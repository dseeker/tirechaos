extends SceneTree
## Actual public Hub and visible Timing HUD, same-input-frame labels for
## all seven standalone trials. No body/score/time writes from camera C.
## Existing Creator/Avalanche/Lab already refresh their camera HUD on C;
## descent/true mountains display actual rendered view each frame.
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
	var label:Label=g.status_label
	var aim_text:=label.text
	# AIM remains aim instructions; do not make a false selected view
	# label show 'in play' before the actual solver launch.
	for next in [1,2,0]:
		var before:=state_rows(g)
		press(g,KEY_C)
		check(g.camera_choice==next and label.text==aim_text and before==state_rows(g),"actual "+name+" AIM C"+str(next)+" does not change aim label or physics")
	var timing:=g.timing_hud as GolfTimingHUD
	check(is_instance_valid(timing) and timing.is_visible_in_tree() and timing.set_button.is_visible_in_tree() and not timing.set_button.disabled,"actual "+name+" visible public Timing HUD launch")
	if not is_instance_valid(timing) or timing.set_button.disabled:return
	timing.set_button.pressed.emit()
	check(g.state==1,"actual "+name+" solver running")
	if g.state!=1:return
	await ticks(4)
	check(label.text.ends_with(LABELS[0]),"actual "+name+" initial action HUD label")
	var labels:Array[String]=[label.text]
	for next in [1,2,0]:
		var before:=state_rows(g)
		press(g,KEY_C)
		# Deliberately no await between input and observation: the previous
		# half-second stale HUD regression would necessarily fail here.
		check(g.camera_choice==next and g.drone_enabled==(next==1) and label.text.ends_with(LABELS[next]),"actual "+name+" immediate C"+str(next)+" HUD label "+label.text)
		check(before==state_rows(g),"actual "+name+" C"+str(next)+" no synchronous body, score or time changes")
		labels.append(label.text)
		await ticks(4)
		check(g.state==1 and label.text.ends_with(LABELS[next]),"actual "+name+" next real process keeps same HUD camera")
	actual.append({"mode":name,"labels":labels,"actual_bodies":body_rows(g).size(),"running":g.state==1,"time_scale":Engine.time_scale})
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if "--execute-standalone-camera-hud-qa" not in args:quit(2);return
	var only:=""
	for a in args:
		if a.begins_with("--camera-hud-qa-mode="):only=a.trim_prefix("--camera-hud-qa-mode=")
	var before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	if change_scene_to_file("res://scenes/tire_lab.tscn")!=OK:quit(3);return
	await scene_changed;await ticks(2)
	for item in MODES:
		if only.is_empty() or item[0]==only:await exercise(item)
	check(actual.size()==(MODES.size() if only.is_empty() else 1),"all requested actual mode routes exercised")
	check(before==(FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"),"ordinary career save bytes unchanged")
	print("STANDALONE CAMERA HUD ACTUAL ",JSON.stringify({"only":only,"modes":actual,"checks":checks,"failures":bad,"native_raster_proven":false}))
	quit(int(bad>0))
