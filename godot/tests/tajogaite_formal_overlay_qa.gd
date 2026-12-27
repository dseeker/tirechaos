extends SceneTree
# One ordinary five-launch volley, no expanded budget or runtime intervention.
var checks:=0
var failures:=0
var native_dir:=""
var captures:=0
var combo_witness:=false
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
	print("TAJ_CREST_NATIVE ",JSON.stringify({"label":label,"camera":LabTrace.vec(g.camera.global_position),"camera_rotation":LabTrace.vec(g.camera.global_rotation),"fov":g.camera.fov,"tire":LabTrace.vec(g.tire.global_position),"state":g.state,"render":RenderingServer.get_current_rendering_method(),"speed":g.tire.linear_velocity.length(),"path":g.total_path,"score":g.stage_score,"hits":g.career_hits.hits.size(),"shots":g.shots,"actual_result":g.career.last_result}))
	check(rc==OK and g.tire.global_transform==pose,"actual native unaltered subject "+label)
	RenderingServer.render_loop_enabled=false
	RenderingServer.viewport_set_active(root.get_viewport_rid(),false)
	paused=false;captures+=1
func predict_static(w:MountainWorld,origin:Vector2,angle:float,speed:float,effective:float,sites:Array[Dictionary],gates:Array[Vector3],gate_heading:float)->Dictionary:
	var gravity:=float(ProjectSettings.get_setting("physics/3d/default_gravity",9.82))
	var q:=origin;var vel:=Vector2.from_angle(angle)*speed
	var best_dist:Array[float]=[]
	for a in sites:best_dist.append(INF)
	var dt:=.018
	var predicted_gates:Dictionary={}
	var axis:=Vector2.from_angle(gate_heading)
	for i in 300:
		var n:=w.normal_at(q.x,q.y)
		# Static slope projection. Gentle fixed roll drag, no dynamic
		# target or contact model (light first carton mass is negligible).
		var accel:=Vector2(n.x,n.z)*n.y*gravity/effective-vel*.025
		vel+=accel*dt
		var prev:=q;q+=vel*dt
		for k in gates.size():
			var center:=Vector2(gates[k].x,gates[k].z)
			var da:float=(prev-center).dot(axis);var db:float=(q-center).dot(axis)
			if da<0. and db>=0.:
				var crossing:=prev.lerp(q,clampf(-da/maxf(.0001,db-da),0.,1.))
				var ground:=w.height(crossing.x,crossing.y)+.32
				if crossing.distance_to(center)<1.20 and absf(ground-gates[k].y)<1.30:predicted_gates[k]=true
		for j in sites.size():
			best_dist[j]=minf(best_dist[j],q.distance_to(Vector2(sites[j].position)))
		if q.distance_to(origin)>60. or vel.length()<.4:break
	var rank:=0.;var predicted:=0
	for j in sites.size():
		var a:Dictionary=sites[j]
		var tolerance:float=.40 if a.finite_carton else float(a.radius_m)+.10
		var d:=best_dist[j]
		var closeness:=clampf(1.-d/maxf(.25,tolerance*2.),0.,1.)
		rank+=closeness*(1.15 if j==0 else .90)
		if d<tolerance:predicted+=1;rank+=.85
	# Prioritize first actually visible prop alignment, not an incidental
	# downstream crossing that misses the station on entry.
	rank-=minf(4.,best_dist[0]*2.2)
	# Existing visible ground hoops are a real 250pt optional opportunity.
	# Their static predicted plane crossing is testing strategy only.
	rank+=predicted_gates.size()*.72
	return {"rank":rank,"predicted_contacts":predicted,"min_planar_distances_m":best_dist,"predicted_ground_hoops":predicted_gates.keys()}
# Static risk management for a normal player: choose the order of the
# already selected five inputs from map distance and measured source drop,
# not prior actual run traces or outcomes. Attempt riskier directions first
# so the last eligible shot can be a lower-risk supported descent.
func static_boundary_risk(w:MountainWorld,origin:Vector2,bearing:float)->Dictionary:
	var dir:=Vector2.from_angle(deg_to_rad(bearing-90.))
	var h0:=w.height(origin.x,origin.y)
	var last:=origin;var distance:=0.
	for i in range(1,240):
		var q:=origin+dir*float(i*5)
		if w.outside_map(Vector3(q.x,w.height(q.x,q.y),q.y)):break
		last=q;distance=float(i*5)
	var drop:=maxf(0.,h0-w.height(last.x,last.y))
	var risk:=700./maxf(5.,distance)+drop/maxf(5.,distance)*.5
	return {"risk":risk,"straight_source_boundary_distance_m":distance,"source_drop_m":drop}
