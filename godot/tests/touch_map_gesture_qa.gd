extends SceneTree
## Actual public recordless Atlas with raw native-input ScreenTouch/Drag.
## No synthetic mouse/key, forced point, fake terrain, score or body writes.
## Web DOM cancellation is a separate actual-browser proof.
var checks:=0
var failures:=0
var selection_signals:=0
var dims:=Vector2i(1280,720)
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func frames(n:=5)->void:
	for i in n:await process_frame
func touch(p:Vector2,index:int,pressed:bool,canceled:=false)->void:
	var e:=InputEventScreenTouch.new()
	e.position=p;e.index=index;e.pressed=pressed;e.canceled=canceled
	root.push_input(e,true)
	await frames(2)
func drag(p:Vector2,index:int,d:Vector2)->void:
	var e:=InputEventScreenDrag.new()
	e.position=p;e.index=index;e.relative=d
	root.push_input(e,true)
	await frames(2)
func visible(c:Control)->Rect2:
	if not is_instance_valid(c) or not c.is_visible_in_tree():return Rect2()
	var area:=c.get_global_rect().intersection(root.get_visible_rect())
	var parent:=c.get_parent()
	while is_instance_valid(parent):
		if parent is Control and (parent.clip_contents or parent is ScrollContainer):area=area.intersection(parent.get_global_rect())
		parent=parent.get_parent()
	return area
func reveal(c:Control)->bool:
	if not is_instance_valid(c) or not c.is_visible_in_tree():return false
	var scrollers:Array[ScrollContainer]=[]
	var parent:=c.get_parent()
	while is_instance_valid(parent):
		if parent is ScrollContainer:scrollers.append(parent)
		parent=parent.get_parent()
	for i in 30:
		var r:=visible(c)
		if r.size.x>=44 and r.size.y>=44:return true
		var moved:=false
		for scroll in scrollers:
			var a:=visible(scroll)
			if a.size.y<80:continue
			if a.intersection(c.get_global_rect()).size.y>=44:continue
			var start:=a.get_center()
			var sign_y:=1.0 if c.get_global_rect().get_center().y<a.get_center().y else -1.0
			var end:=start+Vector2(0,sign_y*a.size.y*.32)
			var before:=scroll.scroll_vertical
			await touch(start,8,true);await drag(end,8,end-start);await touch(end,8,false)
			print("MAP QA RAW SCROLL ",before," -> ",scroll.scroll_vertical," visible ",visible(c))
			if scroll.scroll_vertical!=before:moved=true;break
		if not moved:return false
	return visible(c).size.x>=44 and visible(c).size.y>=44
func tap(c:Control)->bool:
	if not await reveal(c):
		check(false,"actual visible target "+str(c.name if is_instance_valid(c) else "missing"));return false
	var a:=visible(c)
	print("MAP QA TARGET ",c.name," ",a)
	await touch(a.get_center(),0,true);await touch(a.get_center(),0,false);return true
func world_at(map:FreeExploreMap,screen:Vector2)->Vector2:
	var local:Vector2=map.get_global_transform_with_canvas().affine_inverse()*screen
	return map.view_bounds.position+(local-map.image_rect.position)/map.image_rect.size*map.view_bounds.size
func screen_at(map:FreeExploreMap,fraction:Vector2)->Vector2:
	return map.get_global_transform_with_canvas()*(map.image_rect.position+fraction*map.image_rect.size)
func save_hash()->String:
	return FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "absent"
