extends SceneTree
## Actual combined application PlayerSettings UI and restart route. Run ONLY
## with disposable named XDG_DATA_HOME/config/cache and no user save in scope.
## Touch session uses genuine raw ScreenTouch/Drag only, including every
## category and quality choice; ordinary keyboard/mouse is a separate control.
## No forced scroll, direct preference setters, or hidden click are used.
## Actual browser/iPad persistence across real products is a separate gate.
const Touch=preload("res://scripts/touch_preference_provenance.gd")
const SAVE_PATH:="user://tirechaos-settings.cfg"
var phase:=""
var checks:=0
var failures:=0
var next_finger:=51

func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func frames(n:=3)->void:
	for i in n:await process_frame
func key(code:Key)->void:
	var e:=InputEventKey.new();e.keycode=code;e.pressed=true;root.push_input(e,true)
	await frames(2);var release:=InputEventKey.new();release.keycode=code;release.pressed=false;root.push_input(release,true);await frames(2)
func visible_rect(control:Control)->Rect2:
	var r:=control.get_global_rect().intersection(root.get_visible_rect())
	var parent:=control.get_parent()
	while parent is Control:
		if parent.clip_contents or parent is ScrollContainer:r=r.intersection(parent.get_global_rect())
		parent=parent.get_parent()
	return r

func touch_mode()->bool:
	var navigation:Variant=root.get_node_or_null("ModeNavigation")
	return is_instance_valid(navigation) and is_instance_valid(navigation.touch_review)
func button(node:Node,caption:String)->Button:
	if not is_instance_valid(node):return null
	for child in node.get_children():
		if child is Button and child.text==caption:return child
		var result:=button(child,caption)
		if is_instance_valid(result):return result
	return null
func click(control:Control,touch:=false)->void:
	if touch_mode() and not touch:
		check(false,"touch session prohibits mouse/key substitute");return
	if not is_instance_valid(control) or not control.is_visible_in_tree():
		check(false,"actual visible control is present");return
	var rect:=visible_rect(control)
	if rect.size.x<=0. or rect.size.y<=0.:
		check(false,"actual target is not clipped outside visible region");return
	var p:=rect.get_center()
	check(true,"actual visible clipped control "+String(control.name))
	print("TOUCH PREFERENCE UI TARGET ",control.name," rect=",control.get_global_rect()," clipped=",rect)
	if touch:
		var navigation:=root.get_node_or_null("ModeNavigation")
		if not is_instance_valid(navigation) or not is_instance_valid(navigation.touch_review):
			check(false,"actual raw touch adapter exists");return
		var required:=maxf(44.,navigation.touch_review.target_minimum())
		var target_ok:=rect.size.x>=required and rect.size.y>=required and not Input.emulate_mouse_from_touch
		check(target_ok,"actual clipped touch target >= "+str(required)+" logical pixels and no emulated mouse")
		if not target_ok:return
		var finger:=next_finger;next_finger+=1
		var e:=InputEventScreenTouch.new();e.index=finger;e.position=p;e.pressed=true;root.push_input(e,true)
		await frames(2);var release:=InputEventScreenTouch.new();release.index=finger;release.position=p;release.pressed=false;root.push_input(release,true);await frames(4)
	else:
		var motion:=InputEventMouseMotion.new();motion.position=p;motion.global_position=p;root.push_input(motion,true)
		var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=p;e.global_position=p;e.pressed=true;root.push_input(e,true)
		await frames(2);var release:=InputEventMouseButton.new();release.button_index=MOUSE_BUTTON_LEFT;release.position=p;release.global_position=p;release.pressed=false;root.push_input(release,true);await frames(4)
