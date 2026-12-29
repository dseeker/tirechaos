extends SceneTree
## Actual public Hub/TimingHUD and physical launch route. Real Control bounds,
## source camera projection and synchronous physical reads, no solver writes.
## Native raster/editorial review is still separate.
const MODES=[
	["bowling",2,"res://scenes/tire_bowling.tscn"],
	["curling",3,"res://scenes/tire_curling.tscn"],
	["derby",6,"res://scenes/dizzy_derby.tscn"],
	["ring",7,"res://scenes/ring_toss.tscn"],
	["golf",8,"res://scenes/tire_golf.tscn"],
	["artist",9,"res://scenes/avalanche_artist.tscn"],
	["speed",10,"res://scenes/speed_demon.tscn"]]
const LABELS=["SKATE CAM","FORMATION","CHASE"]
var checks:=0
var bad:=0
var actual:Array[Dictionary]=[]
var expected:=false
var logical_width:=1600
func _initialize()->void:call_deferred("run")
func check(v:bool,s:String)->void:
	checks+=1;bad+=int(not v);print("PASS " if v else "FAIL ",s)
func ticks(n:int)->void:
	for i in n:await physics_frame
func press(g:Node,key:Key)->void:
	var e:=InputEventKey.new();e.keycode=key;e.pressed=true
	g.call("_unhandled_key_input",e)
func body_rows(g:Node)->Array[Dictionary]:
	var list:Array[Dictionary]=[]
	for p in g.find_children("*","RigidBody3D",true,false):
		var b:=p as RigidBody3D
		list.append({"path":str(g.get_path_to(b)),"pose":b.global_transform,"linear":b.linear_velocity,"angular":b.angular_velocity,"freeze":b.freeze,"sleep":b.sleeping})
	list.sort_custom(func(a:Dictionary,b:Dictionary):return a.path<b.path)
	return list
func state_rows(g:Node)->Dictionary:
	var d:Dictionary={"bodies":body_rows(g),"scale":Engine.time_scale}
	for k in ["state","score","bowling_score","curling_score","shot","combo","chain_count","chain_depth","total_strokes","next_checkpoint","down_this_round","pin_scored","shot_clock","elapsed"]:
		if k in g:
			var v:Variant=g.get(k)
			d[k]=v.duplicate(true) if v is Dictionary or v is Array else v
	return d
func open_mode(index:int,path:String)->Node:
	var nav:=root.get_node("ModeNavigation");nav.open_modes();await process_frame
	check(nav.hub.visible and nav.hub.cards[index].is_visible_in_tree(),"actual visible Hub card "+str(index))
	nav.hub.cards[index].pressed.emit()
	for i in 300:
		await process_frame
		if is_instance_valid(current_scene) and current_scene.scene_file_path==path:return current_scene
	check(false,"actual public scene "+path)
	return null

