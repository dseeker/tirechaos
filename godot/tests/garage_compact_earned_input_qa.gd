extends SceneTree
## Actual pointer and focused keyboard actions at compact logical 960x540,
## ordinary real CareerProgress qualification fixture and isolated save path.
## No claim of rendered studio pixels or naturally earned full tour.
const Runtime=preload("res://scripts/career_runtime.gd")
const P=Runtime.Progress
const CompactLayout=preload("res://scripts/garage_compact_layout_review.gd")
class FixtureGame extends Node3D:
	var career:=Runtime.new()
	var state:="READY"
	var shots:=5
	const MAX_SHOTS:=5
	var biome:=0
	var livery_calls:=0
	var fitting_calls:=0
	var stage_calls:=0
	func _select_tire(i:int)->void:career.select(i)
	func _career_set_stage(s:int,m:int)->bool:stage_calls+=1;biome=s;return career.set_mode(m)
	func _apply_career_livery()->void:livery_calls+=1
	func _apply_career_fitting()->void:fitting_calls+=1
var g:FixtureGame
var ui:Control
var checks:=0
var fails:=0
func _initialize()->void:call_deferred("run")
func settle(n:=6)->void:
	for i in n:await process_frame
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:fails+=1
	print(("PASS " if ok else "FAIL ")+msg)
func clipped(c:Control)->Rect2:
	var r:=c.get_global_rect().intersection(ui.get_global_rect());var p:=c.get_parent()
	while is_instance_valid(p):
		if p is Control and (p.clip_contents or p is ScrollContainer):r=r.intersection(p.get_global_rect())
		p=p.get_parent()
	return r
func full(c:Control)->bool:
	return c.is_visible_in_tree() and clipped(c).is_equal_approx(c.get_global_rect())
func reveal(c:Control)->void:
	var n:=c.get_parent()
	while is_instance_valid(n):
		if n is ScrollContainer:n.ensure_control_visible(c);await settle(5)
		n=n.get_parent()
func click(c:Control)->void:
	await reveal(c)
	check(full(c),"actual full visible pointer target "+str(c.name))
	var p:=clipped(c).get_center();var m:=InputEventMouseMotion.new();m.position=p;m.global_position=p;root.push_input(m,true);await process_frame
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new();e.position=p;e.global_position=p;e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0;e.pressed=pressed;root.push_input(e,true);await process_frame
func key(code:Key)->void:
	for pressed in [true,false]:
		var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=pressed;root.push_input(e,true);await process_frame
func focus_enter(c:Control)->void:
	await reveal(c);c.grab_focus();await settle(2)
	check(full(c) and root.gui_get_focus_owner()==c,"actual full visible keyboard focus "+str(c.name));await key(KEY_ENTER);await settle(4)
func choose_popup(picker:OptionButton,index:int)->void:
	await click(picker)
	check(root.gui_get_focus_owner()==picker or picker.get_popup().visible,"actual pointer focuses footer picker")
	if not picker.get_popup().visible:await key(KEY_ENTER)
	check(picker.get_popup().visible,"actual footer popup opens through focused input")
	for i in 12:
		var focused:=picker.get_popup().get_focused_item()
		if focused==index:break
		await key(KEY_DOWN if focused<index else KEY_UP)
	check(picker.get_popup().get_focused_item()==index,"actual popup keyboard focuses intended item")
	await key(KEY_ENTER);await settle(5)
	check(not picker.get_popup().visible and picker.selected==index,"actual popup Enter commits intended item")
func find_button(node:Node,needle:String)->Button:
	if node is Button and str(node.text).contains(needle):return node
	for ch in node.get_children():
		var b:=find_button(ch,needle)
		if is_instance_valid(b):return b
	return null
func set_dim(dim:Vector2i)->void:
	root.content_scale_size=dim;root.size=dim;ui.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT);ui.size=Vector2(dim);ui._responsive_layout();await settle(10)
