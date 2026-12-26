extends SceneTree
# Actual next-generation scene, read-only isolated progress. Earned portfolio
# fixture tests visibility and select authorization, not earning via gameplay.
const Runtime=preload("res://scripts/career_runtime.gd")
var failures:=0
var checks:=0
var path:=""
var before:=false
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func settle(n:=4)->void:
	for i in n:await process_frame
func snap(name:String)->void:
	if path.is_empty() or DisplayServer.get_name()=="headless":return
	RenderingServer.render_loop_enabled=true
	for i in 3:
		await process_frame
		await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	check(im.save_png(path.path_join(name+".png"))==OK,"saved actual "+name)
	RenderingServer.render_loop_enabled=false
func click(control:Control)->void:
	var pos:=control.get_global_rect().get_center()
	var move:=InputEventMouseMotion.new()
	move.position=pos
	root.push_input(move,true)
	for pressed in [true,false]:
		var event:=InputEventMouseButton.new()
		event.position=pos
		event.global_position=pos
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=pressed
		root.push_input(event,true)
		await process_frame
func key(code:Key)->void:
	for pressed in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=code
		event.pressed=pressed
		Input.parse_input_event(event)
		await process_frame
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):path=a.trim_prefix("--capture-dir=")
		if a=="--garage-before":before=true
	if not path.is_empty():DirAccess.make_dir_recursive_absolute(path)
	RenderingServer.render_loop_enabled=false
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g)
	await settle(12)
	check(g.career.read_only,"isolated capture/save disabled")
	await key(KEY_G)
	await settle(42)
	var ui:Control=g.career_panel
	check(ui.visible and ui.rows.size()==15,"G opens actual garage with all 15 models")
	await snap("fresh-collection")
	if before:quit(1 if failures>0 else 0);return
	check(ui.tire_grid is GridContainer and ui.tire_grid.columns in [1,2,3],"responsive visual grid, not table")
	check(ui.rows[0].size.y>=232 and ui.thumbnails[0].size.y>=136,"card art gets usable image area")
	check(ui.inspected==0 and g.career.selected_id=="child_bike","starter equipped")
	var p:Runtime.Progress=g.career.progress
	for i in 15:
		check(ui.thumbnails[i].texture!=null,"real render "+Runtime.Progress.TIRE_IDS[i])
		check(ui.statuses[i].text.ends_with("EQUIPPED" if i==0 else "LOCKED"),"initial status "+str(i))
		check(ui._can_equip(Runtime.Progress.TIRE_IDS[i])==(i==0),"initial authorization "+str(i))
	await click(ui.rows[1])
	check(ui.inspected==1 and g.career.selected_id=="child_bike" and ui.hero_action.disabled,"locked click inspects, never equips")
	await settle(36)
	await snap("locked-preview")
	await key(KEY_ESCAPE)
	check(not ui.visible,"Escape returns to descent")
	await key(KEY_G)
	await settle()
	check(ui.visible and ui.inspected==0,"reopen equipped tire")
	# Fixture earns all tiers; underlying progression logic remains authoritative.
	p.clean_stars=[3,3,3,3,3,3]
	p.mastery_stars=[3,3,3,3,3,3]
	p.records["mastery:irish_meadows:quarry_loader"]={"clears":1,"best_stars":2}
	p.records["mastery:irish_meadows:mining_truck"]={"clears":1,"best_stars":3}
	ui.refresh()
	check(p.available_tires().size()==15,"eligible fixture exposes all tiers")
	for i in 15:
		check(ui.statuses[i].text.ends_with("EQUIPPED" if i==0 else "EARNED"),"earned tile "+str(i))
		check(ui._can_equip(Runtime.Progress.TIRE_IDS[i])==(i<12),"clean mode authorization "+str(i))
	await click(ui.rows[1])
	await settle()
	check(g.career.selected_id=="adult_bike" and is_equal_approx(g.tire.mass,1.1),"actual mouse equips earned adult bike and respawns tire")
	check(ui.statuses[1].text.ends_with("EQUIPPED"),"visual equipped state follows runtime")
	# Keyboard follows the actual responsive grid, not a hardcoded three-column layout.
	await key(KEY_LEFT);check(ui.rows[0].has_focus(),"keyboard left navigates adjacent card")
	await key(KEY_RIGHT);check(ui.rows[1].has_focus(),"keyboard right returns to adjacent card")
	await key(KEY_DOWN)
	var keyboard_index:int=1+int(ui.tire_grid.columns)
	check(ui.rows[keyboard_index].has_focus(),"keyboard down navigates actual responsive grid")
	await key(KEY_ENTER);await settle()
	var keyboard_id:String=Runtime.Progress.TIRE_IDS[keyboard_index]
	check(g.career.selected_id==keyboard_id,"keyboard Enter equips earned card")
	ui.catalog_scroll.ensure_control_visible(ui.rows[14])
	await settle(8)
	await click(ui.rows[14])
	check(ui.inspected==14 and g.career.selected_id==keyboard_id and ui.hero_action.disabled,"clean tour cannot equip legendary even when earned")
	await settle(36)
	await snap("legendary-inspect")
	check(g._career_set_stage(0,Runtime.Progress.Mode.MASTERY),"eligible mastery stage loads")
	await settle(8)
	if not ui.visible:await key(KEY_G)
	ui.refresh()
	for i in 15:check(ui._can_equip(Runtime.Progress.TIRE_IDS[i]),"mastery authorization "+str(i))
	ui.catalog_scroll.ensure_control_visible(ui.rows[13])
	await settle(8)
	await click(ui.rows[13])
	await settle(8)
	check(g.career.selected_id=="mining_truck" and ui.statuses[13].text.ends_with("EQUIPPED"),"mastery earned mining tire mouse equip")
	await settle(36)
	await snap("mastery-collection")
	if ui.hero_studio:
		var old:float=ui.hero_studio.model.rotation.y
		await settle(60)
		check(absf(ui.hero_studio.model.rotation.y-old)>.01,"live true 3D hero orbit")
		check(ui.hero_studio.get_child_count()==1,"only one hero viewport")
	for dimensions in [Vector2i(1600,900),Vector2i(1280,720),Vector2i(1920,810)]:
		if DisplayServer.get_name()!="headless":DisplayServer.window_set_size(dimensions)
		await settle(10)
		var bounds:=ui.get_global_rect()
		ui.hero_scroll.ensure_control_visible(ui.hero_action);await settle(6)
		check(bounds.encloses(ui.hero_action.get_global_rect()),"equip CTA scroll reachable inside logical canvas at "+str(dimensions))
		check(bounds.encloses(ui.stage_picker.get_global_rect()),"route picker inside canvas at "+str(dimensions))
		check(not ui.catalog_scroll.get_global_rect().intersects(ui.hero_action.get_global_rect()),"catalog and hero do not overlap "+str(dimensions))
	await key(KEY_ESCAPE)
	check(not ui.visible,"mastery garage closes with Escape")
	print("GARAGE VISUAL QA checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
