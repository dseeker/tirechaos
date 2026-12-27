extends SceneTree
## Actual ordinary game entry, meter-grid collision and actual natural rolls.
## Seed only prior-stage clean eligibility; never inject velocity, hit or pose.
var checks:=0
var failures:=0
var native_dir:=""
var baseline:=false
var target_replay:=false
var proof_count:=0
var normal_review:=false
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func ticks(n:int)->void:
	for i in n:await physics_frame
func snap(g:Node3D,label:String)->void:
	if native_dir.is_empty():return
	paused=true
	var pose:Transform3D=g.tire.global_transform
	RenderingServer.viewport_set_active(root.get_viewport_rid(),true)
	RenderingServer.render_loop_enabled=true
	for i in 12:await RenderingServer.frame_post_draw
	var rc:=root.get_texture().get_image().save_png(native_dir.path_join(label+".png"))
	print("TAJ_NATIVE ",JSON.stringify({"label":label,"camera":LabTrace.vec(g.camera.global_position),"tire":LabTrace.vec(g.tire.global_position),"fov":g.camera.fov,"shot":g.camera.shot,"speed":g.tire.linear_velocity.length(),"path":g.total_path,"score":g.stage_score,"state":g.state,"render":RenderingServer.get_current_rendering_method()}))
	check(rc==OK and g.tire.global_transform==pose,"actual native unaltered subject "+label)
	RenderingServer.render_loop_enabled=false
	RenderingServer.viewport_set_active(root.get_viewport_rid(),false)
	paused=false;proof_count+=1
