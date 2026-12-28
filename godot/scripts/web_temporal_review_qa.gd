extends RefCounted
## QA-only read-only actual rendered-frame observer. No input, pause, clock,
## scoring, camera, material, physics or save writes. Not used in normal Web.
const FRAME_COUNT:=60
const MAX_IMAGE_BYTES:=2_000_000
var owner:Node
var mode:=""
var ready_count:=0
var run_count:=0
var run_id:=-1
var last_frames:Dictionary={}
var failed:=false
var probe_world:Dictionary={}

func attach(node:Node,selected:String)->void:
	if selected not in ["images","timing"]: return
	owner=node
	mode=selected
	JavaScriptBridge.eval("window.__tireChaosTemporal={rows:[],error:'',ready:0,running:0,mode:"+JSON.stringify(mode)+"}")
	RenderingServer.frame_post_draw.connect(_after_draw)

func detach()->void:
	if RenderingServer.frame_post_draw.is_connected(_after_draw):RenderingServer.frame_post_draw.disconnect(_after_draw)

func _fail(reason:String)->void:
	failed=true
	JavaScriptBridge.eval("window.__tireChaosTemporal.error="+JSON.stringify(reason))
	detach()

static func _v(v:Vector3)->Array:
	return [v.x,v.y,v.z]
static func _basis(b:Basis)->Array:
	return [_v(b.x),_v(b.y),_v(b.z)]
static func _transform(t:Transform3D)->Dictionary:
	return {"origin":_v(t.origin),"basis":_basis(t.basis)}

func _shadow(scene:Node)->Dictionary:
	for projector in owner.get_tree().get_nodes_in_group("web_projected_ground_shadows"):
		if not projector is WebStableGroundShadows:continue
		var id:int=scene.tire.get_instance_id()
		var s:Dictionary=projector.snapshot()
		s["oriented_shape_bounds"]=projector.oriented_shape_bounds
		if not projector.active.has(id):return s
		var slot:Dictionary=projector.slots[projector.active[id]]
		var visual:MeshInstance3D=slot.visual
		var bounds:AABB=visual.get_aabb()
		s["hero_mesh_visible"]=visual.visible
		s["hero_mesh_anchor"]=_v(visual.global_position)
		s["hero_mesh_bounds"]={"position":_v(bounds.position),"size":_v(bounds.size)}
		s["hero_update_seconds"]=float(slot.updated)
		s["hero_strength"]=float(slot.mat.get_shader_parameter("strength"))
		s["hero_slot"]=int(projector.active[id])
		var mesh:Mesh=visual.mesh
		var world_points:Array=[]
		var pixel_points:Array=[]
		if mode=="images" and visual.visible and mesh.get_surface_count()>0:
			var arrays:=mesh.surface_get_arrays(0)
			if not arrays.is_empty() and arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array:
				for point:Vector3 in arrays[Mesh.ARRAY_VERTEX]:
					var world_point:=visual.to_global(point)
					world_points.append(_v(world_point))
					var pixel:Vector2=scene.camera.unproject_position(world_point)
					pixel_points.append([pixel.x,pixel.y])
		s["hero_mesh_world_points"]=world_points
		s["hero_mesh_viewport_points"]=pixel_points
		return s
	return {"backend":"missing"}

func _ground_probes(scene:Node,phase:String,viewport_size:Vector2)->Array:
	# Fixed actual terrain points per phase, projected through the actual eye.
	# Observations are not occlusion classification; never mutate terrain.
	if not "world" in scene or not scene.world is MountainWorld:return []
	if not probe_world.has(phase):
		var points:Array=[]
		var center:Vector3=scene.tire.global_position
		var bounds:Array=scene.world.physical_bounds()
		for dx:float in [-4.0,-2.0,-1.0,1.0,2.0,4.0]:
			for dz:float in [-4.0,-2.0,-1.0,1.0,2.0,4.0]:
				var x:=center.x+dx
				var z:=center.z+dz
				if x<bounds[0] or x>bounds[1] or z<bounds[2] or z>bounds[3]:continue
				if scene.world.surface_kind(x,z)!="GRASS":continue
				var pos:=Vector3(x,scene.world.height(x,z),z)
				points.append(pos)
		probe_world[phase]=points
	var observations:Array=[]
	for i in probe_world[phase].size():
		var p:Vector3=probe_world[phase][i]
		if scene.camera.is_position_behind(p):continue
		var uv:Vector2=scene.camera.unproject_position(p)/viewport_size
		if uv.x<0.02 or uv.x>0.98 or uv.y<0.02 or uv.y>0.98:continue
		observations.append({"id":i,"world":_v(p),"uv":[uv.x,uv.y]})
	return observations