func run()->void:
	if OS.get_environment("TOUCH_JOURNEY_ISOLATED")!="1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		check(false,"explicit isolated QA profile required");finish();return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--touch-qa-size="):
			var parts:=arg.trim_prefix("--touch-qa-size=").split("x")
			if parts.size()==2:dims=Vector2i(int(parts[0]),int(parts[1]))
	root.content_scale_size=dims;root.size=dims;await frames(6)
	check(root.get_visible_rect().size==Vector2(dims),"actual requested logical viewport")
	var nav:Variant=root.get_node("ModeNavigation")
	var review:Variant=nav.touch_review
	check(is_instance_valid(review) and not Input.emulate_mouse_from_touch and not Input.emulate_touch_from_mouse,"actual touch-only session")
	if not is_instance_valid(review):finish();return
	var err:=change_scene_to_file("res://scenes/tire_bowling.tscn")
	check(err==OK,"actual public Bowling entry")
	if err!=OK:finish();return
	await scene_changed;await frames(7)
	if not await tap(nav.main_menu_button):finish();return
	if not await tap(nav.hub.cards[11]):finish();return
	for i in 240:
		if is_instance_valid(current_scene) and current_scene.scene_file_path=="res://scenes/descent_explore.tscn" and is_instance_valid(current_scene.exploration_panel) and current_scene.exploration_panel.visible:break
		await process_frame
	var game:Variant=current_scene
	check(game.scene_file_path=="res://scenes/descent_explore.tscn" and game.exploration_mode and game.career.read_only and game.state=="READY","actual public permitted recordless Atlas")
	if game.scene_file_path!="res://scenes/descent_explore.tscn":finish();return
	var panel:Variant=game.exploration_panel
	var map:FreeExploreMap=panel.map
	var active:=TouchFirstProfile.map_gestures_requested()
	var x_plus:Control=panel.find_child("TouchXPlus",true,false)
	check(is_instance_valid(x_plus)==active,"map controls only active opted-in gesture profile")
	if not active:finish();return
	if not await reveal(map):check(false,"actual visible map");finish();return
	var selected_before:=map.selected
	var body_before:int=game.tire.get_instance_id()
	var position_before:Vector3=game.tire.global_position
	var score_before:int=game.stage_score
	var records_before:Dictionary=game.career.progress.records.duplicate(true)
	var saved_before:=save_hash()
	map.point_selected.connect(func(_point:Vector2):selection_signals+=1)
	var middle:=screen_at(map,Vector2(.5,.5))
	var first:=screen_at(map,Vector2(.4,.5))
	var second:=screen_at(map,Vector2(.6,.5))
	var clip:=visible(map)
	check(clip.has_point(middle) and clip.has_point(first) and clip.has_point(second),"genuine visible map pair in actual image")
	if not clip.has_point(middle) or not clip.has_point(first) or not clip.has_point(second):finish();return
	await touch(middle,0,true)
	await touch(middle,0,false,true)
	check(map.selected==selected_before and selection_signals==0,"canceled real tap never selects")
	var anchor_before:=world_at(map,middle)
	await touch(first,0,true)
	await touch(second,1,true)
	check(review.snapshot().secondary_finger==1 and review.snapshot().active_finger==0,"actual second map finger shares owner")
	var farther_first:=screen_at(map,Vector2(.3,.5))
	var farther_second:=screen_at(map,Vector2(.7,.5))
	await drag(farther_first,0,farther_first-first)
	await drag(farther_second,1,farther_second-second)
	await touch(farther_second,1,false)
	await touch(farther_first,0,false)
	await frames(5)
	var tolerance:=maxf(.02,map.full_bounds.size.length()*.00001)
	var anchor_error:=world_at(map,middle).distance_to(anchor_before)
	print("MAP PINCH WITNESS ",JSON.stringify({"zoom":map.zoom,"selected":str(map.selected),"anchor_error_m":anchor_error,"rebuilds":map.actual_gesture_rebuilds}))
	check(map.zoom>1.5 and map.zoom<2.5 and anchor_error<=tolerance and is_equal_approx(panel.zoom_slider.value,map.zoom),"actual pinch zoom preserves actual midpoint world anchor and slider")
	check(map.selected==selected_before and selection_signals==0,"pinch never selects")
	var center_before:=map.center
	var span_before:=map.view_bounds.size
	var delta_screen:=screen_at(map,Vector2(.6,.5))-middle
	var inverse:=map.get_global_transform_with_canvas().affine_inverse()
	var delta_local:Vector2=inverse*(middle+delta_screen)-inverse*middle
	var expected_center:= (center_before-delta_local/map.image_rect.size*span_before).clamp(map.full_bounds.position+span_before*.5,map.full_bounds.end-span_before*.5)
	await touch(middle,0,true)
	await drag(middle+delta_screen,0,delta_screen)
	await touch(middle+delta_screen,0,false)
	await frames(5)
	check(map.center.distance_to(expected_center)<=tolerance and map.center.distance_to(center_before)>.05,"actual pan follows world-meter displacement and real bounds")
	check(map.selected==selected_before and selection_signals==0,"pan never selects")
	var pairs_before:int=review.snapshot().map_pair_cancellations
	await touch(first,0,true)
	await touch(second,1,true)
	await touch(Vector2(-1,-1),1,false,true)
	await touch(first,0,false)
	check(map.selected==selected_before and selection_signals==0 and review.snapshot().map_pair_cancellations==pairs_before+1 and review.snapshot().active_finger==-1 and review.snapshot().secondary_finger==-1,"actual canceled secondary terminates only map pair without selecting")
	await touch(first,0,true)
	await touch(second,1,true)
	await touch(Vector2(-1,-1),0,false,true)
	await touch(second,1,false)
	check(map.selected==selected_before and selection_signals==0 and review.snapshot().map_pair_cancellations==pairs_before+2 and review.snapshot().blocked_fingers==0,"actual canceled primary terminates map pair and suppresses partner until release")
	var expected_point:=world_at(map,middle)
	await touch(middle,0,true)
	await touch(middle,0,false)
	check(map.selected.distance_to(expected_point)<=tolerance and selection_signals==1,"actual single same-finger tap selects once at real world point")
	var x_before:float=panel.x_spin.value
	if not await tap(x_plus):finish();return
	check(is_equal_approx(panel.x_spin.value,x_before+panel.x_spin.step) and is_equal_approx(map.selected.x,panel.x_spin.value),"actual visible X plus updates original SpinBox and map point")
	var z_minus:Control=panel.find_child("TouchZMinus",true,false)
	var z_before:float=panel.z_spin.value
	if not await tap(z_minus):finish();return
	check(is_equal_approx(panel.z_spin.value,z_before-panel.z_spin.step) and is_equal_approx(map.selected.y,panel.z_spin.value),"actual visible Z minus updates original SpinBox and map point")
	check(game.state=="READY" and game.tire.get_instance_id()==body_before and game.tire.global_position==position_before and game.stage_score==score_before and game.career.progress.records==records_before and save_hash()==saved_before and panel.visible,"map gestures/coordinate editing do not move physical tire, launch, score, or mutate ordinary records")
	finish()
func finish()->void:
	print("TOUCH MAP GESTURE QA ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