func exercise(item:Array)->void:
	var name:String=item[0]
	var g:=await open_mode(item[1],item[2])
	if g==null:return
	await ticks(3)
	var applicable:=g is TireTrials or g is AdvancedTireTrials
	check(applicable and g.camera_choice==0 and g.state==0,"actual "+name+" default aim and C0")
	if not applicable:return
	var dock:Control=g.dock_panel if g is TireTrials else g.trial_controls
	var rail:TrialRunHud=g.live_trial_hud
	var h:=g.timing_hud as GolfTimingHUD
	check((rail!=null)==expected and dock.visible and h.is_visible_in_tree() and h.set_button.is_visible_in_tree() and not h.set_button.disabled,"actual "+name+" independent optional rail only hides while running")
	var v:=root.get_visible_rect()
	check(v.grow(1.).encloses(dock.get_global_rect()) and dock.get_global_rect().grow(1.).encloses(h.set_button.get_global_rect()),"actual "+name+" aim/launch remains in bounds")
	for next in [1,2,0]:
		var before:=state_rows(g)
		press(g,KEY_C)
		check(g.camera_choice==next and before==state_rows(g) and dock.visible and (rail==null or not rail.visible),"actual AIM C"+str(next)+" does not launch or replace controls")
	h.set_button.pressed.emit()
	check(g.state==1,"actual "+name+" solver running")
	if g.state!=1:return
	await ticks(4)
	var rows:Array[Dictionary]=[]
	var subject_clear:=true
	for next in [0,1,2]:
		var before:=state_rows(g)
		if next!=0:press(g,KEY_C)
		check(g.camera_choice==next and before==state_rows(g),"actual rolling C"+str(next)+" does not change physical state or score")
		if expected:
			check(rail.visible and not dock.visible and rail.camera_label.text.begins_with(LABELS[next]),"actual immediate rail camera label and no central running dock")
		else:check(rail==null and dock.visible,"stock/negative no new rail and ordinary running dock visible")
		await ticks(5)
		var b:RigidBody3D=g.active_tire if g is TireTrials else g.tire
		var witness:Dictionary={"mode":name,"camera":next,"physical":state_rows(g)}
		if expected:
			var r:=rail.get_global_rect()
			check(v.grow(1.).encloses(r) and r.end.x<=v.size.x*.28+2. and r.end.y<=v.end.y-30.,"actual rail inside lower side, centre 44% clear and progress space")
			check(rail.mouse_filter==Control.MOUSE_FILTER_IGNORE and rail.speed_bar.mouse_filter==Control.MOUSE_FILTER_IGNORE,"actual overlay accepts no gameplay input")
			check(rail.camera_label.text.begins_with(LABELS[next]) and not rail.objective_label.text.is_empty() and not rail.detail_label.text.is_empty() and rail.speed_bar.value>=0. and rail.speed_bar.value<=1.,"actual camera/score-context telemetry")
			var c:Camera3D=g.camera
			if not c.is_position_behind(b.global_position):
				var center:=c.unproject_position(b.global_position)
				subject_clear=subject_clear and not r.has_point(center)
				witness["actual_tire_projection"]=center
				witness["actual_center_overlaps_rail"]=r.has_point(center)
			witness["rail"]=rail.inspection()
		rows.append(witness)
	if expected:check(subject_clear,"actual sampled tire centre outside optional rail")
	var nav:=root.get_node("ModeNavigation")
	check(nav.main_menu_button.visible and not nav.menu_open,"actual public menu remains accessible while playing "+name)
	actual.append({"mode":name,"rows":rows})
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if "--execute-trial-live-hud-qa" not in args:quit(2);return
	var only:=""
	var pref:Variant=null
	for a in args:
		if a.begins_with("--trial-live-hud-mode="):only=a.trim_prefix("--trial-live-hud-mode=")
		if a.begins_with("--trial-live-hud-width="):logical_width=int(a.trim_prefix("--trial-live-hud-width="))
		if a=="--trial-live-hud-expect=on":expected=true
		if a=="--trial-live-hud-save=on":pref=true
		if a=="--trial-live-hud-save=off":pref=false
	var key:=&"trial_run_hud_review"
	var settings:=root.get_node("PlayerSettings")
	var policy:=ExperimentalFeatures.status(key,settings.experimental_values)
	check(not policy.default_on and policy.runtime_effective==expected and settings.experimental_controls.has(String(key)),"actual default-off typed setting and latched active selection")
	check(not ExperimentalFeatures.requested(key,PackedStringArray(["--trial-run-hud-review","--no-trial-run-hud-review"]),false),"explicit negative wins")
	if pref is bool:
		check(settings.set_experimental_value(String(key),pref),"actual save setting")
		check(settings.experimental_values[String(key)]==pref and settings.experimental_persistence_snapshot().config_matches_preferences,"actual ConfigFile persisted")
		check(ExperimentalFeatures.runtime_requested(key)==expected,"saved toggle does not mutate live session")
		print("TRIAL HUD PREF ",JSON.stringify({"policy":ExperimentalFeatures.status(key,settings.experimental_values),"checks":checks,"failures":bad}))
		quit(int(bad>0));return
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_size=Vector2i(logical_width,900)
	root.size=Vector2i(logical_width,720)
	var before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	if change_scene_to_file("res://scenes/tire_lab.tscn")!=OK:quit(3);return
	await scene_changed;await ticks(2)
	for item in MODES:
		if only.is_empty() or item[0]==only:await exercise(item)
	check(actual.size()==(MODES.size() if only.is_empty() else 1),"all requested actual mode navigation and rolling routes")
	check(before==(FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"),"ordinary career save bytes unchanged")
	print("TRIAL HUD ACTUAL ",JSON.stringify({"only":only,"width":logical_width,"expected":expected,"modes":actual,"checks":checks,"failures":bad,"native_raster_proven":false}))
	quit(int(bad>0))
