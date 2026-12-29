extends SceneTree
## Ordinary public Free Exploration -> actual Dolomite radial source.
## No save writes/entitlements, scene metadata, forced stage, body or score.
const KEY:=&"career_launch_instrument"
var checks:=0
var bad:=0
var expected:=false
var proof:Dictionary={}
var samples:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func check(v:bool,label:String)->void:
	checks+=1;bad+=int(not v);print("PASS " if v else "FAIL ",label)
func frames(n:=5)->void:
	for i in n:await process_frame
func fits(c:Control)->bool:
	return is_instance_valid(c) and c.is_visible_in_tree() and root.get_visible_rect().grow(1.).encloses(c.get_global_rect())
func click_at(point:Vector2)->void:
	var m:=InputEventMouseMotion.new();m.position=point;m.global_position=point;root.push_input(m,true);await process_frame
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new();e.position=point;e.global_position=point;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=pressed
		root.push_input(e,true);await process_frame
func click(c:Control)->void:await click_at(c.get_global_rect().get_center())
func wheel_at(c:Control)->void:
	var p:=c.get_global_rect().get_center()
	var e:=InputEventMouseButton.new();e.position=p;e.global_position=p;e.button_index=MOUSE_BUTTON_WHEEL_DOWN;e.pressed=true
	root.push_input(e,true);await frames(5)
func key(code:int)->void:
	for pressed in [true,false]:
		var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=pressed;root.push_input(e,true);await process_frame
func v3(v:Vector3)->Array:return [v.x,v.y,v.z]
func save_hash()->String:return FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
func snapshot(g:Node3D)->Dictionary:
	var t:RigidBody3D=g.tire
	return {"tick":g.tick,"time":g.time,"state":g.state,"shot":g.shots,"run":g.run_id,"position":v3(t.global_position),"basis":[v3(t.global_basis.x),v3(t.global_basis.y),v3(t.global_basis.z)],"velocity":v3(t.linear_velocity),"spin":v3(t.angular_velocity),"score":g.stage_score,"hits":g.career_hits.hits.size(),"path":g.total_path}
func finish()->void:
	print("EXPLORATION RADIAL INSTRUMENT ACTUAL ",JSON.stringify({"expected":expected,"proof":proof,"samples":samples,"checks":checks,"failures":bad,"native_raster_proven":false}))
	quit(int(bad>0))
func ready(g:Node3D,shots:int,run:int)->bool:
	return g.state=="READY" and g.shots==shots and g.run_id==run and g.tire.freeze and not g.dragging
func aim_at(control:Control,bearing:float)->Vector2:
	var r:=control.get_global_rect()
	var radius:=minf(r.size.x,r.size.y)*.33
	var a:=deg_to_rad(bearing)
	return r.get_center()+Vector2(sin(a),-cos(a))*radius
