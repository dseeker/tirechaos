extends SceneTree
# Actual existing mode navigator and new legal native recordless controls.
# No direct body, stream, score or input-state setters, no fake terminal.
var checks:=0
var failures:=0
var rows:Array[Dictionary]=[]
func check(ok:bool,label:String)->void:
	checks+=1
	if ok:print("PASS "+label)
	else:failures+=1;printerr("FAIL "+label)
func _initialize()->void:
	call_deferred("_main")
func press(key:Key,shift:=false)->void:
	var e:=InputEventKey.new();e.keycode=key;e.physical_keycode=key;e.shift_pressed=shift;e.pressed=true
	Input.parse_input_event(e);e=e.duplicate() as InputEventKey;e.pressed=false;Input.parse_input_event(e)
func click(control:Control,fraction:=.5)->bool:
	if not is_instance_valid(control) or not control.is_visible_in_tree() or control.get_global_rect().size.x<1.0 or control.get_global_rect().size.y<1.0:return false
	var rect:=control.get_global_rect()
	var p:=rect.position+Vector2(rect.size.x*fraction,rect.size.y*.5)
	if not root.get_visible_rect().has_point(p):return false
	var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=p;e.global_position=p;e.pressed=true
	Input.parse_input_event(e);e=e.duplicate() as InputEventMouseButton;e.pressed=false;Input.parse_input_event(e);return true
func _save_hash()->String:
	return FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "absent"
func _main()->void:
	if OS.get_environment("SLIGO_NATIVE_QA_ISOLATED")!="1" or not "sligo-native-qa" in OS.get_environment("XDG_DATA_HOME"):
		printerr("disposable QA only");quit(2);return
	var before:=_save_hash()
	if change_scene_to_file("res://scenes/tire_bowling.tscn")!=OK:quit(2);return
	await scene_changed
	for i in 12:await process_frame
	var nav:Variant=root.get_node_or_null("ModeNavigation")
	check(is_instance_valid(nav),"existing mode navigation ready")
	if not is_instance_valid(nav):_finish(before,{});return
	press(KEY_F8)
	for i in 12:await process_frame
	var hub:Variant=nav.hub
	check(hub.visible and hub.cards.size()==12,"original twelve destinations remain")
	var card:=hub.find_child("SligoNativeReview",true,false) as Control
	if not IrishSligoNativeGrid.requested():
		check(not is_instance_valid(card),"ordinary and explicit negative omit native review card")
		press(KEY_ESCAPE)
		for i in 4:await process_frame
		check(not paused and current_scene.scene_file_path=="res://scenes/tire_bowling.tscn","ordinary navigation unchanged")
		_finish(before,{});return
	check(is_instance_valid(card),"explicit native review card exists")
	if not is_instance_valid(card):_finish(before,{});return
	# Existing mode navigation opens on hero. The appended optional card is
	# the previous focus item before existing Return via two Shift-Tabs.
	press(KEY_TAB,true);await process_frame
	press(KEY_TAB,true);await process_frame
	check(root.gui_get_focus_owner()==card,"actual keyboard route focuses native review card")
	if root.gui_get_focus_owner()!=card:_finish(before,{});return
	press(KEY_ENTER)
	for i in 1800:
		await process_frame
		if current_scene is IrishSligoNativeFree and current_scene.state in ["READY","FAULT"]:break
	var scene:=current_scene as IrishSligoNativeFree
	check(is_instance_valid(scene) and scene.state=="READY","actual Hub navigation loads measured READY scene")
	if scene==null or scene.state!="READY":
		_finish(before,{"state":scene.state if scene!=null else "missing","fault":scene.reason if scene!=null else ""});return
	check(scene.career.read_only and scene.career.exploring() and scene.selector.item_count==15,"actual recordless all 15 real tire catalog options")
	check(scene.ground_art.atlas_sha==IrishSligoNativeGrid.CLASS_SHA and scene.ground_art.atlas.get_width()==2241 and scene.ground_art.atlas.get_height()==4641,"actual exact full source categorical atlas")
	check(scene.spec.id=="child_bike" and scene.tire.mass==float(scene.spec.mass) and scene.tire.freeze and scene.tire.global_position.y>209.63,"actual original stock tire finite mass and measured seated READY")
	check(click(scene.power_slider,.95),"genuine pointer on actual launch power")
	await process_frame
	check(scene.speed>10.0 and scene.speed<=CareerLaunchProfile.speed_range(scene.spec).y,"actual control sets legal launch bracket")
	check(click(scene.start_button),"genuine pointer on actual Launch")
	for i in 1200:
		await physics_frame
		if not is_instance_valid(scene.tire) or scene.state!="RUNNING":break
		if i%30==0:
			rows.append({"tick":scene.solver_ticks,"position":LabTrace.vec(scene.tire.global_position),"velocity":LabTrace.vec(scene.tire.linear_velocity),"angular":LabTrace.vec(scene.tire.angular_velocity),"contacts":scene.tire.get_contact_count(),"class":scene.grid.class_at(scene.tire.global_position.x,scene.tire.global_position.z),"time_scale":Engine.time_scale,"view":scene.mode})
		if i==120:press(KEY_C)
	check(scene.launch_count==1 and not scene.launch_witness.is_empty() and scene.launch_witness.recordless,"one actual player-commanded launch")
	check(scene.contacts_seen>10 and scene.path_m>5.0 and scene.peak_speed>2.0,"actual real rolling and solver terrain support")
	check(rows.size()>5 and rows.all(func(r):return r.time_scale==1.0),"actual observed one-x solver motion, no global clock changes")
	check(scene.mode==1,"actual manual C switches from Skate to Formation")
	var receipt:Dictionary={"actual_launch":scene.launch_witness,"actual_path_m":scene.path_m,"actual_peak_speed":scene.peak_speed,"actual_contacts_seen":scene.contacts_seen,"actual_solver_ticks":scene.solver_ticks,"state":scene.state,"stream":scene.stream.receipt(),"material_sha":scene.ground_art.atlas_sha}
	press(KEY_F8)
	for i in 12:await process_frame
	check(nav.hub.visible and paused,"actual Main Menu accessible during measured run")
	_finish(before,receipt)
func _finish(before:String,receipt:Dictionary)->void:
	check(_save_hash()==before,"actual career save remains exactly unchanged")
	var file:=FileAccess.open("user://sligo-native-free-witness.json",FileAccess.WRITE)
	if file==null:quit(2);return
	file.store_string(JSON.stringify({"checks":checks,"failures":failures,"receipt":receipt,"actual_rows":rows,"native_raster_qualified":false,"natural_terminal_qualified":false}))
	file.close();print("SLIGO_NATIVE_FREE_RESULT ",checks-failures,"/",checks)
	quit(0 if failures==0 else 1)
