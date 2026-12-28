extends SceneTree
## Actual persistent menu/settings navigation across the seven standalone modes.
## Independent flags are checked on actual reconstructed scenes, not mock state.
var checks:=0
var failures:=0
var nav:Node
var settings:Node
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func key(k:Key)->void:
	var e:=InputEventKey.new();e.keycode=k;e.pressed=true;Input.parse_input_event(e);await process_frame
	e=InputEventKey.new();e.keycode=k;Input.parse_input_event(e);await process_frame
func flags(g:Node)->Dictionary:
	var d:Dictionary={}
	if g is TireTrials:d["bowling"]=g.bowling_coherence_review
	else:
		d={"speed":g.speed_intent_review,"derby_terrain":g.derby_risk_review,"derby_time":g.derby_time_review,"artist":g.artist_goals_review,"ring":g.ring_goal_review}
	return d
func expected(index:int)->Dictionary:
	if index in [2,3]:return {"bowling":index==2 and BowlingRackCoherence.enabled()}
	return {"speed":index==10 and SpeedIntentionalLaunch.enabled(),"derby_terrain":index==6 and DerbyVariedTerrain.enabled(),"derby_time":index==6 and DerbySafeTime.enabled(),"artist":index==9 and ArtistChainGoals.enabled(),"ring":index==7 and RingLandingGoal.enabled()}
func inspect(index:int)->void:
	var g:=current_scene;var f:=flags(g);var on:=true in f.values()
	check(f==expected(index),"actual mode scope and independent selection "+str(index))
	check(g.choice.recordless()==on,"actual scoped record isolation "+str(index))
	check(g.state==0 and g.power==g.power_slider.min_value and g.aim==0 and g.offset==0 and g.timing_hud.is_visible_in_tree() and nav.main_menu_button.is_visible_in_tree(),"actual ready controls and menu visible "+str(index))
	var status_text:String=g.status_label.text
	var guidance_text:=""
	var guidance_visible:=false
	if g is AdvancedTireTrials:
		guidance_text=g.record_label.text;guidance_visible=g.record_label.is_visible_in_tree()
		if f.get("speed",false):check(guidance_visible and guidance_text.contains(SpeedIntentionalLaunch.side(g.stage)),"Speed visible first-gate side guidance before launch")
		if f.get("artist",false):check(guidance_visible and guidance_text.contains(str(ArtistChainGoals.objects(g.stage))) and guidance_text.contains(str(ArtistChainGoals.depth(g.stage))),"Artist visible actual cascade goal before launch")
		if f.get("derby_time",false):check(guidance_visible and guidance_text.contains("SAFE TIME"),"Derby target visible before launch")
		if f.get("ring",false):check(guidance_visible and guidance_text.contains("LAND TO ADVANCE"),"Ring goal visible before launch")
		if index==10 and not on:check(guidance_text=="GATES 0/%d  ·  0.00 SEC  ·  0 M"%g.checkpoints.size(),"ordinary Speed exact old ready text")
		if index==9 and not on:check(guidance_text=="LOCAL BEST %05d   ·   MAX 00 KM/H"%g.best_score,"ordinary Artist exact old ready text")
		if on:check(g.record_label.get_global_rect().end.x<=root.get_visible_rect().end.x+.5,"active header goal within actual viewport")
	print("MINIGAME_NAV_ACTUAL ",JSON.stringify({"mode":index,"flags":f,"recordless":g.choice.recordless(),"power":g.power,"aim":g.aim,"offset":g.offset,"status_text":status_text,"status_visible":g.status_label.is_visible_in_tree(),"guidance":guidance_text,"guidance_visible":guidance_visible}))
	g.timing_hud.set_button.grab_focus();await process_frame
	check(root.gui_get_focus_owner()==g.timing_hud.set_button,"actual ready launch control focus "+str(index))
	var snapshot:=[g.state,g.shot,g.power,g.aim,g.offset]
	await key(KEY_ESCAPE)
	check(paused and nav.pause_panel.visible and root.gui_get_focus_owner()==nav.resume_button,"actual ready pause focus "+str(index))
	await key(KEY_F12)
	check(paused and settings.panel.visible,"actual settings opened from mode "+str(index))
	await key(KEY_ESCAPE)
	check(paused and not settings.panel.visible and nav.pause_panel.visible,"settings back preserves actual pause "+str(index))
	await key(KEY_F8)
	check(paused and nav.hub.visible and not nav.pause_panel.visible,"actual mode selector reached from pause "+str(index))
	nav.hub.cards[index].pressed.emit();await process_frame
	check(current_scene==g and not paused and snapshot==[g.state,g.shot,g.power,g.aim,g.offset],"same mode resumes exact state and controls "+str(index))
func run()->void:
	change_scene_to_file("res://scenes/tire_bowling.tscn");await scene_changed;await process_frame;await process_frame
	nav=root.get_node("ModeNavigation");settings=root.get_node("PlayerSettings")
	for mode in [2,3,6,7,8,9,10]:
		if mode!=2:
			nav.main_menu_button.pressed.emit();check(paused and nav.hub.visible,"actual menu before switch "+str(mode));nav.hub.cards[mode].pressed.emit();await scene_changed;await process_frame;await process_frame
		check(current_scene.scene_file_path==TireModeHub.MODES[mode][4],"actual navigated target "+str(mode));await inspect(mode)
	# Return directly to Ring from Speed and exercise real missed-shot result.
	nav.main_menu_button.pressed.emit();nav.hub.cards[7].pressed.emit();await scene_changed;await process_frame;await process_frame
	var g:=current_scene as AdvancedTireTrials;g.timing_hud.set_button.pressed.emit()
	check(g.state==AdvancedTireTrials.State.RUNNING,"ordinary explicit Ring minimum launch runs from actual menu")
	for i in 2000:
		await physics_frame
		if g.state==AdvancedTireTrials.State.RESULT:break
	check(g.state==AdvancedTireTrials.State.RESULT and not g.last_result.landed,"genuine minimum Ring result")
	var saved:=g.last_result.duplicate(true);await key(KEY_ESCAPE);await key(KEY_F12);await key(KEY_ESCAPE);await key(KEY_F8);await key(KEY_ESCAPE)
	check(current_scene==g and g.state==AdvancedTireTrials.State.RESULT and g.last_result==saved and not paused,"actual result settings/menu round-trip preserves result")
	g.launch_button.pressed.emit();await ticks(4)
	check(g.state==AdvancedTireTrials.State.AIM and g.stage==(0 if RingLandingGoal.enabled() else 1),"actual displayed retry/continue button obeys its independent rule")
	nav.main_menu_button.pressed.emit();nav.hub.cards[2].pressed.emit();await scene_changed;await process_frame;await process_frame
	check(current_scene.scene_file_path=="res://scenes/tire_bowling.tscn" and current_scene.state==0 and not paused,"actual Ring result returns directly to Bowling")
	print("MINIGAME REVIEW NAV QA %d assertions, %d failures"%[checks,failures]);quit(1 if failures else 0)
