extends SceneTree
## Actual real garage Control with actual authoritative runtime; isolated
## read-only fixture, no terrain world or fake UI. Native run optionally
## captures actual showroom frames, headless verifies real pointer/keyboard.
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
	func _select_tire(i:int)->void:career.select(i)
	func _career_set_stage(s:int,m:int)->bool:biome=s;return career.set_mode(m)
	func _apply_career_livery()->void:livery_calls+=1
	func _apply_career_fitting()->void:fitting_calls+=1
var checks:=0
var failures:=0
var capture_dir:=""
var garage:Control
var g:FixtureGame
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func settle(n:=4)->void:
	for i in n:await process_frame
func reveal(c:Control)->void:
	var n:=c.get_parent()
	while is_instance_valid(n):
		if n is ScrollContainer:n.ensure_control_visible(c);await settle(5)
		n=n.get_parent()
func click(c:Control)->void:
	await reveal(c)
	var rect:=c.get_global_rect().intersection(Rect2(Vector2.ZERO,Vector2(root.content_scale_size)))
	if rect.size.x<=1 or rect.size.y<=1:print("CLICK OUT OF BOUNDS ",c.get_path()," ",rect);return
	var p:=rect.get_center();var m:=InputEventMouseMotion.new();m.position=p;m.global_position=p;root.push_input(m,true);await process_frame
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new();e.position=p;e.global_position=p;e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0;e.pressed=pressed;root.push_input(e,true);await process_frame
func key(code:Key)->void:
	for pressed in [true,false]:
		var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=pressed;root.push_input(e,true);await process_frame
func snap(name:String)->void:
	if capture_dir.is_empty() or DisplayServer.get_name()=="headless":return
	for i in 3:await process_frame;await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image();print("SHOWROOM_CAPTURE ",name," size=",im.get_size()," saved=",im.save_png(capture_dir.path_join(name+".png")))
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):capture_dir=arg.trim_prefix("--capture-dir=")
	if not capture_dir.is_empty():DirAccess.make_dir_recursive_absolute(capture_dir)
	root.size=Vector2i(1280,720);g=FixtureGame.new();g.career.setup(true);root.add_child(g)
	var layer:=CanvasLayer.new();g.add_child(layer);garage=load("res://scripts/career_garage.gd").new();garage.game=g;layer.add_child(garage);garage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);garage.toggle();await settle(12)
	check(g.career.read_only and garage.rows.size()==15,"actual showroom 15 cards in read-only session")
	check(garage.tire_grid.columns==2 and garage.rows[0].size.y>=250 and garage.thumbnails[0].size.y>=160,"standard widescreen two large cards and expanded actual image area")
	var hero:Control=garage.hero_studio if is_instance_valid(garage.hero_studio) else garage.hero_image
	check(hero.size.y>=330 and hero.get_global_rect().size.x>=360,"persistent enlarged actual showroom region")
	check(garage.active_preview_tab==0 and garage.preview_panels[0].visible and not garage.preview_panels[1].visible and not garage.preview_panels[2].visible,"single active cosmetic tab avoids dense stacked controls")
	check(garage.representative_labels[0].text.contains("CUSTOM PREVIEW") if garage.has_design_thumbnail("child_bike",1) else garage.representative_labels[0].text.contains("STOCK IMAGE"),"card never claims a stock thumbnail is a rendered custom livery")
	await snap("01-showroom-default")
	await click(garage.livery_buttons[2]);await settle(6)
	check(garage.preview_design==2 and garage.livery_apply.disabled and g.career.livery_for()==0,"actual pointer locked Elite preview is inspectable but never equipped")
	await snap("02-locked-elite")
	await click(garage.preview_tabs[1]);await settle(5)
	check(garage.active_preview_tab==1 and garage.preview_panels[1].visible and not garage.preview_panels[0].visible and garage.preview_design==2,"actual pointer fitting tab preserves prior livery preview")
	var original:Dictionary=g.career.spec();await click(garage.fitting_buttons[2]);await settle(8)
	check(garage.fitting_preview==2 and garage.preview_design==2 and garage.fitting_apply.disabled,"actual pointer locked fitting02 independently inspectable; fixes earlier capture false negative")
	check(g.career.spec()==original and g.career.fitting_preference_for()==0,"preview does not mutate physical specification or saved fitting")
	await snap("03-locked-fitting-preview")
	await click(garage.preview_tabs[2]);await settle(6)
	check(garage.active_preview_tab==2 and garage.hero_metric_tags[0].text.contains("FITTING PREVIEW") and garage.hero_numbers[0].text!="%.2f kg"%float(original.mass),"actual specs tab shows calculated preview rather than applying mass")
	await snap("04-specs-preview")
	await click(garage.rows[1]);await settle(6)
	check(garage.inspected==1 and g.career.selected_id=="child_bike" and garage.hero_action.disabled and garage.preview_design==0 and garage.fitting_preview==0,"locked class inspection resets that class's previews without equipping")
	garage.rows[1].grab_focus();await key(KEY_LEFT);check(garage.rows[0].has_focus(),"actual keyboard left across two-column collection")
	await key(KEY_RIGHT);check(garage.rows[1].has_focus(),"actual keyboard right returns to adjacent tire")
	await key(KEY_DOWN);check(garage.rows[3].has_focus(),"actual keyboard down follows responsive two-column grid")
	# Actual eligible state demonstration read-only; verify both choices can
	# be inspected independently but scored career still uses stock fitting.
	var p:P=g.career.progress;p.clean_stars=[3,3,3,3,3,3];p.mastery_stars=[3,3,3,3,3,3]
	p.records["mastery:irish_meadows:quarry_loader"]={"clears":1,"best_stars":2};p.records["mastery:irish_meadows:mining_truck"]={"clears":1,"best_stars":3}
	garage.refresh();await settle(8);await reveal(garage.rows[14]);await click(garage.rows[14]);await settle(8)
	check(garage.inspected==14 and g.career.selected_id=="child_bike","actual giant inspect in clean mode cannot equip even with entitlement fixture")
	await click(garage.preview_tabs[1]);await click(garage.fitting_buttons[1]);await settle(8)
	check(garage.fitting_preview==1 and garage.fitting_title.text.contains("CHAIN"),"actual giant class-specific chain fitting preview")
	await snap("05-legendary-preview")
	# Simulate alternate logical canvas dimensions without changing physical
	# state or creating multiple viewports. Ensure content can be scrolled.
	for dim in [Vector2(1280,720),Vector2(1920,810),Vector2(960,720)]:
		garage.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT);garage.size=dim;garage._responsive_layout();await settle(9)
		var bounds:=garage.get_global_rect();check(bounds.encloses(garage.stage_picker.get_global_rect()),"actual route selector remains inside logical size "+str(dim))
		await reveal(garage.hero_action)
		check(garage.hero_scroll.get_global_rect().intersects(garage.hero_action.get_global_rect()),"equip action reachable via actual showroom scroll "+str(dim))
		check(not garage.catalog_scroll.get_global_rect().intersects(garage.hero_scroll.get_global_rect()),"collection and showroom never overlap "+str(dim))
	print("CAREER GARAGE SHOWROOM QA checks=",checks," failures=",failures);quit(1 if failures>0 else 0)
