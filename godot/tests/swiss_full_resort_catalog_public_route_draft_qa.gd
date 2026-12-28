extends SceneTree
## Prepared-only full public stage gate. Do not execute as part of compact
## sweeps. Actual programmatic hub/Atlas controls and existing launch action;
## no post-selection transform changes, injected impulse, or synthetic score.
const Catalog=preload("res://scripts/swiss/swiss_full_resort_catalog.gd")
const CASES={"5719":{"recipe":"ski_goggles_case","tire":"adult_bike","speed":8.,"release":Vector2(3511.9375,2198.9619140625)},"7615":{"recipe":"ski_rack","tire":"heavy_truck","speed":10.,"release":Vector2(2457.99438476562,4752.4052734375)},"6074":{"recipe":"snow_cannon_shell","tire":"monster_truck","speed":10.,"release":Vector2(469.574676513672,2526.97387695312)}}
var checks:=0;var bad:=0
func _initialize()->void:call_deferred("run")
func check(v:bool,s:String)->void:
	checks+=1;bad+=int(not v);print("PASS " if v else "FAIL ",s)
func frames(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	var case_id:="7615"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--review-site="):case_id=a.trim_prefix("--review-site=")
	if not CASES.has(case_id) or "--execute-full-swiss-public-route" not in OS.get_cmdline_user_args():printerr("Full public scene is an explicitly scheduled independent gate; nothing run");quit(2);return
	var rec:Dictionary=CASES[case_id];var source_id:="SWISS-TARGET-"+case_id
	var before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	change_scene_to_file("res://scenes/tire_lab.tscn");await scene_changed;await frames(2)
	var nav:=root.get_node("ModeNavigation");nav.open_modes();await process_frame
	check(nav.hub.cards.size()==12 and nav.hub.cards[11].visible,"actual public exploration mode card")
	set_meta(FreeExplorePlacement.STAGE_META,4);nav.hub.cards[11].pressed.emit()
	var g:Node3D
	for i in 500:
		await process_frame
		var maybe:=current_scene
		if is_instance_valid(maybe) and maybe.has_method("explore_stage_index") and int(maybe.call("explore_stage_index"))==4 and maybe.get("state")=="READY" and is_instance_valid(maybe.get("exploration_panel")):g=maybe;break
	if g==null:check(false,"actual Swiss exploration stage READY");quit(3);return
	await frames(3)
	check(g.career.exploring() and g.career.read_only,"actual public exploration read-only career")
	var spec:Dictionary={}
	for list in g.targets.placements.values():
		for s in list:
			if s.id==source_id:spec=s;break
	if spec.is_empty():check(false,"same actual registered source ID in complete stage");quit(4);return
	check((str(spec.get("full_resort_recipe",""))==rec.recipe) if Catalog.allowed() else str(spec.get("full_resort_recipe","" )).is_empty(),"actual source body candidate/default selection")
	if bad>0:quit(4);return
	var panel:FreeExplorePanel=g.exploration_panel;var release:Vector2=rec.release;var p:Vector2=spec.position
	var dir:Vector2=(p-release).normalized();var heading:=fposmod(rad_to_deg(atan2(dir.y,dir.x))+90.,360.)
	# Set aim via the ready-state public heading property before validation;
	# normal Atlas confirmation still performs actual release shape safety.
	g.heading=heading;panel.tire_picker.select(CareerProgress.TIRE_IDS.find(rec.tire));panel.map.selected=release;panel._picked(release)
	if panel.confirm_button.disabled:check(false,"predeclared recorded release safe: "+panel.status.text);quit(5);return
	panel.confirm_button.pressed.emit()
	for i in 90:
		await physics_frame
		if not panel.busy:break
	check(not panel.visible and g.career.selected_id==rec.tire and g.tire.freeze and Vector2(g.tire.position.x,g.tire.position.z).distance_to(release)<.05,"public actual Atlas placement accepted, frozen correct tire and exact release")
	if bad>0:quit(5);return
	var target:RigidBody3D=g.targets.live.get(source_id)
	check(is_instance_valid(target) and bool(target.get_meta("full_resort_gear",false))==Catalog.allowed() and target.get_meta("target_id")==source_id,"same actual regional target in scene")
	if not is_instance_valid(target):quit(6);return
	var initial:Vector3=target.global_position;var launch_pos:Vector3=g.tire.global_position
	check(g.launch(rec.speed,heading) and g.state=="RUNNING" and not g.tire.freeze,"existing public launch accepted, no injected velocity")
	var hit:Dictionary={};var peak:=0.;var motion:=0.
	for i in 360:
		await physics_frame
		if is_instance_valid(target):peak=maxf(peak,target.linear_velocity.length());motion=maxf(motion,target.global_position.distance_to(initial))
		if g.ledger.hits.has(source_id):hit=g.ledger.hits[source_id]
		if not hit.is_empty() and i>=120:break
		if g.state!="RUNNING":break
	var rows:Array=[]
	for event in g.score_events:
		if event.event=="physical_target_hit" and event.data.id==source_id:rows.append(event)
	check(not hit.is_empty() and float(hit.get("evidence_ns",0.))>0. and rows.size()==1 and int(rows[0].data.base_points)==440 and g.targets.struck.has(source_id),"actual same target solver credit once and unchanged base440")
	check(motion>.02 and peak>.05,"actual finite physical target displacement")
	check(before==(FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"),"ordinary career save bytes unchanged")
	print("SWISS PUBLIC ROUTE ACTUAL ",JSON.stringify({"active":Catalog.allowed(),"id":source_id,"recipe":rec.recipe,"release":[release.x,release.y],"actual_release":LabTrace.vec(launch_pos),"heading":heading,"power":g.power,"hit":hit,"rows":rows,"peak_target_speed_mps":peak,"max_displacement_m":motion,"state":g.state,"survey_detail":g.world.survey_detail!=null,"registry_count":g.targets.source_count,"resident_peak":g.world.max_resident,"score":g.stage_score}))
	print("SWISS PUBLIC ROUTE ",checks-bad,"/",checks," failures=",bad);quit(int(bad>0))
