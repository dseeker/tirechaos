extends SceneTree
## Actual career entrypoint, geographic stage/target/thermal/terminal proof.
## Eligibility only seeded; never alter current-stage points, target state,
## tire transforms, velocity, contact impulse, hit ledger or rest state.
var checks:=0
var failures:=0
var native_dir:=""
var captures:=0
var shot_limit:=8
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func ticks(n:int)->void:
	for i in n:await physics_frame
func snap(g:Node3D,label:String)->void:
	if native_dir.is_empty():return
	# Keep actual camera, terrain, and actual tire pose. Pause only the
	# live inspection while reading a rendered frame, then resume.
	paused=true
	var pose:Transform3D=g.tire.global_transform
	RenderingServer.render_loop_enabled=true
	for i in 3:await RenderingServer.frame_post_draw
	var rc:=root.get_texture().get_image().save_png(native_dir.path_join(label+".png"))
	print("KILAUEA_NATURAL_NATIVE ",label," save=",rc," tire=",g.tire.global_position," cam=",g.camera.global_position," speed=",g.tire.linear_velocity.length()," heat=",g.heat," score=",g.stage_score," state=",g.state)
	check(rc==OK and g.tire.global_transform==pose,"actual native unaltered subject "+label)
	RenderingServer.render_loop_enabled=false
	paused=false;captures+=1
