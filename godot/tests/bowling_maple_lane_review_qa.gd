extends SceneTree
## Held art candidate: actual public Bowling route. Native raster acceptance is
## always separate from headless shape/material and solver parity.
const KEY:=&"bowling_maple_lane"
var checks:=0
var bad:=0
var expected:=false
var physical_rows:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func check(v:bool,s:String)->void:
	checks+=1;bad+=int(not v);print("PASS " if v else "FAIL ",s)
func ticks(n:int)->void:
	for i in n:await physics_frame
func press(g:TireTrials,key:Key)->void:
	var e:=InputEventKey.new();e.keycode=key;e.pressed=true
	g._unhandled_key_input(e)
func shot_state(g:TireTrials)->Dictionary:
	var rows:Array[Dictionary]=[]
	for p in g.pins:
		if is_instance_valid(p):rows.append({"name":str(p.name),"p":LabTrace.vec(p.position),"v":LabTrace.vec(p.linear_velocity),"w":LabTrace.vec(p.angular_velocity),"rotation":LabTrace.vec(p.rotation),"freeze":p.freeze})
	var b:=g.active_tire
	return {"tire":{"position":LabTrace.vec(b.position),"velocity":LabTrace.vec(b.linear_velocity),"rotation":LabTrace.vec(b.rotation),"angular":LabTrace.vec(b.angular_velocity)} if is_instance_valid(b) else {},"pins":rows,"score":g.bowling_score,"unique_hits":g.pin_scored.size(),"state":g.state,"shot":g.shot}
func cycle(g:TireTrials,next:int)->void:
	var before:=shot_state(g)
	var scale:=Engine.time_scale
	press(g,KEY_C)
	check(g.camera_choice==next and g.drone_enabled==(next==1) and before==shot_state(g) and Engine.time_scale==scale,"actual C choice "+str(next)+" does not alter physics, score or time")
func open_card(index:int,path:String)->TireTrials:
	var nav:=root.get_node("ModeNavigation")
	nav.open_modes();await process_frame
	check(nav.hub.visible and nav.hub.cards[index].is_visible_in_tree(),"actual public visible mode card "+str(index))
	nav.hub.cards[index].pressed.emit()
	for i in 200:
		await process_frame
		if current_scene is TireTrials and current_scene.scene_file_path==path:return current_scene as TireTrials
	check(false,"public game mode loads "+path)
	return null
func public_launch(g:TireTrials,target:float)->void:
	# GolfTimingHUD is the actual visible manual-launch input; the legacy
	# hidden sliders/shot button are NOT pressed directly by this route.
	var timing:=g.timing_hud as GolfTimingHUD
	check(is_instance_valid(timing) and timing.is_visible_in_tree() and timing.set_button.is_visible_in_tree() and not timing.set_button.disabled and not g.shot_button.visible,"actual visible timing HUD manual launch control")
	if not is_instance_valid(timing):return
	for i in 60:
		if absf(g.power-target)<.01:break
		press(g,KEY_W if g.power<target else KEY_S)
	check(absf(g.power-target)<.01 and absf(timing.power_value-target)<.01 and absf(g.aim)<.01 and absf(g.offset)<.01,"actual public keys and timing HUD agree exact launch")
	timing.set_button.pressed.emit()

func shape_digest(g:TireTrials)->String:
	var shape:=g.pin_shape as ConvexPolygonShape3D
	if shape==null:return ""
	var points:Array=[]
	for p in shape.points:points.append(LabTrace.vec(p))
	return JSON.stringify(points).sha256_text()