func reveal(control:Control)->void:
	if not is_instance_valid(control) or not control.is_visible_in_tree():
		check(false,"actual original control exists and category is shown");return
	var owner:=control.get_parent()
	var scroll:ScrollContainer
	while owner is Control:
		if owner is ScrollContainer:
			scroll=owner;break
		owner=owner.get_parent()
	var minimum:=44.0 if touch_mode() else 1.0
	for i in 90:
		var clipped:=visible_rect(control)
		if clipped.size.x>=minimum and clipped.size.y>=minimum:return
		if not is_instance_valid(scroll):break
		var r:=visible_rect(scroll)
		if r.size.y<80.0:break
		var sign_y:=1.0 if control.get_global_rect().get_center().y<r.get_center().y else -1.0
		var before:=scroll.scroll_vertical
		if touch_mode():
			var first:=r.get_center()-Vector2(0,sign_y*r.size.y*.30)
			var last:=r.get_center()+Vector2(0,sign_y*r.size.y*.30)
			var finger:=next_finger;next_finger+=1
			var e:=InputEventScreenTouch.new()
			e.position=first;e.index=finger;e.pressed=true;root.push_input(e,true)
			await frames(2)
			var drag:=InputEventScreenDrag.new()
			drag.position=last;drag.index=finger;drag.relative=last-first;root.push_input(drag,true)
			await frames(2)
			var release:=InputEventScreenTouch.new()
			release.position=last;release.index=finger;release.pressed=false;root.push_input(release,true)
		else:
			var bar:=scroll.get_v_scroll_bar()
			var point:=visible_rect(bar).get_center()
			if not visible_rect(bar).has_area():point=r.position+Vector2(r.size.x*.97,r.size.y*.5)
			var motion:=InputEventMouseMotion.new()
			motion.position=point;motion.global_position=point;root.push_input(motion,true)
			var wheel:=InputEventMouseButton.new()
			wheel.button_index=MOUSE_BUTTON_WHEEL_UP if sign_y>0 else MOUSE_BUTTON_WHEEL_DOWN
			wheel.position=point;wheel.global_position=point;wheel.pressed=true;root.push_input(wheel,true)
			await frames(2)
			var released:=InputEventMouseButton.new()
			released.button_index=wheel.button_index;released.position=point;released.global_position=point;released.pressed=false;root.push_input(released,true)
		await frames(4)
		print("TOUCH PREFERENCE REAL SCROLL ",before," -> ",scroll.scroll_vertical," target ",control.name)
		if scroll.scroll_vertical==before:break
	check(false,"actual input can reach original visible target "+str(control.name))
func file_hash(path:String)->String:
	return FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "absent"
func career_hash()->String:return file_hash(CareerProgress.SAVE_PATH)
func other_values(p:Node)->Dictionary:
	var values:Dictionary=p.experimental_values.duplicate();values.erase(Touch.KEY);return values
func raw_state()->Dictionary:
	var c:=ConfigFile.new();var loaded:=c.load(SAVE_PATH)==OK
	var record:=Touch.from_config(c)
	return {"exists":loaded,"state":record,"key_exists":c.has_section_key("experimental",Touch.KEY),"marker_exists":c.has_section_key("experimental_meta",Touch.META),"raw_value":c.get_value("experimental",Touch.KEY) if c.has_section_key("experimental",Touch.KEY) else null,"config_hash":file_hash(SAVE_PATH)}
func raw_expected(mode:String,value:Variant=null)->void:
	var row:=raw_state()
	check(row.exists,"actual settings ConfigFile exists")
	check(row.state.mode==mode,"actual raw touch mode "+mode)
	if mode=="explicit":
		check(row.key_exists and row.raw_value==value and row.state.get("value",null)==value,"actual stored explicit boolean "+str(value))
	else:
		check(not row.key_exists and row.marker_exists==(mode=="inherit"),"no serialized derived touch bool; intentional reset marker only")
	print("TOUCH PREFERENCE RAW ",JSON.stringify(row))
func session_expected(p:Node,value:bool)->void:
	var state:Dictionary=p.experimental_snapshot()[Touch.KEY]
	check(state.runtime_effective==value and state.session_requested==value,"actual latched touch runtime "+str(value))
func settings(p:Node)->void:
	if not p.panel.visible:
		if touch_mode():
			var nav:Variant=root.get_node("ModeNavigation")
			var review:Variant=nav.touch_review
			await click(review.get_node_or_null("TouchActionToggle"),true)
			var sheet:Control=review.get_node_or_null("TouchActionsSheet")
			await click(button(sheet,"SETTINGS"),true)
		else:await key(KEY_F12)
	check(p.panel.visible and paused,"actual appropriate input opens Settings")
	if p.experimental_visible:
		if touch_mode():await click(p.experimental_back,true)
		else:await key(KEY_ESCAPE)
		check(not p.experimental_visible and p.panel.visible,"actual original Back returns to Settings")
func experiments(p:Node,touch:=false)->void:
	await settings(p)
	await reveal(p.experimental_button)
	await click(p.experimental_button,touch)
	check(p.experimental_visible and p.experimental_column.visible,"actual Experimental Features UI visible")
