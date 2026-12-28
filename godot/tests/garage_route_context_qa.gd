extends SceneTree
## Actual modal Control pointer and keyboard input, real CareerRuntime and
## CareerProgress with isolated writable QA profile. No render claim.
const Runtime=preload("res://scripts/career_runtime.gd")
const P=Runtime.Progress
const Dev=preload("res://scripts/developer_sandbox_session.gd")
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
func find_button(node:Node,needle:String)->Button:
	if node is Button and str(node.text).contains(needle):return node
	for ch in node.get_children():
		var b:=find_button(ch,needle)
		if is_instance_valid(b):return b
	return null
func set_dim(dim:Vector2i)->void:
	root.content_scale_size=dim;root.size=dim;ui.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT);ui.size=Vector2(dim);ui._responsive_layout();await settle(10)

func choose_option(c:OptionButton,index:int)->void:
	await click(c);await settle(3)
	c.grab_focus();await key(KEY_ENTER);await settle(3)
	var popup:=c.get_popup()
	check(popup.visible,"actual OptionButton popup visible "+str(c.name))
	await key(KEY_HOME)
	for attempt in 8:
		var old:=popup.get_focused_item()
		if old==index:break
		await key(KEY_DOWN if old<index else KEY_UP)
	check(popup.get_focused_item()==index,"actual popup keyboard focuses requested row "+str(index))
	await key(KEY_ENTER);await settle(4)
func note()->String:return ui.mode_note.text
func snap(name:String)->void:
	var rows:Array=[]
	for i in 6:rows.append(ui.stage_picker.get_item_text(i))
	print("GARAGE_ROUTE_CONTEXT ",JSON.stringify({"step":name,"live_mode":g.career.mode,"live_stage":g.biome,"next_mode":ui.mode_picker.selected,"next_stage":ui.stage_picker.selected,"note":note(),"rows":rows,"save_sha256":FileAccess.get_sha256(P.SAVE_PATH),"selected":g.career.selected_id,"load_calls":g.stage_calls}))