func _after_draw()->void:
	if failed or not is_instance_valid(owner):detach();return
	var scene:=owner.get_tree().current_scene
	if scene==null or not "tire" in scene or not "camera" in scene or not "career_hits" in scene:return
	if not is_instance_valid(scene.tire) or not is_instance_valid(scene.camera):return
	var phase:String=str(scene.state)
	if phase=="READY":
		if ready_count>=FRAME_COUNT:return
	elif phase=="RUNNING":
		if ready_count!=FRAME_COUNT or scene.distance<4.0 or run_count>=FRAME_COUNT:return
		if run_id<0:run_id=int(scene.run_id)
		if int(scene.run_id)!=run_id:_fail("run changed within observed rolling sequence");return
	else:return
	var shadows:=_shadow(scene)
	if shadows.get("backend")!="world_ground_projected_mesh":
		_fail("projected backend unavailable");return
	if phase=="READY" and ready_count==0 and not shadows.get("hero_mesh_visible",false):return
	var frame:=Engine.get_process_frames()
	var physics:=Engine.get_physics_frames()
	if last_frames.has(phase) and frame!=int(last_frames[phase])+1:
		_fail("nonconsecutive actual post-draw process IDs");return
	last_frames[phase]=frame
	var viewport:=owner.get_viewport()
	var out_size:=viewport.get_visible_rect().size
	var row:Dictionary={
		"phase":phase,"process_frame":frame,"physics_frame":physics,
		"engine_version":str(Engine.get_version_info().string),"render_method":RenderingServer.get_current_rendering_method(),
		"tick":int(scene.tick),"run_id":int(scene.run_id),"time_usec":Time.get_ticks_usec(),"scene_time":float(scene.time),
		"distance":float(scene.distance),"score":int(scene.stage_score),
		"hits":scene.career_hits.hits.size(),"world":scene.scene_file_path,
		"tire":_transform(scene.tire.global_transform),"velocity":_v(scene.tire.linear_velocity),
		"angular_velocity":_v(scene.tire.angular_velocity),"camera":_transform(scene.camera.global_transform),
		"fov":float(scene.camera.fov),"near":float(scene.camera.near),"far":float(scene.camera.far),
		"viewport":[out_size.x,out_size.y],"scale":viewport.scaling_3d_scale,"shadow":shadows,
		"quality":int(owner.get_node("/root/PlayerSettings").values["quality"]),
		"physics_paused":owner.get_tree().paused,"time_scale":Engine.time_scale,
		"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	}
	if mode=="images" and "world" in scene and scene.world is MountainWorld and is_instance_valid(scene.world.regional_upland_landscape):
		var ecology:RegionalGroundEcology=scene.world.regional_upland_landscape.ground_ecology
		if is_instance_valid(ecology):row["ecology"]=ecology.snapshot()
	if mode=="images":
		row["terrain_probe_points"]=_ground_probes(scene,phase,out_size)
		var image:=viewport.get_texture().get_image()
		if image==null or image.is_empty():_fail("actual post-draw viewport readback unavailable");return
		var png:=image.save_png_to_buffer()
		if png.is_empty() or png.size()>MAX_IMAGE_BYTES:_fail("empty or oversized actual PNG");return
		if frame!=Engine.get_process_frames() or physics!=Engine.get_physics_frames():
			_fail("frame identity changed during actual image readback");return
		row["png"]=Marshalls.raw_to_base64(png)
		row["image_process_frame"]=frame
		row["image_physics_frame"]=physics
		row["image_size"]=[image.get_width(),image.get_height()]
	if phase=="READY":ready_count+=1
	else:run_count+=1
	var js:="(()=>{let q=window.__tireChaosTemporal;if(q.rows.length>=120){q.error='bounded row overflow';return;}q.rows.push("+JSON.stringify(row)+");q.ready="+str(ready_count)+";q.running="+str(run_count)+";})()"
	JavaScriptBridge.eval(js)
	if run_count==FRAME_COUNT:detach()