func quality(p:Node,wanted:int)->void:
	await settings(p)
	var control:OptionButton=p.controls.quality
	await reveal(control)
	if touch_mode():
		check(wanted>=0 and wanted<control.item_count and not control.is_item_disabled(wanted),"actual intended quality exists")
		if failures>0:return
		await click(control,true)
		var nav:Variant=root.get_node("ModeNavigation")
		var sheet:Control=nav.touch_review.get_node_or_null("TouchChoiceSheet")
		var row:=button(sheet,("✓  " if wanted==control.selected else "")+control.get_item_text(wanted))
		await reveal(row)
		await click(row,true)
		check(control.selected==wanted and p.values.quality==wanted and not is_instance_valid(nav.touch_review.get_node_or_null("TouchChoiceSheet")),"actual touch quality choice selects and closes correct row")
		return
	# Real native mouse and key input, not OptionButton.select() or direct
	# setters/emitted signals. Godot4.8 PopupMenu handles ui_down cyclically
	# from current mouse_over; KEY_HOME is not a first-row action here.
	await click(control,false)
	var popup:=control.get_popup()
	check(popup.visible,"actual quality popup opens")
	if not popup.visible:return
	var labels:=["Performance","Balanced","High"]
	var count:=popup.get_item_count()
	var initial:=popup.get_focused_item()
	var valid:=wanted>=0 and wanted<labels.size() and wanted<count and initial>=-1 and initial<count
	if valid:
		valid=popup.get_item_text(wanted).begins_with(labels[wanted]) and popup.get_item_text(wanted)==control.get_item_text(wanted) and not popup.is_item_disabled(wanted)
	check(valid,"actual predeclared quality item index and label exist")
	if not valid:return
	var steps:=wanted+1 if initial<0 else posmod(wanted-initial,count)
	check(steps>=0 and steps<=count,"bounded one-cycle focus traversal from actual initial focus")
	print("TOUCH PREFERENCE QUALITY FOCUS initial=",initial," target=",wanted," actual_label=",popup.get_item_text(wanted)," exact_steps=",steps)
	if steps<0 or steps>count:return
	var expected:=initial
	for i in steps:
		await key(KEY_DOWN)
		expected=(expected+1)%count
		var focused:=popup.get_focused_item()
		check(popup.visible and focused==expected,"actual monotonic ui_down focus "+str(expected))
		print("TOUCH PREFERENCE QUALITY FOCUS STEP ",i," actual=",focused," expected=",expected)
		if not popup.visible or focused!=expected:return
	check(popup.get_focused_item()==wanted,"actual popup focuses intended quality")
	if popup.get_focused_item()!=wanted:return # never accept a wrong item
	await key(KEY_ENTER)
	check(not popup.visible and control.selected==wanted and p.values.quality==wanted,"actual quality UI selection persisted through handler")
func toggle_feature(p:Node,id:String,value:bool,touch:=false)->void:
	await experiments(p,touch)
	var control:CheckButton=p.experimental_controls[id]
	if touch:
		var category:int=3 if id==Touch.KEY else 2
		await click(p.touch_experimental_tabs[category],true)
		check(p.touch_experimental_category==category and control.is_visible_in_tree(),"actual category chip shows the original preference "+id)
	check(not control.disabled and control.button_pressed!=value,"actual available toggle starts at opposite choice "+id)
	await reveal(control)
	await click(control,touch)
	check(control.button_pressed==value and p.experimental_values[id]==value,"actual UI toggle saved "+id+"="+str(value))
func finish(before_career:String,p:Node)->void:
	check(career_hash()==before_career,"actual career/progress bytes unchanged by settings")
	print("TOUCH PREFERENCE FINAL ",JSON.stringify({"phase":phase,"raw":raw_state(),"actual_preferences":p.experimental_snapshot()[Touch.KEY],"persistence":p.experimental_persistence_snapshot(),"actual_quality":int(p.values.quality),"career_before":before_career,"career_after":career_hash()}))
	print("TOUCH PREFERENCE UI CHECKS ",checks-failures,"/",checks)
	quit(0 if failures==0 else 1)

