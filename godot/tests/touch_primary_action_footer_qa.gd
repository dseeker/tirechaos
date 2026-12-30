extends SceneTree
## Actual engine logical touch in original scenes, not Safari/device.
var checks:int=0
var failures:int=0
var requested_size:=Vector2i(720,400)
var footer_expected:bool=false
var nav:Variant
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func frames(n:=3)->void:
	for i in n:await process_frame
func touch(p:Vector2,index:int,pressed:bool,canceled:=false)->void:
	var e:=InputEventScreenTouch.new()
	e.position=p;e.index=index;e.pressed=pressed;e.canceled=canceled
	root.push_input(e,true)
	await frames(2)
func drag(p:Vector2,index:int,relative:Vector2)->void:
	var e:=InputEventScreenDrag.new()
	e.position=p;e.index=index;e.relative=relative
	root.push_input(e,true)
	await frames(2)
func visible_rect(c:Control)->Rect2:
	var r:=c.get_global_rect().intersection(root.get_visible_rect())
	var node:=c.get_parent()
	while node is Control:
		if node.clip_contents or node is ScrollContainer:r=r.intersection(node.get_global_rect())
		node=node.get_parent()
	return r
func tap(c:Control,index:int)->bool:
	if not is_instance_valid(c) or not c.is_visible_in_tree():
		check(false,"actual visible touch target exists");return false
	var r:=visible_rect(c)
	print("TOUCH TARGET ",c.name," ",c.get_global_rect()," clipped ",r)
	if r.size.x<44 or r.size.y<44:
		check(false,"actual clipped touch area >=44 logical "+str(c.name));return false
	await touch(r.get_center(),index,true)
	await touch(r.get_center(),index,false)
	return true
func button(parent:Node,label:String)->Button:
	for n in parent.get_children():
		if n is Button and n.text==label:return n
		var nested:=button(n,label)
		if is_instance_valid(nested):return nested
	return null
func count_buttons(parent:Node,label:String)->int:
	var count:int=0
	for n in parent.get_children():
		if n is Button and n.text==label:count+=1
		count+=count_buttons(n,label)
	return count
func scroll_to(c:Control,scroll:ScrollContainer)->bool:
	for i in 16:
		if visible_rect(c).size.y>=44:return true
		var r:=visible_rect(scroll)
		if r.size.y<80:return false
		var sign_y:float=1.0 if c.get_global_rect().position.y<r.position.y else -1.0
		var start:=r.get_center()
		var end:=start+Vector2(0,sign_y*r.size.y*.32)
		var before:=scroll.scroll_vertical
		await touch(start,9,true)
		await drag(end,9,end-start)
		await touch(end,9,false)
		print("ACTUAL SCROLL ",i," ",before," -> ",scroll.scroll_vertical," target ",c.get_global_rect()," clipped ",visible_rect(c))
	return visible_rect(c).size.y>=44
func actions()->Control:
	var adapter:Node=nav.get_node_or_null("TouchFirstControls")
	if adapter==null:return null
	return adapter.get_node_or_null("TouchActionsSheet") as Control
func open_actions(index:int)->Control:
	var adapter:Node=nav.get_node_or_null("TouchFirstControls")
	if adapter==null:return null
	var toggle:Button=adapter.get_node_or_null("TouchActionToggle") as Button
	if not await tap(toggle,index):return null
	await frames(5)
	return actions()