func run()->void:
	root.size=Vector2i(1280,720);root.content_scale_size=Vector2i(1280,720)
	g=FixtureGame.new();g.career.setup(false);root.add_child(g)
	check(not g.career.read_only,"isolated writable career fixture only")
	var layer:=CanvasLayer.new();g.add_child(layer);ui=load("res://scripts/career_garage.gd").new();ui.game=g;layer.add_child(ui);ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);ui.toggle();await settle(8);await set_dim(Vector2i(1280,720));check(full(ui.mode_note),"actual visible current/pending footer at standard width")
	var p:P=g.career.progress
	check(note().contains("CLEAN TOUR"),"new clean career keeps original onboarding guidance")
	var clean_rows:Array=[]
	for stage in 6:
		var a:=p.begin_attempt(stage,"child_bike",P.Mode.CAREER)
		check(not a.is_empty(),"real eligible career fixture attempt "+str(stage+1))
		if not a.is_empty():p.finish_attempt(a.serial,ceili(P.target_for(stage)*1.15),true,"RUN COMPLETE",10)
	check(p.mastery_unlocked(),"real core qualification earned mastery")
	ui.refresh();await settle(6)
	await click(ui.livery_buttons[2]);await focus_enter(ui.livery_apply)
	await click(ui.preview_tabs[1]);await click(ui.fitting_buttons[1]);await focus_enter(ui.fitting_apply)
	var spec:Dictionary=g.career.spec().duplicate(true);var before:=FileAccess.get_sha256(P.SAVE_PATH);var records:Dictionary=p.records.duplicate(true)
	check(before.length()==64 and g.career.livery_for()==2 and g.career.fitting_preference_for()==1 and g.career.resolved_fitting_id()=="stock","actual saved customization baseline and scored stock fitting")
	for i in 6:clean_rows.append(ui.stage_picker.get_item_text(i))
	snap("clean")
	check(note().contains("CLEAN CAREER") and note().contains("CLEAN TOUR"),"live clean mode remains semantically accurate after mastery unlock")
	await choose_option(ui.mode_picker,P.Mode.MASTERY)
	check(ui.mode_picker.selected==P.Mode.MASTERY and g.career.mode==P.Mode.CAREER,"actual popup selects pending mastery, live remains clean")
	check(note().contains("LIVE: CLEAN CAREER") and note().contains("NEXT: MASTERY REPLAY"),"pending Mastery guidance distinguishes current and next")
	snap("mastery")
	await choose_option(ui.mode_picker,P.Mode.PRACTICE)
	check(ui.mode_picker.selected==P.Mode.PRACTICE and g.career.mode==P.Mode.CAREER,"actual popup selects pending practice without altering live career")
	check(note().contains("LIVE: CLEAN CAREER") and note().contains("NEXT: PRACTICE") and note().contains("NO AWARDS OR RECORDS"),"pending Practice clearly recordless and live career still authoritative")
	var no_badges:=true
	for i in 6:
		var row:String=ui.stage_picker.get_item_text(i)
		no_badges=no_badges and not row.contains("★") and not row.contains("☆") and not row.contains(" HITS") and not row.contains("10-HIT") and not row.contains("KM/H")
	check(no_badges,"pending Practice rows contain no misleading saved award or record badges")
	await choose_option(ui.stage_picker,2)
	check(ui.stage_picker.selected==2 and note().contains("DOLOMITE DESCENT"),"actual route popup updates pending stage guidance")
	check(g.career.mode==P.Mode.CAREER and g.biome==0 and g.career.selected_id=="child_bike" and g.career.spec()==spec and g.career.resolved_fitting_id()=="stock" and p.records==records and FileAccess.get_sha256(P.SAVE_PATH)==before,"before Load exact live mode, route, physical spec, equip, saved profile and progression unchanged")
	snap("pending-practice")
	await set_dim(Vector2i(1920,810));check(full(ui.mode_note) and note().contains("DOLOMITE DESCENT"),"actual visible pending context survives ultrawide resizing")
	await set_dim(Vector2i(1280,720))
	await click(find_button(ui,"LOAD MOUNTAIN"));await settle(6)
	check(not ui.visible and g.stage_calls==1 and g.biome==2 and g.career.mode==P.Mode.PRACTICE and g.career.resolved_fitting_id()==Runtime.Fittings.id_for_level("child_bike",1),"actual Load Mountain changes requested mode/route and real earned fitting resolves only then")
	check(FileAccess.get_sha256(P.SAVE_PATH)==before and p.records==records,"Load does not write or award records")
	ui.toggle();await settle(6)
	check(note().contains("LIVE: PRACTICE") and note().contains("NO AWARDS OR RECORDS"),"actual reopened Practice footer explains current mode and recordless next")
	snap("live-practice")
	await choose_option(ui.mode_picker,P.Mode.CAREER)
	var same:=true
	for i in 6:same=same and ui.stage_picker.get_item_text(i)==clean_rows[i]
	check(same,"pending clean rows exactly restore original earned medals and record labels")
	check(g.career.mode==P.Mode.PRACTICE and FileAccess.get_sha256(P.SAVE_PATH)==before,"pending clean still does not switch mode or save")
	await click(find_button(ui,"RETURN"));await settle(4);ui.toggle();await settle(4)
	check(ui.mode_picker.selected==P.Mode.PRACTICE and g.stage_calls==1,"close without Load discards pending route and restores actual live selection")
	snap("reopened")
	# Real runtime process-local dev setup, never modifies the saved profile.
	Dev.enabled=true;g.career.setup(false);ui.refresh();await settle(5)
	check(g.career.read_only and g.career.progress.developer_sandbox and note().contains("LIVE: DEV SANDBOX") and note().contains("NO AWARDS OR RECORDS") and note().contains("CHAOSDEV"),"actual developer sandbox keeps recordless and restore guidance")
	check(ui.mode_picker.is_item_disabled(P.Mode.CAREER) and ui.mode_picker.is_item_disabled(P.Mode.MASTERY) and ui.stage_picker.get_item_text(0).contains("SUGGESTED START") and not ui.stage_picker.get_item_text(0).contains("CLEAN TOUR"),"sandbox route labels do not imply clean career awards")
	check(FileAccess.get_sha256(P.SAVE_PATH)==before,"sandbox context does not modify real saved profile")
	snap("developer-sandbox");Dev.enabled=false
	print("GARAGE ROUTE CONTEXT QA %d assertions, %d failures"%[checks,fails]);quit(1 if fails else 0)
