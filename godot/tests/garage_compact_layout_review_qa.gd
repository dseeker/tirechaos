extends SceneTree
## Actual production garage controls, headless read-only fixture (no rendered studio claim).
## Default/negative deliberately reproduce the 13 known compact baseline failures.
const CompactLayout=preload("res://scripts/garage_compact_layout_review.gd")
const Runtime=preload("res://scripts/career_runtime.gd")
const P=Runtime.Progress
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
var failed_checks:Array[String]=[]
func _initialize()->void:call_deferred("run")
func settle(n:=6)->void:
	for i in n:await process_frame
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:fails+=1;failed_checks.append(msg)
	print(("PASS " if ok else "FAIL ")+msg)
func rect(c:Control)->Array:
	var r:=c.get_global_rect();return [r.position.x,r.position.y,r.size.x,r.size.y]
func clipped(c:Control)->Rect2:
	var r:=c.get_global_rect().intersection(ui.get_global_rect());var p:=c.get_parent()
	while is_instance_valid(p):
		if p is Control and (p.clip_contents or p is ScrollContainer):r=r.intersection(p.get_global_rect())
		p=p.get_parent()
	return r
func ratio(c:Control)->float:
	var r:=c.get_global_rect();var v:=clipped(c);return v.size.x*v.size.y/maxf(r.size.x*r.size.y,1.) if c.is_visible_in_tree() else 0.
func reveal(c:Control)->void:
	var n:=c.get_parent()
	while is_instance_valid(n):
		if n is ScrollContainer:n.ensure_control_visible(c);await settle(5)
		n=n.get_parent()
func click(c:Control)->bool:
	await reveal(c)
	var r:=clipped(c)
	if r.size.x<1. or r.size.y<1.:return false
	var p:=r.get_center();var m:=InputEventMouseMotion.new();m.position=p;m.global_position=p;root.push_input(m,true);await process_frame
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new();e.position=p;e.global_position=p;e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0;e.pressed=pressed;root.push_input(e,true);await process_frame
	return true
func key(code:Key)->void:
	for pressed in [true,false]:
		var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=pressed;root.push_input(e,true);await process_frame
func find_button(node:Node,needle:String)->Button:
	if node is Button and str(node.text).contains(needle):return node
	for ch in node.get_children():
		var b:=find_button(ch,needle)
		if is_instance_valid(b):return b
	return null
