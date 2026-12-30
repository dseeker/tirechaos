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
var logical_height:=900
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
func click(c:Control)->void:
	var point:=c.get_global_rect().get_center()
	var motion:=InputEventMouseMotion.new();motion.position=point;motion.global_position=point;root.push_input(motion,true)
	await process_frame
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.position=point;e.global_position=point;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
		root.push_input(e,true);await process_frame
func fits(c:Control,v:Rect2)->bool:
	return is_instance_valid(c) and c.is_visible_in_tree() and v.grow(1.).encloses(c.get_global_rect())
func open_mode(index:int,path:String)->Node:
	var nav:=root.get_node("ModeNavigation")
	check(fits(nav.main_menu_button,root.get_visible_rect()),"actual visible in-viewport universal menu")
	await click(nav.main_menu_button)
	check(nav.hub.visible and paused and nav.hub.cards[index].is_visible_in_tree(),"actual public menu pointer opens modal and pauses")
	# Scroll position setup only. Selection still requires actual pointer
	# click on the real visible public card, not signal/scene injection.
	nav.hub.scroll.ensure_control_visible(nav.hub.cards[index])
	await process_frame;await process_frame
	var card:Control=nav.hub.cards[index]
	check(fits(card,root.get_visible_rect()) and nav.hub.scroll.get_global_rect().grow(1.).has_point(card.get_global_rect().get_center()),"actual scrolled public card in clickable area "+str(index))
	await click(card)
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
	var rail_expected:=expected and v.size.x>=800. and v.size.y>=400.
	check(v.grow(1.).encloses(dock.get_global_rect()) and dock.get_global_rect().grow(1.).encloses(h.set_button.get_global_rect()),"actual "+name+" aim/launch remains in bounds")
	for next in [1,2,0]:
		var before:=state_rows(g)
		press(g,KEY_C)
		check(g.camera_choice==next and before==state_rows(g) and dock.visible and (rail==null or not rail.visible),"actual AIM C"+str(next)+" does not launch or replace controls")
	check(fits(h.aim_dial,v) and fits(h.power_meter,v) and fits(h.set_button,v) and fits(h.charge_button,v),"actual "+name+" all manual controls visible and in viewport")
	if h.offset_enabled:check(fits(h.offset_minus,v) and fits(h.offset_plus,v),"actual "+name+" offset controls reachable")
	if name=="ring":check(fits(h.loft_input,v) and fits(h.loft_plus,v) and fits(h.loft_minus,v),"actual ring loft controls reachable")
	await click(h.set_button)
	check(g.state==1,"actual "+name+" solver running")
	if g.state!=1:return
	await ticks(4)
	var rows:Array[Dictionary]=[]
	var subject_clear:=true
	for next in [0,1,2]:
		var before:=state_rows(g)
		if next!=0:press(g,KEY_C)
		check(g.camera_choice==next and before==state_rows(g),"actual rolling C"+str(next)+" does not change physical state or score")
		if rail_expected:
			check(rail.visible and not dock.visible and rail.camera_label.text.begins_with(LABELS[next]),"actual immediate rail camera label and no central running dock")
		else:check((rail==null or not rail.visible) and dock.visible,"stock/negative or tiny viewport fallback keeps ordinary running dock visible")
		await ticks(5)
		var b:RigidBody3D=g.active_tire if g is TireTrials else g.tire
		var witness:Dictionary={"mode":name,"camera":next,"physical":state_rows(g)}
		if rail_expected:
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
	if rail_expected:check(subject_clear,"actual sampled tire centre outside optional rail")
	var nav:=root.get_node("ModeNavigation")
	check(fits(nav.main_menu_button,v) and not nav.menu_open,"actual public menu remains accessible while playing "+name)
	var scene_id:=g.get_instance_id()
	await click(nav.main_menu_button)
	check(nav.hub.visible and paused and current_scene.get_instance_id()==scene_id,"actual modal pointer navigation pauses and retains real running scene")
	var held:=state_rows(g)
	await process_frame;await process_frame
	check(held==state_rows(g),"actual paused modal leaves physical bodies, score and time unchanged")
	check(fits(nav.hub.back_button,v),"actual public back button reachable")
	await click(nav.hub.back_button)
	check(not nav.hub.visible and not paused and current_scene.get_instance_id()==scene_id and g.state==1,"actual public return resumes same running scene")
	actual.append({"mode":name,"rows":rows,"actual_view":str(v),"rail_expected":rail_expected,"dock_inside":v.grow(1.).encloses(dock.get_global_rect()),"same_scene_resume":current_scene.get_instance_id()==scene_id})
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if "--execute-trial-live-hud-qa" not in args:quit(2);return
	var only:=""
	var pref:Variant=null
	for a in args:
		if a.begins_with("--trial-live-hud-mode="):only=a.trim_prefix("--trial-live-hud-mode=")
		if a.begins_with("--trial-live-hud-width="):logical_width=int(a.trim_prefix("--trial-live-hud-width="))
		if a.begins_with("--trial-live-hud-height="):logical_height=int(a.trim_prefix("--trial-live-hud-height="))
		if a=="--trial-live-hud-expect=on":expected=true
		if a=="--trial-live-hud-save=on":pref=true
		if a=="--trial-live-hud-save=off":pref=false
	var key:=&"trial_run_hud_review"
	var settings:=root.get_node("PlayerSettings")
	var policy:=ExperimentalFeatures.status(key,settings.experimental_values)
	check(not policy.default_on and policy.runtime_effective==expected and settings.experimental_controls.has(String(key)),"actual default-off typed setting and latched active selection")
	check(not ExperimentalFeatures.requested(key,PackedStringArray(["--trial-run-hud-review","--no-trial-run-hud-review"]),false),"explicit negative wins")
	if pref is bool:
		var expect_locked:bool="--p0-expect-cli-lock" in args
		check(bool(policy.cli_locked)==expect_locked,"actual explicit CLI lock matches independent expectation")
		if expect_locked:
			var cfg_path:="user://tirechaos-settings.cfg"
			var cfg_before:=FileAccess.get_sha256(cfg_path)
			check(pref==false and not expected and FileAccess.file_exists(cfg_path) and not cfg_before.is_empty() and not policy.saved,"actual stored OFF before locked setter attempts")
			check(not settings.set_experimental_value(String(key),false),"actual locked OFF setter rejected")
			check(not settings.set_experimental_value(String(key),true),"actual locked ON setter rejected")
			var after:=ExperimentalFeatures.status(key,settings.experimental_values)
			check(after.cli_locked and not after.saved and not after.runtime_effective and not after.next_effective,"actual locked saved/runtime/next OFF")
			check(FileAccess.file_exists(cfg_path) and FileAccess.get_sha256(cfg_path)==cfg_before,"actual locked preference config bytes unchanged")
		else:
			check(settings.set_experimental_value(String(key),pref),"actual save setting")
		check(settings.experimental_values[String(key)]==pref and settings.experimental_persistence_snapshot().config_matches_preferences,"actual ConfigFile persisted")
		check(ExperimentalFeatures.runtime_requested(key)==expected,"saved toggle does not mutate live session")
		print("TRIAL HUD PREF ",JSON.stringify({"policy":ExperimentalFeatures.status(key,settings.experimental_values),"checks":checks,"failures":bad}))
		quit(int(bad>0));return
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_size=Vector2i(logical_width,logical_height)
	root.size=Vector2i(logical_width,logical_height)
	var before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	if change_scene_to_file("res://scenes/tire_lab.tscn")!=OK:quit(3);return
	await scene_changed;await ticks(2)
	for item in MODES:
		if only.is_empty() or item[0]==only:await exercise(item)
	check(actual.size()==(MODES.size() if only.is_empty() else 1),"all requested actual mode navigation and rolling routes")
	check(before==(FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"),"ordinary career save bytes unchanged")
	print("TRIAL HUD ACTUAL ",JSON.stringify({"only":only,"width":logical_width,"height":logical_height,"expected":expected,"modes":actual,"checks":checks,"failures":bad,"native_raster_proven":false}))
	quit(int(bad>0))
