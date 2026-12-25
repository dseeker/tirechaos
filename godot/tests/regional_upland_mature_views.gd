extends SceneTree
# Actual mature grove source-only visible A/B, same camera, same
# terrain+original vegetation+targets. Native renderer readback.
var g:Node3D
var out:=""
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;if not ok:bad+=1
	print(("PASS " if ok else "FAIL ")+msg)
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if out.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	for i in 6:g.career.progress.clean_stars[i]=2 if i<1 else 0
	for stage in [0,1]:
		if stage>0:
			if not g._career_set_stage(stage,CareerProgress.Mode.CAREER):quit(2);return
			await physics_frame
		var w:MountainWorld=g.world
		var geo:RegionalUplandLandscape=w.regional_upland_landscape
		if geo==null:quit(3);return
		g.set_process(false);g.set_physics_process(false)
		for layer in g.find_children("*","CanvasLayer",true,false):layer.visible=false
		for side in [-1,1]:
			var chosen:=-1
			for i in range(geo.base_macro_count,geo.plans.size()):
				var d:Dictionary=geo.plans[i]
				if d.kind=="mature woodland" and signf(d.p.y)==side:
					chosen=i;break
			if chosen<0:check(false,"actual mature grove side");continue
			var d:Dictionary=geo.plans[chosen]
			var anchor:Vector3=d.origin
			w.sync_region(anchor);geo.sync(anchor,Vector3.ZERO,true)
			await physics_frame
			var camera:=anchor+Vector3(-36.0,12.0,30.0*side)
			camera.y=maxf(camera.y,w.surface_fx_height(camera.x,camera.z)+8.0)
			g.camera.global_position=camera;g.camera.look_at(anchor+Vector3(10,6,0));g.camera.fov=65.
			var name:=("irish" if stage==0 else "highland")+("-negative" if side<0 else "-positive")
			for show in [false,true]:
				for group in geo.batches.values():
					if group.sku==d.sku:group.node.visible=show
				RenderingServer.render_loop_enabled=true
				for f in 3:await RenderingServer.frame_post_draw
				var path:=out.path_join(name+("-after" if show else "-before")+".png")
				print("MATURE CAPTURE ",path," result=",root.get_texture().get_image().save_png(path)," draws=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," primitives=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)," camera=",LabTrace.vec(camera)," focus=",LabTrace.vec(anchor+Vector3(10,6,0)))
				RenderingServer.render_loop_enabled=false
			if not geo.active.has(chosen):check(false,"mature selected physical tree active");continue
			var body:StaticBody3D=geo.active[chosen]
			var col:CollisionShape3D=body.get_child(0)
			var batch:MultiMeshInstance3D=geo.batches[d.group].node
			var pose:=batch.global_transform*batch.multimesh.get_instance_transform(d.group_index)
			var physical:=Transform3D(body.global_basis.scaled(Vector3.ONE*float(d.factor)),col.global_position)
			var error:=pose.origin.distance_to(physical.origin)
			check(error<.003 and pose.basis.is_equal_approx(physical.basis),"native actual mature source and exact Jolt transform error="+str(error))
			var src:PackedVector3Array=col.shape.get_faces()
			var hit_ok:=false
			for k in range(0,src.size()-2,3):
				var a:Vector3=col.global_transform*src[k]
				var b:Vector3=col.global_transform*src[k+1]
				var c:Vector3=col.global_transform*src[k+2]
				var midpoint:Vector3=(a+b+c)/3.0
				if midpoint.y<w.surface_fx_height(midpoint.x,midpoint.z)+.5:continue
				var normal:Vector3=(b-a).cross(c-a).normalized()
				if normal.length()<.5:continue
				var hit:=body.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(midpoint+normal*.12,midpoint-normal*.12,1))
				if not hit.is_empty() and hit.collider==body:hit_ok=true;break
			check(hit_ok,"genuine Jolt ray on visible mature source trunk")
	print("MATURE NATIVE QA ",checks," checks, ",bad," failures")
	quit(1 if bad>0 else 0)
