extends SceneTree
# Real public startup and actual Settings controls. Each phase is a separate
# process sharing only its isolated normal preference profile.
const KEYS:Array[StringName]=[&"bowling_rack_coherence_review",&"speed_intentional_launch_review",&"derby_varied_terrain_review",&"derby_safe_time_review",&"ring_landing_goal_review",&"artist_chain_goals_review"]
const ORIGINAL:Array[StringName]=[&"proton_scatter_bake",&"avalanche_summit",&"terrain3d_swiss",&"terrain3d_caldera",&"voxel_native",&"photogrammetry_detail",&"everest_survey_relief",&"surveyed_cinema_lighting",&"standalone_daylight",&"outdoor_contact_grade",&"surface_fx_textured",&"material_shard_tier",&"stable_regional_ground_stream",&"hud_motion_review",&"real_carton_material"]
var checks:=0
var failures:=0
var phase:="configure"
var p:Node
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok)
	print(("PASS " if ok else "FAIL ")+label)
func frames(n:=3)->void:
	for i in n:await process_frame
func key(code:Key)->void:
	var e:=InputEventKey.new();e.keycode=code;e.pressed=true;root.push_input(e,true)
	await frames(2);e=InputEventKey.new();e.keycode=code;root.push_input(e,true);await frames(2)
func click(c:Control)->void:
	check(is_instance_valid(c) and c.is_visible_in_tree() and c.get_global_rect().size.x>0.,"actual visible control "+str(c.name))
	var q:=c.get_global_rect().get_center()
	var m:=InputEventMouseMotion.new();m.position=q;m.global_position=q;root.push_input(m,true)
	var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=q;e.global_position=q;e.pressed=true;root.push_input(e,true)
	await frames(2);e=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=q;e.global_position=q;root.push_input(e,true);await frames(3)
func file_hash(path:String)->String:return FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "absent"
func actual_flags()->Array[bool]:
	return [BowlingRackCoherence.enabled(),SpeedIntentionalLaunch.enabled(),DerbyVariedTerrain.enabled(),DerbySafeTime.enabled(),RingLandingGoal.enabled(),ArtistChainGoals.enabled()]
func open()->void:
	await key(KEY_F12);check(p.panel.visible and paused,"actual F12 opens settings")
	await click(p.experimental_button);check(p.experimental_visible and p.experimental_column.visible,"actual Experimental Features subpage")
