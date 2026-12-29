extends RefCounted
## QA-only actual rendered-frame observer. Ordinary QA is read-only. The
## explicit aligned-image lane may only defer one actual browser Space
## press/release to an exact final READY draw; it never changes body, clock,
## camera, material, solver, scoring or save state. Not used in normal Web.
const FRAME_COUNT:=60
const MAX_IMAGE_BYTES:=2_000_000
const ALIGNED_START_TICK:=56
const ALIGNED_STRIDE:=8
const ALIGNED_FIRST_DRAW:=7
const ALIGNED_PRE_ROLL_COUNT:=6
var owner:Node
var mode:=""
var ready_count:=0
var run_count:=0
var run_id:=-1
var last_frames:Dictionary={}
var failed:=false
var probe_world:Dictionary={}
var aligned_launch:=false
var alignment:Dictionary={}
var launch_press:InputEventKey
var launch_release:InputEventKey
var delivering_launch:=false

func attach(node:Node,selected:String,aligned:=false)->void:
	if selected not in ["images","timing"]: return
	owner=node
	mode=selected
	aligned_launch=aligned and mode=="images"
	if aligned_launch:
		alignment={"mode":"public_space_at_final_ready_draw","start_tick":ALIGNED_START_TICK,"stride":ALIGNED_STRIDE,"pre_roll":[]}
	JavaScriptBridge.eval("window.__tireChaosTemporal={rows:[],error:'',ready:0,running:0,mode:"+JSON.stringify(mode)+"}")
	RenderingServer.frame_post_draw.connect(_after_draw)
	if aligned_launch:_publish_alignment()

func _publish_alignment()->void:
	JavaScriptBridge.eval("window.__tireChaosTemporal.alignment="+JSON.stringify(alignment))

func capture_launch_input(event:InputEvent)->bool:
	# A real DOM Playwright Space event reaches the engine's keyboard input
	# path. Own just that pressed/released pair until the final READY draw.
	# During the replay guard the exact duplicated event goes through the
	# existing viewport handlers, including the scene's public advance().
	if not aligned_launch or failed or delivering_launch or alignment.has("launch"):return false
	var key:=event as InputEventKey
	if key==null or key.keycode!=KEY_SPACE:return false
	var scene:=owner.get_tree().current_scene
	if scene==null or not "tick" in scene or scene.state!="READY" or int(scene.tick)!=0 or ready_count>=FRAME_COUNT or key.echo:
		_fail("aligned Space received outside legal READY capture");return true
	var witness:Dictionary={"process_frame":Engine.get_process_frames(),"physics_frame":Engine.get_physics_frames(),"tick":int(scene.tick),"run_id":int(scene.run_id),"keycode":int(key.keycode),"pressed":bool(key.pressed),"echo":bool(key.echo)}
	if key.pressed:
		if launch_press!=null:_fail("duplicate aligned Space press");return true
		launch_press=key.duplicate() as InputEventKey
		alignment["request_press"]=witness
	else:
		if launch_press==null or launch_release!=null:_fail("unmatched aligned Space release");return true
		launch_release=key.duplicate() as InputEventKey
		alignment["request_release"]=witness
	_publish_alignment()
	return true

func _deliver_aligned_launch(scene:Node,frame:int,physics:int)->void:
	if launch_press==null or launch_release==null or scene.state!="READY" or int(scene.tick)!=0 or not scene.tire.freeze:
		_fail("missing genuine browser Space pair or frozen READY at launch anchor");return
	var before:Dictionary={"state":str(scene.state),"run_id":int(scene.run_id),"shots":int(scene.shots),"tick":int(scene.tick),"frozen":bool(scene.tire.freeze)}
	delivering_launch=true
	owner.get_viewport().push_input(launch_press,true)
	owner.get_viewport().push_input(launch_release,true)
	delivering_launch=false
	launch_press=null
	launch_release=null
	var after:Dictionary={"state":str(scene.state),"run_id":int(scene.run_id),"shots":int(scene.shots),"tick":int(scene.tick),"frozen":bool(scene.tire.freeze),"velocity":_v(scene.tire.linear_velocity)}
	if after.state!="RUNNING" or after.run_id!=before.run_id+1 or after.shots!=before.shots-1 or after.tick!=0 or after.frozen or not scene.tire.linear_velocity.is_finite() or scene.tire.linear_velocity.length()<=0.0 or frame!=Engine.get_process_frames() or physics!=Engine.get_physics_frames():
		_fail("public viewport Space did not synchronously launch at tick zero");return
	run_id=after.run_id
	alignment["launch"]={"process_frame":frame,"physics_frame":physics,"before":before,"after":after,"time_scale":Engine.time_scale,"physics_paused":owner.get_tree().paused}
	_publish_alignment()