func finish_check(g:TireTrials)->void:
	check(g.bowling_lane_material_review==expected and g.pins.size()==10 and not g.bowling_pin_finish_review,"actual independent lane policy, original rack art")
	var lane:StaticBody3D=null
	for child in g.get_children():
		if child is StaticBody3D and child.position.is_equal_approx(Vector3(1,-0.175,0)):
			lane=child
			break
	check(lane!=null,"exact actual physical lane body located")
	if lane==null:return
	var collider:=lane.get_child(0) as CollisionShape3D
	var mesh:=lane.get_child(1) as MeshInstance3D
	check(collider.shape is BoxShape3D and (collider.shape as BoxShape3D).size==Vector3(36,.35,6) and is_equal_approx(lane.physics_material_override.friction,.68),"actual original lane collider and tire friction")
	check(mesh.mesh is BoxMesh and (mesh.mesh as BoxMesh).size==Vector3(36,.35,6),"same actual visual slab geometry")
	var material:=mesh.material_override as ShaderMaterial
	check(material!=null and material.shader.resource_path==("res://shaders/bowling_maple_lane.gdshader" if expected else "res://shaders/trials_lane.gdshader"),"actual bound lane source shader")
	if expected and material!=null:
		var paths:={"maple_albedo":"white_maple_veneer_diff_2k.jpg","maple_normal":"white_maple_veneer_nor_gl_2k.jpg","maple_roughness":"white_maple_veneer_rough_2k.jpg"}
		for field in paths:
			var tex:=material.get_shader_parameter(field) as Texture2D
			check(tex!=null and tex.resource_path=="res://assets/bowling_maple/"+paths[field] and tex.get_size()==Vector2(2048,2048),"actual bound exact 2K map "+field)
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if "--execute-bowling-maple-lane-qa" not in args:quit(2);return
	var pref:Variant=null
	for a in args:
		if a=="--bowling-maple-lane-expect=on":expected=true
		elif a=="--bowling-maple-lane-save=on":pref=true
		elif a=="--bowling-maple-lane-save=off":pref=false
	var settings:=root.get_node("PlayerSettings")
	var policy:=ExperimentalFeatures.status(KEY,settings.experimental_values)
	check(not policy.default_on and policy.runtime_effective==expected and settings.experimental_controls.has(String(KEY)),"typed default-off actual session and UI")
	if expected:check(ExperimentalFeatures.unavailable_reason(KEY).is_empty(),"all three exact imported maps present and supported")
	check(not ExperimentalFeatures.requested(KEY,PackedStringArray(["--bowling-maple-lane","--no-bowling-maple-lane"]),false),"explicit negative wins")
	if pref is bool:
		check(settings.set_experimental_value(String(KEY),pref),"actual preference setter")
		check(settings.experimental_values[String(KEY)]==pref and settings.experimental_persistence_snapshot().config_matches_preferences,"actual ConfigFile persisted")
		check(ExperimentalFeatures.runtime_requested(KEY)==expected,"saved toggle does not change current session")
		print("BOWLING MAPLE PREF ",JSON.stringify({"policy":ExperimentalFeatures.status(KEY,settings.experimental_values),"checks":checks,"failures":bad}))
		quit(int(bad>0));return
	var before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	if change_scene_to_file("res://scenes/tire_lab.tscn")!=OK:quit(3);return
	await scene_changed;await ticks(2)
	var g:=await open_card(2,"res://scenes/tire_bowling.tscn")
	if g==null:quit(4);return
	await ticks(5);finish_check(g)
	var hull:=shape_digest(g)
	public_launch(g,12.)
	check(g.state==TireTrials.State.ROLLING and is_instance_valid(g.active_tire),"actual controller accepted physical launch")
	physical_rows.append(shot_state(g))
	for i in 4200:
		if g.state==TireTrials.State.RESULT:break
		await physics_frame
		if i==24:cycle(g,1)
		if i==60:cycle(g,2)
		if i==150:cycle(g,0)
		if i%6==0:physical_rows.append(shot_state(g))
	await ticks(3)
	check(g.state==TireTrials.State.RESULT and int(g.last_result.get("pins",0))==10 and bool(g.last_result.get("strike",false)) and g.bowling_score==300 and g.pin_scored.size()==10,"actual ten-pin physical strike, 300 only once")
	var result:=g.last_result.duplicate(true)
	var final_physical:=shot_state(g)
	var digest:=JSON.stringify(physical_rows).sha256_text()
	var curling:=await open_card(3,"res://scenes/tire_curling.tscn")
	if curling==null:quit(5);return
	await ticks(4)
	check(curling.mode==TireTrials.Mode.CURLING and not curling.bowling_lane_material_review and curling.pin_mesh==null,"actual Curling stock art unaffected")
	var returning:=await open_card(2,"res://scenes/tire_bowling.tscn")
	if returning==null:quit(6);return
	await ticks(5);finish_check(returning)
	check(hull==shape_digest(returning) and returning.camera_choice==0 and returning.state==TireTrials.State.AIM and is_equal_approx(Engine.time_scale,1.0),"actual back/forward original hull, C0 and time")
	check(before==(FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"),"ordinary career save bytes unchanged")
	print("BOWLING MAPLE FINISH ACTUAL ",JSON.stringify({"expected":expected,"policy":policy,"collision_points_sha256":hull,"final_result":result,"final_physical":final_physical,"actual_physical_rows":physical_rows.size(),"actual_physical_sha256":digest,"native_raster_proven":false,"checks":checks,"failures":bad}))
	quit(int(bad>0))
