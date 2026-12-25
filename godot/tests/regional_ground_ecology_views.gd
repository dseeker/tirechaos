extends SceneTree
# Native actual existing terrain and optional botanical/grove geometry only.
# Independent fixed full-stage samples, not hand-placed showcase vegetation.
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
		var world:MountainWorld=g.world
		var geo:RegionalUplandLandscape=world.regional_upland_landscape
		var ground:RegionalGroundEcology=geo.ground_ecology
		if ground==null:quit(3);return
		g.set_process(false);g.set_physics_process(false)
		for layer in g.find_children("*","CanvasLayer",true,false):layer.visible=false
		var p:RegionalTerrainScale=geo.profile
		# Independent upper/middle/lower samples from the same deterministic
		# normalized stage grid. Low tire-height/medium terrain vistas.
		var samples:=[["upper-close",Vector2(.23,.31),1.25,13.],["mid-close",Vector2(.49,.67),1.5,17.],["lower-middle",Vector2(.77,.39),6.5,32.]]
		if "--ground-separated-views" in OS.get_cmdline_user_args():samples=samples.slice(0,2) if stage==0 else samples.slice(1,3)
		for sample in samples:
			var q:Vector2=p.minimum+p.dimensions()*sample[1]
			var eye:=Vector3(q.x,world.surface_fx_height(q.x,q.y)+float(sample[2]),q.y)
			var target_x:=q.x+float(sample[3])
			var target_z:=q.y+5.0
			var focus:=Vector3(target_x,world.surface_fx_height(target_x,target_z)+1.2,target_z)
			world.sync_region(eye);geo.sync(eye,Vector3.ZERO,true);ground.sync(eye,true)
			await physics_frame
			g.camera.global_position=eye;g.camera.look_at(focus);g.camera.fov=65.
			var name:=("irish" if stage==0 else "highland")+"-"+str(sample[0])
			var modes:=["before","ground-only","after"] if "--ground-separated-views" in OS.get_cmdline_user_args() else ["before","after"]
			for mode in modes:
				ground.visible=mode!="before"
				for group in geo.batches.values():
					if str(geo.models[group.sku].role).ends_with("-grove"):group.node.visible=mode=="after"
				RenderingServer.render_loop_enabled=true
				for f in 3:await RenderingServer.frame_post_draw
				var path:=out.path_join(name+"-"+mode+".png")
				print("GROUND CAPTURE ",path," result=",root.get_texture().get_image().save_png(path)," draws=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," primitives=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)," camera=",LabTrace.vec(eye)," focus=",LabTrace.vec(focus)," actual=",JSON.stringify(ground.snapshot()))
				RenderingServer.render_loop_enabled=false
			var max_error:=0.0;var seen:=0
			for d in ground.live.values():
				for node:MultiMeshInstance3D in d.nodes:
					if node.multimesh.instance_count==0:continue
					var t:=node.global_transform*node.multimesh.get_instance_transform(0)
					var error:=absf(t.origin.y-world.surface_fx_height(t.origin.x,t.origin.z)+.025)
					max_error=maxf(max_error,error);seen+=1
			for d in ground.close_live.values():
				for node:MultiMeshInstance3D in d.nodes:
					if node.multimesh.instance_count==0:continue
					var t:=node.global_transform*node.multimesh.get_instance_transform(0)
					var error:=absf(t.origin.y-world.surface_fx_height(t.origin.x,t.origin.z)+.019)
					max_error=maxf(max_error,error);seen+=1
			check(seen>0 and max_error<.006,"actual native grass/heather/fern submitted root to physical terrain maxerror="+str(max_error)+" batches="+str(seen))
			check(ground.find_children("*","CollisionObject3D",true,false).is_empty(),"pure visual botanical geometry, no new hidden collider")
	print("GROUND NATIVE QA ",checks," checks, ",bad," failures")
	quit(1 if bad>0 else 0)
