extends SceneTree
## Actual game scene launch: all terrain, Jolt bodies and existing scoring.
## A command-line stage selection is a test setup ONLY; ordinary users choose
## the mode/stage through the same actual map panel. No injected velocity/hit.
var checks:=0
var fails:=0
var stage_index:=0
var capture_dir:=""
var via_stage_picker:=false
var seed_save:=false
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label);if not ok:fails+=1
func frames(n:int=3)->void:
	for i in n:await physics_frame
func wait_stage(target:int)->Node3D:
	for i in 500:
		await process_frame
		var g:=current_scene
		if is_instance_valid(g) and g.has_method("explore_stage_index") and int(g.call("explore_stage_index"))==target and is_instance_valid(g.get("world")) and g.get("state")=="READY" and is_instance_valid(g.get("exploration_panel")):return g
	return null
func save_frame(name:String)->void:
	if capture_dir.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw;await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image();print("ACTUAL EXPLORE FRAME ",name," ",image.save_png(capture_dir.path_join(name+".png")))
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg=="--explore-stage-picker":via_stage_picker=true
		if arg=="--explore-seeded-save":seed_save=true
		if arg.begins_with("--explore-stage="):stage_index=clampi(arg.trim_prefix("--explore-stage=").to_int(),0,5)
		if arg.begins_with("--capture-dir="):capture_dir=arg.trim_prefix("--capture-dir=")
	if not capture_dir.is_empty():DirAccess.make_dir_recursive_absolute(capture_dir)
	if seed_save and not FileAccess.file_exists(CareerProgress.SAVE_PATH):
		var sample:=CareerProgress.new();check(sample.save_profile()==OK,"isolated QA profile seeded for byte-for-byte preservation")
	var before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	# For initial Irish entry use genuine universal hub card from a small mode.
	change_scene_to_file("res://scenes/tire_lab.tscn");await scene_changed;await frames(2)
	var nav:=root.get_node("ModeNavigation");nav.open_modes();await process_frame
	check(nav.hub.cards.size()==12 and nav.hub.cards[11].visible,"free exploration actual mode card")
	await save_frame("exploration-mode-hub")
	# Start the requested stage from the real mode card via the normal
	# scene metadata route, then verify the stage chooser itself separately.
	set_meta(FreeExplorePlacement.STAGE_META,0 if via_stage_picker else stage_index)
	nav.hub.cards[11].pressed.emit()
	var g:=await wait_stage(0 if via_stage_picker else stage_index)
	if via_stage_picker and stage_index!=0 and g!=null:
		var first:FreeExplorePanel=g.exploration_panel;first.stage_picker.select(stage_index);first.stage_picker.item_selected.emit(stage_index);first.stage_button.pressed.emit()
		g=await wait_stage(stage_index)
		check(g!=null,"actual stage chooser action loads requested exploration mountain")
	if g==null:check(false,"requested actual stage reached READY");quit(2);return
	await frames(3)
	var world:Node3D=g.world;var panel:FreeExplorePanel=g.exploration_panel
	check(g.career.exploring() and g.career.read_only and g.state=="READY","actual requested stage read-only, ready")
	check(panel.visible and panel.map.map_texture!=null and panel.tire_picker.item_count==15 and panel.stage_picker.item_count==6,"map panel open with all actual stage/tire choices")
	var original:Vector3=g.tire.position;var b:=FreeExplorePlacement.bounds(world)
	var spec:Dictionary=CareerTireArt.lookup("mini_car")
	var blocked:Dictionary=await g.call("explore_place",b.end+Vector2(100,100),"mini_car")
	check(not blocked.get("ok",true) and g.tire.position==original,"out of bounds cannot reposition real tire")
	var candidates:Array[Vector2]=[]
	# Predetermined grid over all map directions; choose actual sufficiently
	# gentle points well away from default launch. Do not edit terrain.
	for yf:float in [.72,.24,.52,.86,.37,.14,.67]:
		for xf:float in [.64,.32,.82,.16,.51,.73]:
			var q:=b.position+b.size*Vector2(xf,yf)
			if q.distance_to(Vector2(original.x,original.z))>minf(150.,b.size.length()*.18) and FreeExplorePlacement.unsafe(world,q,spec).is_empty():candidates.append(q)
	var placed:=false;var requested:=Vector2.ZERO
	for q in candidates:
		if not panel.visible:panel.open()
		panel.tire_picker.select(CareerProgress.TIRE_IDS.find("mini_car"))
		panel.map.selected=q;panel._picked(q)
		if panel.confirm_button.disabled:continue
		panel.confirm_button.pressed.emit()
		for _i in 60:
			await physics_frame
			if not panel.busy:break
		if not panel.visible and g.career.selected_id=="mini_car":placed=true;requested=q;break
		print("EXPLORE REJECT ",q," ",panel.status.text)
	if not placed:check(false,"actual clear distant placement");quit(3);return
	var at:Vector3=g.tire.position
	check(Vector2(at.x,at.z).distance_to(requested)<.05 and at.distance_to(original)>minf(100.,b.size.length()*.1),"real tire relocated only after ground confirmation")
	check(g.tire.freeze and g.tire.linear_velocity.length()<.001,"seated tire remains frozen before release")
	check(not world.outside_map(at),"confirmed position inside actual world")
	print("EXPLORE PLACEMENT stage=",stage_index," original=",original," chosen=",at," distance_m=",at.distance_to(original)," bounds=",b)
	await save_frame("exploration-ready-%d"%stage_index)
	# Show actual map marker and confirm/cancel; cancel does not move tire.
	panel.open();await process_frame;await save_frame("exploration-map-%d"%stage_index);panel.close()
	check(g.tire.position.distance_to(at)<.1,"opening then cancel preserves confirmed release")
	var normal:Vector3=world.normal_at(at.x,at.z);var toward:=Vector2(normal.x,normal.z).normalized()
	if toward.length_squared()<.2:toward=Vector2.RIGHT
	var yaw:=atan2(toward.y,toward.x)
	var heading:=fposmod(rad_to_deg(yaw)+90.,360.)
	if stage_index<4:
		g.aim=yaw;g.speed=3.;g.launch()
	else:g.launch(3.,heading)
	check(g.state=="RUNNING" and not g.tire.freeze,"real release starts physical simulation from chosen spot")
	var old_tile:Vector3=g.tire.position
	var denied:Dictionary=await g.call("explore_place",requested+Vector2(20,0),"child_bike")
	check(not denied.get("ok",true) and g.career.selected_id=="mini_car","midrun relocate and tire change denied")
	await frames(150)
	check(g.tire.position.distance_to(old_tile)>.15,"actual solver trajectory moves from chosen release")
	await save_frame("exploration-rolling-%d"%stage_index)
	print("EXPLORE ROLL stage=",stage_index," pos=",g.tire.position," actual_velocity=",g.tire.linear_velocity," state=",g.state)
	# User-authorized departure from a running exploration is an abandonment,
	# not a synthetic completion or a way to transfer the unrestricted profile.
	nav.open_modes();await process_frame;nav.hub.cards[0].pressed.emit();await scene_changed;await frames(2)
	var ordinary:=current_scene
	check(ordinary.scene_file_path in ["res://scenes/descent.tscn","res://scenes/descent_next_gen.tscn"] and not bool(ordinary.get("exploration_mode")),"return to ordinary career/navigation is isolated")
	if ordinary.get("career")!=null:check(not ordinary.career.exploring(),"no free profile leaked into normal career")
	var after:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	check(before==after,"ordinary career save bytes unchanged")
	print("FREE EXPLORATION ACTUAL STAGE QA ",stage_index," / ",checks," checks, ",fails," failures")
	quit(1 if fails else 0)