func run()->void:
	check(CompactLayout.requested(PackedStringArray([CompactLayout.FLAG])) and not CompactLayout.requested(PackedStringArray([CompactLayout.FLAG,CompactLayout.NEGATIVE])) and not CompactLayout.requested(PackedStringArray()),"default off and explicit negative precedence")
	check(CompactLayout.requested(PackedStringArray(),true,false) and not CompactLayout.requested(PackedStringArray([CompactLayout.FLAG]),true,true),"Web source explicit negative precedence")
	check(CompactLayout.enabled(),"active compact review")
	g=FixtureGame.new();g.career.setup(false);root.add_child(g)
	check(not g.career.read_only,"isolated writable career fixture only")
	var layer:=CanvasLayer.new();g.add_child(layer);ui=load("res://scripts/career_garage.gd").new();ui.game=g;layer.add_child(ui);ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);ui.toggle();await settle(8)
	await set_dim(Vector2i(1280,720));await set_dim(Vector2i(960,540))
	check(ui.compact_layout and ui.hero_scroll.get_global_rect().size.y>126 and ui.get_global_rect().size==Vector2(960,540),"actual responsive compact geometry applied")
	var p:P=g.career.progress
	for stage in 6:
		var a:=p.begin_attempt(stage,"child_bike",P.Mode.CAREER)
		check(not a.is_empty(),"real eligible career fixture attempt "+str(stage+1))
		if not a.is_empty():p.finish_attempt(a.serial,ceili(P.target_for(stage)*1.15),true,"RUN COMPLETE",10)
	check(p.mastery_unlocked() and p.available_liveries("child_bike").size()==3,"actual qualification fixture earned elite and fitting mastery")
	ui.refresh();await settle(6)
	var before:=g.career.spec().duplicate(true)
	await click(ui.preview_tabs[0]);await click(ui.livery_buttons[2]);await settle(4)
	check(ui.preview_design==2 and ui.fitting_preview==0 and not ui.livery_apply.disabled,"actual earned livery preview inspect, functional fitting remains stock")
	await focus_enter(ui.livery_apply)
	check(g.career.livery_for()==2 and g.livery_calls==1 and g.career.spec()==before,"actual focused Enter applies real cosmetic and preserves physical spec")
	await click(ui.preview_tabs[1]);await click(ui.fitting_buttons[1]);await settle(4)
	check(ui.preview_design==2 and ui.fitting_preview==1 and not ui.fitting_apply.disabled,"actual pointer independent functional fitting preview")
	check(ui.hero_metric_tags[0].text.contains("FITTING PREVIEW") and ui.hero_numbers[0].text!="%.2f kg"%float(before.mass),"actual effective mass preview labeled, no physical apply")
	await focus_enter(ui.fitting_apply)
	check(g.career.fitting_preference_for()==1 and g.career.livery_for()==2 and g.fitting_calls==1 and g.career.resolved_fitting_id()=="stock" and g.career.spec()==before,"actual saved independent choices; scored career stays stock physical fitting")
	var reload:=P.new();check(reload.load_profile(P.SAVE_PATH,"user://qa-no-legacy.cfg")==OK and reload.livery_for("child_bike")==2 and reload.fitting_preference_for("child_bike")==1,"actual existing career save/reload preserved independent fields")
	await click(ui.preview_tabs[2]);await reveal(ui.hero_numbers[0]);check(full(ui.hero_numbers[0]),"actual full visible specs in compact scroll")
	# Focused grid movement works at actual single-column compact layout.
	await reveal(ui.rows[0]);ui.rows[0].grab_focus();await key(KEY_DOWN);await settle(4)
	check(root.gui_get_focus_owner()==ui.rows[1],"actual compact single-column Down focus")
	await key(KEY_UP);await settle(4);check(root.gui_get_focus_owner()==ui.rows[0],"actual compact Up returns first tire focus")
	await set_dim(Vector2i(1920,810));await set_dim(Vector2i(960,540))
	check(ui.preview_design==2 and ui.fitting_preview==1 and g.career.spec()==before,"actual wide→compact responsive change preserves independent choices")
	# Actual OptionButton popup keyboard interactions; route/footer remains visible.
	await choose_popup(ui.mode_picker,P.Mode.PRACTICE)
	check(ui.mode_picker.selected==P.Mode.PRACTICE and g.career.mode==P.Mode.CAREER,"actual mode popup chooses pending practice without altering live career")
	await choose_popup(ui.stage_picker,2)
	check(ui.stage_picker.selected==2 and ui.stage_picker.tooltip_text==ui.stage_picker.get_item_text(2),"actual route popup chooses full labeled route; tooltip retains exact selected value")
	await click(find_button(ui,"LOAD MOUNTAIN"));await settle(6)
	check(not ui.visible and g.stage_calls==1 and g.biome==2 and g.career.mode==P.Mode.PRACTICE,"actual visible Load Mountain dispatches correct UI mode+route and closes garage")
	check(g.career.resolved_fitting_id()==Runtime.Fittings.id_for_level("child_bike",1),"real practice resolution uses earned stored fitting")
	ui.toggle();await settle(7);check(ui.visible and ui.rows[0].has_focus(),"actual reopen restores selected tire keyboard focus")
	await click(find_button(ui,"RETURN"));await settle(5);check(not ui.visible and g.stage_calls==1,"actual visible Back closes without loading another stage")
	print("GARAGE EARNED ACTUAL ",JSON.stringify({"livery":g.career.livery_for(),"fitting":g.career.fitting_preference_for(),"resolved_fitting":g.career.resolved_fitting_id(),"mode":g.career.mode,"route":g.biome,"stage_calls":g.stage_calls,"livery_calls":g.livery_calls,"fitting_calls":g.fitting_calls,"save_sha256":FileAccess.get_sha256(P.SAVE_PATH)}))
	print("GARAGE COMPACT EARNED QA %d assertions, %d failures"%[checks,fails]);quit(1 if fails else 0)