func primary_target(sheet:Control,label:String,allow_primary:bool=true)->Button:
	if not is_instance_valid(sheet):check(false,"actual action sheet exists");return null
	var footer:Control=sheet.find_child("TouchActionsFixedFooter",true,false) as Control
	var scroller:ScrollContainer=sheet.find_child("TouchActionsScroll",true,false) as ScrollContainer
	var target:Button=button(sheet,label)
	var back:Button=button(sheet,"BACK TO GAME")
	check(is_instance_valid(scroller) and is_instance_valid(target) and is_instance_valid(back),"actual original action and Back controls")
	if not is_instance_valid(scroller) or not is_instance_valid(target) or not is_instance_valid(back):return null
	check(count_buttons(sheet,label)==1 and count_buttons(sheet,"BACK TO GAME")==1,"actual one original action, no duplicate")
	if footer_expected and allow_primary:
		check(is_instance_valid(footer) and footer.is_ancestor_of(target) and footer.is_ancestor_of(back) and not scroller.is_ancestor_of(target) and target.name=="TouchPrimaryAction","actual primary and Back fixed outside scroll")
		check(visible_rect(target).size.x>=44 and visible_rect(target).size.y>=44 and visible_rect(back).size.x>=44 and visible_rect(back).size.y>=44,"actual primary and Back fully reachable clipped44 logical")
		check(scroller.scroll_vertical==0,"actual no scrolling required for primary")
	else:
		check(not is_instance_valid(footer) and scroller.is_ancestor_of(target) and not scroller.is_ancestor_of(back),"actual original scroll action with fixed Back, no footer override")
		if requested_size==Vector2i(720,400) and label=="START AVALANCHE":
			check(visible_rect(target).size.y<44,"actual original short Avalanche launch not initially reachable")
		check(await scroll_to(target,scroller),"actual original raw scroll exposes action")
	return target
func finish()->void:
	print("TOUCH PRIMARY FOOTER QA ",checks-failures,"/",checks)
	quit(1 if failures>0 else 0)
