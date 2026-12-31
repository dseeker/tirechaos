extends SceneTree
## Actual native non-gameplay visual inspection of existing licensed actors.
## Independent same-World3D viewport/camera; never moves the gameplay camera,
## tire, targets, water, life clock, score or settings. No simulated impact.
var game:Node3D
var inspect_view:=SubViewport.new()
var inspect_cam:=Camera3D.new()
var output:=""
var failures:=0
var report:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func v(p:Vector3)->Array:return [p.x,p.y,p.z]
func check(ok:bool,label:String)->void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func actual_group(pocket:int)->Array[DescentTarget]:
	var x:Array[DescentTarget]=[]
	for a in game.world.wildlife:
		if is_instance_valid(a) and a.has_meta("irish_wildlife_pocket") and int(a.get_meta("irish_wildlife_pocket"))==pocket:x.append(a)
	return x
func center_of(group:Array[DescentTarget])->Vector3:
	var center:=Vector3.ZERO
	for a in group:center+=a.global_position
	return center/float(maxi(1,group.size()))
func clear_los(from:Vector3,to:Vector3)->bool:
	for i in range(1,16):
		var p:=from.lerp(to,float(i)/16.)
		if game.world.surface_fx_height(p.x,p.z)>p.y-.14:return false
	return true
func group_eye(group:Array[DescentTarget])->Dictionary:
	var center:=center_of(group)
	var radius:=0.
	for a in group:radius=maxf(radius,Vector2(a.global_position.x-center.x,a.global_position.z-center.z).length())
	var distance:=maxf(8.,radius*1.75+5.6)
	var target:=center+Vector3.UP*.38
	var best:Dictionary={}
	for i in 12:
		var theta:=TAU*float(i)/12.+.31
		var point:=center+Vector3(cos(theta)*distance,0.,sin(theta)*distance)
		point.y=game.world.surface_fx_height(point.x,point.z)+2.25
		var clear_count:=0
		for a in group:
			if clear_los(point,a.global_position+Vector3.UP*.25):clear_count+=1
		if best.is_empty() or clear_count>int(best.clear_count):
			best={"eye":point,"target":target,"clear_count":clear_count,"group_count":group.size(),"fov":45.}
		if clear_count==group.size():break
	return best
func actors(group:Array[DescentTarget])->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	for a in group:out.append({"id":a.target_id,"kind":a.kind,"position":v(a.global_position),"actual_clip":a.animal_clip,"model":a.animal_model.scene_file_path if is_instance_valid(a.animal_model) else ""})
	return out