func angle_matches(g:Node3D,bearing:float)->bool:
	var want:=deg_to_rad(bearing-90.)
	return absf(wrapf(float(g.aim_slider.value)-bearing,-180.,180.))<=.11 and absf(wrapf(float(g.aim)-want,-PI,PI))<.003 and absf(wrapf(float(g.tire.rotation.y)+want,-PI,PI))<.003
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if "--execute-exploration-radial-instrument-qa" not in args:quit(2);return
	expected="--exploration-radial-instrument-expect=on" in args
	check(WorldPreviewProfile.active() and "--capture-mode" not in args,"actual ordinary world profile, no capture override")
	check(ExperimentalFeatures.runtime_requested(KEY)==expected,"actual startup request")
	var initial_save:=save_hash()
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_size=Vector2i(1280,720);root.size=Vector2i(1280,720)
	await frames(9)
	if change_scene_to_file("res://scenes/tire_lab.tscn")!=OK:quit(3);return
	await scene_changed;await frames(8)
	var nav:=root.get_node("ModeNavigation")
	check(fits(nav.main_menu_button),"actual public Main Menu visible")
	await click(nav.main_menu_button)
	check(nav.hub.visible and paused,"actual pointer opens public Hub")
	var card:Control=nav.hub.cards[11]
	for i in 12:
		if fits(card) and nav.hub.scroll.get_global_rect().has_point(card.get_global_rect().get_center()):break
		await wheel_at(nav.hub.scroll)
	check(fits(card) and nav.hub.scroll.get_global_rect().has_point(card.get_global_rect().get_center()),"actual visible Free Exploration card")
	if bad>0:finish();return
	await click(card)
	var game:Node3D=null
	for i in 2400:
		await process_frame
		if is_instance_valid(current_scene) and current_scene.scene_file_path=="res://scenes/descent_explore.tscn" and is_instance_valid(current_scene.exploration_panel) and current_scene.exploration_panel.visible:
			game=current_scene;break
	if game==null:check(false,"actual public Free Exploration Atlas opened");finish();return
	var panel:FreeExplorePanel=game.exploration_panel
	check(game.exploration_mode and game.career.exploring() and game.career.read_only and not game.career.progress.developer_sandbox and not game.career.progress.clean_stars.has(1) and not game.career.progress.clean_stars.has(2) and not game.career.progress.clean_stars.has(3),"ordinary existing recordless profile; no manufactured progression")
	check(fits(panel.stage_picker.open_button),"actual Atlas stage chooser visible")
	if bad>0:finish();return
	await click(panel.stage_picker.open_button);await frames()
	check(is_instance_valid(panel.choice_overlay) and panel.choice_rows.size()==6,"actual public Atlas all six mountain choices")
	if bad>0:finish();return
	var choice:Control=panel.choice_rows[2]
	for i in 10:
		if fits(choice) and panel.choice_scroll.get_global_rect().has_point(choice.get_global_rect().get_center()):break
		await wheel_at(panel.choice_scroll)
	check(fits(choice) and panel.choice_scroll.get_global_rect().has_point(choice.get_global_rect().get_center()),"actual visible Dolomite choice")
	if bad>0:finish();return
	await click(choice);await frames()
	check(panel.stage_picker.selected==2 and fits(panel.stage_button) and not panel.stage_button.disabled,"actual Dolomite selected via visible list, LOAD accessible")
	if bad>0:finish();return
	await click(panel.stage_button)
	for i in 2400:
		await process_frame
		if game.biome==2 and game.state=="READY" and is_instance_valid(game.world.regional_profile) and panel.visible:break
	await frames(8)
	check(game.biome==2 and game.world.regional_profile is DolomiteStrataTerrain and game._radial_launch() and game.aim_slider.min_value==0. and game.aim_slider.max_value==360.,"actual default published Dolomite source, 360° radial authoritative Range")
	check(panel.visible and panel.stage_picker.selected==2 and fits(panel.confirm_button),"actual Atlas reopened on real radial mountain")
	check(game.career_launch_review_active()==expected,"actual optional instrument scope in ordinary Explore")
	if expected:
		check(not game.career_launch_instrument.angle.enabled and not game.career_launch_instrument.power.enabled,"actual Atlas modal blocks instrument input")
	if bad>0:finish();return
	var before_place:Dictionary=snapshot(game)
	var map_point:Vector2=panel.map.selected
	proof["atlas_point"]=[map_point.x,map_point.y]
	proof["actual_source"]=game.world.regional_profile.get_script().resource_path
	proof["before_placement"]=before_place
	check(not panel.confirm_button.disabled,"actual selected radial summit permits public physical ground validation")
	if bad>0:finish();return
	await click(panel.confirm_button)
	for i in 240:
		await process_frame
		if not panel.visible and game.exploration_origin.is_finite():break
	await frames(8)
	check(not panel.visible and game.exploration_origin.is_finite() and game.state=="READY" and game.tire.freeze,"actual public ground placement confirmed by original collision validation")
	if bad>0:finish();return
	var initial_aim:float=game.aim_slider.value
	var initial_power:float=game.power_slider.value
	var initial_shots:int=game.shots
	var initial_run:int=game.run_id
	proof["after_placement"]=snapshot(game)
	# F7 opens the same actual Atlas again and does not change the tire.
	await key(KEY_F7);await frames()
	check(panel.visible and fits(panel.cancel_button) and ready(game,initial_shots,initial_run),"actual F7 existing map/modal, no auto launch")
	if expected:check(not game.career_launch_instrument.angle.enabled,"actual F7 modal disables the real instrument")
	await click(panel.cancel_button);await frames()
	check(not panel.visible and snapshot(game)==proof.after_placement,"actual RETURN without moving preserves true body and run")
	if expected:
		var inst:CareerLaunchInstrument=game.career_launch_instrument
		var dial:Control=inst.angle
		var meter:Control=inst.power
		check(inst.angle.source==game.aim_slider and inst.power.source==game.power_slider and inst.angle.radial and fits(dial) and fits(meter) and fits(game.launch_button) and inst.angle.enabled and inst.power.enabled,"actual accessible compass/meter and original authoritative sources")
		if bad>0:finish();return
		for bearing in [0.,90.,180.,270.,359.9,.1,initial_aim]:
			await click_at(aim_at(dial,float(bearing)))
			check(angle_matches(game,float(bearing)) and ready(game,initial_shots,initial_run),"actual radial north/east/south/west/seam/restored pointer degree "+str(bearing))
		var slider:HSlider=game.power_slider
		var r:=meter.get_global_rect()
		for value in [slider.min_value,slider.max_value,initial_power]:
			await click_at(r.position+Vector2(7.+(float(value)-slider.min_value)/(slider.max_value-slider.min_value)*(r.size.x-14.),r.size.y*.5))
			check(absf(slider.value-float(value))<.011 and absf(float(game.speed)-float(value))<.011 and ready(game,initial_shots,initial_run),"actual original tire power pointer value "+str(value))
	else:
		check(not is_instance_valid(game.career_launch_instrument) and game.aim_slider.is_visible_in_tree() and game.power_slider.is_visible_in_tree() and fits(game.launch_button),"actual stock/negative original controls visible, no new instrument")
		await frames(30)
	check(absf(wrapf(float(game.aim_slider.value)-initial_aim,-180.,180.))<.011 and absf(float(game.power_slider.value)-initial_power)<.011 and ready(game,initial_shots,initial_run),"actual exact original legal launch selection restored; no auto launch")
	proof["prelaunch"]=snapshot(game)
	check(save_hash()==initial_save,"actual ordinary Career save unchanged before launch")
	if bad>0:finish();return
	await click(game.launch_button)
	check(game.state=="RUNNING" and game.shots==initial_shots-1 and game.run_id==initial_run+1 and not game.tire.freeze,"one actual legal Free Exploration launch via original button")
	if expected:check(not game.career_launch_review_active() and game.launch_button.get_parent()==game.career_launch_original_line,"actual non-ready original nodes restored")
	for i in 240:
		await physics_frame
		if game.state!="RUNNING":break
		if int(game.tick)%6==0:samples.append(snapshot(game))
	check(samples.size()>=20 and game.career.exploring() and game.career.read_only and save_hash()==initial_save,"actual natural radial trajectory, no ordinary progression writes")
	finish()
