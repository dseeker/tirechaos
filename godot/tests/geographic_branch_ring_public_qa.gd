extends SceneTree
## Actual full Swiss/Everest ordinary Free Exploration public Atlas journey
## to an independently selected measured branch. No direct body mutation,
## velocity/score injection, forced ring crossing or modified stage ending.
const Planner=preload("res://scripts/geographic_route_ring_plan.gd")
const Rings=preload("res://scripts/geographic_route_rings.gd")
var g:Node3D
var actor:RigidBody3D
var index:=4
var expected:=false
var out:=""
var checks:=0
var bad:Array[String]=[]
var frames:Array[Dictionary]=[]
var layout:Dictionary={}
var selected:Dictionary={}
var actual_launch:Dictionary={}
var saved_before:=""
var actual_key_events:Array[String]=[]
func _initialize()->void:call_deferred("run")
func need(ok:bool,label:String)->bool:
	checks+=1
	if not ok:bad.append(label);printerr("FAIL "+label)
	else:print("PASS "+label)
	return ok
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func xy(v:Vector2)->Array:return [v.x,v.y]
func pose(n:Node3D)->Array:return [vec(n.global_position),vec(n.global_basis.x),vec(n.global_basis.y),vec(n.global_basis.z)]
func ticks(n:int)->void:
	for i in n:await physics_frame
func press(key:Key)->void:
	actual_key_events.append(OS.get_keycode_string(key))
	for down:bool in [true,false]:
		var e:=InputEventKey.new();e.keycode=key;e.pressed=down;root.push_input(e,true)
		await process_frame
func saved_hash()->String:return FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
func plan_json(p:Dictionary)->Dictionary:
	var result:Dictionary={"ground":[],"air":[],"branches":[]}
	for q:Vector3 in p.get("ground",[]):result.ground.append(vec(q))
	for q:Vector3 in p.get("air",[]):result.air.append(vec(q))
	for k in ["ground_heading","air_heading"]:
		if p.has(k):result[k]=p[k]
	for k in ["ground_site","ramp_site"]:
		if p.has(k):result[k]=xy(p[k])
	for b in p.get("branch_ground",[]):
		var points:Array=[]
		for q:Vector3 in b.points:points.append(vec(q))
		result.branches.append({"sequence":b.sequence,"site":xy(b.site),"heading":b.heading,"approach":xy(b.approach),"summit_bearing_deg":b.summit_bearing_deg,"points":points,"ground_corridor":b.ground_corridor.duplicate(true)})
	return result
func read_preview()->Dictionary:
	# Separate off-tree read-only planner adapter, no scene geometry. Uses
	# the real stage target catalog and the exact existing bridge callbacks.
	var scout:=Rings.new();scout.stage=g;scout.world=g.world;scout.biome=index
	var summit:Vector3=g.world.summit_position()
	for records in g.targets.placements.values():
		for record in records:
			if record.position.distance_to(Vector2(summit.x,summit.z))<580.0:scout.occupied.append(record)
	scout.planning=true
	var p:=Planner.layout(scout.ring_ground_height,scout.ring_site_safe,Vector2(summit.x,summit.z),true,scout.branch_ground_height,scout.branch_site_safe)
	scout.free()
	return p
func finish(code:int)->void:
	var events:Array[Dictionary]=[]
	if is_instance_valid(g):
		for row in g.events:
			if row.event in ["launch","trick_gate","route_ring_chain","ledger_reward","physical_target_hit"]:events.append(row.duplicate(true))
	var r:Dictionary={"actual_public_source_route":true,"headless_only":true,"native_raster_proven":false,"stage_index":index,"branch_expected":expected,"actual_layout":layout,"selected_branch":selected,"actual_launch":actual_launch,"frames":frames,"events":events,"actual_hit_ids":g.hit_ids.keys() if is_instance_valid(g) else [],"actual_final_score":g.stage_score if is_instance_valid(g) else 0,"actual_state":g.state if is_instance_valid(g) else "","saved_before":saved_before,"saved_after":saved_hash(),"checks":checks,"errors":bad}
	if not out.is_empty() and DirAccess.dir_exists_absolute(out):
		var f:=FileAccess.open(out.path_join("actual-public-branch.json"),FileAccess.WRITE)
		if f!=null:f.store_string(JSON.stringify(r,"\t")+"\n")
	if is_instance_valid(g):g.trace.close();g.career.cancel()
	print("GEOGRAPHIC BRANCH PUBLIC ",index," checks=",checks," errors=",bad)
	quit(code if bad.is_empty() else maxi(code,1))