func run()->void:
	g=FixtureGame.new();g.career.setup(true);root.add_child(g)
	var layer:=CanvasLayer.new();g.add_child(layer);ui=load("res://scripts/career_garage.gd").new();ui.game=g;layer.add_child(ui);ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);ui.toggle();await settle(12)
	var dims=[Vector2i(1280,720),Vector2i(960,720),Vector2i(960,540),Vector2i(1920,810),Vector2i(2560,1080)]
	for dim in dims:
		root.content_scale_size=dim;root.size=dim;ui.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT);ui.size=Vector2(dim);ui._responsive_layout();await settle(10)
		var keydim=str(dim)
		check(ui.get_global_rect().size.is_equal_approx(Vector2(dim)),"actual logical dimensions "+keydim)
		var cta:=find_button(ui,"LOAD MOUNTAIN")
		var back:=find_button(ui,"RETURN")
		var fixed={"back":ratio(back),"mode_picker":ratio(ui.mode_picker),"stage_picker":ratio(ui.stage_picker),"load":ratio(cta),"style_tab":ratio(ui.preview_tabs[0]),"fitting_tab":ratio(ui.preview_tabs[1]),"specs_tab":ratio(ui.preview_tabs[2])}
		print("GARAGE_FIXED ",JSON.stringify({"dim":[dim.x,dim.y],"actual":[ui.size.x,ui.size.y],"columns":ui.tire_grid.columns,"ratios":fixed,"footer":rect(ui.footer_controls),"hero_scroll":rect(ui.hero_scroll),"catalog":rect(ui.catalog_scroll),"grid":rect(ui.tire_grid)}))
		for k in fixed:check(fixed[k]>.995,"fixed control fully visible "+k+" "+keydim)
		check(not ui.catalog_scroll.get_global_rect().intersects(ui.hero_scroll.get_global_rect()),"no layout overlap "+keydim)
		var selected:=g.career.selected_id;var before:=g.career.spec().duplicate(true)
		await click(ui.rows[14]);await settle(8)
		check(ui.inspected==14 and g.career.selected_id==selected,"actual locked last card inspected without equipping "+keydim)
		await click(ui.preview_tabs[0]);await settle(4);await reveal(ui.livery_buttons[2]);var lr:=ratio(ui.livery_buttons[2]);await click(ui.livery_buttons[2]);await settle(4)
		await reveal(ui.livery_apply);var la:=ratio(ui.livery_apply);var lg:=ratio(ui.livery_gate)
		check(ui.preview_design==2 and ui.livery_apply.disabled,"actual locked Elite inspectable "+keydim)
		await click(ui.preview_tabs[1]);await settle(4);await reveal(ui.fitting_buttons[2]);var fr:=ratio(ui.fitting_buttons[2]);await click(ui.fitting_buttons[2]);await settle(5)
		await reveal(ui.fitting_apply);var fa:=ratio(ui.fitting_apply);var fg:=ratio(ui.fitting_gate)
		check(ui.preview_design==2 and ui.fitting_preview==2 and ui.fitting_apply.disabled,"real independent locked previews "+keydim)
		await click(ui.preview_tabs[2]);await settle(4);await reveal(ui.hero_numbers[0]);var spec:=ratio(ui.hero_numbers[0]);await reveal(ui.hero_action);var action:=ratio(ui.hero_action)
		print("GARAGE_DETAIL ",JSON.stringify({"dim":[dim.x,dim.y],"inspected":ui.inspected,"livery_button":lr,"livery_apply":la,"livery_gate":lg,"fitting_button":fr,"fitting_apply":fa,"fitting_gate":fg,"spec_number":spec,"equip":action,"detail":rect(ui.detail_column),"showroom":rect(ui.showroom_panel),"hero_scroll":rect(ui.hero_scroll)}))
		for ratio_value in [lr,la,fr,fa,spec,action]:check(ratio_value>.995,"fully accessible actual detail action or number "+keydim)
		if dim==Vector2i(960,540):
			await reveal(ui.showroom_panel)
			var studio_ratio:=ratio(ui.showroom_panel)
			print("GARAGE_COMPACT_STUDIO ",JSON.stringify({"dim":[dim.x,dim.y],"panel":rect(ui.showroom_panel),"inner":rect(ui.hero_image if is_instance_valid(ui.hero_image) else ui.hero_studio),"scroll":rect(ui.hero_scroll),"ratio":studio_ratio}))
			if CompactLayout.enabled():check(studio_ratio>.995,"entire compact showroom can be revealed without clipping")
		check(g.career.spec()==before and g.career.livery_for()==0 and g.career.fitting_preference_for()==0,"inspection no saved/physics mutation "+keydim)
		await click(ui.rows[0]);await settle(4)
	# Actual existing mode selector behavior before LOAD. User should see which mode governs available fitting/equip.
	var p:P=g.career.progress;p.clean_stars=[3,3,3,3,3,3];p.mastery_stars=[3,3,3,3,3,3];p.records["mastery:irish_meadows:quarry_loader"]={"clears":1,"best_stars":2};p.records["mastery:irish_meadows:mining_truck"]={"clears":1,"best_stars":3}
	ui.refresh();await settle(5);await click(ui.rows[14]);await settle(5)
	var live_mode:int=g.career.mode;ui.mode_picker.grab_focus();await key(KEY_ENTER);await key(KEY_DOWN);await key(KEY_ENTER);await settle(6)
	print("GARAGE_MODE_ACTUAL ",JSON.stringify({"live_mode":live_mode,"picker_mode":ui.mode_picker.selected,"mode_note":ui.mode_note.text,"equip_text":ui.hero_action.text,"equip_disabled":ui.hero_action.disabled,"inspected":ui.inspected,"route":ui.stage_picker.selected}))
	var active:=CompactLayout.enabled()
	var baseline_expected:=["fixed control fully visible back (960, 540)","fixed control fully visible stage_picker (960, 540)","fixed control fully visible load (960, 540)","fixed control fully visible fitting_tab (960, 540)","fixed control fully visible specs_tab (960, 540)","actual locked Elite inspectable (960, 540)","real independent locked previews (960, 540)"]
	for i in 6:baseline_expected.append("fully accessible actual detail action or number (960, 540)")
	var accepted:=fails==0 if active else failed_checks==baseline_expected
	print("GARAGE RESPONSIVE AUDIT %d checks, %d failures"%[checks,fails]);print("GARAGE COMPACT REVIEW RESULT ",JSON.stringify({"active":active,"accepted":accepted,"failed_checks":failed_checks}));quit(0 if accepted else 1)
