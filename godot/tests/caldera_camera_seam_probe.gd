extends SceneTree
## Exact previously black sector1/band6 native fixture, combined actual stage.
## Camera-only inspection. No tire teleport, score, physics or terrain edits.
var g:Node3D
var output:=""
func _initialize()->void:call_deferred("run")
func ray(from:Vector3,to:Vector3,excluded:Array[RID])->Dictionary:
	var q:=PhysicsRayQueryParameters3D.create(from,to,1,excluded);q.hit_back_faces=true;q.hit_from_inside=true
	return root.world_3d.direct_space_state.intersect_ray(q)
func visual_height(w:MountainWorld,p:Vector3)->float:
	var stream:=w.regional_stream;var key:=stream._key(p);var origin:=stream._origin(key);var spacing:=float(stream._visual_spacing(key))
	var lx:=p.x-origin.x;var lz:=p.z-origin.z;var x:=origin.x+floorf(lx/spacing)*spacing;var z:=origin.z+floorf(lz/spacing)*spacing
	var u:float=(p.x-x)/spacing;var v:float=(p.z-z)/spacing
	var h00:=w.height(x,z);var h10:=w.height(x+spacing,z);var h01:=w.height(x,z+spacing)
	if u+v<=1.0:return h00+(h10-h00)*u+(h01-h00)*v
	var h11:=w.height(x+spacing,z+spacing);return h11+(h01-h11)*(1-u)+(h10-h11)*(1-v)
func old_skirt_hit(w:MountainWorld,eye:Vector3,dir:Vector3,limit:float)->Vector2:
	# Return earliest previous arbitrary-depth skirt and actual exact connector
	# intersections along this camera ray before actual physics hit.
	var stream:=w.regional_stream;var p:=stream.profile;var size:=float(RegionalTerrainStream.TILE)
	var origin:=stream._key(eye);var old_hit:=INF;var new_hit:=INF
	for axis in [0,1]:
		var d:float=dir.x if axis==0 else dir.z
		if absf(d)<.00001:continue
		var e:float=eye.x if axis==0 else eye.z;var lo:float=p.minimum.x if axis==0 else p.minimum.y
		var idx:int=origin.x if axis==0 else origin.y
		for k in range(idx-2,idx+4):
			var boundary:=lo+float(k)*size;var t:float=(boundary-e)/d
			if t<=.01 or t>limit:continue
			var q:=eye+dir*t;var other:=stream._key(q);var edge_pos:Vector2;var along:Vector2;var k0:Vector2i;var k1:Vector2i;var local:float
			if axis==0:
				k0=Vector2i(k-1,other.y);k1=Vector2i(k,other.y);edge_pos=Vector2(boundary,p.minimum.y+other.y*size);along=Vector2.DOWN;local=q.z-edge_pos.y
			else:
				k0=Vector2i(other.x,k-1);k1=Vector2i(other.x,k);edge_pos=Vector2(p.minimum.x+other.x*size,boundary);along=Vector2.RIGHT;local=q.x-edge_pos.x
			if not stream.coarse.has(k0) or not stream.coarse.has(k1):continue
			var a:=stream._visual_spacing(k0);var b:=stream._visual_spacing(k1)
			var ha:=RegionalLodSeam.edge_height(p,edge_pos,along,local,a);var hb:=RegionalLodSeam.edge_height(p,edge_pos,along,local,b)
			var depth:=maxf(2.0,float(p.coarse_spacing_m)*.65)
			if p.dense_geometry and ((q.y<=ha and q.y>=ha-depth) or (q.y<=hb and q.y>=hb-depth)):old_hit=minf(old_hit,t)
			if a!=b and q.y>=minf(ha,hb) and q.y<=maxf(ha,hb):new_hit=minf(new_hit,t)
	return Vector2(old_hit,new_hit)
