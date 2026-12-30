extends SceneTree
## Actual Creator scene, raw engine touchscreen/system-key input. Not
## physical Safari/iPad keyboard opening or IME proof.
var checks:int=0
var failures:int=0
var text_changes:int=0
var submits:int=0
var submitted_text:String=""
var requested_size:=Vector2i(1180,820)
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
func key(code:Key,unicode_value:int)->void:
	var e:=InputEventKey.new()
	e.keycode=code;e.physical_keycode=code;e.unicode=unicode_value;e.pressed=true
	root.push_input(e,true)
	await frames(2)
	var release:=InputEventKey.new()
	release.keycode=code;release.physical_keycode=code;release.pressed=false
	root.push_input(release,true)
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
	if r.size.x<44 or r.size.y<44:
		check(false,"actual clipped touch area >=44 logical "+str(c.name));return false
	await touch(r.get_center(),index,true)
	await touch(r.get_center(),index,false)
	return true
func scroll_to(c:Control,scroll:ScrollContainer)->bool:
	for i in 16:
		if visible_rect(c).size.y>=44:return true
		var r:=visible_rect(scroll)
		if r.size.y<100:return false
		var sign_y:float=1.0 if c.get_global_rect().position.y<r.position.y else -1.0
		var start:=r.get_center()
		var end:=start+Vector2(0,sign_y*r.size.y*.32)
		var before:=scroll.scroll_vertical
		await touch(start,9,true)
		await drag(end,9,end-start)
		await touch(end,9,false)
		print("ACTUAL SCROLL ",i," ",before," -> ",scroll.scroll_vertical," target ",c.get_global_rect()," clipped ",visible_rect(c))
	return visible_rect(c).size.y>=44
func button(parent:Node,label:String)->Button:
	for n in parent.get_children():
		if n is Button and n.text==label:return n
		var nested:=button(n,label)
		if is_instance_valid(nested):return nested
	return null
func finish()->void:
	print("CREATOR RETAP QA ",checks-failures,"/",checks)
	quit(1 if failures>0 else 0)
func run()->void:
	root.content_scale_size=requested_size
	root.size=requested_size
	await frames(5)
	check(root.get_visible_rect().size==Vector2(requested_size),"actual logical review size")
	var nav:Variant=root.get_node("ModeNavigation")
	var active:bool=ExperimentalFeatures.runtime_requested(&"touch_first_controls")
	var expected:bool="--touch-first-controls" in OS.get_cmdline_user_args() and "--no-touch-first-controls" not in OS.get_cmdline_user_args()
	check(active==expected and is_instance_valid(nav.touch_review)==expected,"actual optional raw touch profile and negative")
	if not expected:finish();return
	check(not Input.emulate_mouse_from_touch and not Input.emulate_touch_from_mouse,"actual no dual emulation")
	check(change_scene_to_file("res://scenes/chaos_creator.tscn")==OK,"actual Creator scene")
	await scene_changed
	await frames(12)
	var creator:Variant=current_scene
	var field:LineEdit=creator.code_field
	var scroll:ScrollContainer=creator.editor_scroll
	check(is_instance_valid(field) and is_instance_valid(scroll) and not creator.running,"actual Creator portable layout editor")
	if failures>0:finish();return
	check(field.virtual_keyboard_enabled and field.virtual_keyboard_show_on_focus and not field.keep_editing_on_text_submit,"actual engine LineEdit keyboard/submit property contract")
	var scroll_start:int=scroll.scroll_vertical
	check(await scroll_to(field,scroll),"actual raw swipes expose real layout editor")
	check(scroll.scroll_vertical>scroll_start and visible_rect(field).size.y>=44,"actual scroll movement and clipped44 logical field")
	if failures>0:finish();return
	field.text_changed.connect(func(_value:String):text_changes+=1)
	field.text_submitted.connect(func(value:String):submits+=1;submitted_text=value)
	var initial_layout:String=creator.encode_layout()
	var initial_camera:int=creator.camera_choice
	var initial_launches:int=creator.launches
	var initial_hits:int=creator.hits
	var initial_text:String=field.text
	var start_completed:int=nav.touch_review.snapshot().completed
	check(await tap(field,31),"actual first raw field tap")
	check(field.has_focus() and field.is_editing() and nav.touch_review.snapshot().completed==start_completed+1,"same finger first tap actually edits")
	if failures>0:finish();return
	await key(KEY_A,65)
	check(field.text!=initial_text and field.text.ends_with("A") and text_changes==1,"actual external keyboard text entered in real field")
	var before_submit:String=field.text
	await key(KEY_ENTER,0)
	check(submits==1 and submitted_text==before_submit and field.has_focus() and not field.is_editing(),"actual Enter submits, unedits, retains same focus")
	if failures>0:finish();return
	var before_retap:int=nav.touch_review.snapshot().completed
	check(await tap(field,32),"actual second raw field tap after Enter")
	check(field.has_focus() and field.is_editing() and nav.touch_review.snapshot().completed==before_retap+1 and field.text==before_submit,"retap resumes real editor without text mutation")
	if failures>0:finish();return
	await key(KEY_C,67)
	await key(KEY_SPACE,32)
	check(field.text.ends_with("C ") and text_changes==3,"actual typing after retap including shortcut-like C and Space")
	check(not creator.running and creator.launches==initial_launches and creator.camera_choice==initial_camera and creator.hits==initial_hits and creator.encode_layout()==initial_layout,"no Creator launch, camera, props or score mutation from text")
	await key(KEY_ENTER,0)
	check(submits==2 and field.has_focus() and not field.is_editing(),"actual second Enter stops editing")
	var after_submit:String=field.text
	var before_cancel:int=nav.touch_review.snapshot().cancelled
	var p:=visible_rect(field).get_center()
	await touch(p,33,true)
	await touch(p,33,false,true)
	check(not field.is_editing() and field.text==after_submit and nav.touch_review.snapshot().cancelled==before_cancel+1 and nav.touch_review.snapshot().active_finger<0,"actual canceled raw touch cannot reopen or mutate text")
	# Raw drag the field down toward earlier rows; duration and travel
	# remain real and must not reopen editor.
	var old_scroll:int=scroll.scroll_vertical
	var end:=p+Vector2(0,visible_rect(scroll).size.y*.25)
	await touch(p,34,true)
	await drag(end,34,end-p)
	await touch(end,34,false)
	check(scroll.scroll_vertical<old_scroll and not field.is_editing() and field.text==after_submit and nav.touch_review.snapshot().active_finger<0,"actual raw drag scrolls, does not reopen")
	var import_button:=button(creator,"IMPORT")
	var import_visible:bool=false
	if is_instance_valid(import_button):import_visible=await scroll_to(import_button,scroll)
	check(import_visible,"actual raw scroll exposes original IMPORT")
	if is_instance_valid(import_button) and visible_rect(import_button).size.y>=44:
		check(await tap(import_button,35),"actual ordinary invalid layout IMPORT")
		check("INVALID LAYOUT CODE" in creator.status.text and creator.encode_layout()==initial_layout and not creator.running,"invalid text cannot mutate genuine layout")
	check(creator.launches==initial_launches and creator.camera_choice==initial_camera and creator.hits==initial_hits,"original Creator gameplay unchanged")
	finish()
