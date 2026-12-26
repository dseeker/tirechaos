extends SceneTree
# Genuine native renderer readback and matching Jolt rays at actual far
# woodland/stone habitat sites. Same-pose before/after visibility only.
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
	for i in range(0,physical.size()-2,15):
		var a:Vector3=shape.global_transform*physical[i]
		var b:Vector3=shape.global_transform*physical[i+1]
		var c:Vector3=shape.global_transform*physical[i+2]
		var mid:Vector3=(a+b+c)/3.0
		if mid.y<w.surface_fx_height(mid.x,mid.z)+.18:continue
		var n:Vector3=(b-a).cross(c-a).normalized()
		if n.length()<.5:continue
		var query:=PhysicsRayQueryParameters3D.create(mid+n*.12,mid-n*.12,1)
		query.hit_back_faces=true
		var hit:=w.get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty() and hit.collider==body:return true
	return false
func capture(label:String,at:Vector3,target:Vector3,geo:RegionalUplandLandscape)->void:
	g.camera.global_position=at;g.camera.look_at(target);g.camera.fov=65.0
	for enabled in ([true] if "--upland-after-only" in OS.get_cmdline_user_args() else [false,true]):
		geo.visible=enabled
		RenderingServer.render_loop_enabled=true
		for i in 3:await RenderingServer.frame_post_draw
		var path:=out.path_join(label+("-after" if enabled else "-before")+".png")
		var im:=root.get_texture().get_image()
		print("UPLAND CAPTURE ",path," result=",im.save_png(path)," draws=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," primitives=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)," camera=",LabTrace.vec(at)," focus=",LabTrace.vec(target))
		RenderingServer.render_loop_enabled=false
func measure(geo:RegionalUplandLandscape,label:String)->void:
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
		alignment=alignment and batch.multimesh.mesh==geo.models[d.sku].near and error<.003 and pose.basis.is_equal_approx(physical.basis)
		count+=1
	check(alignment and count>0,"actual native MultiMesh getter and matching scaled source Jolt transform "+label)
	print("UPLAND NATIVE ",label," live=",count," max_world_error_m=",max_error," renderer=",RenderingServer.get_current_rendering_method())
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
		# Three actual independent elevation/longitudinal habitat samples
		# per region: exposed upper, middle slope, lower sheltered woods.
		var samples:=[["upper",.15,.36,"weathered rock"],["mid",.40,.64,"woodland"],["lower",.67,.88,"woodland"]]
		for sample in samples:
			var ix:= -1
			# Select the independently authored site; fallback to another
			# valid source kind if the actual ecological mask excludes woods.
			for preferred in [sample[3],"weathered rock"]:
				for i in geo.plans.size():
					var d:Dictionary=geo.plans[i]
					if d.kind!=preferred:continue
					var p:Vector2=d.p
					var rel:float=(p.x-w.regional_profile.minimum.x)/w.regional_profile.dimensions().x
					if rel<sample[1] or rel>sample[2]:continue
					if absf(p.y)<w.regional_profile.maximum.y*.20:continue
					ix=i;break
				if ix>=0:break
			if ix<0:check(false,"native distant habitat site exists "+str(sample[0]));continue
			var d:Dictionary=geo.plans[ix]
			var kind:String=d.kind
			var anchor:Vector3=d.origin
			w.sync_region(anchor);geo.sync(anchor,Vector3.ZERO,true)
			await physics_frame
			# Actual terrain clearance independent of camera floor. Overhead
			# enough to clear leaf canopy and the real solid rock envelope.
			var eye:=anchor+Vector3(-26,12,23)
			eye.y=maxf(eye.y,w.surface_fx_height(eye.x,eye.z)+9.0)
			await capture("%s-%s-%s"%["irish" if stage==0 else "highland",sample[0],kind.replace(" ","-")],eye,anchor+Vector3(12,1.8,0),geo)
			measure(geo,"stage"+str(stage)+" "+kind)
			check(geo.active.has(ix) and ray(geo.active[ix],w),"actual Jolt ray hits selected native visible "+kind)
	print("UPLAND NATIVE QA ",checks," checks, ",bad," failures")
	quit(1 if bad>0 else 0)