func _aligned_pre_roll(scene:Node)->void:
	# Maintain actual software readback workload between the legal launch
	# and the predetermined first moving solver tick. These are diagnostic
	# hashes only; never substituted for any of the required 120 PNG rows.
	var frame:=Engine.get_process_frames()
	var physics:=Engine.get_physics_frames()
	var index:int=alignment.pre_roll.size()+1
	var tick:int=scene.tick
	if tick!=index*ALIGNED_STRIDE or tick>=ALIGNED_START_TICK or frame!=int(alignment.launch.process_frame)+index or physics!=int(alignment.launch.physics_frame)+tick or int(scene.run_id)!=run_id or owner.get_tree().paused or Engine.time_scale!=1.0:
		_fail("aligned pre-roll missed exact launch-local solver tick");return
	var shadows:=_shadow(scene)
	if shadows.get("backend")!="world_ground_projected_mesh":
		_fail("projected backend unavailable during pre-roll");return
	var image:=owner.get_viewport().get_texture().get_image()
	if image==null or image.is_empty():_fail("actual pre-roll viewport readback unavailable");return
	var png:=image.save_png_to_buffer()
	if png.is_empty() or png.size()>MAX_IMAGE_BYTES:_fail("empty or oversized actual pre-roll PNG");return
	var hash:=HashingContext.new()
	if hash.start(HashingContext.HASH_SHA256)!=OK or hash.update(png)!=OK:
		_fail("actual pre-roll SHA failed");return
	var digest:=hash.finish().hex_encode()
	if frame!=Engine.get_process_frames() or physics!=Engine.get_physics_frames():
		_fail("pre-roll frame identity changed during readback");return
	alignment.pre_roll.append({"tick":tick,"process_frame":frame,"physics_frame":physics,"scene_time":float(scene.time),"distance":float(scene.distance),"process_delta_seconds":owner.get_process_delta_time(),"environment_clocks":_environment_clocks(scene),"time_scale":Engine.time_scale,"image_size":[image.get_width(),image.get_height()],"png_sha256":digest})
	_publish_alignment()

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

func _environment_clocks(scene:Node)->Dictionary:
	# Observations only. These actual simulation/material clocks help a
	# separate READY raster postmortem diagnose animated background
	# variation. They do not relax exact pose or raw PNG equality.
	if not "world" in scene or not scene.world is MountainWorld:return {}
	var world:MountainWorld=scene.world
	var clocks:Dictionary={"world_life_clock":float(world.life_clock)}
	for pair in [["ground_wind_clock",world.ground_material,"wind_clock"],["meadow_wind_clock",world.meadow_material,"wind_clock"],["regional_weather_clock",world.regional_drift_material,"weather_clock"]]:
		if not is_instance_valid(pair[1]):continue
		var clock:Variant=pair[1].get_shader_parameter(pair[2])
		if clock is float or clock is int:clocks[pair[0]]=float(clock)
	return clocks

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
		if ready_count!=FRAME_COUNT or run_count>=FRAME_COUNT:return
		if aligned_launch:
			if not alignment.has("launch"):_fail("RUNNING without aligned public launch witness");return
			if run_count==0 and int(scene.tick)<ALIGNED_START_TICK:
				_aligned_pre_roll(scene)
				return
			var expected_tick:=ALIGNED_START_TICK+ALIGNED_STRIDE*run_count
			var expected_frame:=int(alignment.launch.process_frame)+ALIGNED_FIRST_DRAW+run_count
			if int(scene.tick)!=expected_tick or scene.distance<4.0 or Engine.get_process_frames()!=expected_frame or Engine.get_physics_frames()!=int(alignment.launch.physics_frame)+expected_tick or Engine.time_scale!=1.0 or owner.get_tree().paused or alignment.pre_roll.size()!=ALIGNED_PRE_ROLL_COUNT:
				_fail("aligned moving draw missed predeclared exact solver tick");return
		elif scene.distance<4.0:return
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
	var version:=Engine.get_version_info()
	var row:Dictionary={
		"phase":phase,"process_frame":frame,"physics_frame":physics,
		"engine_version":str(version.string),"engine_identity":{"major":int(version.major),"minor":int(version.minor),"patch":int(version.patch),"status":str(version.status),"build":str(version.build),"hash":str(version.hash)},
		"render_method":RenderingServer.get_current_rendering_method(),"process_delta_seconds":owner.get_process_delta_time(),"environment_clocks":_environment_clocks(scene),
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
	if aligned_launch and phase=="READY" and ready_count==FRAME_COUNT:
		_deliver_aligned_launch(scene,frame,physics)
	if run_count==FRAME_COUNT:detach()