func change(key_id:StringName,value:bool)->void:
	var c:CheckButton=p.experimental_controls[String(key_id)]
	p.experimental_scroll.ensure_control_visible(c);await frames(4)
	check(not c.disabled and p.experimental_scroll.get_global_rect().has_point(c.get_global_rect().get_center()),"actual reachable practice toggle "+String(key_id))
	await click(c)
	check(p.experimental_snapshot()[String(key_id)].saved==value,"actual preference saved "+String(key_id))
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mini-registry-phase="):phase=arg.trim_prefix("--mini-registry-phase=")
	p=root.get_node("PlayerSettings")
	var expected:Array[StringName]=ORIGINAL.duplicate();expected.append_array(KEYS)
	var actual:Array[StringName]=[]
	for d in ExperimentalFeatures.definitions():actual.append(d.id)
	check(actual==expected and p.experimental_values.size()==21,"exact ordered original 15 plus six practice IDs")
	for id in KEYS:
		var d:=ExperimentalFeatures.find(id);var pos:=d.positive[0];var neg:=d.negative[0]
		check(not d.default_on and d.detail.contains("no local records"),"default off and honest practice scope "+String(id))
		check(ExperimentalFeatures.mini_review_override(id,[],false,false)==null and ExperimentalFeatures.mini_review_override(id,[pos],false,false)==true and ExperimentalFeatures.mini_review_override(id,[pos,neg],false,false)==false,"explicit CLI precedence "+String(id))
		check(ExperimentalFeatures.mini_review_override(id,[],true,false)==true and ExperimentalFeatures.mini_review_override(id,[pos],true,true)==false and ExperimentalFeatures.mini_review_override(id,[neg],true,false)==false,"existing URL negative wins even CLI positive "+String(id))
	var source_flags:=actual_flags()
	var wanted:Array[bool]=[false,false,false,false,false,false]
	if phase=="active":wanted.fill(true)
	if phase in ["mixed","reset"]:wanted=[true,true,true,false,true,true]
	if phase=="negative":wanted=[false,true,true,true,true,true]
	check(source_flags==wanted,"actual six startup-latched source adapters "+str(source_flags))
	var career_before:=file_hash(CareerProgress.SAVE_PATH)
	var records_before:=file_hash(AdvancedTireTrials.RECORD_PATH)
	var settings_before:Dictionary=p.values.duplicate(true)
	var err:=change_scene_to_file("res://scenes/tire_bowling.tscn");check(err==OK,"actual public Bowling load");await scene_changed;await frames(4)
	var g:=current_scene as TireTrials
	check(g.bowling_coherence_review==wanted[0] and g.choice.recordless()==wanted[0],"actual current Bowling scoped practice and record policy")
	var state_before:=[g.get_instance_id(),g.state,g.round_index,g.roll_index,g.aim,g.power,g.offset]
	await open()
	if phase=="configure":
		for id in KEYS:await change(id,true)
		for id in KEYS:check(p.experimental_snapshot()[String(id)].pending_restart,"actual pending restart "+String(id))
	elif phase=="active":
		await change(&"derby_safe_time_review",false)
		check(p.experimental_snapshot().derby_varied_terrain_review.saved and not p.experimental_snapshot().derby_safe_time_review.saved,"independent Derby choices")
	elif phase=="all-negative":
		for id in KEYS:
			var d:Dictionary=p.experimental_snapshot()[String(id)]
			check(d.cli_locked and d.saved and not d.runtime_effective and p.experimental_controls[String(id)].disabled,"all explicit negatives lock retained ON "+String(id))
	elif phase=="negative":
		var d:Dictionary=p.experimental_snapshot().bowling_rack_coherence_review
		check(d.cli_locked and d.saved and not d.runtime_effective and p.experimental_controls.bowling_rack_coherence_review.disabled,"explicit both CLI negative locks ON saved preference without changing it")
		check(not p.set_experimental_value("bowling_rack_coherence_review",false),"actual locked control cannot overwrite saved ON")
	elif phase=="reset":
		await click(p.experimental_reset)
		for i in KEYS.size():
			var id:=KEYS[i];check(not p.experimental_snapshot()[String(id)].saved and p.experimental_snapshot()[String(id)].pending_restart==wanted[i],"actual reset restores default off with truthful pending "+String(id))
	# Test actual final focus/scroll and real Escape navigation even on phases
	# which do not edit preferences.
	if phase=="all-negative":
		p.experimental_back.grab_focus();await frames(3);check(root.gui_get_focus_owner()==p.experimental_back,"all locked practice controls leave actual Back focus usable")
	else:
		p.experimental_controls.artist_chain_goals_review.grab_focus();await frames(3)
		check(root.gui_get_focus_owner()==p.experimental_controls.artist_chain_goals_review and p.experimental_scroll.get_global_rect().has_point(p.experimental_controls.artist_chain_goals_review.get_global_rect().get_center()),"real final practice row focus and scroll")
	await key(KEY_ESCAPE);check(p.panel.visible and not p.experimental_visible and paused,"actual Escape returns to Settings")
	await key(KEY_ESCAPE);check(not p.panel.visible and not paused,"actual second Escape returns to game")
	check(actual_flags()==source_flags and state_before==[g.get_instance_id(),g.state,g.round_index,g.roll_index,g.aim,g.power,g.offset] and g.bowling_coherence_review==wanted[0],"pending preferences never mutate current scene, risk or launch")
	check(file_hash(CareerProgress.SAVE_PATH)==career_before and file_hash(AdvancedTireTrials.RECORD_PATH)==records_before and p.values==settings_before,"actual career/record bytes and ordinary settings preserved")
	print("MINIGAME REGISTRY NATIVE QA %d assertions, %d failures phase=%s"%[checks,failures,phase]);quit(1 if failures>0 else 0)