func run()->void:
	var args:=OS.get_cmdline_user_args()
	expected="--geographic-branches-expect=on" in args
	for a in args:
		if a.begins_with("--geographic-branch-stage="):index=int(a.trim_prefix("--geographic-branch-stage="))
		if a.begins_with("--geographic-branch-raw="):out=a.trim_prefix("--geographic-branch-raw=")
	if index not in [4,5] or (not expected and "--geographic-branches-expect=off" not in args) or out.is_empty() or DirAccess.dir_exists_absolute(out) or not OS.has_feature("editor") or DisplayServer.get_name()!="headless" or not OS.get_environment("XDG_DATA_HOME").contains("geographic-branch-qa"):quit(2);return
	if DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	saved_before=saved_hash()
	if not need(ExperimentalFeatures.runtime_requested(&"geographic_branch_ring_routes")==expected,"actual exact independent branch startup policy"):finish(3);return
	change_scene_to_file("res://scenes/tire_lab.tscn");await scene_changed;await ticks(2)
	var nav:=root.get_node("ModeNavigation");nav.open_modes();await process_frame
	if not need(nav.hub.cards.size()==12 and nav.hub.cards[11].visible,"actual original Free Exploration destination"):finish(3);return
	set_meta(FreeExplorePlacement.STAGE_META,index);nav.hub.cards[11].pressed.emit()
	for i in 550:
		await process_frame
		var m:=current_scene
		if is_instance_valid(m) and m.has_method("explore_stage_index") and int(m.call("explore_stage_index"))==index and m.get("state")=="READY" and is_instance_valid(m.get("exploration_panel")):g=m;break
	if not need(is_instance_valid(g),"actual selected geographic exploration READY"):finish(3);return
	await ticks(3)
	var rings:Node3D=g.route_rings
	if not need(g.career.exploring() and g.career.read_only and is_instance_valid(rings) and rings.branch_routes==expected,"actual ordinary read-only source stage and branch policy"):finish(3);return
	var preview:=read_preview()
	var actual:Dictionary=rings.plan
	var primary:=preview.duplicate(true);primary.erase("branch_ground")
	var actual_primary:=actual.duplicate(true);actual_primary.erase("branch_ground")
	if not need(actual_primary==primary and (actual==preview if expected else not actual.has("branch_ground")),"actual stage original primary/ramp unchanged; positive matches independent measured source preview"):finish(3);return
	layout=plan_json(preview)
	if not need(not preview.get("branch_ground",[]).is_empty(),"actual source stage has at least one independently feasible branch"):finish(3);return
	var branch:Dictionary=preview.branch_ground[0]
	selected=layout.branches[0].duplicate(true)
	var direction:=Vector2.from_angle(float(branch.heading))
	var desired_heading:=fposmod(rad_to_deg(atan2(direction.x,-direction.y)),360.0)
	var initial_heading:float=g.heading
	var heading_steps:=roundi(wrapf(desired_heading-initial_heading,-180.0,180.0)/5.0)
	var heading:=fposmod(initial_heading+float(heading_steps)*5.0,360.0)
	var panel:FreeExplorePanel=g.exploration_panel
	if panel.visible:await press(KEY_F7)
	if not need(not panel.visible,"actual original F7 closes Atlas in headless; native sliders intentionally absent"):finish(4);return
	for i in absi(heading_steps):await press(KEY_D if heading_steps>0 else KEY_A)
	if not need(absf(wrapf(g.heading-heading,-180.0,180.0))<.01 and absf(wrapf(heading-desired_heading,-180.0,180.0))<=2.501,"actual original 5-degree aim keys and measured legal heading"):finish(4);return
	await press(KEY_F7)
	if not need(panel.visible,"actual original F7 opens Atlas"):finish(4);return
	panel.tire_picker.select(CareerProgress.TIRE_IDS.find("adult_bike"));panel.map.selected=branch.approach;panel._picked(branch.approach)
	if not need(not panel.confirm_button.disabled,"actual safe public Atlas-selected measured branch approach"):finish(4);return
	panel.confirm_button.pressed.emit()
	for i in 100:
		await physics_frame
		if not panel.busy:break
	if not need(not panel.visible and g.career.selected_id=="adult_bike" and g.tire.freeze and Vector2(g.tire.position.x,g.tire.position.z).distance_to(branch.approach)<.05,"actual public terrain seating/no body injection"):finish(4);return
	actor=g.tire
	var limits:Vector2=CareerLaunchProfile.speed_range(g.spec)
	var desired_speed:=clampf(16.0,limits.x,limits.y)
	var power_steps:=roundi((desired_speed-float(g.power))/.5)
	for i in absi(power_steps):await press(KEY_W if power_steps>0 else KEY_S)
	if not need(absf(g.power-desired_speed)<=.251 and absf(wrapf(g.heading-heading,-180.0,180.0))<.01 and g.stage_score==0 and g.hit_ids.is_empty() and g.state=="READY" and actor.freeze,"actual original READY A/D W/S controls and no progress manufactured"):finish(4);return
	var status_before:String=rings.status()
	var before_pose:=pose(actor)
	actual_key_events.append(OS.get_keycode_string(KEY_SPACE))
	for down:bool in [true,false]:
		var release_event:=InputEventKey.new();release_event.keycode=KEY_SPACE;release_event.pressed=down;root.push_input(release_event,true)
	if not need(g.state=="RUNNING" and not actor.freeze and g.launch_serial==1,"actual one genuine public release"):finish(4);return
	actual_launch={"pose":pose(actor),"velocity":vec(actor.linear_velocity),"spin":vec(actor.angular_velocity),"power":g.power,"heading":g.heading,"actual_shots_left":g.shots_left,"tire":"adult_bike","recordless":g.career.read_only,"status_before":status_before,"actual_heading_requested":desired_heading,"actual_power_requested":desired_speed,"actual_key_events":actual_key_events.duplicate(),"actual_ready_pose_before_release":before_pose}
	for i in 360:
		await physics_frame
		if not is_instance_valid(actor):break
		frames.append({"index":i,"tick":Engine.get_physics_frames(),"pose":pose(actor),"velocity":vec(actor.linear_velocity),"spin":vec(actor.angular_velocity),"state":g.state,"score":g.stage_score,"actual_hit_count":g.hit_ids.size()})
		if g.state!="RUNNING":break
	var gate_points:=0;var chain_points:=0;var collected:Array=[]
	var original_sum:=0
	for row in g.events:
		if row.event=="trick_gate" and row.data.sequence==branch.sequence:
			gate_points+=int(row.data.points);collected.append(row.data.index)
		elif row.event=="route_ring_chain" and row.data.sequence==branch.sequence:chain_points+=int(row.data.points)
		if row.event=="physical_target_hit":original_sum+=int(row.data.base_points)
		elif row.event=="ledger_reward":original_sum+=int(row.data.points)
	if expected:
		need(collected==[0,1,2] and gate_points==750 and chain_points==350 and rings.challenges.sequence_awards.has(branch.sequence),"actual public legal launch threads full new three-gate chain in physical order")
	else:
		need(collected.is_empty() and gate_points==0 and chain_points==0 and not rings.challenges.sequence_awards.has(branch.sequence),"stock/negative actual same legal launch has no added branch points")
	need(original_sum==g.stage_score,"actual physical and route score events conserve final score")
	var no_quota:=true
	for id in g.hit_ids.keys():
		if str(id).begins_with("B%d-GROUND-"%index):no_quota=false
	need(no_quota and saved_hash()==saved_before,"style branch never counts as target hit or writes ordinary career save")
	finish(0)