func run()->void:
	var blind:bool="--taj-crest-blind" in OS.get_cmdline_user_args()
	combo_witness="--taj-crest-combo-witness" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):native_dir=arg.trim_prefix("--capture-dir=")
	if DisplayServer.get_name()=="headless":native_dir=""
	if not native_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(native_dir)
		RenderingServer.render_loop_enabled=false
		RenderingServer.viewport_set_active(root.get_viewport_rid(),false)
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(4)
	for i in 6:g.career.progress.clean_stars[i]=2 if i<3 else 0
	check(g._career_set_stage(3,CareerProgress.Mode.CAREER),"legal clean career entry")
	await ticks(6);g._select_tire(5);g.slow_enabled=false;await ticks(3)
	check(g.career.selected_id=="luxury_car" and g.state=="READY","actual ordinarily eligible stock performance car")
	var w:MountainWorld=g.world;var p:=w.regional_profile as TajogaiteSurveyRegion
	check(p!=null and p.crest_enabled(),"explicit native measured crest")
	var halo:=w.regional_stream.get_node_or_null("Tajogaite2022MeasuredScenicHalo") as MeshInstance3D
	var requested:=TajogaiteScenicHalo.requested()
	var visual:=DisplayServer.get_name()!="headless"
	check((halo!=null)==(requested and visual),"explicit separate measured halo flag controls only rendered scenic mesh")
	if requested and visual:
		check(halo!=null and p.scenic_halo_review.get("view_only",false) and int(p.scenic_halo_review.get("triangles",0))>100 and int(p.scenic_halo_review.get("collision_nodes",-1))==0,"actual verified source halo geometry exists without collision")
		if halo==null:
			print("TAJ_HALO_STATE ",JSON.stringify(p.scenic_halo_review))
			quit(3);return
		check(halo.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and halo.mesh.get_aabb().size.x>3000.,"actual distant measured halo, no added shadow cost")
		var arr:PackedVector3Array=halo.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var nonphysical:=0
		for i in 12:
			var q:Vector3=arr[mini(arr.size()-1,int(i*arr.size()/12))]
			var test_ray:=PhysicsRayQueryParameters3D.create(q+Vector3.UP*30.,q-Vector3.UP*30.,1)
			if w.get_world_3d().direct_space_state.intersect_ray(test_ray).is_empty() and w.outside_map(q):nonphysical+=1
		check(nonphysical==12,"twelve real exterior measured halo points have no physical ground collider")
	else:
		check(p.scenic_halo_review.is_empty(),"original integrated source default/headless scenic policy remains exact")
	print("TAJ_HALO_STATE ",JSON.stringify(p.scenic_halo_review))

	var launch:=p.launch_point();var h0:=w.height(launch.x,launch.y)
	check(launch==Vector2(175,-49) and absf(h0+700.-1046.8795)<.001 and Vector2(g.tire.position.x,g.tire.position.z).distance_to(launch)<.01,"actual alternate survey seat without changing source")
	var ray:=PhysicsRayQueryParameters3D.create(Vector3(launch.x,h0+30.,launch.y),Vector3(launch.x,h0-30.,launch.y),1)
	ray.exclude=[g.tire.get_rid()]
	var contact:=w.get_world_3d().direct_space_state.intersect_ray(ray)
	check(not contact.is_empty() and contact.collider==w.surface and absf(contact.position.y-w.surface_fx_height(launch.x,launch.y))<.035,"actual Jolt support at measured crest")
	var n:=w.normal_at(launch.x,launch.y);var down10:=0;var down20:=0
	for s in 12:
		var dir:=Vector2.from_angle(TAU*s/12.)
		var q:=launch+dir*10.;down10+=int(h0-w.height(q.x,q.y)>.65)
		q=launch+dir*20.;down20+=int(h0-w.height(q.x,q.y)>1.1)
	check(down10>=11 and down20==12 and n.y>.99,"near-summit genuine source has 360-degree receiving slopes")
	var sites:Array[Dictionary]=w.get_meta("tajogaite_crest_sites",[])
	var ids:Dictionary={};var sector_ids:Dictionary={};var valid:=true
	for s in sites:
		valid=valid and s.seat_spread_m<=.2201 and s.normal_y>=.79 and s.lava_clearance_m>=6. and is_instance_valid(w.targets.get_node_or_null(s.id))
		ids[s.id]=true;sector_ids[s.sector]=true
	check(valid and ids.size()==sites.size() and sector_ids.size()>=8 and sites.size()<=24,"ordinary sparse, supported source equipment")
	print("TAJ_CREST_ORIGINAL ",JSON.stringify(w.caldera_expedition_sites))
	print("TAJ_CREST_LAYOUT ",JSON.stringify({"normal":LabTrace.vec(n),"launch":str(launch),"down10":down10,"down20":down20,"sites":sites,"ground_hoops":g.challenges.ground_centers,"ground_heading":g.challenges.ground_course_heading}))
	var gate_ids:Array[String]=[]
	for gate in g.challenges.rings:
		if gate.sequence=="GROUND":gate_ids.append(gate.id)
	check(gate_ids==["B3-GROUND-0","B3-GROUND-1","B3-GROUND-2"] and g.challenges.ground_centers.size()==3 and absf(wrapf(g.challenges.ground_course_heading,-PI,PI))>.25,"same three existing ground hoop IDs, off-neutral static source lane")

	var attempts:Array[Dictionary]=[]
	if blind:
		# Fixed predeclared inputs, not designed around equipment.
		attempts=[{"bearing":90.,"fraction":0.0,"label":"neutral minimum"},{"bearing":0.,"fraction":.68,"label":"north"},{"bearing":120.,"fraction":.90,"label":"120"},{"bearing":210.,"fraction":.84,"label":"210"},{"bearing":300.,"fraction":.74,"label":"300"}]
	else:
		# Predeclare five player inputs from static source contours and actual
		# visible equipment geometry only. Model free rolling acceleration on
		# measured local normals, approximate tyre inertia, and no contact.
		# Does not read real gameplay paths/hits or execute runtime steering.
		var spec:Dictionary=g.effective_spec()
		var effective:float=1.+g.tire.inertia.z/maxf(.001,g.tire.mass*pow(float(spec.radius),2.))
		var candidates:Array[Dictionary]=[]
		for sector in 12:
			var group:Array[Dictionary]=[]
			for a in sites:
				if int(a.sector)==sector:group.append(a)
			if group.is_empty():continue
			group.sort_custom(func(a,b):return int(a.band)<int(b.band))
			var first:Dictionary=group.front();var delta:Vector2=first.position-launch
			var heading:=delta.angle();var best:Dictionary={}
			for fraction in [.68,.82,.95,1.0]:
				var speed:=lerpf(g.power_slider.min_value,g.power_slider.max_value,fraction)
				for offset in [-.15,-.125,-.10,-.075,-.05,-.025,0.,.025,.05,.075,.10,.125,.15]:
					var angle:float=heading+float(offset)
					var choice:=predict_static(w,launch,angle,speed,effective,group,g.challenges.ground_centers,g.challenges.ground_course_heading)
					var rank:float=choice.rank
					if best.is_empty() or rank>float(best.priority):
						best={"bearing":fposmod(rad_to_deg(angle)+90.,360.),"fraction":fraction,"label":str(first.id),"priority":rank,"sector":sector,"predicted_static":choice}
			if not best.is_empty():candidates.append(best)
		candidates.sort_custom(func(a,b):return float(a.priority)>float(b.priority))
		attempts=candidates.slice(0,5)
		for a in attempts:a["static_boundary_risk"]=static_boundary_risk(w,launch,float(a.bearing))
		# Attempt the single most exposed source direction first;
		# otherwise preserve static target-priority order. This does
		# not look at actual trajectories or previous run outcomes.
		var highest:=0
		for i in range(1,attempts.size()):
			if float(attempts[i].static_boundary_risk.risk)>float(attempts[highest].static_boundary_risk.risk):highest=i
		if highest>0 and not combo_witness:
			var first_risk:Dictionary=attempts.pop_at(highest);attempts.push_front(first_risk)
	check(attempts.size()==5 and g.shots==5 and g.career_hits.volleys==1,"one ordinary initial five-shot budget; predeclared all inputs")
	print("TAJ_CREST_AIMS ",JSON.stringify(attempts))
	var completed:=0;var total_path:=0.;var max_speed:=0.;var best_combo:=0;var hits:Dictionary={};var first_cleared:=false
	var final_rested:=false;var final_outside:=false
	var captured_hit:=false;var captured_hoop:=false
	await snap(g,"00-crest-ready")
	if not native_dir.is_empty():
		var ready_pose:Transform3D=g.tire.global_transform
		var initial_manual:int=g.camera.manual
		print("TAJ_FORMAL_CAMERA_DEFAULT ",initial_manual)
		for i in DescentCamera.CYCLE_ORDER.size():
			if g.camera.manual==DescentCamera.Shot.DRONE:break
			g.camera.cycle()
		await ticks(120)
		check(g.camera.manual==DescentCamera.Shot.DRONE,"actual player-selected crest drone under current formal camera cycle")
		await snap(g,"00b-crest-drone")
		for i in DescentCamera.CYCLE_ORDER.size():
			if g.camera.manual==initial_manual:break
			g.camera.cycle()
		await ticks(120)
		check(g.camera.manual==initial_manual and g.tire.global_transform==ready_pose,"restore unchanged formal camera mode; no tire pose edit")

	for shot in attempts:
		if g.state!="READY":break
		g.aim_slider.value=shot.bearing
		g.power_slider.value=lerpf(g.power_slider.min_value,g.power_slider.max_value,shot.fraction)
		var before:=g.tire.global_position as Vector3
		var before_score:int=g.stage_score
		var before_hits:int=g.career_hits.hits.size()
		g.launch();check(g.state=="RUNNING","actual ordinary launch "+str(shot.label))
		var drop:=0.
		for i in 30000:
			await physics_frame
			drop=maxf(drop,before.y-g.tire.global_position.y)
			if not native_dir.is_empty() and g.state=="RUNNING":
				if not captured_hit and g.career_hits.hits.size()>before_hits:
					await snap(g,"01-actual-first-object-hit");captured_hit=true
				if not captured_hoop and g.challenges.rings.any(func(gate):return gate.sequence=="GROUND" and gate.passed):
					await snap(g,"02-actual-ground-hoop");captured_hoop=true
			if g.state!="RUNNING":break
		var rest:Dictionary=g.run_rest.snapshot()
		var ending:bool=g.state=="RESULTS"
		var real_rest:bool=ending and not g.run_failed and float(rest.rest_seconds)>=1.99 and rest.supported
		var real_outside:bool=ending and g.run_failed and w.outside_map(g.tire.global_position)
		check(real_rest or real_outside,"actual terminal supported rest or actual map exit")
		final_rested=real_rest;final_outside=real_outside
		var valid_hits:=true
		for id in g.career_hits.hits:
			var evidence:Dictionary=g.career_hits.hits[id]
			valid_hits=valid_hits and float(evidence.evidence_ns)>0.0 and float(evidence.speed_mps)>=1.2
			hits[id]=evidence
		check(valid_hits and g.stage_score>=before_score and g.career_hits.volleys==1,"actual positive contact evidence and no expanded volley")
		completed+=1;total_path+=g.total_path;max_speed=maxf(max_speed,g.top_speed);best_combo=maxi(best_combo,g.career_hits.best_combo)
		if completed==1:first_cleared=bool(g.career.last_result.get("passed",false))
		print("TAJ_CREST_RUN ",JSON.stringify({"aim":shot,"remaining":g.shots,"hits":hits.size(),"score":g.stage_score,"combo":best_combo,"path":g.total_path,"drop":drop,"speed_mps":g.top_speed,"real_rest":real_rest,"real_outside":real_outside,"result":g.career.last_result}))
		if not ending or bool(g.career.last_result.get("passed",false)) or g.shots<=0:break
		g.advance();await ticks(4)
	var passed:bool=g.career.last_result.get("passed",false)
	check(completed<=5 and g.career_hits.volleys==1,"never replenished shots")
	check(not first_cleared,"ordinary first launch not automatically solved")
	if blind:
		check(not passed,"blind five-throw comparator does not clear career")
	elif combo_witness:
		check(best_combo>=2 and hits.size()>=6,"independent actual ordinary object combo witness")
		check(final_outside and not passed,"out-of-map results remain failed despite real hit/score/combos")
	else:
		check(passed and bool(g.career.last_result.get("recorded",false)) and int(g.career.last_result.get("stars",0))>=1 and hits.size()>=6 and g.stage_score>=3000 and final_rested and not final_outside,"actual six-hit 3000-point recorded career clear within one volley, genuine supported terminal rest")
		check("suv" in g.career.last_result.get("tires",[]),"ordinary actual career unlock from recorded clear")
		check(g.challenges.rings.any(func(gate):return gate.sequence=="GROUND" and gate.passed),"actual existing ground hoop collection achieved")
		await snap(g,"03-actual-career-clear")
		if not native_dir.is_empty():check(captured_hit and captured_hoop and captures==5,"actual native ready, object impact, hoop and recorded stage result captures")
	print("TAJ_CREST_HIT_LEDGER ",JSON.stringify(hits))
	print("TAJ_CREST_SUMMARY ",JSON.stringify({"blind":blind,"combo_witness":combo_witness,"complete":completed,"hits":hits.size(),"combo":best_combo,"clear":passed,"recorded":g.career.last_result.get("recorded",false),"valid_terminal_rest":final_rested,"terminal_outside":final_outside,"total_path_m":total_path,"max_speed_mps":max_speed,"checks":checks,"failures":failures,"score":g.stage_score,"volley":g.career_hits.volleys,"captures":captures,"actual_result":g.career.last_result}))
	# Native QA only cleanup after all observed gameplay/captures.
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