func run()->void:
	# Positive proof does not run with a normal user profile. The external
	# harness must configure disposable test home before Godot starts.
	if OS.get_environment("TOUCH_PREF_ISOLATED_QA")!="1" or not OS.get_environment("XDG_DATA_HOME").contains("touch-preference-combined-ui-qa"):
		printerr("disposable isolated test profile required");quit(2);return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--touch-pref-phase="):phase=arg.trim_prefix("--touch-pref-phase=")
	var p:=root.get_node_or_null("PlayerSettings")
	if not is_instance_valid(p) or not is_instance_valid(p.panel):
		printerr("actual full PlayerSettings autoload unavailable");quit(2);return
	var dims:=Vector2i(720,400) if touch_mode() else Vector2i(1600,900)
	root.content_scale_size=dims;root.size=dims
	await frames(6)
	var err:=change_scene_to_file("res://scenes/tire_bowling.tscn")
	check(err==OK,"actual native Bowling public mode entry")
	if err!=OK:quit(2);return
	await scene_changed;await frames(8)
	check(root.get_visible_rect().size==Vector2(dims),"actual logical dimensions")
	var before_career:=career_hash()
	var old_other:=other_values(p)
	var before_mode:Dictionary=p.experimental_persistence_snapshot().touch_preference
	print("TOUCH PREFERENCE START ",JSON.stringify({"phase":phase,"raw":raw_state(),"actual":p.experimental_snapshot()[Touch.KEY],"provenance":before_mode}))
	match phase:
		"fresh-save":
			check(before_mode.mode=="absent" and not raw_state().key_exists,"fresh ordinary profile has no explicit touch choice")
			session_expected(p,false)
			await quality(p,1)
			if failures>0:finish(before_career,p);return
			raw_expected("absent")
			check(other_values(p)==old_other,"unrelated quality save leaves all other features alike")
		"choose-on":
			raw_expected("absent");session_expected(p,false)
			check(p.values.quality==1,"actual restart recovered quality")
			await toggle_feature(p,Touch.KEY,true,false)
			raw_expected("explicit",true);session_expected(p,false)
			check(other_values(p)==old_other,"touch toggle does not change other preferences")
		"locked-negative":
			raw_expected("explicit",true);session_expected(p,false)
			var state:Dictionary=p.experimental_snapshot()[Touch.KEY]
			check(state.cli_locked and state.saved,"explicit negative is session-only and existing true remains")
			await quality(p,0)
			if failures>0:finish(before_career,p);return
			raw_expected("explicit",true)
			await experiments(p,false)
			await reveal(p.experimental_controls[Touch.KEY])
			check(p.experimental_controls[Touch.KEY].is_visible_in_tree() and visible_rect(p.experimental_controls[Touch.KEY]).has_area() and p.experimental_controls[Touch.KEY].disabled,"actual visible CLI-locked touch control cannot be toggled")
			check(other_values(p)==old_other,"negative session+quality leaves other flags")
		"preserve-on-and-choose-off":
			raw_expected("explicit",true);session_expected(p,true)
			var navigation:=root.get_node("ModeNavigation")
			check(is_instance_valid(navigation.touch_review),"actual direct touch adapter active")
			await quality(p,2)
			if failures>0:finish(before_career,p);return
			raw_expected("explicit",true)
			check(other_values(p)==old_other,"active touch true preserved by unrelated quality")
			await toggle_feature(p,"hud_motion_review",not bool(old_other.hud_motion_review),true)
			raw_expected("explicit",true)
			var expected_other:=old_other.duplicate();expected_other.hud_motion_review=not bool(old_other.hud_motion_review)
			check(other_values(p)==expected_other,"only actual unrelated feature changed")
			await toggle_feature(p,Touch.KEY,false,true)
			raw_expected("explicit",false);session_expected(p,true)
			check(other_values(p)==expected_other,"actual touch OFF toggle leaves unrelated feature")
		"preserve-off-reset":
			raw_expected("explicit",false);session_expected(p,false)
			await quality(p,1)
			if failures>0:finish(before_career,p);return
			raw_expected("explicit",false)
			check(other_values(p)==old_other,"explicit false preserved by unrelated quality")
			await experiments(p,false);await reveal(p.experimental_reset);await click(p.experimental_reset,false)
			raw_expected("inherit");session_expected(p,false)
			check(p.values.quality==1 and p.experimental_values==ExperimentalFeatures.defaults(),"actual deliberate reset restores experiments only, keeps quality")
		"legacy-preserve-on","legacy-preserve-off":
			var expected:=phase=="legacy-preserve-on"
			raw_expected("explicit",expected);session_expected(p,expected)
			check(not raw_state().marker_exists,"actual legacy seed has boolean only, no provenance")
			await quality(p,1)
			if failures>0:finish(before_career,p);return
			raw_expected("explicit",expected)
			check(raw_state().marker_exists and other_values(p)==old_other,"legacy bool value retained under explicit provenance; other flags unchanged")
		"verify-reset":
			raw_expected("inherit");session_expected(p,false)
			check(p.values.quality==1 and p.experimental_values==ExperimentalFeatures.defaults(),"actual restart recovered inherited profile choice and quality")
		_:
			check(false,"expected predeclared isolated phase")
	finish(before_career,p)