func ray_error(g:Node3D,p:Vector2)->float:
	var w:MountainWorld=g.world;var y:=w.surface_fx_height(p.x,p.y)
	var ray:=PhysicsRayQueryParameters3D.create(Vector3(p.x,y+40,p.y),Vector3(p.x,y-40,p.y),1)
	ray.exclude=[g.tire.get_rid()]
	var hit:=w.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.collider!=w.surface:return INF
	return absf(hit.position.y-y)
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):native_dir=a.trim_prefix("--capture-dir=")
		if a=="--taj-proof-baseline":baseline=true
		if a=="--taj-proof-target-replay":target_replay=true
		if a=="--taj-proof-normal-review":normal_review=true
	if not native_dir.is_empty() and DisplayServer.get_name()!="headless":
		DirAccess.make_dir_recursive_absolute(native_dir)
		RenderingServer.render_loop_enabled=false
		RenderingServer.viewport_set_active(root.get_viewport_rid(),false)
	else:native_dir=""
	check(not WorldPreviewProfile.enabled(TajogaiteSurveyRegion.FLAG,PackedStringArray([TajogaiteSurveyRegion.FLAG]),false,true),"explicit Web fallback policy")
	check(not WorldPreviewProfile.enabled(TajogaiteSurveyRegion.FLAG,PackedStringArray(),true,false),"native default remains authored Caldera")
	check(not WorldPreviewProfile.enabled(TajogaiteSurveyRegion.FLAG,PackedStringArray([TajogaiteSurveyRegion.FLAG,"--no-tajogaite-survey-native"]),false,false),"explicit negative wins")
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(4)
	for i in 6:g.career.progress.clean_stars[i]=2 if i<3 else 0
	check(g._career_set_stage(3,CareerProgress.Mode.CAREER),"legal clean career entry")
	await ticks(6)
	var w:MountainWorld=g.world
	if baseline:
		check(w.regional_profile is CalderaErodedRegion,"ordinary authored Caldera unchanged")
	else:check(w.regional_profile is TajogaiteSurveyRegion,"explicit measured Tajogaite selected")
	if (baseline and not w.regional_profile is CalderaErodedRegion) or (not baseline and not w.regional_profile is TajogaiteSurveyRegion):quit(3);return
	g._select_tire(5);g.slow_enabled=false;await ticks(3)
	check(g.career.selected_id=="luxury_car" and g.state=="READY","actual legal performance-car ready state")
	check(g.stage_score==0 and g.career_hits.hits.is_empty() and g.heat==0,"actual stage begins with no manufactured score/hit/heat")
	if not baseline:
		var p:=w.regional_profile as TajogaiteSurveyRegion
		print("TAJ_SOURCE ",JSON.stringify(p.survey_snapshot()))
		if TajogaiteMeasuredNormalField.requested():
			check(p.measured_normals!=null and p.measured_normals.verified and p.measured_normals.witness_count==10,"verified measured sub-metre source normal data, encoding, registration and void witnesses")
			if not native_dir.is_empty():check(p.measured_normals.texture!=null and p.measured_normals.texture.get_size()==Vector2(3924,3104) and bool(w.ground_material.get_shader_parameter("use_measured_normal")),"actual native shader uses genuine measured normal texture")
		else:check(p.measured_normals==null and not bool(w.ground_material.get_shader_parameter("use_measured_normal")),"ordinary source unchanged without explicit normal flag")
		check(w.physical_bounds()==[-142.,658.,-240.,240.] and w.regional_stream.coarse.size()==15,"800x480m actual playable source, 15 tiles")
		check(p.field.values.size()==1178*933 and p.field.sample_post(-12,0)>1048.9 and p.field.sample_post(-12,0)<1049.2,"resampled measured 1m launch elevation independently pinned")
		check(p.field.sample_post(848,470)==TajogaiteSurveyField.NODATA,"source nodata not fabricated")
		check(bool(w.ground_material.get_shader_parameter("irregular_heat_art"))==p.irregular_heat_enabled(),"explicit irregular fictional heat material policy, no source hazard change")
		check(bool(w.ground_material.get_shader_parameter("thermal_skin_art"))==p.thermal_skin_enabled(),"explicit bounded thermal skin policy, no source hazard change")
		check(w.ground_material.shader.resource_path=="res://shaders/tajogaite_survey.gdshader" and w.ground_material.get_shader_parameter("authored_heat_sites")==PackedVector4Array(TajogaiteSurveyRegion.AUTHORED_HAZARDS),"native geographic photo material / exact authored heat contract")
		if not native_dir.is_empty():
			check(p.field.photo_texture!=null and p.field.photo_texture.get_size()==Vector2(3924,3104),"actual same-year source image loaded in rendered stage")
			check(p.apron_triangles>1000,"actual measured, nonphysical and masked apron mesh")
		check(w.caldera_expedition_sites.size()>=24,"actual sparse terrain-seated equipment")
		var layout_ok:=true;var ids:Dictionary={}
		for d in w.caldera_expedition_sites:
			var q:Vector2=d.position
			var target:=w.targets.get_node_or_null(d.id) as DescentTarget
			layout_ok=layout_ok and is_instance_valid(target) and not ids.has(d.id) and not p.outside(Vector3(q.x,p.height(q.x,q.y),q.y)) and p.lava_signed_distance(q.x,q.y)>=4.0 and float(d.seat_spread_m)<=.2401
			ids[d.id]=true
		check(layout_ok,"all ordinary shaft/site targets physically seat on measured source and clear heat")
		print("TAJ_LAYOUT ",JSON.stringify(w.caldera_expedition_sites))
		var original_pose:Transform3D=g.tire.global_transform
		var rays:=0;var max_error:=0.0
		for j in 3:
			for i in 5:
				var q:=p.minimum+Vector2(80.+i*160.,80.+j*160.)
				w.sync_region(Vector3(q.x,p.height(q.x,q.y),q.y),Vector3.ZERO);await ticks(2)
				for delta in [Vector2(0,0),Vector2(.23,.41),Vector2(11.61,-15.27),Vector2(-12.2,7.8)]:
					var er:=ray_error(g,q+delta)
					if is_finite(er):rays+=1;max_error=maxf(max_error,er)
		w.sync_region(g.tire.global_position,Vector3.ZERO);await ticks(3)
		check(rays==60 and max_error<.035,"60 real Jolt rays across all 15 independent source tiles, exact physical diagonal")
		check(g.tire.global_transform==original_pose and g.state=="READY","physical preflight never moves tire")
		print("TAJ_JOLT ",rays," max_error_m=",max_error)
	await snap(g,"00-ready")
	if not native_dir.is_empty():
		# Use the game's actual C-key camera cycle, as a player would, while
		# the unlaunched tire remains supported at the real summit.
		var ready_pose:Transform3D=g.tire.global_transform
		for i in 4:g.camera.cycle()
		await ticks(120)
		check(g.camera.manual==DescentCamera.Shot.DRONE,"actual player-selected drone")
		await snap(g,"00b-ready-drone")
		for i in 2:g.camera.cycle()
		await ticks(120)
		check(g.camera.manual==DescentCamera.Shot.HERO,"actual player-selected close hero")
		await snap(g,"00c-ready-hero")
		for i in 2:g.camera.cycle()
		await ticks(120)
		check(g.camera.manual==DescentCamera.Shot.DIRECTOR and g.tire.global_transform==ready_pose,"restore ordinary director; no tire pose edit")
	var attempts:Array[Dictionary]=[]
	if baseline:
		attempts=[{"bearing":270.,"fraction":.90,"label":"authored-normal"}]
	else:
		# Three ordinary route headings with source-independent real compass
		# inputs, then optional visible equipment aiming. Never move a target.
		attempts=[{"bearing":90.,"fraction":.90,"label":"west-normal"},{"bearing":45.,"fraction":.95,"label":"southwest"},{"bearing":135.,"fraction":1.0,"label":"northwest"}]
		var visible_downhill:Array[Dictionary]=[]
		for d in w.caldera_expedition_sites:
			if d.near and int(d.band)==0:
				var delta:Vector2=d.position-TajogaiteSurveyRegion.START
				var down:float=w.height(TajogaiteSurveyRegion.START.x,TajogaiteSurveyRegion.START.y)-w.height(d.position.x,d.position.y)
				if down>0.:visible_downhill.append({"bearing":fposmod(rad_to_deg(delta.angle())+90.,360.),"label":d.id,"drop":down})
		visible_downhill.sort_custom(func(a,b):return float(a.drop)>float(b.drop))
		for target in visible_downhill:
			for fraction in [.95,1.]:
				var aim_try:Dictionary=target.duplicate();aim_try["fraction"]=fraction;attempts.append(aim_try)
	# Render only one representative natural shot in native; the headless
	# path performs several terminal natural runs and positive hit evidence.
	if target_replay and not baseline:
		# Independently replay the observed legal aim using only visible
		# equipment location and player power input; no trajectory edits.
		var target:=w.targets.get_node("B3-TAJ-00-01") as DescentTarget
		var delta:=Vector2(target.position.x,target.position.z)-TajogaiteSurveyRegion.START
		attempts=[{"bearing":fposmod(rad_to_deg(delta.angle())+90.,360.),"fraction":.95,"label":"B3-TAJ-00-01-fresh-legal"}]
	if not native_dir.is_empty():attempts=attempts.slice(0,1)
	var complete:=0;var hits:Dictionary={};var total_path:=0.;var max_speed:=0.;var heated_moving_total:=0;var shot_rows:Array[Dictionary]=[]
	for shot in attempts.slice(0,12):
		if g.state!="READY":break
		g.aim_slider.value=float(shot.bearing)
		g.power_slider.value=lerpf(g.power_slider.min_value,g.power_slider.max_value,float(shot.fraction))
		var launch_pose:Vector3=g.tire.global_position
		var before_score:int=g.stage_score
		g.launch();check(g.state=="RUNNING","actual ordinary physical launch "+str(shot.label))
		var heat_ticks:=0;var heated_moving:=0;var heat_ray:=INF;var peak_heat:=0.;var drop_m:=0.;var captured_live:=false;var captured_hit:=false
		for i in ((3600 if target_replay else 1800) if not native_dir.is_empty() else 30000):
			await physics_frame
			drop_m=maxf(drop_m,launch_pose.y-g.tire.global_position.y);peak_heat=maxf(peak_heat,g.heat)
			if g.heat>0. and g.state=="RUNNING" and w.surface_kind(g.tire.global_position.x,g.tire.global_position.z)=="LAVA":
				heat_ticks+=1
				if g.tire.linear_velocity.length()>.05 and not g.tire.freeze:
					heated_moving+=1
					if not is_finite(heat_ray):heat_ray=ray_error(g,Vector2(g.tire.global_position.x,g.tire.global_position.z))
					if not native_dir.is_empty() and not FileAccess.file_exists(native_dir.path_join("02b-actual-heat.png")):await snap(g,"02b-actual-heat")
					if not native_dir.is_empty() and heated_moving>=60 and not FileAccess.file_exists(native_dir.path_join("02c-sustained-heat.png")):await snap(g,"02c-sustained-heat")
					if not native_dir.is_empty() and heated_moving>=180 and not FileAccess.file_exists(native_dir.path_join("02d-deep-moving-heat.png")):await snap(g,"02d-deep-moving-heat")
			if not native_dir.is_empty() and not captured_live and g.state=="RUNNING" and g.total_path>22.:
				await snap(g,"01-natural-roll");captured_live=true
				if normal_review:break
			if not native_dir.is_empty() and not captured_hit and g.career_hits.hits.size()>0 and g.state=="RUNNING":
				await snap(g,"02-genuine-target-impact");captured_hit=true
			if g.state!="RUNNING":break
			if not native_dir.is_empty() and (not target_replay or (captured_hit and heated_moving>=180)) and g.total_path>85.:
				await snap(g,"03-natural-downhill");break
		var ending:bool=g.state=="RESULTS";var rest:Dictionary=g.run_rest.snapshot()
		var true_rest:bool=ending and not g.run_failed and float(rest.rest_seconds)>=1.99 and bool(rest.supported)
		var true_outside:bool=ending and g.run_failed and w.outside_map(g.tire.global_position)
		var valid_hits:=true
		for id in g.career_hits.hits:
			var evidence:Dictionary=g.career_hits.hits[id]
			valid_hits=valid_hits and float(evidence.evidence_ns)>0.0 and float(evidence.speed_mps)>=1.2
			hits[id]=evidence
		check(valid_hits and g.stage_score>=before_score,"all earned hits have actual positive finite contact evidence")
		if native_dir.is_empty():check(ending and (true_rest or true_outside),"genuine terminal supported rest or actual source boundary "+str(shot.label))
		if true_rest or true_outside:complete+=1
		if heated_moving>0 and is_finite(heat_ray) and heat_ray<.035:heated_moving_total+=heated_moving
		var row={"bearing":shot.bearing,"fraction":shot.fraction,"aim":shot.label,"path_m":g.total_path,"duration_s":g.time,"drop_m":drop_m,"speed_mps":g.top_speed,"score":g.stage_score,"hits":hits.size(),"heat_contact_ticks":heat_ticks,"moving_heat_ticks":heated_moving,"heat_actual_ray_error_m":heat_ray if is_finite(heat_ray) else null,"peak_heat":peak_heat,"terminal":ending,"rest":rest,"actual_outside":true_outside,"position":LabTrace.vec(g.tire.global_position)}
		shot_rows.append(row);print("TAJ_ACTUAL ",JSON.stringify(row));total_path+=g.total_path;max_speed=maxf(max_speed,g.top_speed)
		if not native_dir.is_empty():break
		if not ending:break
		if bool(g.career.last_result.get("passed",false)) or (not baseline and complete>=3 and hits.size()>0):break
		g.advance();await ticks(4)
	if native_dir.is_empty() and not baseline:
		check((complete>=1 if target_replay else complete>=3) and total_path>100.,"autonomous terminal outcomes and substantial measured descent")
		check(hits.size()>0,"at least one genuine ordinary positive target impact")
		check(heated_moving_total>0,"actual moving tire contacts fictional heat on exact Jolt measured surface")
		print("TAJ_HIT_LEDGER ",JSON.stringify(hits))
	if not native_dir.is_empty():
		check(proof_count>=2 and total_path>20.,"actual native ready + ordinary moving gameplay captures")
		if target_replay:
			check(hits.size()>0 and heated_moving_total>=180,"native legal action replay has actual target impact and sustained moving heat contact")
			print("TAJ_HIT_LEDGER ",JSON.stringify(hits))
	print("TAJ_SUMMARY ",JSON.stringify({"baseline":baseline,"complete":complete,"total_path_m":total_path,"max_speed_mps":max_speed,"hits":hits.size(),"moving_heat_ticks_verified":heated_moving_total,"captures":proof_count,"shots":shot_rows,"checks":checks,"failures":failures}))
	print("TAJOGAITE ACTUAL STAGE QA ",checks," checks, ",failures," failures")
	# All assertions and capture traces are finalized. A real native run
	# may end while an actual impact/rolling voice is still playing.
	# Explicitly stop and detach only these QA scene resources, allowing
	# the audio mixer and deferred scene deletion to finish before exit.
	# No game logic or audio behavior changed during any observed run.
	if is_instance_valid(g):
		for child in g.find_children("*","AudioStreamPlayer3D",true,false):
			child.stop();child.stream=null
		for child in g.find_children("*","AudioStreamPlayer",true,false):
			child.stop();child.stream=null
		g.queue_free()
		for i in 12:await process_frame
		OS.delay_msec(300)
		for i in 6:await process_frame
	if not native_dir.is_empty():RenderingServer.viewport_set_active(root.get_viewport_rid(),true)
	quit(1 if failures>0 else 0)