func ray_error(g:Node3D,p:Vector2)->float:
	var w:MountainWorld=g.world;var y:=w.surface_fx_height(p.x,p.y)
	var ray:=PhysicsRayQueryParameters3D.create(Vector3(p.x,y+30,p.y),Vector3(p.x,y-30,p.y),1)
	ray.exclude=[g.tire.get_rid()]
	var hit:=w.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.collider!=w.surface:return INF
	return absf(hit.position.y-y)
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--kilauea-natural-dir="):native_dir=arg.trim_prefix("--kilauea-natural-dir=")
		if arg.begins_with("--kilauea-shots="):shot_limit=clampi(int(arg.trim_prefix("--kilauea-shots=")),1,24)
	if not native_dir.is_empty() and DisplayServer.get_name()!="headless":
		DirAccess.make_dir_recursive_absolute(native_dir);RenderingServer.render_loop_enabled=false
	else:native_dir=""
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(4)
	for i in 6:g.career.progress.clean_stars[i]=2 if i<3 else 0
	check(g._career_set_stage(3,CareerProgress.Mode.CAREER),"legally eligible actual clean Caldera stage")
	await ticks(4)
	var w:MountainWorld=g.world
	check(w.regional_profile is KilaueaSurveyRegion,"actual historical survey mode selected")
	if not w.regional_profile is KilaueaSurveyRegion:quit(3);return
	var p:=w.regional_profile as KilaueaSurveyRegion
	g._select_tire(5);g.slow_enabled=false
	check(g.career.selected_id=="luxury_car" and g.state=="READY","actual legal performance-car ready state")
	check(g.stage_score==0 and g.career_hits.hits.is_empty() and g.heat==0,"current stage starts without synthetic score or contact")
	check(w.physical_bounds()==[-612.,3388.,-2100.,1900.] and w.regional_stream.coarse.size()==625,"actual streamed 4km bounds and 25×25 tiles")
	check(w.ground_material.get_shader_parameter("kilauea_survey")==true and not w.ground_material.get_shader_parameter("caldera_radial"),"actual shader selects measured profile, no old radial hazard")
	var shader_hazards:PackedVector4Array=w.ground_material.get_shader_parameter("kilauea_authored_hazards")
	check(shader_hazards==PackedVector4Array(KilaueaSurveyRegion.AUTHORED_HAZARDS),"same authored geometry bound to actual visible heat and CPU heat")
	check(w.caldera_expedition_sites.size()>=24 and w.targets.get_child_count()==w.caldera_expedition_sites.size(),"actual sparse ordinary expedition equipment")
	var sites_ok:=true;var sectors:Dictionary={};var near_count:=0;var ids:Dictionary={}
	for d in w.caldera_expedition_sites:
		var t:=w.targets.get_node_or_null(d.id) as DescentTarget
		var q:Vector2=d.position
		sites_ok=sites_ok and is_instance_valid(t) and not ids.has(d.id) and not p.outside(Vector3(q.x,p.height(q.x,q.y),q.y)) and p.lava_signed_distance(q.x,q.y)>=4.0 and float(d.seat_spread_m)<=.2401
		ids[d.id]=true
		if d.near:near_count+=1;sectors[int(d.sector)]=true
	check(sites_ok and sectors.size()==8 and near_count>=12,"actual safe separated near equipment across eight compass sectors")
	print("KILAUEA_LAYOUT_ACTUAL ",JSON.stringify(w.caldera_expedition_sites))
	# Before legal launch only, inspect collision readiness across the real
	# survey in independent sites. The tire remains at the fixed ready rim.
	var launch_pose:Transform3D=g.tire.global_transform
	var max_ray:=0.0;var ray_count:=0
	for q in [KilaueaSurveyRegion.START,Vector2(350,100),Vector2(450,200),Vector2(800,300),Vector2(920,460),Vector2(1300,-400),Vector2(2100,1400)]:
		w.sync_region(Vector3(q.x,p.height(q.x,q.y),q.y),Vector3.ZERO);await physics_frame;await physics_frame
		var e:=ray_error(g,q+Vector2(.31,.67))
		if is_finite(e):ray_count+=1;max_ray=maxf(max_ray,e)
	w.sync_region(g.tire.global_position,Vector3.ZERO);await ticks(2)
	check(ray_count==7 and max_ray<.035,"actual streamed Jolt surfaces match authoritative depth across rim and six heat regions")
	check(g.tire.global_transform==launch_pose and g.state=="READY","preflight inspection never alters tire")
	await snap(g,"00-ready")
	var attempts:Array[Dictionary]=[]
	# Fixed compass bearings independently sampled from real rim geometry.
	for bearing in [90.,135.,180.,45.,270.,0.,315.,225.]:attempts.append({"bearing":bearing,"fraction":1.0,"label":"compass"})
	# Additional legal choices use actual visible equipment, never the
	# simulated trajectory. No targets relocated to manufacture contact.
	for d in w.caldera_expedition_sites:
		if d.near and int(d.band)==0:
			var delta:Vector2=d.position-KilaueaSurveyRegion.START
			attempts.append({"bearing":fposmod(rad_to_deg(delta.angle())+90.,360.),"fraction":.8,"label":d.id})
	var seen:Dictionary={};var stats:Array[Dictionary]=[];var total_lava:=0;var max_heat:=0.;var total_path:=0.;var captured_live:=false;var captured_heat:=false;var complete:=0
	for attempt in attempts.slice(0,shot_limit):
		if g.state!="READY":break
		g.aim_slider.value=float(attempt.bearing);g.power_slider.value=lerpf(g.power_slider.min_value,g.power_slider.max_value,float(attempt.fraction))
		var pre_score:int=g.stage_score
		g.launch();check(g.state=="RUNNING","legal actual normal launch "+str(attempt.bearing))
		var peak_heat:=0.;var lava_ticks:=0;var heated_rolling:=false;var observed_ray:=INF;var max_drop:=0.
		var launch_y:float=g.tire.global_position.y
		for i in 60000:
			await physics_frame
			var pos:Vector3=g.tire.global_position
			max_drop=maxf(max_drop,launch_y-pos.y);peak_heat=maxf(peak_heat,g.heat)
			if not captured_live and not native_dir.is_empty() and g.state=="RUNNING" and g.total_path>80.:
				await snap(g,"01-natural-descent");captured_live=true
			if g.state=="RUNNING" and w.surface_kind(pos.x,pos.z)=="LAVA" and g.heat>0.:
				lava_ticks+=1
				if g.tire.linear_velocity.length()>.05 and not g.tire.freeze:heated_rolling=true
				if not is_finite(observed_ray):observed_ray=ray_error(g,Vector2(pos.x,pos.z))
				if not captured_heat and not native_dir.is_empty() and heated_rolling:
					await snap(g,"02-genuine-heat-contact");captured_heat=true
			if g.state!="RUNNING":break
			if i%12000==11999:print("KILAUEA_LIVE ",attempt.bearing," time=",g.time," path=",g.total_path," score=",g.stage_score," heat=",g.heat)
		var ending:bool=g.state=="RESULTS";var result:Dictionary=g.career.last_result
		var new_ids:=0;var actual_evidence:=true
		for id in g.career_hits.hits:
			var e:Dictionary=g.career_hits.hits[id]
			actual_evidence=actual_evidence and float(e.evidence_ns)>0.0 and float(e.speed_mps)>=1.2
			if not seen.has(id):new_ids+=1
			seen[id]=true
		var rest:Dictionary=g.run_rest.snapshot()
		var reason:String=g.event_label.text.split("  •")[0]
		var true_rest:bool=ending and not g.run_failed and float(rest.rest_seconds)>=1.99 and bool(rest.supported)
		var true_outside:bool=ending and g.run_failed and w.outside_map(g.tire.global_position)
		check(ending and (true_rest or true_outside),"genuine sustained rest or genuine boundary failure "+str(attempt.bearing))
		check(actual_evidence and g.stage_score>=pre_score,"actual finite collision evidence and conserved progression")
		if true_rest or true_outside:complete+=1
		total_lava+=lava_ticks;max_heat=maxf(max_heat,peak_heat);total_path+=g.total_path
		var row:Dictionary={"bearing":attempt.bearing,"fraction":attempt.fraction,"aim":attempt.label,"duration_s":g.time,"path_m":g.total_path,"drop_m":max_drop,"top_mps":g.top_speed,"score":g.stage_score,"unique_hits":seen.size(),"new_hits":new_ids,"terminal":reason,"rest":rest,"actual_outside":true_outside,"heat_contact_ticks":lava_ticks,"peak_heat":peak_heat,"moving_heated":heated_rolling,"lava_ray_error_m":observed_ray if is_finite(observed_ray) else null,"position":LabTrace.vec(g.tire.global_position),"passed":result.get("passed",false)}
		stats.append(row);print("KILAUEA_NATURAL_ACTUAL ",JSON.stringify(row))
		if bool(result.get("passed",false)) or not ending:break
		g.advance();await ticks(4)
	check(complete>=mini(3,shot_limit) and total_path>100.,"multiple autonomous actual downhill outcomes, no teleport")
	check(seen.size()>0,"at least one genuine unique physical hit")
	var genuine_heat:bool=total_lava>0 and max_heat>0. and stats.any(func(r):return r.moving_heated and r.lava_ray_error_m!=null and float(r.lava_ray_error_m)<.035)
	if p.basin_heat!=null or OS.get_cmdline_user_args().has("--require-heat"):check(genuine_heat,"genuine rolling heat contact on exact physical surface")
	else:print("KILAUEA_BASELINE_HEAT_OBSERVED ",genuine_heat," ; separate mandatory basin heat regression")
	check(bool(g.career.last_result.get("passed",false)) and g.stage_score>=CareerProgress.STAGE_GOALS[3] and seen.size()>=CareerHitLedger.HIT_GOALS[3],"unchanged actual stage points and six distinct hits earned")
	print("KILAUEA_NATURAL_SUMMARY ",JSON.stringify({"launches":stats.size(),"completed":complete,"total_path_m":total_path,"unique_hits":seen.size(),"score":g.stage_score,"heat_ticks":total_lava,"peak_heat":max_heat,"captures":captures,"outcome":g.career.last_result}))
	print("KILAUEA SURVEY STAGE QA ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