func ready_scene(path:String)->bool:
	var rc:int=change_scene_to_file(path)
	check(rc==OK,"actual original scene "+path)
	if rc!=OK:return false
	await scene_changed
	await frames(12)
	return true
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--touch-qa-size="):
			var parts:=arg.trim_prefix("--touch-qa-size=").split("x")
			if parts.size()==2:requested_size=Vector2i(int(parts[0]),int(parts[1]))
	root.content_scale_size=requested_size
	root.size=requested_size
	await frames(5)
	check(root.get_visible_rect().size==Vector2(requested_size),"actual requested logical viewport")
	nav=root.get_node("ModeNavigation")
	var active:bool=ExperimentalFeatures.runtime_requested(&"touch_first_controls")
	var expected:bool="--touch-first-controls" in OS.get_cmdline_user_args() and "--no-touch-first-controls" not in OS.get_cmdline_user_args()
	footer_expected=expected and "--touch-primary-action-footer" in OS.get_cmdline_user_args() and "--no-touch-primary-action-footer" not in OS.get_cmdline_user_args()
	check(active==expected and is_instance_valid(nav.get_node_or_null("TouchFirstControls"))==expected,"actual optional direct touch and explicit negative")
	check(ExperimentalFeatures.runtime_requested(&"touch_primary_action_footer")==footer_expected,"actual fixed run action requested with active parent only")
	if not expected:finish();return
	check(not Input.emulate_mouse_from_touch and not Input.emulate_touch_from_mouse,"actual no emulated dual input")
	if not await ready_scene("res://scenes/avalanche.tscn"):finish();return
	var game:Variant=current_scene
	check(game.phase=="PLANNING" and not game.layout.is_empty() and game.active.is_empty(),"actual existing Avalanche planning scene")
	if failures>0:finish();return
	var layout:String=JSON.stringify(game.layout)
	var attempts:int=game.attempts
	var released:int=game.released
	var sheet:Control=await open_actions(20)
	var start:Button=await primary_target(sheet,"START AVALANCHE")
	if not is_instance_valid(start):finish();return
	var scroller:ScrollContainer=sheet.find_child("TouchActionsScroll",true,false) as ScrollContainer
	for id in game.touch_review_actions():
		var label:String=String(game.touch_review_actions()[id])
		if id=="launch":continue
		var item:=button(sheet,label)
		check(is_instance_valid(item) and count_buttons(sheet,label)==1 and scroller.is_ancestor_of(item),"actual original scroll control retained "+String(id))
	if failures>0:finish();return
	# Cancel and Back never launch or mutate the actual storm layout.
	var before_cancel:int=nav.get_node("TouchFirstControls").snapshot().cancelled
	var p:=visible_rect(start).get_center()
	await touch(p,21,true)
	await touch(p,21,false,true)
	check(game.phase=="PLANNING" and game.attempts==attempts and game.released==released and game.active.is_empty() and JSON.stringify(game.layout)==layout and nav.get_node("TouchFirstControls").snapshot().cancelled==before_cancel+1,"actual canceled START no launch, world or layout mutation")
	check(await tap(button(sheet,"BACK TO GAME"),22),"actual fixed Back")
	check(not is_instance_valid(actions()) or not actions().visible,"actual action sheet closed")
	check(game.phase=="PLANNING" and game.attempts==attempts,"Back no launch")
	sheet=await open_actions(23);start=await primary_target(sheet,"START AVALANCHE")
	if not is_instance_valid(start) or failures>0:finish();return
	check(await tap(start,24),"actual original Start action")
	check(game.phase=="COUNTDOWN" and game.attempts==attempts+1 and game.released==0 and game.active.is_empty() and JSON.stringify(game.layout)==layout,"one actual natural countdown, no early release, original layout preserved")
	sheet=await open_actions(25)
	var retry:Button=await primary_target(sheet,"RETURN TO PLANNING",false)
	if not is_instance_valid(retry):finish();return
	check(await tap(retry,26),"actual existing Return to Planning")
	check(game.phase=="PLANNING" and game.active.is_empty() and game.attempts==attempts+1 and JSON.stringify(game.layout)==layout,"actual original layout restored after countdown cancellation")
	if failures>0:finish();return
	if not await ready_scene("res://scenes/chaos_creator.tscn"):finish();return
	var creator:Variant=current_scene
	var original_layout:String=creator.encode_layout()
	var launches:int=creator.launches
	var camera:int=creator.camera_choice
	check(not creator.running,"actual Creator editor")
	sheet=await open_actions(30)
	var launch:Button=await primary_target(sheet,"LAUNCH")
	if not is_instance_valid(launch):finish();return
	check(await tap(launch,31),"actual existing Creator launch")
	check(creator.running and creator.launches==launches+1 and creator.camera_choice==camera and creator.encode_layout()==original_layout,"one genuine Creator launch unchanged original layout")
	sheet=await open_actions(32)
	var stop:Button=await primary_target(sheet,"STOP RUN")
	if not is_instance_valid(stop):finish();return
	check(await tap(stop,33),"actual existing Creator stop")
	check(not creator.running and creator.launches==launches+1 and creator.encode_layout()==original_layout,"actual Creator return to preserved editor")
	if failures>0:finish();return
	if not await ready_scene("res://scenes/tire_lab.tscn"):finish();return
	var lab:Variant=current_scene
	var attempt:int=lab.attempt
	var old_tire_id:int=lab.tire.get_instance_id() if is_instance_valid(lab.tire) else -1
	check(not lab.active and lab.outcome=="READY" and old_tire_id>0,"actual Tire Lab ready")
	sheet=await open_actions(40)
	launch=await primary_target(sheet,"LAUNCH")
	if not is_instance_valid(launch):finish();return
	check(await tap(launch,41),"actual existing Lab launch")
	check(lab.active and lab.outcome=="RUNNING" and lab.attempt==attempt and is_instance_valid(lab.tire) and lab.tire.get_instance_id()!=old_tire_id,"one actual Tire Lab launch replaces body within same ready trial")
	sheet=await open_actions(42)
	# Reset is generic secondary, not primary, and remains in scroll.
	var reset:=button(sheet,"RESET TRIAL")
	var parent_scroll:ScrollContainer=sheet.find_child("TouchActionsScroll",true,false) as ScrollContainer
	check(is_instance_valid(reset) and parent_scroll.is_ancestor_of(reset),"actual original reset remains secondary")
	if is_instance_valid(reset):
		var reset_visible:bool=await scroll_to(reset,parent_scroll)
		var reset_tapped:bool=false
		if reset_visible:reset_tapped=await tap(reset,43)
		check(reset_visible and reset_tapped,"actual existing Lab reset")
		check(not lab.active and lab.outcome=="READY" and lab.attempt==attempt+1,"actual Lab reset returns ready and advances trial identity")
	finish()
