extends SceneTree
# Combined actual registry user controls; does not replace full optional-addon
# configure or actual gameplay/renderer gates.
const KEYS:Array[StringName]=[&"menu_destination_brief",&"creator_camera_handoff",&"swiss_impact_orbit",&"tire_height_r8_review",&"lake_impact_uniform_reuse",&"resisted_impact_foley"]
const ALL:Array[String]=["proton_scatter_bake","avalanche_summit","terrain3d_swiss","terrain3d_caldera","voxel_native","photogrammetry_detail","everest_survey_relief","surveyed_cinema_lighting","standalone_daylight","outdoor_contact_grade","surface_fx_textured","resisted_impact_foley","material_shard_tier","stable_regional_ground_stream","hud_motion_review","real_carton_material","career_launch_instrument","career_stock_compact_ready","trial_run_hud_review","ring_compact_loft_hud","menu_destination_brief","creator_camera_handoff","swiss_impact_orbit","tire_height_r8_review","lake_impact_uniform_reuse"]
const PREF:="user://tirechaos-settings.cfg"
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func ck(label:String,ok:bool)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func frames(n:=3)->void:
	for i in n:await process_frame
func key(k:Key)->void:
	for down in [true,false]:
		var e:=InputEventKey.new();e.keycode=k;e.physical_keycode=k;e.pressed=down;root.push_input(e,true)
		await frames(2)
func click(c:Control)->void:
	ck("actual visible original control "+str(c.name),is_instance_valid(c) and c.is_visible_in_tree() and c.get_global_rect().size.x>0.0 and c.get_global_rect().size.y>0.0)
	var pos:=c.get_global_rect().get_center()
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=pos;e.global_position=pos;e.pressed=down;root.push_input(e,true)
		await frames(3)
func digest(path:String)->String:return FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "missing"
func others(p:Node)->Dictionary:
	var d:Dictionary=p.experimental_values.duplicate(true)
	for k in KEYS:d.erase(String(k))
	return d
func run()->void:
	var phase:=OS.get_environment("P1_REGISTRY_QA_PHASE")
	if OS.get_environment("P1_REGISTRY_QA_ISOLATED")!="1" or not OS.get_environment("XDG_DATA_HOME").contains("p1-registry-qa") or phase not in ["fresh","on","negative","disable","off","positive"]:
		printerr("disposable known combined P1 registry phase required");quit(2);return
	var args:=OS.get_cmdline_user_args()
	if "--capture-mode" in args or "--baseline-world-preview" in args:quit(2);return
	var p:=root.get_node("PlayerSettings")
	var save_before:=digest(CareerProgress.SAVE_PATH)
	var settings_before:=digest(PREF)
	var ordinary:Dictionary=p.values.duplicate(true)
	var prior_other:=others(p)
	var defaults:=ExperimentalFeatures.defaults()
	ck("actual exact 25 native registry identities",defaults.size()==25 and defaults.keys()==ALL and p.experimental_values.keys()==ALL)
	ck("actual native quality and solver defaults unchanged",Engine.physics_ticks_per_second==120 and p.values.quality==2)
	var expected_saved:=phase in ["on","negative","disable"]
	var expected_runtime:=phase in ["on","disable","positive"]
	var locked:=phase in ["negative","positive"]
	for id in KEYS:
		var spec:=ExperimentalFeatures.find(id)
		var status:Dictionary=ExperimentalFeatures.status(id,p.experimental_values)
		ck("actual original default OFF and explicit negative "+String(id),spec!=null and not spec.default_on and not ExperimentalFeatures.requested(id,PackedStringArray([spec.positive[0],spec.negative[0]]),false))
		ck("actual startup saved/active/available and CLI lock "+String(id),status.available and status.saved==expected_saved and status.runtime_effective==expected_runtime and status.cli_locked==locked and p.experimental_controls.has(String(id)))
	ck("actual original runtime efficiency backend selection",CareerTireArt._height_r8_review_requested()==expected_runtime and LakeImpactUniformsReview.enabled()==expected_runtime)
	if phase in ["fresh","negative","disable","positive"]:
		var err:=change_scene_to_file("res://scenes/tire_lab.tscn")
		ck("actual public Lab scene entered",err==OK)
		if err!=OK:quit(3);return
		await scene_changed;await frames(5)
		var original:=current_scene
		var nav:=root.get_node("ModeNavigation")
		ck("actual original mode Hub adapter",nav.hub.destination_brief_review==expected_runtime)
		await key(KEY_F12);ck("actual public Settings opens and pauses",p.panel.visible and paused)
		await click(p.experimental_button);ck("actual original Experimental controls visible",p.experimental_visible and p.experimental_column.visible)
		for id in KEYS:
			var item:CheckButton=p.experimental_controls[String(id)]
			# QA scroll exposure only, not a claim of raw scroll UX.
			p.experimental_scroll.ensure_control_visible(item);await frames(5)
			ck("actual original fully visible checkbox "+String(id),p.experimental_scroll.get_global_rect().encloses(item.get_global_rect()) and item.disabled==locked)
			await click(item)
			var d:Dictionary=ExperimentalFeatures.status(id,p.experimental_values)
			var want:=expected_saved if locked else phase=="fresh"
			ck("actual saved choice/pending/runtime relationship "+String(id),d.saved==want and d.runtime_effective==expected_runtime and (d.cli_locked==locked) and (locked or d.pending_restart))
			var cfg:=ConfigFile.new()
			ck("actual original ConfigFile choice "+String(id),cfg.load(PREF)==OK and cfg.get_value("experimental",String(id),null)==want)
		await key(KEY_ESCAPE);ck("actual returns from experiments",p.panel.visible and not p.experimental_visible and paused)
		await key(KEY_ESCAPE);ck("actual original scene resumes",not p.panel.visible and not paused and current_scene==original)
	else:
		for id in KEYS:
			var d:Dictionary=ExperimentalFeatures.status(id,p.experimental_values)
			ck("actual saved restart applies with no pending "+String(id),d.saved==d.runtime_effective and not d.pending_restart)
	ck("actual unrelated settings and old registry values unchanged",p.values==ordinary and others(p)==prior_other)
	ck("actual career bytes unchanged",digest(CareerProgress.SAVE_PATH)==save_before)
	var after:=digest(PREF)
	if locked or phase in ["on","off"]:ck("actual restart/locked clicks do not rewrite settings",after==settings_before)
	var state:Dictionary=p.experimental_snapshot()
	var f:=FileAccess.open("user://combined-p1-registry-"+phase+".json",FileAccess.WRITE)
	if f==null:quit(4);return
	f.store_string(JSON.stringify({"phase":phase,"checks":checks,"failures":bad,"expected_saved_at_start":expected_saved,"expected_runtime":expected_runtime,"settings_before":settings_before,"settings_after":after,"career_before":save_before,"career_after":digest(CareerProgress.SAVE_PATH),"quality":p.values.quality,"physics_hz":Engine.physics_ticks_per_second,"features":state,"original_other_registry_preserved":others(p)==prior_other,"full_optional_addon_gate_replaced":false,"actual_web_or_raster_claim":false}));f.close();quit(0 if bad==0 else 1)
