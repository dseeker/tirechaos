extends SceneTree
# Actual isolated native settings/startup and lightweight physical contact
# checks. Rendered native and actual exported browser visuals are separate.
const IDS:=["surface_fx_textured","material_shard_tier","stable_regional_ground_stream"]
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func ticks(n:int)->void:
	for i in n:await physics_frame
func career_hash()->String:
	return FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else ""
func adapters()->Array:
	return [SurfaceParticleAtlas.enabled(),MaterialShardFX.enabled(),ExperimentalFeatures.runtime_requested(&"stable_regional_ground_stream")]
func run()->void:
	var arm:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--visual-defaults-arm="):arm=arg.trim_prefix("--visual-defaults-arm=")
	await process_frame
	var settings:=root.get_node("PlayerSettings")
	var st:Dictionary=settings.experimental_snapshot()
	var saved:Array=[]
	for id in IDS:saved.append(st[id].saved)
	var expected_saved:Array=[true,true,true]
	var expected_active:Array=[true,true,true]
	if arm=="saved-off":expected_saved=[false,false,false];expected_active=[false,false,false]
	if arm=="partial":expected_saved=[false,true,true];expected_active=[false,false,true]
	if arm in ["negative","baseline"]:expected_active=[false,false,false]
	if arm=="fine-only":expected_active=[true,false,true]
	check(ExperimentalFeatures.definitions().size()==15 and IDS.all(func(id):return ExperimentalFeatures.defaults()[id]),"only the three intended existing visual defaults are ON")
	check(saved==expected_saved and adapters()==expected_active,"actual startup preserves every explicit saved choice and effective dependency")
	var old:Dictionary=ExperimentalFeatures.defaults()
	old.surface_fx_textured=false;old.material_shard_tier=false;old.stable_regional_ground_stream=false
	check(ExperimentalFeatures.merge_saved(old,{"hud_motion_review":true}).surface_fx_textured==false and ExperimentalFeatures.merge_saved(old,{"material_shard_tier":"bad"}).material_shard_tier==false,"partial newer journal cannot synthesize ON over a valid saved OFF")
	check(ExperimentalFeatures.merge_saved(old,{"material_shard_tier":true}).material_shard_tier and not ExperimentalFeatures.merge_saved(old,{"material_shard_tier":true}).surface_fx_textured,"partial supplied valid bool merges individually, not a blanket default reset")
	check(ExperimentalFeatures.requested(&"surface_fx_textured",PackedStringArray(["--capture-mode"]),false) and not ExperimentalFeatures.requested(&"surface_fx_textured",PackedStringArray(["--baseline-world-preview"]),false),"ordinary capture tests new production default; only explicit baseline retains legacy")
	check(not ExperimentalFeatures.effective_requested(&"material_shard_tier",PackedStringArray(["--material-shard-tier","--no-surface-fx-textured"]),false) and not ExperimentalFeatures.requested(&"stable_regional_ground_stream",PackedStringArray(["--stable-regional-ground-stream","--legacy-ground-stream"]),false),"explicit negatives and actual prerequisite always win")
	if arm=="partial":
		check(st.material_shard_tier.dependency_blocked and settings.experimental_controls.material_shard_tier.disabled and settings.experimental_controls.material_shard_tier.button_pressed,"saved fragment ON visibly retained while source OFF blocks dependent")
		check(settings.set_experimental_value("surface_fx_textured",true) and settings.experimental_snapshot().material_shard_tier.next_effective and not MaterialShardFX.enabled(),"pending source ON restores dependent next startup only")
	var before_hash:=career_hash()
	if arm=="fresh":
		change_scene_to_file("res://scenes/descent_next_gen.tscn");await scene_changed;await ticks(8)
		var game:Node=current_scene
		var ecology:RegionalGroundEcology=game.world.regional_upland_landscape.ground_ecology
		var snapshot:Dictionary=ecology.snapshot()
		check(ecology.stable_stream and snapshot.total_instances>0 and snapshot.total_instances<=4200 and snapshot.total_triangles<=590000 and snapshot.blocked_near==0,"actual ordinary authored Irish ground uses real stable roots within low-tier caps")
		check(game.state=="READY" and game.shots==5 and game.stage_score==0,"fresh ordinary career starts clean")
		game.launch()
		for i in 650:
			await physics_frame
			if game.state!="RUNNING":break
		var contact:Dictionary=game.terrain_fx.textured_snapshot()
		check(game.distance>0 and int(contact.get("positive_solver_ticks",0))>0 and int(contact.get("emitted_dust",0))>0,"actual normal physical terrain contact creates source-driven fine particle events")
		var same_world:int=game.world.get_instance_id()
		var same_shots:int=game.shots
		var same_score:int=game.stage_score
		var same_tire:Vector3=game.tire.position
		# This is a settings transaction, not a simulated press of an impact.
		check(settings.set_experimental_value("material_shard_tier",false) and settings.set_experimental_value("surface_fx_textured",false) and settings.set_experimental_value("stable_regional_ground_stream",false),"actual saved explicit opt-outs persist")
		check(adapters()==[true,true,true] and ecology.stable_stream and game.world.get_instance_id()==same_world and game.tire.position==same_tire and game.shots==same_shots and game.stage_score==same_score,"actual preference changes never rebuild or mutate live physical run")
		check(settings.experimental_persistence_snapshot().config_matches_preferences,"actual ConfigFile records valid explicit OFF")
	elif arm=="saved-off":
		settings.restore_experimental_defaults()
		check(adapters()==[false,false,false] and IDS.all(func(id):return settings.experimental_snapshot()[id].saved and settings.experimental_snapshot()[id].pending_restart),"reset chooses new defaults only for next startup")
	elif arm in ["negative","baseline","fine-only","capture-default"]:
		check(st.surface_fx_textured.cli_locked or arm=="fine-only","explicit source or capture/baseline lock visible")
	check(career_hash()==before_hash,"isolated settings and source checks do not change career save")
	print("VISUAL DEFAULTS STARTUP QA ",checks," assertions, ",failures," failures arm=",arm)
	quit(failures)

