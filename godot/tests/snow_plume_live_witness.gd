extends RefCounted
## QA-only native rendered observation. Never changes production particles.
var tracked:Dictionary={}
var frames:Array[Dictionary]=[]
func observe(nodes:Array[GPUParticles3D],cam:Camera3D,frame:int,simulation_seconds:float)->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	if DisplayServer.get_name()=="headless" or RenderingServer.get_rendering_device()==null:return result
	for fx:GPUParticles3D in nodes:
		if not is_instance_valid(fx) or fx.draw_pass_1==null:continue
		var id:=str(fx.get_instance_id())
		if not tracked.has(id):
			tracked[id]={"first_frame":frame,"first_tick":Engine.get_physics_frames(),"first_sim_seconds":simulation_seconds,"finished":false,"finished_process":-1}
			fx.finished.connect(_finished.bind(id))
		var state:Dictionary=tracked[id]
		var local:=fx.capture_aabb()
		var padding:float=fx.draw_pass_1.get_aabb().get_longest_axis_size()
		var excess:=local.get_longest_axis_size()-2.*padding
		var bounds:=_project(cam,fx.global_transform,local)
		var age:=simulation_seconds-float(state.first_sim_seconds)
		var row:Dictionary={"id":id,"frame":frame,"process_frame":Engine.get_process_frames(),"physics_tick":Engine.get_physics_frames(),"one_shot":fx.one_shot,"lifetime_s":fx.lifetime,"emitting":fx.emitting,"finished":state.finished,"finished_process":state.finished_process,"first_frame":state.first_frame,"first_tick":state.first_tick,"origin":_v(fx.global_position),"first_sim_seconds":state.first_sim_seconds,"observed_age_s":age,"amount":fx.amount,"visible":fx.is_visible_in_tree(),"local_aabb":[_v(local.position),_v(local.size)],"mesh_padding_m":padding,"excess_extent_m":excess,"projected":bounds,"qualified":fx.one_shot and fx.amount>0 and not state.finished and age>=0. and age<=fx.lifetime and excess>.05 and bounds.get("on_screen_px2",0.)>=16. and fx.is_visible_in_tree()}
		result.append(row)
		frames.append(row)
	return result
func _finished(id:String)->void:
	if tracked.has(id):
		tracked[id].finished=true
		tracked[id].finished_process=Engine.get_process_frames()
func _v(v:Vector3)->Array:return [v.x,v.y,v.z]
func _project(cam:Camera3D,world:Transform3D,box:AABB)->Dictionary:
	var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF)
	for i in 8:
		var p:=world*box.get_endpoint(i)
		if cam.is_position_behind(p):return {}
		var v:=cam.unproject_position(p)
		if not v.is_finite():return {}
		lo=lo.min(v);hi=hi.max(v)
	var roi:=Rect2(lo,hi-lo)
	var clipped:=roi.intersection(cam.get_viewport().get_visible_rect())
	return {"unclipped":[roi.position.x,roi.position.y,roi.size.x,roi.size.y],"clipped":[clipped.position.x,clipped.position.y,clipped.size.x,clipped.size.y],"on_screen_px2":clipped.get_area()}
func qualified_frames()->Array[int]:
	var result:Array[int]=[]
	for row in frames:
		if row.qualified and not result.has(row.frame):result.append(row.frame)
	return result
## Separate replay only, never during the 150-frame moving take. Caller must
## supply complete actual tire/chunks/target/camera/score/time snapshot.
## Any drift, invalid draw, missing PNG or restore mismatch rejects.
func frozen_a_off_a(tree:SceneTree,fx:GPUParticles3D,cam:Camera3D,folder:String,snapshot:Callable)->Dictionary:
	var result:Dictionary={"accepted_source":false,"arms":[],"reason":"invalid preconditions"}
	if DisplayServer.get_name()=="headless" or RenderingServer.get_rendering_device()==null or not is_instance_valid(fx) or fx.draw_pass_1==null or not snapshot.is_valid() or not fx.is_visible_in_tree() or DirAccess.dir_exists_absolute(folder):return result
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:return result
	var was_paused:=tree.paused
	var was_speed:=fx.speed_scale
	var was_visible:=fx.visible
	tree.paused=true
	fx.speed_scale=0.
	var before= snapshot.call()
	var box:=fx.capture_aabb()
	var pad:=fx.draw_pass_1.get_aabb().get_longest_axis_size()
	var roi:=_project(cam,fx.global_transform,box)
	result["before"]=before
	result["roi"]=roi
	result["aabb"]=[_v(box.position),_v(box.size)]
	result["id"]=str(fx.get_instance_id())
	var ok:bool=box.get_longest_axis_size()-2.*pad>.05 and roi.get("on_screen_px2",0.)>=16.
	for arm:String in ["a","off","a_repeat"]:
		if not ok:break
		fx.visible=arm!="off"
		for i in 12:
			await tree.process_frame
			await RenderingServer.frame_post_draw
		var state= snapshot.call()
		var image:=tree.root.get_texture().get_image()
		var path:=folder.path_join(arm+".png")
		ok=state==before and image!=null and not image.is_empty() and image.get_size()==Vector2i(1280,720) and image.save_png(path)==OK
		var now:=fx.capture_aabb()
		if arm!="off":ok=ok and now==box
		result.arms.append({"name":arm,"process_frame":Engine.get_process_frames(),"physics_frame":Engine.get_physics_frames(),"actual_visible":fx.is_visible_in_tree(),"speed_scale":fx.speed_scale,"state":state,"aabb":[_v(now.position),_v(now.size)],"sha256":FileAccess.get_sha256(path) if ok else ""})
	fx.visible=was_visible
	fx.speed_scale=was_speed
	tree.paused=was_paused
	result["restored"]=snapshot.call()==before and fx.visible==was_visible and is_equal_approx(fx.speed_scale,was_speed) and tree.paused==was_paused
	result["accepted_source"]=ok and result.arms.size()==3 and result.restored
	result["reason"]="requires independent raw pixel AND human review" if result.accepted_source else "state/draw/aabb/restore failed"
	var f:=FileAccess.open(folder.path_join("frozen-ab.json"),FileAccess.WRITE)
	if f:f.store_string(JSON.stringify(result,"\t")+"\n")
	return result
