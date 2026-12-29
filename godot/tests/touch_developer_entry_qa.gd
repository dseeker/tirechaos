extends SceneTree
## Actual raw touch entry/empty submit/Cancel lifecycle. Deliberately never
## prefill or inject the developer code. Correct-code confirmation must use
## actual user-visible keyboard/text input, separate from this headless gate.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func frames(n:=4)->void:
	for i in n:await process_frame
func rect(c:Control)->Rect2:
	if not is_instance_valid(c) or not c.is_visible_in_tree():return Rect2()
	var area:=c.get_global_rect().intersection(root.get_visible_rect())
	var parent:=c.get_parent()
	while is_instance_valid(parent):
		if parent is Control and (parent.clip_contents or parent is ScrollContainer):area=area.intersection(parent.get_global_rect())
		parent=parent.get_parent()
	return area
func tap(c:Control)->bool:
	var area:=rect(c)
	if area.size.x<44 or area.size.y<44:
		check(false,"actual visible touch target "+str(c.name if is_instance_valid(c) else "missing"));return false
	print("DEV TOUCH TARGET ",c.name," ",area)
	for pressed in [true,false]:
		var e:=InputEventScreenTouch.new()
		e.index=0;e.position=area.get_center();e.pressed=pressed
		root.push_input(e,true)
		await frames(2)
	return true
func button(node:Node,caption:String)->Button:
	for child in node.get_children():
		if child is Button and child.text==caption:return child
		var nested:=button(child,caption)
		if is_instance_valid(nested):return nested
	return null
func hash_save()->String:
	return FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "absent"
func run()->void:
	if OS.get_environment("TOUCH_JOURNEY_ISOLATED")!="1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		check(false,"explicit isolated QA profile required");finish();return
	root.content_scale_size=Vector2i(1280,720)
	root.size=Vector2i(1280,720)
	await frames(5)
	var nav:Variant=root.get_node("ModeNavigation")
	var active:=TouchFirstProfile.developer_entry_requested()
	check(not DeveloperSandboxSession.enabled,"ordinary developer sandbox off")
	var is_garage:bool="--touch-dev-garage" in OS.get_cmdline_user_args()
	var initial:="res://scenes/descent_next_gen.tscn" if is_garage else "res://scenes/tire_bowling.tscn"
	var err:=change_scene_to_file(initial)
	check(err==OK,"actual public scene")
	if err!=OK:finish();return
	await scene_changed
	await frames(8)
	var original_id:int=current_scene.get_instance_id()
	var save:=hash_save()
	var surface:Control
	if is_garage:
		if not await tap(current_scene.garage_button):finish();return
		surface=current_scene.career_panel
	else:
		if not await tap(nav.main_menu_button):finish();return
		surface=nav.hub
	var entry:Control=surface.find_child("TouchDeveloperCodeEntry",true,false)
	check(is_instance_valid(entry)==active,"developer entry only opt-in touch profile, explicit negative hidden")
	if not active:finish();return
	if not await tap(entry):finish();return
	var review:Variant=nav.touch_review
	var sheet:Control=review.get_node_or_null("TouchDeveloperCodeSheet")
	check(is_instance_valid(sheet) and review.developer_sheet_open(),"actual clearly labeled testing code sheet opens")
	if not is_instance_valid(sheet):finish();return
	var field:LineEdit=sheet.find_child("TouchDeveloperCodeField",true,false) as LineEdit
	check(is_instance_valid(field) and field.text.is_empty() and field.virtual_keyboard_enabled and field.has_focus(),"real empty focused code field supports native keyboard, no autofill")
	if not await tap(button(sheet,"SUBMIT TEST CODE")):finish();return
	check(not DeveloperSandboxSession.enabled and current_scene.get_instance_id()==original_id and hash_save()==save and review.developer_sheet_open(),"empty submit changes no entitlement or save and remains in sheet")
	root.content_scale_size=Vector2i(1024,768);root.size=Vector2i(1024,768)
	await frames(8)
	check(review.developer_sheet_open() and is_instance_valid(field) and field.text.is_empty(),"actual viewport resize retains same real code field")
	if not await tap(button(sheet,"CANCEL")):finish();return
	check(not review.developer_sheet_open() and surface.visible and current_scene.get_instance_id()==original_id and not DeveloperSandboxSession.enabled and hash_save()==save,"actual Cancel returns underlying authorized UI, ordinary state/save unchanged")
	finish()
func finish()->void:
	print("TOUCH DEVELOPER ENTRY QA ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