func inspect(label:String,eye:Vector3,target:Vector3,excluded:Array[RID])->void:
	var w:MountainWorld=g.world;var stream:=w.regional_stream;var key:=stream._key(eye)
	var clip=w.caldera_clipmap;var plugin_active:bool=is_instance_valid(clip) and clip.enabled
	var plugin_uses:bool=plugin_active and clip.uses_plugin_visual(Vector2(eye.x,eye.z))
	var plugin_h:Variant=clip.plugin_height(Vector2(eye.x,eye.z)) if plugin_active else null
	var plugin_sample:Variant=plugin_h if plugin_h!=null and is_finite(float(plugin_h)) else null
	var down:=ray(eye+Vector3.UP*200.0,eye-Vector3.UP*250.0,excluded)
	var down_h:Variant=down.position.y if not down.is_empty() else null
	var center:=ray(eye,target,excluded);var hit_dist:float=eye.distance_to(center.position) if not center.is_empty() else -1.0
	var hit_name:String=str(center.collider.get_path()) if not center.is_empty() and center.collider is Node else "none"
	g.camera.global_position=eye;g.camera.look_at(target);g.camera.fov=64.0;g.camera.make_current()
	var vp:=root.get_visible_rect().size;var near_hits:=0;var old_before:=0;var new_before:=0;var rays:=0;var minimum:=INF;var old_min:=INF;var new_min:=INF
	for ix in 9:
		for iz in 5:
			var uv:=Vector2((float(ix)+.5)/9.0,(float(iz)+.5)/5.0)*vp
			var d:Vector3=g.camera.project_ray_normal(uv);var h:=ray(eye,eye+d*100.0,excluded)
			var dist:float=eye.distance_to(h.position) if not h.is_empty() else 100.0
			if dist<5.0:near_hits+=1
			minimum=minf(minimum,dist)
			var seam:=old_skirt_hit(w,eye,d,dist)
			if is_finite(seam.x):old_before+=1;old_min=minf(old_min,seam.x)
			if is_finite(seam.y):new_before+=1;new_min=minf(new_min,seam.y)
			rays+=1
	print("CALDERA CAMERA PROBE ",JSON.stringify({"label":label,"eye":LabTrace.vec(eye),"target":LabTrace.vec(target),"camera_tile":[key.x,key.y],"eye_tile_is_fine":stream.fine.has(key),"eye_visual_spacing":stream._visual_spacing(key),"analytic_h":w.height(eye.x,eye.z),"exact_collision_h":w.surface_fx_height(eye.x,eye.z),"visual_mesh_h":visual_height(w,eye),"actual_ray_ground_h":down_h,"eye_clearance":eye.y-w.surface_fx_height(eye.x,eye.z),"target_clearance":target.y-w.surface_fx_height(target.x,target.z),"clipmap_active":plugin_active,"clipmap_uses_eye":plugin_uses,"clipmap_h":plugin_sample,"clipmap_bounds":str(clip.bounds) if plugin_active else "none","center_ray_hit_distance":hit_dist,"center_ray_hit":hit_name,"center_ray_is_terrain":not center.is_empty() and center.collider==stream.collider,"center_ray_point":LabTrace.vec(center.position) if not center.is_empty() else null,"near_physical_rays":near_hits,"ray_count":rays,"minimum_physical_distance":minimum,"old_skirt_occluded_rays":old_before,"old_skirt_min_distance":old_min if is_finite(old_min) else null,"new_connector_occluded_rays":new_before,"new_connector_min_distance":new_min if is_finite(new_min) else null,"actual_stream":stream.snapshot()}))
func capture(label:String)->void:
	if output.is_empty() or DisplayServer.get_name()=="headless":return
	RenderingServer.render_loop_enabled=true
	for i in 4:await process_frame;await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image();print("CALDERA CAMERA NATIVE ",label," save=",im.save_png(output.path_join(label+".png")))
	RenderingServer.render_loop_enabled=false
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
	if not output.is_empty():DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	for i in 3:g.career.progress.clean_stars[i]=2
	if not g._career_set_stage(3,CareerProgress.Mode.CAREER):quit(2);return
	await physics_frame
	var w:MountainWorld=g.world;var geo:CalderaDistributedGeology=w.caldera_rock_landscape.distributed
	if geo==null:quit(3);return
	g.set_process(false);g.set_physics_process(false)
	for layer in g.find_children("*","CanvasLayer",true,false):layer.visible=false
	var pick:Dictionary={}
	for d in geo.plans:
		if d.sector==1 and d.band==6 and d.id.ends_with("_0"):pick=d;break
	if pick.is_empty():quit(4);return
	var anchor:Vector3=pick.origin;w.sync_region(anchor);geo.sync(anchor,Vector3.ZERO,true);await physics_frame
	var radial:=Vector3(anchor.x-CalderaRadialRegion.CRATER.x,0,anchor.z-CalderaRadialRegion.CRATER.y).normalized();var lateral:=Vector3.UP.cross(radial).normalized()
	var eye:=anchor+radial*14.0+lateral*18.0+Vector3.UP*7.0;eye.y=maxf(eye.y,w.surface_fx_height(eye.x,eye.z)+4.0)
	var target:=anchor-radial*4.0+Vector3.UP*2.2
	geo.visible=false
	var excluded:Array[RID]=[]
	for body in geo.active.values():excluded.append(body.get_rid())
	inspect("exact-original-camera",eye,target,excluded);await capture("01-exact-original-camera")
	# Same camera pose, now correctly sync around the camera's physical cell.
	# Fixture-only; real tire and its score are not moved/modified.
	w.sync_region(eye);w.regional_stream._update_medium_lod(w.regional_stream._key(eye));await physics_frame
	inspect("same-camera-eye-streamed",eye,target,excluded);await capture("02-same-camera-eye-streamed")
	var raised:=eye+Vector3.UP*18.0
	inspect("raised-diagnostic-camera",raised,target,excluded);await capture("03-raised-diagnostic-camera")
	print("CALDERA CAMERA PROBE COMPLETE anchor=",anchor," site=",pick.id," no tire pose or gameplay mutation")
	quit()
