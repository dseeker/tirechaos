extends SceneTree
## Actual game entry, input dispatch, persistent file, and real optional
## backend objects. Test profiles are isolated by XDG_DATA_HOME in CI.
var tests:=0
var failed:=0
var phase:="configure"
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	tests+=1;failed+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func frames(n:=3)->void:
	for i in n:await process_frame
func key(code:Key)->void:
	var e:=InputEventKey.new();e.keycode=code;e.pressed=true;root.push_input(e,true)
	await frames(2);e=InputEventKey.new();e.keycode=code;e.pressed=false;root.push_input(e,true);await frames(2)
func click(c:Control)->void:
	check(is_instance_valid(c) and c.is_visible_in_tree() and c.get_global_rect().size.x>0.,"actual visible input control "+str(c.name))
	var p:=c.get_global_rect().get_center()
	var m:=InputEventMouseMotion.new();m.position=p;m.global_position=p;root.push_input(m,true)
	var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=p;e.global_position=p;e.pressed=true;root.push_input(e,true)
	await frames(2);e=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=p;e.global_position=p;e.pressed=false;root.push_input(e,true);await frames(3)
func snap(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw
	var out:=OS.get_environment("EXPERIMENTAL_OUTPUT")
	if not out.is_empty():check(root.get_texture().get_image().save_png(out+"/"+name+".png")==OK,"actual native framebuffer "+name)
func scene(path:String)->Node:
	var err:=change_scene_to_file(path)
	if err!=OK:check(false,"actual public scene loads: "+path);quit(2);return null
	await scene_changed;await frames(5);return current_scene
func career_hash()->String:
	return FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "absent"
func open_experiments(p:Node)->void:
	await key(KEY_F12)
	check(p.panel.visible and paused,"actual F12 opens settings and pauses game")
	await click(p.experimental_button)
	check(p.experimental_visible and p.experimental_column.visible and not p.settings_column.visible,"actual button opens separate Experimental Features page")
func finish()->void:
	print("EXPERIMENTAL NATIVE QA ",phase," ",tests," checks, ",failed," failures")
	quit(failed)
func actual_caldera(expected_clip:bool,expected_voxel:String)->void:
	var mount:=Node3D.new();root.add_child(mount)
	var camera:=Camera3D.new();mount.add_child(camera);camera.make_current()
	var w:=MountainWorld.new();w.enable_regional_caldera=true;mount.add_child(w);w.build(3,false);await frames(5)
	check(w.regional_profile is CalderaErodedRegion,"actual existing default authored eroded Caldera profile")
	var clip_active:=is_instance_valid(w.caldera_clipmap) and w.caldera_clipmap.enabled
	check(clip_active==expected_clip,"actual Caldera Terrain3D clipmap request changes native backend")
	if clip_active:
		w.caldera_clipmap.set_camera(camera)
		check(w.caldera_clipmap.terrain.collision.mode==0 and w.caldera_clipmap.terrain.data.get_regions_active().size()==64,"actual 64 native Terrain3D visual regions, original collision authority")
	var count:=0
	for body in w.voxel_outcrops:
		if is_instance_valid(body) and body.backend==expected_voxel:count+=1
	check(count>0 and count==w.voxel_outcrops.size(),"actual voxel obstacle mesher backend "+expected_voxel)
	print("EXPERIMENTAL ACTUAL CALDERA ",JSON.stringify({"clip":clip_active,"voxel_backend":expected_voxel,"actual_voxel_sites":count,"actual_snapshot":w.caldera_clipmap.snapshot() if clip_active else {}}))
	if DisplayServer.get_name()!="headless":
		var q:=Vector2(-12.,0.)
		camera.global_position=Vector3(q.x-30.,w.height(q.x,q.y)+14.,q.y-20.)
		camera.look_at(Vector3(q.x,w.height(q.x,q.y),q.y))
		await snap("native-caldera-safe-original-mesh")
	mount.queue_free();await frames(3)
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--experimental-test-phase="):phase=arg.trim_prefix("--experimental-test-phase=")
	var p:=root.get_node("PlayerSettings")
	check(p.experimental_values.size()==137 and p.values.master==.65,"existing settings format migrates all 137 real features without changing audio preference")
	var dingle_fixed_args:=PackedStringArray(["--irish-actual-dingle-c-review","--impact-fixed-space-gate-review","--irish-fixed-camera-presentation-review","--irish-dingle-c-fixed-camera-review"])
	check(ExperimentalFeatures.effective_requested(&"irish_dingle_c_fixed_camera_review",dingle_fixed_args,false),"actual C fixed camera requires source, clock and rig")
	for blocked in ["--no-irish-actual-dingle-c-review","--no-impact-fixed-space-gate-review","--no-irish-fixed-camera-presentation-review","--no-irish-dingle-c-fixed-camera-review"]:check(not ExperimentalFeatures.effective_requested(&"irish_dingle_c_fixed_camera_review",dingle_fixed_args+PackedStringArray([blocked]),false),"explicit OFF blocks C fixed camera "+blocked)
	var dingle_gust_args:=PackedStringArray(["--irish-actual-dingle-c-review","--irish-dingle-c-impact-dust-gust-review"])
	check(not ExperimentalFeatures.requested(&"irish_dingle_c_impact_dust_gust_review",PackedStringArray([]),false) and ExperimentalFeatures.effective_requested(&"irish_dingle_c_impact_dust_gust_review",dingle_gust_args,false),"actual C impact gust default OFF and exact source dependency")
	for blocked in ["--no-irish-actual-dingle-c-review","--no-irish-dingle-c-impact-dust-gust-review"]:check(not ExperimentalFeatures.effective_requested(&"irish_dingle_c_impact_dust_gust_review",dingle_gust_args+PackedStringArray([blocked]),false),"explicit OFF blocks C dust gust "+blocked)
	check(not ExperimentalFeatures.effective_requested(&"irish_dingle_c_impact_dust_gust_review",PackedStringArray(["--no-irish-dingle-c-impact-dust-gust-review","--irish-dingle-c-impact-dust-gust-review","--irish-actual-dingle-c-review"]),false),"explicit negative wins reverse order")
	check(ImpactSpectacle.ring_legacy_policy(false,false,false) and not ImpactSpectacle.ring_legacy_policy(false,true,false) and not ImpactSpectacle.ring_legacy_policy(true,false,false),"actual ring presentation defaults, C-only vs existing independent atlas")
	for atlas:bool in [false,true]:
		for c_gust:bool in [false,true]:check(ImpactSpectacle.ring_legacy_policy(atlas,c_gust,true),"explicit legacy ring diagnostic wins both rendering options")
	var dingle_target_args:=PackedStringArray(["--irish-actual-dingle-c-review","--irish-actual-dingle-targets-review","--irish-yielding-props-review","--irish-starter-source-props","--irish-starter-flat-cartons","--irish-starter-playfield"])
	check(ExperimentalFeatures.effective_requested(&"irish_actual_dingle_targets_review",dingle_target_args,false),"actual C gameplay requires verified terrain and existing genuine recipe flags")
	for blocked in ["--no-irish-actual-dingle-c-review","--no-irish-actual-dingle-targets-review","--no-irish-yielding-props-review","--no-irish-starter-source-props","--no-irish-starter-flat-cartons","--no-irish-starter-playfield"]:check(not ExperimentalFeatures.effective_requested(&"irish_actual_dingle_targets_review",dingle_target_args+PackedStringArray([blocked]),false),"actual C target explicit OFF dependency "+blocked)
	var c_material_args:=PackedStringArray(["--irish-actual-dingle-c-review","--irish-actual-dingle-c-habitat-review","--irish-actual-dingle-c-material-review"])
	check(ExperimentalFeatures.effective_requested(&"irish_actual_dingle_c_material_review",c_material_args,false),"actual C surface requires actual geographic source")
	check(ExperimentalFeatures.find(&"irish_actual_dingle_c_material_review").support==ExperimentalFeatures.Support.FORWARD_PLUS,"actual C surface native Forward+")
	check(not bool(ExperimentalFeatures.validate({"irish_actual_dingle_c_material_review":false})["irish_actual_dingle_c_material_review"]),"actual C surface saved OFF retained")
	for blocked in ["--no-irish-actual-dingle-c-review","--no-irish-actual-dingle-c-habitat-review","--no-irish-actual-dingle-c-material-review"]:check(not ExperimentalFeatures.effective_requested(&"irish_actual_dingle_c_material_review",c_material_args+PackedStringArray([blocked]),false),"actual C surface explicit OFF "+blocked)
	var c_dirt_args:=c_material_args+PackedStringArray(["--irish-actual-dingle-c-dirt-pbr-review"])
	check(ExperimentalFeatures.effective_requested(&"irish_actual_dingle_c_dirt_pbr_review",c_dirt_args,false),"actual C dirt metric positive")
	check(ExperimentalFeatures.find(&"irish_actual_dingle_c_dirt_pbr_review").support==ExperimentalFeatures.Support.FORWARD_PLUS,"actual C dirt Forward+ only")
	check(not ExperimentalFeatures.requested(&"irish_actual_dingle_c_dirt_pbr_review",PackedStringArray(),false) and not bool(ExperimentalFeatures.validate({"irish_actual_dingle_c_dirt_pbr_review":false})["irish_actual_dingle_c_dirt_pbr_review"]),"actual C dirt independent default OFF saved OFF")
	check(not ExperimentalFeatures.effective_requested(&"irish_actual_dingle_c_dirt_pbr_review",PackedStringArray(["--irish-actual-dingle-c-review","--irish-actual-dingle-c-dirt-pbr-review"]),false),"actual C dirt requires actual habitat and source material")
	check(not ExperimentalFeatures.effective_requested(&"irish_actual_dingle_c_dirt_pbr_review",PackedStringArray(["--irish-actual-dingle-c-review","--irish-actual-dingle-c-habitat-review","--irish-actual-dingle-c-dirt-pbr-review"]),false),"actual C dirt requires actual source material")
	check(not ExperimentalFeatures.effective_requested(&"irish_actual_dingle_c_dirt_pbr_review",PackedStringArray(["--no-irish-actual-dingle-c-dirt-pbr-review"])+c_dirt_args,false),"actual C dirt explicit OFF wins reverse order")
	for blocked in ["--no-irish-actual-dingle-c-review","--no-irish-actual-dingle-c-habitat-review","--no-irish-actual-dingle-c-material-review","--no-irish-actual-dingle-c-dirt-pbr-review"]:check(not ExperimentalFeatures.effective_requested(&"irish_actual_dingle_c_dirt_pbr_review",c_dirt_args+PackedStringArray([blocked]),false),"actual C dirt ancestor explicit OFF "+blocked)
	var c_grass_relief_args:=c_material_args+PackedStringArray(["--irish-actual-dingle-c-grass-relief-review"])
	check(ExperimentalFeatures.effective_requested(&"irish_actual_dingle_c_grass_relief_review",c_grass_relief_args,false),"actual C dry grass relief positive independently")
	check(ExperimentalFeatures.find(&"irish_actual_dingle_c_grass_relief_review").support==ExperimentalFeatures.Support.FORWARD_PLUS,"actual C dry grass relief Forward+ only")
	check(not ExperimentalFeatures.requested(&"irish_actual_dingle_c_grass_relief_review",PackedStringArray(),false) and not bool(ExperimentalFeatures.validate({"irish_actual_dingle_c_grass_relief_review":false})["irish_actual_dingle_c_grass_relief_review"]),"actual C grass relief independent default and saved OFF")
	check(not ExperimentalFeatures.effective_requested(&"irish_actual_dingle_c_grass_relief_review",PackedStringArray(["--irish-actual-dingle-c-review","--irish-actual-dingle-c-habitat-review","--irish-actual-dingle-c-grass-relief-review"]),false),"actual C grass relief requires actual source material")
	check(not ExperimentalFeatures.effective_requested(&"irish_actual_dingle_c_grass_relief_review",PackedStringArray(["--no-irish-actual-dingle-c-grass-relief-review"])+c_grass_relief_args,false),"actual C grass relief explicit OFF wins reverse order")
	check(not ExperimentalFeatures.effective_requested(&"irish_actual_dingle_c_dirt_pbr_review",c_grass_relief_args,false),"actual C grass relief does not enable DIRT")
	check(ExperimentalFeatures.effective_requested(&"irish_actual_dingle_c_dirt_pbr_review",c_grass_relief_args+PackedStringArray(["--irish-actual-dingle-c-dirt-pbr-review"]),false),"actual C grass relief can compose independent DIRT")
	for blocked in ["--no-irish-actual-dingle-c-review","--no-irish-actual-dingle-c-habitat-review","--no-irish-actual-dingle-c-material-review","--no-irish-actual-dingle-c-grass-relief-review"]:check(not ExperimentalFeatures.effective_requested(&"irish_actual_dingle_c_grass_relief_review",c_grass_relief_args+PackedStringArray([blocked]),false),"actual C relief ancestor explicit OFF "+blocked)
	check(not ExperimentalFeatures.effective_requested(&"irish_actual_dingle_c_material_review",PackedStringArray(["--irish-actual-dingle-c-review","--irish-actual-dingle-c-material-review"]),false),"actual C surface without shared habitat OFF")
	var apron_args:=c_material_args+PackedStringArray(["--irish-actual-dingle-c-wide-vista","--irish-actual-dingle-c-apron-art-review"])
	check(ExperimentalFeatures.effective_requested(&"irish_actual_dingle_c_apron_art_review",apron_args,false),"actual C exterior requires source material and real wide vista")
	check(ExperimentalFeatures.find(&"irish_actual_dingle_c_apron_art_review").support==ExperimentalFeatures.Support.FORWARD_PLUS,"actual C exterior native Forward+ only")
	check(not ExperimentalFeatures.requested(&"irish_actual_dingle_c_apron_art_review",PackedStringArray(),false) and not bool(ExperimentalFeatures.validate({"irish_actual_dingle_c_apron_art_review":false})["irish_actual_dingle_c_apron_art_review"]),"actual C exterior independent default OFF saved OFF")
	for blocked in ["--no-irish-actual-dingle-c-review","--no-irish-actual-dingle-c-habitat-review","--no-irish-actual-dingle-c-material-review","--no-irish-actual-dingle-c-wide-vista","--no-irish-actual-dingle-c-apron-art-review"]:check(not ExperimentalFeatures.effective_requested(&"irish_actual_dingle_c_apron_art_review",apron_args+PackedStringArray([blocked]),false),"actual C geographic exterior explicit OFF "+blocked)
	check(not ExperimentalFeatures.effective_requested(&"irish_actual_dingle_c_apron_art_review",c_material_args+PackedStringArray(["--irish-actual-dingle-c-apron-art-review"]),false),"actual C exterior without actual wide vista stays OFF")
	var c_day_args:=PackedStringArray(["--irish-actual-dingle-c-review","--irish-actual-dingle-c-daylight-review"])
	check(ExperimentalFeatures.effective_requested(&"irish_actual_dingle_c_daylight_review",c_day_args,false),"actual C clear daylight source chain positive")
	check(ExperimentalFeatures.find(&"irish_actual_dingle_c_daylight_review").support==ExperimentalFeatures.Support.FORWARD_PLUS,"actual C clear daylight Forward+ only")
	check(not bool(ExperimentalFeatures.validate({"irish_actual_dingle_c_daylight_review":false})["irish_actual_dingle_c_daylight_review"]),"actual C clear daylight saved OFF retained")
	for blocked in ["--no-irish-actual-dingle-c-review","--no-irish-actual-dingle-c-daylight-review"]:check(not ExperimentalFeatures.effective_requested(&"irish_actual_dingle_c_daylight_review",c_day_args+PackedStringArray([blocked]),false),"actual C clear daylight ancestor explicit OFF "+blocked)
	check(not ExperimentalFeatures.effective_requested(&"irish_actual_dingle_c_daylight_review",PackedStringArray(["--irish-actual-dingle-c-daylight-review"]),false),"actual C clear daylight foreign source OFF")
	var c_habitat_args:=PackedStringArray(["--irish-actual-dingle-c-review","--irish-actual-dingle-c-habitat-review","--irish-actual-dingle-c-low-flora-review","--irish-actual-dingle-c-living-fauna-review"])
	for id:StringName in [&"irish_actual_dingle_c_habitat_review",&"irish_actual_dingle_c_low_flora_review",&"irish_actual_dingle_c_living_fauna_review"]:
		check(ExperimentalFeatures.effective_requested(id,c_habitat_args,false),"actual C source habitat chain positive "+str(id))
		check(ExperimentalFeatures.find(id).support==ExperimentalFeatures.Support.DESKTOP,"actual C habitat native-only "+str(id))
		check(not bool(ExperimentalFeatures.validate({str(id):false})[str(id)]),"actual C source habitat saved OFF retained "+str(id))
	for blocked in ["--no-irish-actual-dingle-c-review","--no-irish-actual-dingle-c-habitat-review","--no-irish-actual-dingle-c-low-flora-review","--no-irish-actual-dingle-c-living-fauna-review"]:check(not ExperimentalFeatures.effective_requested(&"irish_actual_dingle_c_living_fauna_review",c_habitat_args+PackedStringArray([blocked]),false),"actual C scenic ancestor explicit OFF "+blocked)
	check(not ExperimentalFeatures.effective_requested(&"irish_actual_dingle_c_low_flora_review",PackedStringArray(["--irish-actual-dingle-c-low-flora-review","--irish-actual-dingle-c-review"]),false),"actual C low flora without source stays OFF")
	var c_photo_args:=PackedStringArray(["--irish-actual-dingle-c-review","--irish-actual-dingle-c-habitat-review","--irish-actual-dingle-c-low-flora-review","--irish-actual-dingle-c-photo-sward-review"])
	check(ExperimentalFeatures.effective_requested(&"irish_actual_dingle_c_photo_sward_review",c_photo_args,false),"actual C photo source requires existing actual low flora")
	check(ExperimentalFeatures.find(&"irish_actual_dingle_c_photo_sward_review").support==ExperimentalFeatures.Support.DESKTOP,"actual C photo source native-only")
	check(not ExperimentalFeatures.requested(&"irish_actual_dingle_c_photo_sward_review",PackedStringArray(),false) and not bool(ExperimentalFeatures.validate({"irish_actual_dingle_c_photo_sward_review":false})["irish_actual_dingle_c_photo_sward_review"]),"actual photo source independent default OFF saved OFF")
	for blocked in ["--no-irish-actual-dingle-c-review","--no-irish-actual-dingle-c-habitat-review","--no-irish-actual-dingle-c-low-flora-review","--no-irish-actual-dingle-c-photo-sward-review"]:
		check(not ExperimentalFeatures.effective_requested(&"irish_actual_dingle_c_photo_sward_review",c_photo_args+PackedStringArray([blocked]),false),"actual C photo source explicit OFF "+blocked)
		check(not ExperimentalFeatures.effective_requested(&"irish_actual_dingle_c_photo_sward_review",PackedStringArray([blocked])+c_photo_args,false),"actual C photo source negative wins order "+blocked)
	check(not ExperimentalFeatures.effective_requested(&"irish_actual_dingle_c_photo_sward_review",PackedStringArray(["--irish-actual-dingle-c-review","--irish-actual-dingle-c-habitat-review","--irish-actual-dingle-c-photo-sward-review"]),false),"actual C photo source without existing low flora stays OFF")
	for pair:Array in [[&"irish_actual_dingle_c_visual_normals","--irish-actual-dingle-c-visual-normals","--no-irish-actual-dingle-c-visual-normals"],[&"irish_actual_dingle_c_wide_vista","--irish-actual-dingle-c-wide-vista","--no-irish-actual-dingle-c-wide-vista"]]:
		var visual_args:=PackedStringArray(["--irish-actual-dingle-c-review",pair[1]])
		check(ExperimentalFeatures.effective_requested(pair[0],visual_args,false),"actual C independent visual source chain "+str(pair[0]))
		check(not ExperimentalFeatures.effective_requested(pair[0],PackedStringArray([pair[1]]),false),"actual C visual source requires coherent terrain "+str(pair[0]))
		check(not ExperimentalFeatures.effective_requested(pair[0],visual_args+PackedStringArray([pair[2]]),false) and not ExperimentalFeatures.effective_requested(pair[0],visual_args+PackedStringArray(["--no-irish-actual-dingle-c-review"]),false),"actual C visual source negative wins "+str(pair[0]))
		check(ExperimentalFeatures.find(pair[0]).support==ExperimentalFeatures.Support.DESKTOP and not bool(ExperimentalFeatures.validate({str(pair[0]):false})[str(pair[0])]),"actual C visual source native-only and saved OFF "+str(pair[0]))
	for pair:Array in [[&"irish_actual_dingle_c_material_review","--irish-actual-dingle-c-material-review","--no-irish-actual-dingle-c-material-review"],[&"irish_actual_dingle_c_habitat_review","--irish-actual-dingle-c-habitat-review","--no-irish-actual-dingle-c-habitat-review"],[&"irish_actual_dingle_c_low_flora_review","--irish-actual-dingle-c-low-flora-review","--no-irish-actual-dingle-c-low-flora-review"],[&"irish_actual_dingle_c_photo_sward_review","--irish-actual-dingle-c-photo-sward-review","--no-irish-actual-dingle-c-photo-sward-review"],[&"irish_actual_dingle_c_living_fauna_review","--irish-actual-dingle-c-living-fauna-review","--no-irish-actual-dingle-c-living-fauna-review"],[&"irish_actual_dingle_tire_damping_review","--irish-actual-dingle-tire-damping-review","--no-irish-actual-dingle-tire-damping-review"],[&"irish_actual_dingle_c_launch_crest","--irish-actual-dingle-c-launch-crest","--no-irish-actual-dingle-c-launch-crest"],[&"irish_dingle_c_fixed_camera_review","--irish-dingle-c-fixed-camera-review","--no-irish-dingle-c-fixed-camera-review"],[&"irish_dingle_c_impact_dust_gust_review","--irish-dingle-c-impact-dust-gust-review","--no-irish-dingle-c-impact-dust-gust-review"],[&"irish_actual_dingle_c_review","--irish-actual-dingle-c-review","--no-irish-actual-dingle-c-review"],[&"irish_actual_dingle_c_authored_ponds","--irish-actual-dingle-c-authored-ponds","--no-irish-actual-dingle-c-authored-ponds"],[&"irish_actual_dingle_targets_review","--irish-actual-dingle-targets-review","--no-irish-actual-dingle-targets-review"],[&"career_desktop_compact_dock_review","--career-desktop-compact-dock-review","--no-career-desktop-compact-dock-review"],[&"skate_minimum_oversize_fit_review","--skate-minimum-oversize-fit-review","--no-skate-minimum-oversize-fit-review"],[&"skate_short_hero_return_review","--skate-short-hero-return-review","--no-skate-short-hero-return-review"],[&"career_mission_readout_review","--career-mission-readout-review","--no-career-mission-readout-review"],[&"irish_carton_solver_queue_review","--irish-carton-solver-queue-review","--no-irish-carton-solver-queue-review"],[&"irish_field_height_probe_cache_review","--irish-field-height-probe-cache-review","--no-irish-field-height-probe-cache-review"],[&"irish_starter_carton_art_review","--irish-starter-carton-art-review","--no-irish-starter-carton-art-review"],[&"irish_satellite_probe_cache_review","--irish-satellite-probe-cache-review","--no-irish-satellite-probe-cache-review"],[&"irish_ticknock_daylight_review","--irish-ticknock-daylight-review","--no-irish-ticknock-daylight-review"],[&"irish_early_meadow_energy_review","--irish-early-meadow-energy-review","--no-irish-early-meadow-energy-review"],[&"irish_neutral_film_lighting_review","--irish-neutral-film-lighting-review","--no-irish-neutral-film-lighting-review"],[&"irish_natural_turf_color_review","--irish-natural-turf-color-review","--no-irish-natural-turf-color-review"],[&"irish_turf_relief_review","--irish-turf-relief-review","--no-irish-turf-relief-review"],[&"irish_natural_leaf_color_review","--irish-natural-leaf-color-review","--no-irish-natural-leaf-color-review"],[&"skate_intimate_mount_review","--skate-intimate-mount-review","--no-skate-intimate-mount-review"],[&"irish_early_meadow_district","--irish-early-meadow-district","--no-irish-early-meadow-district"],[&"irish_broad_meadow_saddles","--irish-broad-meadow-saddles","--no-irish-broad-meadow-saddles"],[&"irish_opening_fauna_habitat_review","--irish-opening-fauna-habitat-review","--no-irish-opening-fauna-habitat-review"],[&"career_desktop_navigation_clarity_review","--career-desktop-navigation-clarity-review","--no-career-desktop-navigation-clarity-review"],[&"irish_deterministic_tire_deformation_review","--irish-deterministic-tire-deformation-review","--no-irish-deterministic-tire-deformation-review"],[&"irish_mapped_hedge_bridge_review","--irish-mapped-hedge-bridge-review","--no-irish-mapped-hedge-bridge-review"],[&"skate_all_impact_return_review","--skate-all-impact-return-review","--no-skate-all-impact-return-review"],[&"skate_airborne_frame_review","--skate-airborne-frame-review","--no-skate-airborne-frame-review"],[&"skate_reachable_return_review","--skate-reachable-return-review","--no-skate-reachable-return-review"],[&"irish_starter_playfield","--irish-starter-playfield","--no-irish-starter-playfield"],[&"irish_starter_terrain_review","--irish-starter-terrain-review","--no-irish-starter-terrain-review"],[&"irish_yielding_props_review","--irish-yielding-props-review","--no-irish-yielding-props-review"],[&"first_career_impact_feedback","--first-career-impact-feedback","--no-first-career-impact-feedback"],[&"irish_rolling_meadows","--irish-rolling-meadows","--no-irish-rolling-meadows"],[&"skate_handheld_review","--skate-handheld-review","--no-skate-handheld-review"],[&"irish_living_meadow","--irish-living-meadow","--no-irish-living-meadow"],[&"irish_opening_habitat_review","--irish-meadow-habitat-art","--no-irish-meadow-habitat-art"],[&"irish_meadow_daylight_review","--irish-meadow-daylight-review","--no-irish-meadow-daylight-review"],[&"irish_natural_film_lighting_review","--irish-natural-film-lighting-review","--no-irish-natural-film-lighting-review"],[&"irish_starter_hard_clearance","--irish-starter-hard-clearance","--no-irish-starter-hard-clearance"],[&"irish_meadow_water_art","--irish-meadow-water-art","--no-irish-meadow-water-art"],[&"irish_meadow_render_lod_review","--irish-meadow-render-lod-review","--no-irish-meadow-render-lod-review"],[&"irish_lush_pasture","--irish-lush-pasture","--no-irish-lush-pasture"],[&"irish_habitat_mosaic","--irish-habitat-mosaic","--no-irish-habitat-mosaic"],[&"irish_meadow_distance_habitat_review","--irish-meadow-distance-habitat-review","--no-irish-meadow-distance-habitat-review"],[&"irish_starter_source_props","--irish-starter-source-props","--no-irish-starter-source-props"],[&"irish_authentic_farm_props_art_review","--irish-authentic-farm-props-art-review","--no-irish-authentic-farm-props-art-review"],[&"irish_galvanized_bucket_review","--irish-galvanized-bucket-review","--no-irish-galvanized-bucket-review"],[&"irish_meadow_natural_banks","--irish-meadow-natural-banks","--no-irish-meadow-natural-banks"],[&"irish_starter_flat_cartons","--irish-starter-flat-cartons","--no-irish-starter-flat-cartons"],[&"irish_broad_field_habitat","--irish-broad-field-habitat","--no-irish-broad-field-habitat"],[&"irish_pasture_render_detail","--irish-pasture-render-detail","--no-irish-pasture-render-detail"],[&"irish_far_geomorphology","--irish-far-geomorphology","--no-irish-far-geomorphology"],[&"irish_meadow_afternoon_review","--irish-meadow-afternoon-review","--no-irish-meadow-afternoon-review"],[&"irish_starter_ramp_shoulders","--irish-starter-ramp-shoulders","--no-irish-starter-ramp-shoulders"],[&"irish_meadow_pool_riffle","--irish-meadow-pool-riffle","--no-irish-meadow-pool-riffle"],[&"irish_meadow_wetbed_review","--irish-meadow-wetbed-review","--no-irish-meadow-wetbed-review"],[&"irish_meadow_bank_surface_review","--irish-meadow-bank-surface-review","--no-irish-meadow-bank-surface-review"],[&"irish_meadow_bank_eligibility_review","--irish-meadow-bank-eligibility-review","--no-irish-meadow-bank-eligibility-review"],[&"irish_wildlife_pockets","--irish-wildlife-pockets","--no-irish-wildlife-pockets"],[&"irish_opengrass_renderer","--irish-opengrass-renderer","--no-irish-opengrass-renderer"],[&"skate_standoff_review","--skate-standoff-review","--no-skate-standoff-review"],[&"irish_physical_woodland_corridors","--irish-physical-woodland-corridors","--no-irish-physical-woodland-corridors"],[&"irish_dense_habitat_corridors","--irish-dense-habitat-corridors","--no-irish-dense-habitat-corridors"],[&"irish_opw_field_relief","--irish-opw-field-relief","--no-irish-opw-field-relief"],[&"impact_physics_clock_review","--impact-physics-clock-review","--no-impact-physics-clock-review"],[&"irish_lower_brook_meander","--irish-lower-brook-meander","--no-irish-lower-brook-meander"],[&"irish_meadow_tributary","--irish-meadow-tributary","--no-irish-meadow-tributary"],[&"irish_meadow_bank_landforms","--irish-meadow-bank-landforms","--no-irish-meadow-bank-landforms"],[&"irish_meadow_water_optics_review","--irish-meadow-water-optics-review","--no-irish-meadow-water-optics-review"],[&"irish_opengrass_art_calibration","--irish-opengrass-art-calibration","--no-irish-opengrass-art-calibration"],[&"irish_opengrass_contact_calibration","--irish-opengrass-contact-calibration","--no-irish-opengrass-contact-calibration"],[&"irish_ramp_earth_skin_review","--irish-ramp-earth-skin-review","--no-irish-ramp-earth-skin-review"],[&"irish_field_patchwork_review","--irish-field-patchwork-review","--no-irish-field-patchwork-review"],[&"irish_clear_distance_fog_review","--irish-clear-distance-fog-review","--no-irish-clear-distance-fog-review"],[&"irish_mapped_field_pattern_review","--irish-mapped-field-pattern-review","--no-irish-mapped-field-pattern-review"],[&"irish_actual_riparian_margin_review","--irish-actual-riparian-margin-review","--no-irish-actual-riparian-margin-review"],[&"irish_riparian_near_pond_review","--irish-riparian-near-pond-review","--no-irish-riparian-near-pond-review"],[&"irish_riparian_dense_margin_review","--irish-riparian-dense-margin-review","--no-irish-riparian-dense-margin-review"],[&"irish_dingle_skyline","--irish-dingle-skyline","--no-irish-dingle-skyline"],[&"irish_dingle_layered_uplands","--irish-dingle-layered-uplands","--no-irish-dingle-layered-uplands"],[&"irish_dingle_layered_macro_review","--irish-dingle-layered-macro-review","--no-irish-dingle-layered-macro-review"],[&"irish_field_material_review","--irish-field-material-review","--no-irish-field-material-review"],[&"irish_field_material_distance_review","--irish-field-material-distance-review","--no-irish-field-material-distance-review"],[&"impact_fixed_space_gate_review","--impact-fixed-space-gate-review","--no-impact-fixed-space-gate-review"],[&"irish_fixed_camera_presentation_review","--irish-fixed-camera-presentation-review","--no-irish-fixed-camera-presentation-review"],[&"skate_ready_operator_review","--skate-ready-operator-review","--no-skate-ready-operator-review"],[&"skate_ready_hud_clearance_review","--skate-ready-hud-clearance-review","--no-skate-ready-hud-clearance-review"],[&"skate_swept_sidestep_review","--skate-swept-sidestep-review","--no-skate-swept-sidestep-review"],[&"irish_near_meadow_landforms","--irish-near-meadow-landforms","--no-irish-near-meadow-landforms"],[&"irish_broad_meadow_landforms","--irish-broad-meadow-landforms","--no-irish-broad-meadow-landforms"],[&"irish_glacial_meadow_relief","--irish-glacial-meadow-relief","--no-irish-glacial-meadow-relief"],[&"irish_meadow_water_turbidity_review","--irish-meadow-water-turbidity-review","--no-irish-meadow-water-turbidity-review"],[&"irish_opengrass_photoleaf_review","--irish-opengrass-photoleaf-review","--no-irish-opengrass-photoleaf-review"],[&"irish_opengrass_rich_near_canopy_review","--irish-opengrass-rich-near-canopy-review","--no-irish-opengrass-rich-near-canopy-review"],[&"irish_opengrass_actual_leaf_geometry_review","--irish-opengrass-actual-leaf-geometry-review","--no-irish-opengrass-actual-leaf-geometry-review"],[&"irish_opengrass_short_pasture_species_review","--irish-opengrass-short-pasture-species-review","--no-irish-opengrass-short-pasture-species-review"],[&"irish_meadow_living_fauna_review","--irish-meadow-living-fauna-review","--no-irish-meadow-living-fauna-review"],[&"first_career_close_pair_review","--first-career-close-pair-review","--no-first-career-close-pair-review"],[&"irish_mapped_hedge_canopy_review","--irish-mapped-hedge-canopy-review","--no-irish-mapped-hedge-canopy-review"],[&"irish_mapped_hedge_source_detail_review","--irish-mapped-hedge-source-detail-review","--no-irish-mapped-hedge-source-detail-review"],[&"irish_satellite_field_macro_review","--irish-satellite-field-macro-review","--no-irish-satellite-field-macro-review"]]:
		check(not ExperimentalFeatures.requested(pair[0],PackedStringArray([]),false) and ExperimentalFeatures.requested(pair[0],PackedStringArray([pair[1]]),false) and not ExperimentalFeatures.requested(pair[0],PackedStringArray([pair[1],pair[2]]),false),"new starter and meadow request, explicit negative wins "+str(pair[0]))
	var ticknock_args:=PackedStringArray(["--irish-ticknock-daylight-review","--irish-meadow-daylight-review"])
	check(ExperimentalFeatures.effective_requested(&"irish_ticknock_daylight_review",ticknock_args,false),"actual Irish sky requires meadow daylight")
	for blocked in ["--no-irish-ticknock-daylight-review","--no-irish-meadow-daylight-review"]:check(not ExperimentalFeatures.effective_requested(&"irish_ticknock_daylight_review",ticknock_args+PackedStringArray([blocked]),false),"Irish photographed weather explicit OFF "+blocked)
	var neutral_film_args:=PackedStringArray(["--irish-natural-film-lighting-review","--irish-neutral-film-lighting-review"])
	check(ExperimentalFeatures.effective_requested(&"irish_neutral_film_lighting_review",neutral_film_args,false),"neutral daylight requires original source-balanced daylight")
	check(not ExperimentalFeatures.effective_requested(&"irish_neutral_film_lighting_review",neutral_film_args+PackedStringArray(["--no-irish-natural-film-lighting-review"]),false),"explicit film off also blocks neutral daylight")
	check(not ExperimentalFeatures.effective_requested(&"irish_natural_turf_color_review",PackedStringArray(["--irish-natural-turf-color-review"]),false),"dry turf calibration requires original exact material and wetbed")
	check(not ExperimentalFeatures.effective_requested(&"irish_natural_leaf_color_review",PackedStringArray(["--irish-natural-leaf-color-review"]),false),"leaf calibration requires actual source photo leaf and calibrated grass")
	var field_material_args:=PackedStringArray(["--irish-field-material-review","--irish-meadow-habitat-art","--irish-dense-habitat-corridors","--irish-broad-field-habitat","--irish-habitat-mosaic","--irish-living-meadow"])
	check(not ExperimentalFeatures.effective_requested(&"irish_field_material_review",field_material_args,false),"field materials require actual independently requested field source")
	check(ExperimentalFeatures.effective_requested(&"irish_field_material_review",field_material_args+PackedStringArray(["--irish-field-patchwork-review","--no-irish-mapped-field-pattern-review"]),false),"authored field branch independently supports turf material")
	check(ExperimentalFeatures.effective_requested(&"irish_field_material_review",field_material_args+PackedStringArray(["--irish-mapped-field-pattern-review","--no-irish-field-patchwork-review"]),false),"mapped real source independently supports turf material")
	check(not ExperimentalFeatures.effective_requested(&"irish_field_material_review",field_material_args+PackedStringArray(["--irish-mapped-field-pattern-review","--no-irish-mapped-field-pattern-review","--irish-field-patchwork-review","--no-irish-field-patchwork-review"]),false),"negative both field sources block turf material")
	check(not ExperimentalFeatures.effective_requested(&"irish_field_material_review",field_material_args+PackedStringArray(["--irish-field-patchwork-review","--no-irish-opening-habitat-review"]),false),"negative whole-map habitat blocks field materials")
	check(not ExperimentalFeatures.effective_requested(&"irish_field_material_review",field_material_args+PackedStringArray(["--irish-mapped-field-pattern-review","--no-irish-field-material-review"]),false),"explicit negative material wins independently")
	var relief_args:=field_material_args+PackedStringArray(["--irish-mapped-field-pattern-review","--irish-meadow-wetbed-review","--irish-rolling-meadows","--irish-meadow-render-lod-review","--irish-turf-relief-review"])
	check(ExperimentalFeatures.effective_requested(&"irish_turf_relief_review",relief_args,false),"actual native relief requires exact field and wet substrate sources")
	for blocked in ["--no-irish-turf-relief-review","--no-irish-field-material-review","--no-irish-meadow-wetbed-review","--no-irish-mapped-field-pattern-review","--no-irish-rolling-meadows"]:
		check(not ExperimentalFeatures.effective_requested(&"irish_turf_relief_review",relief_args+PackedStringArray([blocked]),false),"actual source relief explicit OFF "+blocked)
	var distance_field_args:=field_material_args+PackedStringArray(["--irish-mapped-field-pattern-review","--irish-field-material-distance-review"])
	check(ExperimentalFeatures.effective_requested(&"irish_field_material_distance_review",distance_field_args,false),"distance detail needs real mapped field material")
	check(not ExperimentalFeatures.effective_requested(&"irish_field_material_distance_review",distance_field_args+PackedStringArray(["--no-irish-field-material-distance-review"]),false),"explicit negative distance wins")
	check(not ExperimentalFeatures.effective_requested(&"irish_field_material_distance_review",distance_field_args+PackedStringArray(["--no-irish-field-material-review"]),false),"field material required for distance detail")
	check(ExperimentalFeatures._dependency_reason(&"irish_habitat_mosaic").begins_with("Enable Ireland Living Meadow"),"mosaic dependency reason corresponds to actual required feature")
	check(ExperimentalFeatures.effective_requested(&"irish_habitat_mosaic",PackedStringArray(["--irish-habitat-mosaic","--irish-living-meadow","--no-irish-lush-pasture"]),false),"mosaic independent of pasture opt-out")
	check(ExperimentalFeatures.effective_requested(&"irish_lush_pasture",PackedStringArray(["--irish-lush-pasture","--irish-living-meadow","--no-irish-habitat-mosaic"]),false),"pasture independent of mosaic opt-out")
	check(not ExperimentalFeatures.effective_requested(&"irish_habitat_mosaic",PackedStringArray(["--irish-habitat-mosaic"]),false),"source habitat mosaic cannot bypass living meadow")
	check(ExperimentalFeatures.effective_requested(&"irish_habitat_mosaic",PackedStringArray(["--irish-habitat-mosaic","--irish-living-meadow"]),false),"both explicit real source mosaic prerequisites")
	check(not ExperimentalFeatures.effective_requested(&"irish_habitat_mosaic",PackedStringArray(["--irish-habitat-mosaic","--irish-living-meadow","--no-irish-living-meadow"]),false),"negative living meadow wins dependent source mosaic")
	check(ExperimentalFeatures._dependency_reason(&"irish_lush_pasture").begins_with("Enable Ireland Living Meadow") and ExperimentalFeatures._dependency_reason(&"material_shard_tier").begins_with("Enable Textured surface and contact effects"),"dependency reasons correspond to actual required feature")
	check(not ExperimentalFeatures.effective_requested(&"irish_lush_pasture",PackedStringArray(["--irish-lush-pasture"]),false),"source pasture cannot bypass living meadow")
	check(ExperimentalFeatures.effective_requested(&"irish_lush_pasture",PackedStringArray(["--irish-lush-pasture","--irish-living-meadow"]),false),"both explicit real source pasture prerequisites")
	check(not ExperimentalFeatures.effective_requested(&"irish_lush_pasture",PackedStringArray(["--irish-lush-pasture","--irish-living-meadow","--no-irish-living-meadow"]),false),"negative living meadow wins dependent source canopy")
	check(ExperimentalFeatures.effective_requested(&"irish_meadow_wetbed_review",PackedStringArray(["--irish-meadow-wetbed-review","--irish-opening-habitat-review","--irish-rolling-meadows","--irish-meadow-render-lod-review"]),false),"actual prerequisites allow irish_meadow_wetbed_review")
	check(not ExperimentalFeatures.effective_requested(&"irish_meadow_wetbed_review",PackedStringArray(["--irish-meadow-wetbed-review","--irish-opening-habitat-review","--irish-rolling-meadows","--irish-meadow-render-lod-review","--no-irish-opening-habitat-review"]),false),"negative dependency blocks irish_meadow_wetbed_review: irish_opening_habitat_review")
	check(not ExperimentalFeatures.effective_requested(&"irish_meadow_wetbed_review",PackedStringArray(["--irish-meadow-wetbed-review","--irish-opening-habitat-review","--irish-rolling-meadows","--irish-meadow-render-lod-review","--no-irish-rolling-meadows"]),false),"negative dependency blocks irish_meadow_wetbed_review: irish_rolling_meadows")
	check(not ExperimentalFeatures.effective_requested(&"irish_meadow_wetbed_review",PackedStringArray(["--irish-meadow-wetbed-review","--irish-opening-habitat-review","--irish-rolling-meadows","--irish-meadow-render-lod-review","--no-irish-meadow-render-lod-review"]),false),"negative dependency blocks irish_meadow_wetbed_review: irish_meadow_render_lod_review")
	check(ExperimentalFeatures.effective_requested(&"irish_dense_habitat_corridors",PackedStringArray(["--irish-dense-habitat-corridors","--irish-broad-field-habitat","--irish-habitat-mosaic","--irish-living-meadow"]),false),"actual prerequisites allow irish_dense_habitat_corridors")
	check(not ExperimentalFeatures.effective_requested(&"irish_dense_habitat_corridors",PackedStringArray(["--irish-dense-habitat-corridors","--irish-broad-field-habitat","--irish-habitat-mosaic","--irish-living-meadow","--no-irish-broad-field-habitat"]),false),"negative dependency blocks irish_dense_habitat_corridors: irish_broad_field_habitat")
	check(not ExperimentalFeatures.effective_requested(&"irish_dense_habitat_corridors",PackedStringArray(["--irish-dense-habitat-corridors","--irish-broad-field-habitat","--irish-habitat-mosaic","--irish-living-meadow","--no-irish-habitat-mosaic"]),false),"negative dependency blocks irish_dense_habitat_corridors: irish_habitat_mosaic")
	check(not ExperimentalFeatures.effective_requested(&"irish_dense_habitat_corridors",PackedStringArray(["--irish-dense-habitat-corridors","--irish-broad-field-habitat","--irish-habitat-mosaic","--irish-living-meadow","--no-irish-living-meadow"]),false),"negative dependency blocks irish_dense_habitat_corridors: irish_living_meadow")
	check(ExperimentalFeatures.effective_requested(&"irish_opw_field_relief",PackedStringArray(["--irish-opw-field-relief","--irish-rolling-meadows"]),false),"actual prerequisites allow irish_opw_field_relief")
	check(not ExperimentalFeatures.effective_requested(&"irish_opw_field_relief",PackedStringArray(["--irish-opw-field-relief","--irish-rolling-meadows","--no-irish-rolling-meadows"]),false),"negative dependency blocks irish_opw_field_relief: irish_rolling_meadows")
	check(ExperimentalFeatures.effective_requested(&"irish_meadow_pool_riffle",PackedStringArray(["--irish-meadow-pool-riffle","--irish-meadow-natural-banks"]),false),"actual prerequisites allow irish_meadow_pool_riffle")
	check(not ExperimentalFeatures.effective_requested(&"irish_meadow_pool_riffle",PackedStringArray(["--irish-meadow-pool-riffle","--irish-meadow-natural-banks","--no-irish-meadow-natural-banks"]),false),"negative dependency blocks irish_meadow_pool_riffle: irish_meadow_natural_banks")
	check(ExperimentalFeatures.effective_requested(&"irish_opengrass_renderer",PackedStringArray(["--irish-opengrass-renderer","--irish-living-meadow"]),false),"actual prerequisites allow irish_opengrass_renderer")
	check(not ExperimentalFeatures.effective_requested(&"irish_opengrass_renderer",PackedStringArray(["--irish-opengrass-renderer","--irish-living-meadow","--no-irish-living-meadow"]),false),"negative dependency blocks irish_opengrass_renderer: irish_living_meadow")
	check(ExperimentalFeatures.effective_requested(&"skate_standoff_review",PackedStringArray(["--skate-standoff-review","--skate-handheld-review"]),false),"actual prerequisites allow skate_standoff_review")
	var bypass_args:=PackedStringArray(["--skate-swept-sidestep-review","--skate-handheld-review"])
	check(ExperimentalFeatures.effective_requested(&"skate_swept_sidestep_review",bypass_args,false),"actual handheld supports swept sidestep")
	for blocked in ["--no-skate-swept-sidestep-review","--no-skate-handheld-review"]:check(not ExperimentalFeatures.effective_requested(&"skate_swept_sidestep_review",bypass_args+PackedStringArray([blocked]),false),"explicit negative bypass or prerequisite "+blocked)
	var deterministic_args:=PackedStringArray(["--irish-deterministic-tire-deformation-review","--impact-fixed-space-gate-review"])
	check(ExperimentalFeatures.effective_requested(&"irish_deterministic_tire_deformation_review",deterministic_args,false),"actual deterministic visual contact prerequisite")
	for blocked in ["--no-irish-deterministic-tire-deformation-review","--no-impact-fixed-space-gate-review"]:check(not ExperimentalFeatures.effective_requested(&"irish_deterministic_tire_deformation_review",deterministic_args+PackedStringArray([blocked]),false),"explicit OFF visual contact "+blocked)
	var gate_irish_mapped_hedge_bridge_review:=PackedStringArray(["--irish-mapped-hedge-bridge-review","--irish-mapped-hedge-canopy-review","--irish-mapped-field-pattern-review","--irish-dense-habitat-corridors","--irish-broad-field-habitat","--irish-habitat-mosaic","--irish-living-meadow"])
	check(ExperimentalFeatures.effective_requested(&"irish_mapped_hedge_bridge_review",gate_irish_mapped_hedge_bridge_review,false),"actual prerequisites irish_mapped_hedge_bridge_review")
	for blocked in ["--no-irish-mapped-hedge-bridge-review","--no-irish-mapped-hedge-canopy-review","--no-irish-mapped-field-pattern-review","--no-irish-dense-habitat-corridors","--no-irish-broad-field-habitat","--no-irish-habitat-mosaic","--no-irish-living-meadow"]:check(not ExperimentalFeatures.effective_requested(&"irish_mapped_hedge_bridge_review",gate_irish_mapped_hedge_bridge_review+PackedStringArray([blocked]),false),"explicit OFF irish_mapped_hedge_bridge_review "+blocked)
	var gate_skate_all_impact_return_review:=PackedStringArray(["--skate-all-impact-return-review","--skate-handheld-review"])
	check(ExperimentalFeatures.effective_requested(&"skate_all_impact_return_review",gate_skate_all_impact_return_review,false),"actual prerequisites skate_all_impact_return_review")
	for blocked in ["--no-skate-all-impact-return-review","--no-skate-handheld-review"]:check(not ExperimentalFeatures.effective_requested(&"skate_all_impact_return_review",gate_skate_all_impact_return_review+PackedStringArray([blocked]),false),"explicit OFF skate_all_impact_return_review "+blocked)
	var gate_skate_airborne_frame_review:=PackedStringArray(["--skate-airborne-frame-review","--skate-all-impact-return-review","--skate-handheld-review"])
	check(ExperimentalFeatures.effective_requested(&"skate_airborne_frame_review",gate_skate_airborne_frame_review,false),"actual prerequisites skate_airborne_frame_review")
	for blocked in ["--no-skate-airborne-frame-review","--no-skate-all-impact-return-review","--no-skate-handheld-review"]:check(not ExperimentalFeatures.effective_requested(&"skate_airborne_frame_review",gate_skate_airborne_frame_review+PackedStringArray([blocked]),false),"explicit OFF skate_airborne_frame_review "+blocked)
	var gate_skate_reachable_return_review:=PackedStringArray(["--skate-reachable-return-review","--skate-airborne-frame-review","--skate-all-impact-return-review","--skate-handheld-review"])
	check(ExperimentalFeatures.effective_requested(&"skate_reachable_return_review",gate_skate_reachable_return_review,false),"actual prerequisites skate_reachable_return_review")
	for blocked in ["--no-skate-reachable-return-review","--no-skate-airborne-frame-review","--no-skate-all-impact-return-review","--no-skate-handheld-review"]:check(not ExperimentalFeatures.effective_requested(&"skate_reachable_return_review",gate_skate_reachable_return_review+PackedStringArray([blocked]),false),"explicit OFF skate_reachable_return_review "+blocked)
	var hud_args:=PackedStringArray(["--skate-ready-hud-clearance-review","--skate-ready-operator-review","--skate-handheld-review"])
	check(ExperimentalFeatures.effective_requested(&"skate_ready_hud_clearance_review",hud_args,false),"actual READY operator supports clear nav controls")
	for blocked in ["--no-skate-ready-hud-clearance-review","--no-skate-ready-operator-review","--no-skate-handheld-review"]:check(not ExperimentalFeatures.effective_requested(&"skate_ready_hud_clearance_review",hud_args+PackedStringArray([blocked]),false),"explicit negative HUD or prerequisite "+blocked)
	check(not ExperimentalFeatures.effective_requested(&"skate_standoff_review",PackedStringArray(["--skate-standoff-review","--skate-handheld-review","--no-skate-handheld-review"]),false),"negative dependency blocks skate_standoff_review: skate_handheld_review")
	var intimate_args:=PackedStringArray(["--skate-intimate-mount-review","--skate-standoff-review","--skate-handheld-review"])
	check(ExperimentalFeatures.effective_requested(&"skate_intimate_mount_review",intimate_args,false),"actual intimate operator requires common grounded standoff")
	for blocked in ["--no-skate-intimate-mount-review","--no-skate-standoff-review","--no-skate-handheld-review"]:check(not ExperimentalFeatures.effective_requested(&"skate_intimate_mount_review",intimate_args+PackedStringArray([blocked]),false),"intimate operator explicit OFF dependency "+blocked)
	var minfit_args:=PackedStringArray(["--skate-minimum-oversize-fit-review","--skate-intimate-mount-review","--skate-standoff-review","--skate-handheld-review"])
	check(ExperimentalFeatures.effective_requested(&"skate_minimum_oversize_fit_review",minfit_args,false),"actual minimum intermediate fit requires close grounded operator")
	for blocked in ["--no-skate-minimum-oversize-fit-review","--no-skate-intimate-mount-review","--no-skate-standoff-review","--no-skate-handheld-review"]:check(not ExperimentalFeatures.effective_requested(&"skate_minimum_oversize_fit_review",minfit_args+PackedStringArray([blocked]),false),"minimum intermediate fit explicit OFF dependency "+blocked)
	var short_hero_args:=PackedStringArray(["--skate-short-hero-return-review","--skate-all-impact-return-review","--skate-handheld-review"])
	check(ExperimentalFeatures.effective_requested(&"skate_short_hero_return_review",short_hero_args,false),"actual short HERO return requires automatic grounded return")
	for blocked in ["--no-skate-short-hero-return-review","--no-skate-all-impact-return-review","--no-skate-handheld-review"]:check(not ExperimentalFeatures.effective_requested(&"skate_short_hero_return_review",short_hero_args+PackedStringArray([blocked]),false),"short HERO explicit OFF dependency "+blocked)
	check(ExperimentalFeatures.effective_requested(&"irish_lower_brook_meander",PackedStringArray(["--irish-lower-brook-meander","--irish-rolling-meadows","--irish-meadow-natural-banks","--irish-meadow-pool-riffle","--irish-opw-field-relief"]),false),"actual prerequisites allow lower brook")
	for blocked in ["--no-irish-opw-field-relief","--no-irish-meadow-pool-riffle","--no-irish-meadow-natural-banks","--no-irish-rolling-meadows"]:
		var lower_args:=PackedStringArray(["--irish-lower-brook-meander","--irish-rolling-meadows","--irish-meadow-natural-banks","--irish-meadow-pool-riffle","--irish-opw-field-relief"]);lower_args.append(blocked)
		check(not ExperimentalFeatures.effective_requested(&"irish_lower_brook_meander",lower_args,false),"negative canonical lower brook dependency "+blocked)
	var near_args:=PackedStringArray(["--irish-near-meadow-landforms","--irish-starter-terrain-review","--irish-opw-field-relief","--irish-rolling-meadows"])
	check(ExperimentalFeatures.effective_requested(&"irish_near_meadow_landforms",near_args,false),"actual dependencies allow near meadow hill relief")
	var early_args:=near_args+PackedStringArray(["--irish-early-meadow-district"])
	var early_energy_args:=early_args+PackedStringArray(["--irish-early-meadow-energy-review"])
	check(ExperimentalFeatures.effective_requested(&"irish_early_meadow_energy_review",early_energy_args,false),"gentle early pasture requires actual source district")
	for blocked in ["--no-irish-early-meadow-energy-review","--no-irish-early-meadow-district","--no-irish-starter-terrain-review","--no-irish-opw-field-relief"]:check(not ExperimentalFeatures.effective_requested(&"irish_early_meadow_energy_review",early_energy_args+PackedStringArray([blocked]),false),"early energy explicit OFF dependency "+blocked)
	check(ExperimentalFeatures.effective_requested(&"irish_early_meadow_district",early_args,false) and not ExperimentalFeatures.effective_requested(&"irish_near_meadow_landforms",early_args,false),"early real source precedence without changing saved choice")
	check(ExperimentalFeatures.effective_requested(&"irish_near_meadow_landforms",early_args+PackedStringArray(["--no-irish-early-meadow-district"]),false),"explicit early negative preserves near source")
	check(ExperimentalFeatures.effective_requested(&"irish_early_meadow_district",early_args+PackedStringArray(["--no-irish-near-meadow-landforms"]),false),"explicit near negative preserves early source")
	for blocked in ["--no-irish-starter-terrain-review","--no-irish-opw-field-relief","--no-irish-rolling-meadows"]:check(not ExperimentalFeatures.effective_requested(&"irish_early_meadow_district",early_args+PackedStringArray([blocked]),false),"early source explicit OFF dependency "+blocked)
	var broad_args:=near_args+PackedStringArray(["--irish-broad-meadow-landforms","--no-irish-near-meadow-landforms"])
	var saddles_args:=broad_args+PackedStringArray(["--irish-broad-meadow-saddles"])
	check(ExperimentalFeatures.effective_requested(&"irish_broad_meadow_saddles",saddles_args,false),"broad gentle saddles require original actual broad meadow source")
	for blocked in ["--no-irish-broad-meadow-saddles","--no-irish-broad-meadow-landforms","--no-irish-starter-terrain-review","--no-irish-opw-field-relief","--no-irish-rolling-meadows"]:check(not ExperimentalFeatures.effective_requested(&"irish_broad_meadow_saddles",saddles_args+PackedStringArray([blocked]),false),"broad saddle explicit OFF dependency "+blocked)
	check(ExperimentalFeatures.effective_requested(&"irish_broad_meadow_landforms",broad_args,false),"actual broad relief works with near explicit OFF")
	for blocked in ["--no-irish-broad-meadow-landforms","--no-irish-starter-terrain-review","--no-irish-opw-field-relief","--no-irish-rolling-meadows"]:
		check(not ExperimentalFeatures.effective_requested(&"irish_broad_meadow_landforms",broad_args+PackedStringArray([blocked]),false),"broad relief explicit OFF "+blocked)
	for blocked in ["--no-irish-near-meadow-landforms","--no-irish-starter-terrain-review","--no-irish-opw-field-relief","--no-irish-rolling-meadows"]:check(not ExperimentalFeatures.effective_requested(&"irish_near_meadow_landforms",near_args+PackedStringArray([blocked]),false),"near hills explicit negative "+blocked)
	var natural_bank_args:=PackedStringArray(["--irish-lower-brook-meander","--irish-rolling-meadows","--irish-meadow-natural-banks","--irish-meadow-pool-riffle","--irish-opw-field-relief"])
	for pair:Array in [[&"irish_meadow_tributary","--irish-meadow-tributary","--no-irish-meadow-tributary"],[&"irish_meadow_bank_landforms","--irish-meadow-bank-landforms","--no-irish-meadow-bank-landforms"]]:
		var all_args:=natural_bank_args+PackedStringArray([pair[1]])
		check(ExperimentalFeatures.effective_requested(pair[0],all_args,false),"actual natural water terrain prerequisites "+String(pair[0]))
		check(not ExperimentalFeatures.effective_requested(pair[0],all_args+PackedStringArray([pair[2]]),false),"explicit negative terrain wins "+String(pair[0]))
		check(not ExperimentalFeatures.effective_requested(pair[0],all_args+PackedStringArray(["--no-irish-lower-brook-meander"]),false),"lower brook blocks dependent source "+String(pair[0]))
	check(ExperimentalFeatures.effective_requested(&"irish_meadow_water_optics_review",PackedStringArray(["--irish-meadow-water-optics-review","--irish-meadow-water-art","--irish-meadow-wetbed-review","--irish-opening-habitat-review","--irish-rolling-meadows","--irish-meadow-render-lod-review"]),false),"actual prerequisites allow irish_meadow_water_optics_review")
	var wetbank_args:=PackedStringArray(["--irish-meadow-bank-surface-review","--irish-meadow-wetbed-review","--irish-opening-habitat-review","--irish-rolling-meadows","--irish-meadow-render-lod-review","--irish-meadow-natural-banks"])
	check(ExperimentalFeatures.effective_requested(&"irish_meadow_bank_surface_review",wetbank_args,false),"actual wetbed and natural banks support damp surface")
	var eligible_bank_args:=wetbank_args+PackedStringArray(["--irish-meadow-bank-eligibility-review"])
	check(ExperimentalFeatures.effective_requested(&"irish_meadow_bank_eligibility_review",eligible_bank_args,false),"actual bank dry-neighbour mask prerequisites")
	for blocked in ["--no-irish-meadow-bank-eligibility-review","--no-irish-meadow-bank-surface-review","--no-irish-meadow-wetbed-review","--no-irish-meadow-natural-banks"]:
		check(not ExperimentalFeatures.effective_requested(&"irish_meadow_bank_eligibility_review",eligible_bank_args+PackedStringArray([blocked]),false),"physical bank eligibility explicit OFF "+blocked)
	var rich_leaf_args:=PackedStringArray(["--irish-opengrass-rich-near-canopy-review","--irish-opengrass-photoleaf-review","--irish-opengrass-art-calibration","--irish-opengrass-renderer","--irish-living-meadow"])
	check(ExperimentalFeatures.effective_requested(&"irish_opengrass_rich_near_canopy_review",rich_leaf_args,false),"actual source photoleaf supports rich geometry")
	for blocked in ["--no-irish-opengrass-rich-near-canopy-review","--no-irish-opengrass-photoleaf-review","--no-irish-opengrass-art-calibration"]:check(not ExperimentalFeatures.effective_requested(&"irish_opengrass_rich_near_canopy_review",rich_leaf_args+PackedStringArray([blocked]),false),"explicit negative rich leaf or prerequisite "+blocked)
	var actual_leaf_args:=rich_leaf_args+PackedStringArray(["--irish-opengrass-actual-leaf-geometry-review"])
	check(ExperimentalFeatures.effective_requested(&"irish_opengrass_actual_leaf_geometry_review",actual_leaf_args,false),"actual leaf source exact dependencies")
	for blocked in ["--no-irish-opengrass-actual-leaf-geometry-review","--no-irish-opengrass-rich-near-canopy-review","--no-irish-opengrass-photoleaf-review","--no-irish-opengrass-art-calibration","--no-irish-opengrass-renderer","--no-irish-living-meadow"]:
		check(not ExperimentalFeatures.effective_requested(&"irish_opengrass_actual_leaf_geometry_review",actual_leaf_args+PackedStringArray([blocked]),false),"actual leaf explicit OFF "+blocked)
	var layered_uplands_args:=PackedStringArray(["--irish-dingle-layered-uplands","--irish-dingle-skyline","--irish-rolling-meadows"])
	check(ExperimentalFeatures.effective_requested(&"irish_dingle_layered_uplands",layered_uplands_args,false),"actual layered Dingle source exact dependencies")
	for blocked in ["--no-irish-dingle-layered-uplands","--no-irish-dingle-skyline","--no-irish-rolling-meadows"]:
		check(not ExperimentalFeatures.effective_requested(&"irish_dingle_layered_uplands",layered_uplands_args+PackedStringArray([blocked]),false),"actual layered Dingle explicit OFF "+blocked)
	var layered_macro_args:=layered_uplands_args+PackedStringArray(["--irish-dingle-layered-macro-review","--irish-meadow-habitat-art"])
	check(ExperimentalFeatures.effective_requested(&"irish_dingle_layered_macro_review",layered_macro_args,false),"actual aligned Dingle exterior source exact dependencies")
	for blocked in ["--no-irish-dingle-layered-macro-review","--no-irish-dingle-layered-uplands","--no-irish-dingle-skyline","--no-irish-rolling-meadows","--no-irish-meadow-habitat-art"]:
		check(not ExperimentalFeatures.effective_requested(&"irish_dingle_layered_macro_review",layered_macro_args+PackedStringArray([blocked]),false),"actual aligned Dingle explicit OFF "+blocked)
	var exterior_habitat_args:=layered_macro_args+PackedStringArray(["--irish-dingle-exterior-habitat-review"])
	check(not ExperimentalFeatures.requested(&"irish_dingle_exterior_habitat_review",PackedStringArray([]),false) and ExperimentalFeatures.effective_requested(&"irish_dingle_exterior_habitat_review",exterior_habitat_args,false),"actual mapped Dingle exterior source default OFF and exact dependencies")
	for blocked in ["--no-irish-dingle-exterior-habitat-review","--no-irish-dingle-layered-macro-review","--no-irish-dingle-layered-uplands","--no-irish-dingle-skyline","--no-irish-opening-habitat-review","--no-irish-rolling-meadows"]:
		check(not ExperimentalFeatures.effective_requested(&"irish_dingle_exterior_habitat_review",exterior_habitat_args+PackedStringArray([blocked]),false),"explicit OFF mapped Dingle exterior source "+blocked)
	var opening_fauna_args:=PackedStringArray(["--irish-opening-fauna-habitat-review","--irish-meadow-living-fauna-review","--irish-living-meadow"])
	check(ExperimentalFeatures.effective_requested(&"irish_opening_fauna_habitat_review",opening_fauna_args,false),"opening fixed fauna source exact prerequisites")
	for blocked in ["--no-irish-opening-fauna-habitat-review","--no-irish-meadow-living-fauna-review","--no-irish-living-meadow"]:
		check(not ExperimentalFeatures.effective_requested(&"irish_opening_fauna_habitat_review",opening_fauna_args+PackedStringArray([blocked]),false),"opening fixed fauna explicit OFF "+blocked)
	var original_base_turf_args:=actual_leaf_args+PackedStringArray(["--irish-opengrass-original-base-turf-review","--no-irish-opengrass-short-pasture-species-review"])
	check(not ExperimentalFeatures.requested(&"irish_opengrass_original_base_turf_review",PackedStringArray([]),false) and ExperimentalFeatures.effective_requested(&"irish_opengrass_original_base_turf_review",original_base_turf_args,false),"original base source turf default OFF and no mixed short layer dependency")
	for blocked in ["--no-irish-opengrass-original-base-turf-review","--no-irish-opengrass-actual-leaf-geometry-review","--no-irish-opengrass-rich-near-canopy-review","--no-irish-opengrass-photoleaf-review","--no-irish-opengrass-renderer"]:
		check(not ExperimentalFeatures.effective_requested(&"irish_opengrass_original_base_turf_review",original_base_turf_args+PackedStringArray([blocked]),false),"original base turf explicit OFF "+blocked)
	var short_species_args:=actual_leaf_args+PackedStringArray(["--irish-opengrass-short-pasture-species-review"])
	check(ExperimentalFeatures.effective_requested(&"irish_opengrass_short_pasture_species_review",short_species_args,false),"actual mixed short pasture source exact dependencies")
	for blocked in ["--no-irish-opengrass-short-pasture-species-review","--no-irish-opengrass-actual-leaf-geometry-review","--no-irish-opengrass-rich-near-canopy-review","--no-irish-opengrass-photoleaf-review","--no-irish-opengrass-art-calibration","--no-irish-opengrass-renderer","--no-irish-living-meadow"]:
		check(not ExperimentalFeatures.effective_requested(&"irish_opengrass_short_pasture_species_review",short_species_args+PackedStringArray([blocked]),false),"actual mixed short source explicit OFF "+blocked)
	var riparian_args:=PackedStringArray(["--irish-actual-riparian-margin-review","--irish-mapped-field-pattern-review","--irish-dense-habitat-corridors","--irish-broad-field-habitat","--irish-habitat-mosaic","--irish-living-meadow"])
	check(ExperimentalFeatures.effective_requested(&"irish_actual_riparian_margin_review",riparian_args,false),"actual mapped source supports riparian margin")
	var authentic_args:=PackedStringArray(["--irish-yielding-props-review","--irish-starter-source-props","--irish-authentic-farm-props-art-review","--irish-galvanized-bucket-review"])
	check(ExperimentalFeatures.effective_requested(&"irish_authentic_farm_props_art_review",authentic_args,false),"actual apple and pail art prerequisite")
	check(ExperimentalFeatures.effective_requested(&"irish_galvanized_bucket_review",authentic_args,false),"actual metric bucket recipe prerequisite")
	check(not ExperimentalFeatures.effective_requested(&"irish_authentic_farm_props_art_review",authentic_args+PackedStringArray(["--no-irish-authentic-farm-props-art-review"]),false),"authentic art explicit OFF")
	check(not ExperimentalFeatures.effective_requested(&"irish_galvanized_bucket_review",authentic_args+PackedStringArray(["--no-irish-starter-source-props"]),false),"actual bucket cannot bypass source props prerequisite")
	var hedge_detail_args:=riparian_args+PackedStringArray(["--irish-mapped-hedge-source-detail-review"])
	check(ExperimentalFeatures.effective_requested(&"irish_mapped_hedge_source_detail_review",hedge_detail_args,false),"actual mapped hedge detail prerequisite")
	for blocked in ["--no-irish-mapped-hedge-source-detail-review","--no-irish-mapped-field-pattern-review","--no-irish-living-meadow"]:
		check(not ExperimentalFeatures.effective_requested(&"irish_mapped_hedge_source_detail_review",hedge_detail_args+PackedStringArray([blocked]),false),"hedge detail explicit OFF "+blocked)
	for pair:Array in [[&"irish_riparian_near_pond_review","--irish-riparian-near-pond-review","--no-irish-riparian-near-pond-review"],[&"irish_riparian_dense_margin_review","--irish-riparian-dense-margin-review","--no-irish-riparian-dense-margin-review"]]:
		var wet_source_args:=riparian_args+PackedStringArray([pair[1]])
		check(ExperimentalFeatures.effective_requested(pair[0],wet_source_args,false),"actual physical riparian source prerequisite "+String(pair[0]))
		for blocked in [pair[2],"--no-irish-actual-riparian-margin-review","--no-irish-mapped-field-pattern-review","--no-irish-living-meadow"]:
			check(not ExperimentalFeatures.effective_requested(pair[0],wet_source_args+PackedStringArray([blocked]),false),"riparian explicit OFF "+String(pair[0])+" "+String(blocked))
	for blocked in ["--no-irish-actual-riparian-margin-review","--no-irish-mapped-field-pattern-review","--no-irish-living-meadow"]:check(not ExperimentalFeatures.effective_requested(&"irish_actual_riparian_margin_review",riparian_args+PackedStringArray([blocked]),false),"explicit negative riparian or prerequisite "+blocked)
	for blocked in ["--no-irish-meadow-bank-surface-review","--no-irish-meadow-wetbed-review","--no-irish-meadow-natural-banks"]:check(not ExperimentalFeatures.effective_requested(&"irish_meadow_bank_surface_review",wetbank_args+PackedStringArray([blocked]),false),"explicit negative damp bank or prerequisite "+blocked)
	check(not ExperimentalFeatures.effective_requested(&"irish_meadow_water_optics_review",PackedStringArray(["--irish-meadow-water-optics-review","--irish-meadow-water-art","--irish-meadow-wetbed-review","--irish-opening-habitat-review","--irish-rolling-meadows","--irish-meadow-render-lod-review","--no-irish-meadow-water-art"]),false),"negative dependency blocks irish_meadow_water_optics_review: irish-meadow-water-art")
	check(not ExperimentalFeatures.effective_requested(&"irish_meadow_water_optics_review",PackedStringArray(["--irish-meadow-water-optics-review","--irish-meadow-water-art","--irish-meadow-wetbed-review","--irish-opening-habitat-review","--irish-rolling-meadows","--irish-meadow-render-lod-review","--no-irish-meadow-wetbed-review"]),false),"negative dependency blocks irish_meadow_water_optics_review: irish-meadow-wetbed-review")
	check(not ExperimentalFeatures.effective_requested(&"irish_meadow_water_optics_review",PackedStringArray(["--irish-meadow-water-optics-review","--irish-meadow-water-art","--irish-meadow-wetbed-review","--irish-opening-habitat-review","--irish-rolling-meadows","--irish-meadow-render-lod-review","--no-irish-rolling-meadows"]),false),"negative dependency blocks irish_meadow_water_optics_review: irish-rolling-meadows")
	check(ExperimentalFeatures.effective_requested(&"irish_opengrass_art_calibration",PackedStringArray(["--irish-opengrass-art-calibration","--irish-opengrass-renderer","--irish-living-meadow"]),false),"actual full source grass prerequisites irish_opengrass_art_calibration")
	check(not ExperimentalFeatures.effective_requested(&"irish_opengrass_art_calibration",PackedStringArray(["--irish-opengrass-art-calibration","--irish-opengrass-renderer","--irish-living-meadow","--no-irish-living-meadow"]),false),"negative deepest grass prerequisite irish_opengrass_art_calibration")
	check(not ExperimentalFeatures.effective_requested(&"irish_opengrass_art_calibration",PackedStringArray(["--irish-opengrass-art-calibration","--irish-opengrass-renderer","--irish-living-meadow","--no-irish-opengrass-renderer"]),false),"negative grass renderer prerequisite irish_opengrass_art_calibration")
	check(ExperimentalFeatures.effective_requested(&"irish_opengrass_contact_calibration",PackedStringArray(["--irish-opengrass-contact-calibration","--irish-opengrass-renderer","--irish-living-meadow"]),false),"actual full source grass prerequisites irish_opengrass_contact_calibration")
	check(not ExperimentalFeatures.effective_requested(&"irish_opengrass_contact_calibration",PackedStringArray(["--irish-opengrass-contact-calibration","--irish-opengrass-renderer","--irish-living-meadow","--no-irish-living-meadow"]),false),"negative deepest grass prerequisite irish_opengrass_contact_calibration")
	check(not ExperimentalFeatures.effective_requested(&"irish_opengrass_contact_calibration",PackedStringArray(["--irish-opengrass-contact-calibration","--irish-opengrass-renderer","--irish-living-meadow","--no-irish-opengrass-renderer"]),false),"negative grass renderer prerequisite irish_opengrass_contact_calibration")
	check(ExperimentalFeatures.requested(&"proton_scatter_bake",PackedStringArray(["--scatter-live","--scatter-baked=custom.res"]),false)==false,"historical explicit live-scatter flag wins")
	check(ExperimentalFeatures.requested(&"voxel_native",PackedStringArray(["--voxel-runtime-qa","--voxel-fallback"]),false)==false,"historical explicit baked voxel fallback wins")
	check(ExperimentalFeatures.requested(&"terrain3d_swiss",PackedStringArray(["--swiss-terrain3d"]),false),"historical explicit Swiss Terrain3D request preserved even without preferences")
	check(ExperimentalFeatures.requested(&"standalone_daylight",PackedStringArray(["--capture-mode"]),true)==false,"capture mode ignores persisted optional settings")
	check(not ExperimentalFeatures.effective_requested(&"irish_meadow_distance_habitat_review",PackedStringArray(["--irish-meadow-distance-habitat-review"]),false),"distance habitat cannot bypass its source atlas prerequisite")
	check(ExperimentalFeatures.effective_requested(&"irish_meadow_distance_habitat_review",PackedStringArray(["--irish-meadow-habitat-art","--irish-meadow-distance-habitat-review"]),false),"distance habitat active with exact source habitat")
	check(not ExperimentalFeatures.effective_requested(&"irish_meadow_distance_habitat_review",PackedStringArray(["--irish-meadow-habitat-art","--no-irish-meadow-habitat-art","--irish-meadow-distance-habitat-review"]),false),"source habitat explicit negative blocks distance art")
	check(not ExperimentalFeatures.effective_requested(&"irish_starter_source_props",PackedStringArray(["--irish-starter-source-props"]),false),"source props cannot bypass yielding starter prerequisite")
	check(ExperimentalFeatures.effective_requested(&"irish_starter_source_props",PackedStringArray(["--irish-starter-source-props","--irish-yielding-props-review"]),false),"both exact source prop and yielding flags select dependent tier")
	check(not ExperimentalFeatures.effective_requested(&"irish_starter_source_props",PackedStringArray(["--irish-starter-source-props","--irish-yielding-props-review","--no-irish-yielding-props-review"]),false),"explicit negative yielding prerequisite wins")
	check(not ExperimentalFeatures.effective_requested(&"irish_pasture_render_detail",PackedStringArray(["--irish-pasture-render-detail","--irish-lush-pasture"]),false),"close pasture detail cannot bypass living meadow")
	check(ExperimentalFeatures.effective_requested(&"irish_pasture_render_detail",PackedStringArray(["--irish-pasture-render-detail","--irish-lush-pasture","--irish-living-meadow","--no-irish-broad-field-habitat"]),false),"source detail independent from broad field opt-out")
	check(not ExperimentalFeatures.effective_requested(&"irish_pasture_render_detail",PackedStringArray(["--irish-pasture-render-detail","--irish-lush-pasture","--irish-living-meadow","--no-irish-lush-pasture"]),false),"negative source pasture disables dependent detail")
	check(not ExperimentalFeatures.effective_requested(&"irish_pasture_render_detail",PackedStringArray(["--irish-pasture-render-detail","--irish-lush-pasture","--irish-living-meadow","--no-irish-living-meadow"]),false),"negative deepest living dependency disables detail")
	check(not ExperimentalFeatures.effective_requested(&"irish_broad_field_habitat",PackedStringArray(["--irish-broad-field-habitat","--irish-habitat-mosaic"]),false),"broad field transitive prerequisite cannot bypass Living Meadow")
	check(ExperimentalFeatures.effective_requested(&"irish_broad_field_habitat",PackedStringArray(["--irish-broad-field-habitat","--irish-habitat-mosaic","--irish-living-meadow"]),false),"all broad field prerequisites explicitly enabled")
	check(not ExperimentalFeatures.effective_requested(&"irish_broad_field_habitat",PackedStringArray(["--irish-broad-field-habitat","--irish-habitat-mosaic","--irish-living-meadow","--no-irish-living-meadow"]),false),"negative deepest living dependency disables broad field")
	check(not ExperimentalFeatures.effective_requested(&"irish_broad_field_habitat",PackedStringArray(["--irish-broad-field-habitat","--irish-habitat-mosaic","--irish-living-meadow","--no-irish-habitat-mosaic"]),false),"negative mosaic disables broad field")
	check(not ExperimentalFeatures.effective_requested(&"material_shard_tier",PackedStringArray(["--material-shard-tier"]),false),"fragment tier cannot bypass its source atlas prerequisite")
	check(ExperimentalFeatures.effective_requested(&"material_shard_tier",PackedStringArray(["--material-shard-tier","--surface-fx-textured"]),false),"both explicit material and source atlas flags select the real tier")
	check(not ExperimentalFeatures.effective_requested(&"material_shard_tier",PackedStringArray(["--material-shard-tier","--surface-fx-textured","--no-surface-fx-textured"]),false),"negative source atlas flag disables dependent material tier")
	check(not ExperimentalFeatures.effective_requested(&"material_shard_tier",PackedStringArray(["--material-shard-tier","--surface-fx-textured","--legacy-decorative-contact-mesh"]),false),"existing legacy impact opt-out disables dependent material tier")
	check(not ExperimentalFeatures.requested(&"real_carton_material",PackedStringArray(["--real-carton-material","--no-real-carton-material"]),false),"carton explicit negative wins")
	check(not ExperimentalFeatures.requested(&"stable_regional_ground_stream",PackedStringArray(["--stable-regional-ground-stream","--legacy-ground-stream"]),false),"existing legacy ground stream wins")
	check(not ExperimentalFeatures.requested(&"hud_motion_review",PackedStringArray(["--hud-motion-review","--no-hud-motion-review"]),false),"HUD explicit negative wins")
	if phase=="baseline-caldera":
		await actual_caldera(false,"voxel_tools_native");finish();return
	if phase=="candidate-caldera":
		await actual_caldera(true,"baked_voxel_tools_fallback");finish();return
	if phase=="caldera-render":
		await actual_caldera(false,"baked_voxel_tools_fallback");finish();return
	if phase=="swiss":
		var g=await scene("res://scenes/swiss_nextgen_stage.tscn")
		check(g.state=="LOCKED" and not DeveloperSandboxSession.enabled,"fresh actual Swiss scenery preview grants no career unlock or fake tire")
		var bridge=g.terrain3d_visual
		check(not is_instance_valid(bridge) and not ExperimentalFeatures.runtime_requested(&"terrain3d_swiss"),"held unsafe Terrain3D switch retains original actual Swiss terrain in native scene")
		var calibrated:=0;var scans:=0
		# Exercise the actual target stream at a genuine existing registered
		# rock site, without spawning/upgrading a career tire or awarding score.
		var selected:Dictionary={};var nearest:=INF
		var summit:Vector3=g.world.summit_position()
		for sites in g.targets.placements.values():
			for spec in sites:
				if spec.get("category","")!="rock":continue
				var q:Vector2=spec.position
				var distance:=q.distance_squared_to(Vector2(summit.x,summit.z))
				if distance<nearest:nearest=distance;selected=spec
		check(not selected.is_empty(),"actual registered Swiss rock source site exists")
		if not selected.is_empty():
			var q:Vector2=selected.position
			g.targets.sync(Vector3(q.x,g.world.height(q.x,q.y),q.y));await frames(3)
		for en in g.find_children("*","WorldEnvironment",true,false):calibrated+=int(en.has_meta(DesktopVisualQuality.SURVEYED_META))
		for body in g.find_children("*","RigidBody3D",true,false):scans+=int(body.has_meta("scan_asset"))
		check(calibrated>0,"actual Swiss surveyed native lighting installed")
		check(scans>0 and g.stage_score==0,"actual Swiss representative photogrammetry bodies carry genuine hull metadata, no score or career grant")
		print("EXPERIMENTAL ACTUAL SWISS ",JSON.stringify({"bridge":bridge.snapshot() if is_instance_valid(bridge) else {},"calibrated_environments":calibrated,"actual_scans":scans}))
		await snap("native-swiss-feature-backends");finish();return
	if phase=="everest":
		var g=await scene("res://scenes/everest_nextgen_stage.tscn")
		check(g.state=="LOCKED" and not DeveloperSandboxSession.enabled,"fresh actual Everest scenery preview grants no career unlock or fake tire")
		check(g.world.survey_relief_visual and g.world.visual_material.get_shader_parameter("survey_relief_visual")==true,"actual Everest stage binds true surveyed relief material and finer distant mesh")
		var calibrated:=0
		for en in g.find_children("*","WorldEnvironment",true,false):calibrated+=int(en.has_meta(DesktopVisualQuality.SURVEYED_META))
		check(calibrated>0,"actual Everest surveyed native lighting installed")
		await snap("native-everest-relief");finish();return
	if phase=="trial":
		var trial=await scene("res://scenes/dizzy_derby.tscn")
		var candidate:=0;var aligned:=0
		for en in trial.find_children("*","WorldEnvironment",true,false):
			candidate+=int(bool(en.get_meta("standalone_lighting_candidate",false)))
			aligned+=int(bool(en.get_meta("standalone_lighting_hdr_aligned",false)))
		check(candidate>0 and aligned>0,"actual Derby environment uses existing source HDR sun alignment")
		await snap("native-standalone-lighting");finish();return
	var game=await scene(ProjectSettings.get_setting("application/run/main_scene"))
	var before_hash:=career_hash();var before_score:int=game.stage_score;var before_shots:int=game.shots
	var before_world:int=game.world.get_instance_id();var before_tire:Vector3=game.tire.position
	check(is_instance_valid(game.world.irish_meadow),"actual Irish meadow backend exists in real public campaign")
	var baked:bool=game.world.irish_meadow.baked_plan!=null
	var st:Dictionary=p.experimental_snapshot()
	print("EXPERIMENTAL ACTUAL ENTRY ",JSON.stringify({"phase":phase,"features":st,"actual_meadow_baked":baked,"actual_meadow_layout":game.world.irish_meadow.baked_plan.layout_backend if baked else "live_placement"}))
	if phase=="configure":
		check(baked,"existing actual default baked meadow is active")
		check(not SurfaceParticleAtlas.enabled() and not MaterialShardFX.enabled() and not HUDMotionReview.active() and not CartonSurfaceArt.enabled(),"real new visual adapters keep old defaults")
		check(p.experimental_snapshot().material_shard_tier.dependency_blocked and not p.experimental_snapshot().material_shard_tier.available,"fragment control initially blocked by disabled source atlas")
		await open_experiments(p);await snap("native-experiments-defaults")
		for spec in ExperimentalFeatures.definitions():
			var id:=String(spec.id)
			var item:CheckButton=p.experimental_controls[id]
			if spec.support==ExperimentalFeatures.Support.TERRAIN3D:
				check(item.disabled and not p.experimental_snapshot()[id].available and p.experimental_snapshot()[id].reason.contains("stability"),"actual installed but unverified native renderer visibly held "+id)
				p.experimental_scroll.ensure_control_visible(item);await frames(3);await click(item)
				check(not p.experimental_values[id],"actual disabled native backend cannot be selected "+id)
				continue
			check(not item.disabled,"actual installed native feature available "+id)
			if item.disabled:continue
			p.experimental_scroll.ensure_control_visible(item);await frames(4)
			await click(item)
			var d:Dictionary=p.experimental_snapshot()[id]
			check(d.saved==(not spec.default_on) and d.session_requested==spec.default_on and d.pending_restart,"actual UI change persisted, current runtime unchanged "+id)
		await snap("native-experiments-pending")
		# Escape returns to Settings rather than destroying current session.
		await key(KEY_ESCAPE);check(p.panel.visible and not p.experimental_visible and paused,"Escape returns from experimental subpage to Settings")
		await key(KEY_ESCAPE);check(not p.panel.visible and not paused,"second Escape resumes same exact public game")
		check(game.world.get_instance_id()==before_world and game.tire.position.distance_to(before_tire)<.1 and game.stage_score==before_score and game.shots==before_shots and game.world.irish_meadow.baked_plan!=null,"pending settings do not rebuild game or alter live tire/score/shots")
		check(career_hash()==before_hash,"actual career save bytes unchanged by settings interaction")
		var c:=ConfigFile.new();check(c.load("user://tirechaos-settings.cfg")==OK and c.get_value("settings","master",0.)==.65 and c.get_value("experimental","terrain3d_swiss",true)==false and c.get_value("experimental","proton_scatter_bake",true)==false,"locally persisted actual ConfigFile separate experimental section")
	elif phase=="verify":
		check(not baked and not st.proton_scatter_bake.session_requested,"actual restart activates live meadow instead of baked backend")
		for spec in ExperimentalFeatures.definitions():
			var d:Dictionary=st[String(spec.id)]
			if spec.support==ExperimentalFeatures.Support.TERRAIN3D:
				check(not d.available and not d.saved and not d.session_requested,"held native backend stays disabled after restart "+String(spec.id))
			else:check(d.saved==(not spec.default_on) and d.session_requested==d.saved and not d.pending_restart,"actual startup reapplies saved native feature "+String(spec.id))
		check(SurfaceParticleAtlas.enabled() and MaterialShardFX.enabled() and HUDMotionReview.active() and CartonSurfaceArt.enabled(),"actual startup adapters honor persisted choices")
		check(game.hud_art is CinematicHUDArt,"actual game instantiates new cinematic HUD only after restart")
		var contact_grade:=0
		for en in game.world.find_children("*","WorldEnvironment",true,false):
			if en.environment!=null and en.environment.ssao_enabled and absf(en.environment.ssao_intensity-1.5)<.01:contact_grade+=1
		check(contact_grade>0,"actual Forward+ Irish contact-grade environment active")
		await open_experiments(p);await snap("native-experiments-applied")
		await click(p.experimental_back);await key(KEY_ESCAPE)
		check(career_hash()==before_hash,"opening and closing applied settings does not touch career save")
	elif phase=="avalanche":
		var nav:=root.get_node("ModeNavigation")
		await key(KEY_F8)
		check(nav.hub.visible,"actual F8 opens public universal mode selection")
		var card:Button=nav.hub.cards[1];nav.hub.scroll.ensure_control_visible(card);await frames(4)
		await click(card)
		for i in 180:
			if current_scene is AvalancheGame:break
			await process_frame
		await frames(5)
		var storm:=current_scene as AvalancheGame
		check(is_instance_valid(storm),"actual public Avalanche card changes mode")
		# Real OptionButton signal, same public selection handler; no pose or score injection.
		storm.map_menu.select(2);storm.map_menu.item_selected.emit(2);await frames(5)
		check(storm.summit_active() and storm.field_x()-storm.launch_x()==1390.0,"actual selected Mountain Storm uses long Summit terrain backend")
		print("EXPERIMENTAL ACTUAL AVALANCHE ",storm.summit_active()," course_m=",storm.field_x()-storm.launch_x())
		await snap("native-summit-avalanche")
	elif phase=="reset":
		check(not baked,"pre-reset actual configured live meadow still active")
		await open_experiments(p);await click(p.experimental_reset)
		check(p.experimental_values==ExperimentalFeatures.defaults() and p.values.master==.65,"actual experiments-only reset keeps ordinary volume unchanged")
		check(not ExperimentalFeatures.runtime_requested(&"proton_scatter_bake"),"reset is pending, does not mutate live backend")
		check(SurfaceParticleAtlas.enabled() and MaterialShardFX.enabled() and p.experimental_snapshot().material_shard_tier.dependency_blocked,"reset preserves active effects until restart while next fragment request is blocked")
		check(career_hash()==before_hash,"experiment reset preserves actual career save")
		await snap("native-experiments-reset-pending")
	elif phase=="defaults":
		check(baked and p.experimental_values==ExperimentalFeatures.defaults(),"actual next startup restores prior safe baked/default world behaviour")
		for spec in ExperimentalFeatures.definitions():check(ExperimentalFeatures.runtime_requested(spec.id)==spec.default_on,"restored actual native default "+String(spec.id))
	elif phase=="override":
		check(not baked and st.proton_scatter_bake.cli_locked and st.avalanche_summit.cli_locked and st.avalanche_summit.session_requested,"actual explicit CLI wins saved defaults and retains backend")
		await open_experiments(p)
		check(p.experimental_controls.proton_scatter_bake.disabled and p.experimental_controls.avalanche_summit.disabled,"actual UI shows locked CLI choices")
	finish()