func capture(label:String,eye:Vector3,target:Vector3,fov:float,group:Array[DescentTarget],birds:Array[Dictionary]=[])->void:
	inspect_cam.global_position=eye;inspect_cam.look_at(target,Vector3.UP);inspect_cam.fov=fov
	inspect_view.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var pic:=inspect_view.get_texture().get_image()
	var ok:=pic!=null and not pic.is_empty() and pic.get_width()==1280 and pic.get_height()==720
	if ok:
		var low:=INF;var high:=-INF
		for y in range(80,650,80):
			for x in range(80,1200,100):
				var color:=pic.get_pixel(x,y)
				var lum:=color.get_luminance()
				low=minf(low,lum);high=maxf(high,lum)
		ok=high-low>.03 and pic.save_png(output.path_join(label+".png"))==OK
	check(ok,"actual native inspection image "+label)
	report.append({"label":label,"actual_png":ok,"eye":v(eye),"target":v(target),"fov":fov,"actual_life_clock_s":game.world.life_clock,
		"actual_physics_tick":Engine.get_physics_frames(),"actors":actors(group),"actual_birds":birds,"non_gameplay_inspection":true})
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--wildlife-inspection-dir="):output=arg.trim_prefix("--wildlife-inspection-dir=")
	check(not output.is_empty() and OS.get_environment("IRISH_WILDLIFE_VISUAL_ISOLATED")=="1" and "irish-wildlife-visual" in OS.get_environment("XDG_DATA_HOME") and DisplayServer.get_name()!="headless","actual native isolated inspection")
	if failures>0:quit(2);return
	check(DirAccess.make_dir_recursive_absolute(output)==OK,"native output directory")
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game)
	for i in 12:await physics_frame
	if not is_instance_valid(game.world) or not is_instance_valid(game.tire) or not is_instance_valid(game.camera):check(false,"actual Ireland stage loaded");quit(2);return
	check(game.next_gen_career and game.biome==0 and game.state=="READY" and game.tire.freeze and ExperimentalFeatures.runtime_requested(&"irish_wildlife_pockets"),"actual unmodified READY wildlife geometry")
	inspect_view.size=Vector2i(1280,720)
	inspect_view.world_3d=game.get_world_3d()
	inspect_view.msaa_3d=root.msaa_3d
	inspect_view.screen_space_aa=root.screen_space_aa
	inspect_view.use_taa=root.use_taa
	inspect_view.scaling_3d_scale=root.scaling_3d_scale
	inspect_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(inspect_view);inspect_view.add_child(inspect_cam)
	inspect_cam.near=.08;inspect_cam.far=game.camera.far;inspect_cam.cull_mask=game.camera.cull_mask;inspect_cam.make_current()
	check(root.get_camera_3d()==game.camera and inspect_view.get_camera_3d()==inspect_cam,"independent inspection camera and original gameplay camera remain active in respective viewports")
	var cows:=actual_group(0)
	var sheep:=actual_group(1)
	var pigs:=actual_group(2)
	check(cows.size()>=2 and sheep.size()>=3 and pigs.size()>=2,"actual natural nearby licensed cow/sheep/pig groups available")
	if failures>0:quit(2);return
	for pair in [["near_cows",cows],["near_sheep",sheep],["mid_pigs",pigs]]:
		var group:Array[DescentTarget]=pair[1]
		var pose:=group_eye(group)
		check(int(pose.clear_count)>=2,"actual terrain sightline to natural group "+String(pair[0]))
		await capture(pair[0],pose.eye,pose.target,float(pose.fov),group)
	var birds:Array[Dictionary]=[]
	var focus:=Vector3.ZERO
	for i in mini(2,game.world.birds.size()):
		var bird:Node3D=game.world.birds[i]
		birds.append({"name":String(bird.name),"actual_position":v(bird.global_position)})
		focus+=bird.global_position
	check(not birds.is_empty(),"actual existing flying bird actors")
	if not birds.is_empty():
		focus/=float(birds.size())
		var eye:=focus+Vector3(-11.,0.,-7.)
		eye.y=game.world.surface_fx_height(eye.x,eye.z)+3.6
		await capture("upper_meadow_birds",eye,focus,58.,[],birds)
	var near_group:Array[DescentTarget]=[]
	near_group.append_array(cows);near_group.append_array(sheep)
	var wide_center:=center_of(near_group)
	var wideshot:=wide_center+Vector3(-75.,0.,0.)
	wideshot.y=game.world.surface_fx_height(wideshot.x,wideshot.z)+13.5
	await capture("wide_upper_meadow_distribution",wideshot,wide_center+Vector3(10.,0.,0.),61.,near_group)
	# Fixed camera at actual sheep group; only real game clock advances.
	var gait_pose:=group_eye(sheep)
	await capture("sheep_gait_00",gait_pose.eye,gait_pose.target,43.,sheep)
	var begin:=int(report[-1].actual_physics_tick)
	for i in range(1,9):
		while Engine.get_physics_frames()<begin+i*2*Engine.physics_ticks_per_second:await physics_frame
		await capture("sheep_gait_%02d"%(i*2),gait_pose.eye,gait_pose.target,43.,sheep)
	check(Engine.get_physics_frames()>=begin+16*Engine.physics_ticks_per_second,"actual sixteen-second moving gait inspection sequence")
	check(game.state=="READY" and game.tire.freeze and game.career_hits.hits.is_empty() and game.career_hits.launches==0 and game.stage_score==0 and root.get_camera_3d()==game.camera,"original gameplay camera, state, score and frozen tire untouched")
	var rec:Dictionary={"actual_native_renderer":RenderingServer.get_current_rendering_method(),"actual_gpu":RenderingServer.get_video_adapter_name(),"actual_window":DisplayServer.get_name(),"actual_raster":true,"physical_user_gpu_qualification":false,
		"non_gameplay_inspection":true,"actual_images":report,"failures":failures}
	var file:=FileAccess.open(output.path_join("inspection.json"),FileAccess.WRITE)
	if file!=null:file.store_string(JSON.stringify(rec));file.close()
	print("IRISH_WILDLIFE_NATIVE_INSPECTION "+JSON.stringify(rec))
	game.trace.close()
	quit(0 if failures==0 else 1)
