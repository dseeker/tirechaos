extends SceneTree
## Prepared-only full public stage plus passive terrain support gate. Do not execute as part of compact
## sweeps. Actual programmatic hub/Atlas controls and existing launch action;
## no post-selection transform changes, injected impulse, or synthetic score.
const Catalog=preload("res://scripts/swiss/swiss_full_resort_catalog.gd")
const CASES={"5719":{"recipe":"ski_goggles_case","tire":"adult_bike","speed":8.,"release":Vector2(3511.9375,2198.9619140625)},"7615":{"recipe":"ski_rack","tire":"heavy_truck","speed":10.,"release":Vector2(2457.99438476562,4752.4052734375)},"6074":{"recipe":"snow_cannon_shell","tire":"monster_truck","speed":10.,"release":Vector2(469.574676513672,2526.97387695312)}}
const SOURCE_XZ={"5719":Vector2(3514.63745117188,2198.9619140625),"7615":Vector2(2460.71069335938,4752.4072265625),"6074":Vector2(471.837738037109,2528.37182617188)}
var checks:=0;var bad:=0
func _initialize()->void:call_deferred("run")
func check(v:bool,s:String)->void:
	checks+=1;bad+=int(not v);print("PASS " if v else "FAIL ",s)
func frames(n:int)->void:
	for i in n:await physics_frame
func press(g:Node,key:Key)->void:
	# Programmatic existing public keyboard handler. Not actual mouse input.
	var e:=InputEventKey.new();e.keycode=key;e.pressed=true;g._unhandled_input(e)
func support_sample(world:SwissTerrain,body:RigidBody3D)->Dictionary:
	var min_delta:=INF;var v:=Vector3.INF;var points:=0
	for c in body.get_children():
		if not c is CollisionShape3D:continue
		var verts:=PackedVector3Array()
		if c.shape is BoxShape3D:
			var b:=AABB(-c.shape.size*.5,c.shape.size)
			for i in 8:verts.append(b.get_endpoint(i))
		elif c.shape is ConvexPolygonShape3D:verts=c.shape.points
		else:return {"ok":false,"reason":"unsupported target shape in this explicit gear-site gate"}
		for local in verts:
			var q:Vector3=c.global_transform*local;var d:=q.y-world.height(q.x,q.z);points+=1
			if d<min_delta:min_delta=d;v=q
	if points==0 or not v.is_finite() or not world.fine.has(world._chunk_key(body.global_position)) or not world.fine.has(world._chunk_key(v)):
		return {"ok":false,"reason":"body or lowest actual source point not resident","points":points}
	var h:=world.height(v.x,v.z)
	var hit:=world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(v.x,h+4.,v.z),Vector3(v.x,h-4.,v.z),1))
	if hit.is_empty():return {"ok":false,"reason":"actual terrain layer ray missing","point":LabTrace.vec(v)}
	var floor:Vector3=hit.position
	return {"ok":true,"algebraic_support_m":min_delta,"actual_support_m":v.y-floor.y,"ray_error_m":absf(floor.y-h),"point":LabTrace.vec(v),"normal":LabTrace.vec(hit.normal),"resident":true,"points":points}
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
	check(p.distance_to(SOURCE_XZ[case_id])<.05,"same predeclared compact source world seat in full stage")
	if bad>0:quit(4);return
	var dir:Vector2=(p-release).normalized();var desired:=fposmod(roundf((rad_to_deg(atan2(dir.y,dir.x))+90.)/5.)*5.,360.)
	# Existing programmatic public keyboard actions adjust aim before Atlas
	# confirmation, so the real public release clearance uses exact aim.
	panel.close()
	for i in 73:
		var angle:=wrapf(desired-g.heading,-180.,180.)
		if absf(angle)<.01:break
		press(g,KEY_D if angle>0. else KEY_A)
	var heading:float=g.heading
	check(absf(wrapf(desired-heading,-180.,180.))<.01,"public keyboard aim matches predetermined 5-degree route")
	panel.open();panel.tire_picker.select(CareerProgress.TIRE_IDS.find(rec.tire));panel.map.selected=release;panel._picked(release)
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
	check(not target.contact_monitor and target.max_contacts_reported==0,"ordinary actual unmonitored target contact configuration retained")
	var first_support:=support_sample(g.world,target)
	check(first_support.get("ok",false) and float(first_support.get("actual_support_m",-INF))>=-.035 and float(first_support.get("ray_error_m",INF))<=.015,"actual resident layer1 source terrain support before legal launch")
	if bad>0:quit(6);return
	for i in 80:
		if absf(float(rec.speed)-g.power)<=.25:break
		press(g,KEY_W if g.power<float(rec.speed) else KEY_S)
	check(absf(float(rec.speed)-g.power)<=.25,"actual public keyboard launch power within quarter m/s")
	press(g,KEY_SPACE)
	check(g.state=="RUNNING" and not g.tire.freeze,"existing public SPACE launch accepted, no injected pose/velocity")
	var hit:Dictionary={};var peak:=0.;var motion:=0.;var after_ticks:=0;var missing_support:=0;var below_ticks:=0;var ray_error:=0.;var min_support:=INF;var worst:Dictionary={}
	for i in 360:
		await physics_frame
		if is_instance_valid(target):
			peak=maxf(peak,target.linear_velocity.length());motion=maxf(motion,target.global_position.distance_to(initial))
			var support:=support_sample(g.world,target)
			if support.get("ok",false):
				var d:float=support.actual_support_m;ray_error=maxf(ray_error,float(support.ray_error_m));below_ticks+=int(d<-.035)
				if d<min_support:min_support=d;worst=support.duplicate(true);worst.tick=i
			else:missing_support+=1
		else:missing_support+=1
		if g.ledger.hits.has(source_id):hit=g.ledger.hits[source_id]
		if not hit.is_empty():after_ticks+=1
		if after_ticks>=90:break
		if g.state!="RUNNING":break
	var rows:Array=[]
	for event in g.score_events:
		if event.event=="physical_target_hit" and event.data.id==source_id:rows.append(event)
	check(not hit.is_empty() and float(hit.get("evidence_ns",0.))>0. and rows.size()==1 and int(rows[0].data.base_points)==440 and g.targets.struck.has(source_id),"actual same target solver credit once and unchanged base440")
	check(motion>.02 and peak>.05,"actual finite physical target displacement")
	check(after_ticks>=90 and missing_support==0 and below_ticks==0 and min_support>=-.035 and ray_error<=.015,"actual same body stays resident and supported by true terrain rays through90 post-contact ticks")
	check(before==(FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"),"ordinary career save bytes unchanged")
	print("SWISS PUBLIC ROUTE ACTUAL ",JSON.stringify({"active":Catalog.allowed(),"id":source_id,"recipe":rec.recipe,"release":[release.x,release.y],"actual_release":LabTrace.vec(launch_pos),"heading":heading,"power":g.power,"hit":hit,"rows":rows,"peak_target_speed_mps":peak,"max_displacement_m":motion,"state":g.state,"first_support":first_support,"worst_support":worst,"min_actual_support_m":min_support,"below_ticks":below_ticks,"missing_support_ticks":missing_support,"max_ray_error_m":ray_error,"post_contact_ticks":after_ticks,"survey_detail":g.world.survey_detail!=null,"registry_count":g.targets.source_count,"resident_peak":g.world.max_resident,"score":g.stage_score}))
	print("SWISS PUBLIC ROUTE ",checks-bad,"/",checks," failures=",bad);quit(int(bad>0))
