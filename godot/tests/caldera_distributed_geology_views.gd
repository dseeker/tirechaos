extends SceneTree
# Actual native renderer readback + Jolt physics aligned in two distinct
# lower sectors. Same-pose before/after visibility only, no tire posing.
var g:Node3D
var out:=""
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;if not ok:bad+=1
	print(("PASS " if ok else "FAIL ")+label)
func ray(body:StaticBody3D,w:MountainWorld)->bool:
	var shape:CollisionShape3D=body.get_child(0)
	var physical:PackedVector3Array=(shape.shape as ConcavePolygonShape3D).get_faces()
	for i in range(0,physical.size()-2,57):
		var a:Vector3=shape.global_transform*physical[i]
		var b:Vector3=shape.global_transform*physical[i+1]
		var c:Vector3=shape.global_transform*physical[i+2]
		var mid:Vector3=(a+b+c)/3.0
		if mid.y<w.surface_fx_height(mid.x,mid.z)+.36:continue
		var n:Vector3=(b-a).cross(c-a).normalized()
		if n.length()<.5:continue
		var query:=PhysicsRayQueryParameters3D.create(mid+n*.16,mid-n*.16,1)
		query.hit_back_faces=true
		var hit:=w.get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty() and hit.collider==body:return true
	return false
func capture(label:String,at:Vector3,target:Vector3)->void:
	var geo:CalderaDistributedGeology=g.world.caldera_rock_landscape.distributed
	g.camera.global_position=at;g.camera.look_at(target);g.camera.fov=64.0
	for enabled in [false,true]:
		geo.visible=enabled
		RenderingServer.render_loop_enabled=true
		for i in 3:await RenderingServer.frame_post_draw
		var path:=out.path_join(label+("-after" if enabled else "-before")+".png")
		var im:=root.get_texture().get_image()
		print("DISTRIBUTED CAPTURE ",path," result=",im.save_png(path)," draws=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," primitives=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		RenderingServer.render_loop_enabled=false
func measure(geo:CalderaDistributedGeology,label:String)->void:
	var count:=0;var max_error:=0.0;var alignment:=true
	for i in geo.active:
		var d:Dictionary=geo.plans[i]
		var batch:MultiMeshInstance3D=geo.batches[d.group].node
		var pose:=batch.global_transform*batch.multimesh.get_instance_transform(d.group_index)
		var body:StaticBody3D=geo.active[i]
		var shape:CollisionShape3D=body.get_child(0)
		var physical:=Transform3D(body.global_basis.scaled(Vector3.ONE*float(d.factor)),shape.global_position)
		var error:=pose.origin.distance_to(physical.origin)
		max_error=maxf(max_error,error)
		alignment=alignment and batch.multimesh.mesh==geo.source[d.sku] and error<.003 and pose.basis.is_equal_approx(physical.basis)
		count+=1
	check(alignment and count>0,"actual native MultiMesh getter equals matching scaled Jolt source transform "+label)
	print("DISTRIBUTED NATIVE ",label," live=",count," max_world_error_m=",max_error," renderer=",RenderingServer.get_current_rendering_method())
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if out.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	for i in 6:g.career.progress.clean_stars[i]=2 if i<3 else 0
	if not g._career_set_stage(3,CareerProgress.Mode.CAREER):quit(2);return
	await physics_frame
	var w:MountainWorld=g.world
	var geo:CalderaDistributedGeology=w.caldera_rock_landscape.distributed
	if geo==null:quit(3);return
	g.set_process(false);g.set_physics_process(false)
	for layer in g.find_children("*","CanvasLayer",true,false):layer.visible=false
	for pick in [[1,6],[5,7]]:
		var index:= -1
		for i in geo.plans.size():
			var d:Dictionary=geo.plans[i]
			if d.sector==pick[0] and d.band==pick[1] and d.id.ends_with("_0"):index=i;break
		if index<0:check(false,"lower sector native site exists");continue
		var d:Dictionary=geo.plans[index]
		var anchor:Vector3=d.origin
		w.sync_region(anchor);geo.sync(anchor,Vector3.ZERO,true)
		await physics_frame
		var radial:=Vector3(anchor.x-CalderaRadialRegion.CRATER.x,0,anchor.z-CalderaRadialRegion.CRATER.y).normalized()
		var lateral:=Vector3.UP.cross(radial).normalized()
		var eye:=anchor+radial*14.0+lateral*18.0+Vector3.UP*7.0
		eye.y=maxf(eye.y,w.surface_fx_height(eye.x,eye.z)+4.0)
		await capture("sector-%d-band-%d"%pick,eye,anchor-radial*4.0+Vector3.UP*2.2)
		measure(geo,"sector"+str(pick[0]))
		check(geo.active.has(index) and ray(geo.active[index],w),"actual Jolt ray hits selected native visible scan")
	quit(1 if bad>0 else 0)
