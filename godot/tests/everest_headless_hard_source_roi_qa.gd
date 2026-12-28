extends SceneTree
## Actual current route plus independent opt-in geographic impact camera qualification, no raster.
## Developer-staged initial pose once; actual solver, ledger, director run thereafter.
const Progress=preload("res://scripts/career_progress.gd")
const Route=preload("res://tests/everest_ballistic_route.gd")
const Framing=preload("res://scripts/impact_framing.gd")
const MaterialReview=preload("res://scripts/everest/everest_dated_snow_material.gd")
const RadialArt=preload("res://scripts/everest/everest_target_radial_art.gd")
const MatchedArt=preload("res://tests/everest_art_matched_native_witness.gd")
const PairFrame=preload("res://scripts/geographic_pair_framing.gd")
var g:Node3D
var roi_sampled:=false
var failures:=0
var checks:=0
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func check(ok:bool,reason:String)->bool:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+reason);return ok
func finish(code:int)->void:
	if is_instance_valid(g):g.trace.close()
	Engine.time_scale=1.
	print("EVEREST BALLISTIC ROUTE QA ",checks," checks, ",failures," failures")
	quit(code)
func candidates()->Array[Dictionary]:
	var sites:Array[Dictionary]=[];var summit:Vector3=g.world.summit_position()
	for list in g.targets.placements.values():
		for item in list:
			var p:Vector2=item.position
			var d:=p.distance_to(Vector2(summit.x,summit.z))
			if d<700.:sites.append({"item":item,"distance":d})
	sites.sort_custom(func(a:Dictionary,b:Dictionary):return a.distance<b.distance if not is_equal_approx(a.distance,b.distance) else str(a.item.id)<str(b.item.id))
	return sites
func route_from_live()->Dictionary:
	var live:Array[RigidBody3D]=[];var summit:Vector3=g.world.summit_position()
	for target in g.targets.live.values():
		if is_instance_valid(target) and not target.freeze and target.mass>0.:live.append(target)
	live.sort_custom(func(a:RigidBody3D,b:RigidBody3D):return a.global_position.distance_squared_to(summit)<b.global_position.distance_squared_to(summit) if not is_equal_approx(a.global_position.distance_squared_to(summit),b.global_position.distance_squared_to(summit)) else str(a.get_meta("target_id"))<str(b.get_meta("target_id")))
	for body in live.slice(0,8):
		var route:=Route.choose(g,body)
		if not route.is_empty():return route
	return {}
func actual_dem_ray(point:Vector3)->bool:
	var h:float=g.world.height(point.x,point.z)
	var q:=PhysicsRayQueryParameters3D.create(Vector3(point.x,h+80.,point.z),Vector3(point.x,h-80.,point.z),1)
	var hit:Dictionary=g.world.get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty() and hit.collider.is_in_group("everest_snow_surface") and absf(float(hit.position.y)-h)<.04
func run()->void:
	if DisplayServer.get_name()!="headless":printerr("EVEREST_ROUTE_QA is headless only");quit(2);return
	check(is_equal_approx(float(ProjectSettings.get_setting("physics/3d/default_gravity")),Route.GRAVITY),"ballistic candidate uses actual source gravity")
	g=load("res://scenes/everest_nextgen_stage.tscn").instantiate();root.add_child(g);await ticks(3)
	var p:=Progress.new();p.clean_stars=[3,3,3,3,3,3];p.clean_scores=[2000,3000,3500,4000,4500,5000];p.mastery_stars=[3,3,3,3,3,3];p.selected_tire="monster_truck"
	p.records["mastery:irish_meadows:quarry_loader"]={"clears":1,"best_stars":2};p.records["mastery:irish_meadows:mining_truck"]={"clears":1,"best_stars":3}
	g.use_profile(p,Progress.Mode.MASTERY,true);await ticks(5)
	if not check(g.state=="READY" and g.career.read_only and g.world.is_true_scale_everest() and g.selected_tire_id=="monster_truck" and is_equal_approx(g.tire.mass,205.),"actual eligible real DEM stock Monster205kg"):finish(3);return
	root.size=Vector2i(1280,720)
	var args:=OS.get_cmdline_user_args()
	var mask_path:=""
	for arg in args:
		if arg.begins_with(MaterialReview.DIR):mask_path=arg.trim_prefix(MaterialReview.DIR).path_join("everest-april2024-qualified-snow-class-prior.png")
	var source_mask:=Image.new()
	if not check(FileAccess.get_sha256(mask_path)==MaterialReview.MASK_SHA and source_mask.load(mask_path)==OK and root.size==Vector2i(1280,720),"actual qualified mask and same logical viewport"):finish(3);return
	var expected_relief:bool="--everest-survey-relief" in args and not "--no-everest-survey-relief" in args
	var expected_review:bool="--everest-impact-framing-review" in args and not "--no-everest-impact-framing-review" in args
	check(g.director.impact_frame_review==expected_review,"exact reversible geographic camera review flag")
	var expected_pair:bool=expected_review and "--everest-impact-pair-envelope-review" in args and not "--no-everest-impact-pair-envelope-review" in args
	check(g.director.impact_pair_envelope_review==expected_pair,"exact reversible pair envelope dependency flag")
	var dem=EverestTerrain.DEM
	check(dem.dimensions==Vector2i(257,257) and dem.spacing_m==30. and dem.elevation_m.size()==66049 and g.world.survey_relief_visual==expected_relief,"actual 30m GLO-30 regional DEM and exact selected visual survey option")
	if expected_relief:check(g.world.visual_material.get_shader_parameter("survey_relief_visual")==true and is_instance_valid(g.world.visual_material.get_shader_parameter("survey_relief_map")),"actual current survey relief material/texture resource bound (not raster)")
	var mask:Texture2D=g.world.visual_material.get_shader_parameter("dated_snow_class_prior")
	if not check(expected_review and expected_pair and expected_relief and MaterialReview.FEATURE in args and MaterialReview.NEGATIVE not in args and RadialArt.allowed() and not PhotogrammetryDetail.allowed() and g.world.get_meta("dated_snow_material_active",false) and g.world.visual_material.shader.resource_path==MaterialReview.CANDIDATE and mask!=null and mask.get_size()==Vector2(769,769),"actual combined declared flags, dated class shader and exact guarded mask binding, no physical hull variant"):finish(3);return
	var chosen:=route_from_live()
	if chosen.is_empty():
		# Normal streaming and target activation before release. No fabricated
		# target, pose or unfreeze. Search is bounded around original summit.
		for site in candidates().slice(0,12):
			var q:Vector2=site.item.position;var point:=Vector3(q.x,g.world.height(q.x,q.y)+1.,q.y)
			g.world.request_chunks(point);g.targets.sync(point);await ticks(3)
			var body:RigidBody3D=g.targets.live.get(site.item.id)
			if not is_instance_valid(body) or body.freeze:continue
			chosen=Route.choose(g,body)
			if not chosen.is_empty():break
	if not check(not chosen.is_empty(),"actual named active target and clear oblique Jolt sphere/cylinder sweep on measured cliff region"):finish(4);return
	var target:RigidBody3D=chosen.target;var target_id:String=chosen.id
	# Headless runtime omits live MeshInstance children; exercise exact visual
	# adapter separately on an unattached node with same real registered spec.
	var spec:Dictionary={}
	for list in g.targets.placements.values():
		for candidate:Dictionary in list:
			if candidate.id==target_id:spec=candidate;break
	var mi:=MeshInstance3D.new();var bound:=RadialArt.attach(mi,spec) if not spec.is_empty() else false
	var matched:bool=bound and mi.has_meta("everest_radial_source") and mi.mesh is ArrayMesh and mi.mesh.surface_get_array_index_len(0)==3840 and mi.material_override is StandardMaterial3D and mi.material_override.albedo_texture!=null and mi.material_override.normal_texture!=null and mi.material_override.roughness_texture!=null
	print("COMBINED_ACTUAL_SOURCE_BINDING ",JSON.stringify({"material_shader":g.world.visual_material.shader.resource_path,"active_mask_meta":g.world.get_meta("dated_snow_material_active",false),"actual_detached_radial_adapter":matched,"target_visual_runtime":g.targets.visual,"actual_target_id":target_id,"radial_source":mi.get_meta("everest_radial_source",""),"near_index_count":mi.mesh.surface_get_array_index_len(0) if bound else 0,"not_rendered":true}))
	mi.free()
	if not check(matched and target_id=="EVEREST-TARGET-1474" and not g.targets.visual,"actual exact named detached radial child adapter source binding; no headless live render"):finish(3);return
	var start:Vector3=chosen.start;var velocity:Vector3=chosen.velocity;var spin:Vector3=chosen.spin;var basis:Basis=chosen.basis
	var witness:Dictionary={"id":target_id,"category":chosen.target_category,"mass_kg":chosen.target_mass,"target_initial":LabTrace.vec(chosen.target_start),"target_initial_velocity":LabTrace.vec(chosen.target_velocity),"start":LabTrace.vec(start),"velocity":LabTrace.vec(velocity),"spin":LabTrace.vec(spin),"heading":chosen.heading,"initial_clearance_m":chosen.actual_initial_clearance,"source_relief":chosen.source_relief,"sphere":chosen.sphere,"cylinder":chosen.cylinder,"counts":chosen.counts}
	witness["survey_relief_visual"]=g.world.survey_relief_visual
	witness["actual_dem_dimensions"]=[dem.dimensions.x,dem.dimensions.y]
	check(actual_dem_ray(start) and actual_dem_ray(target.global_position),"actual Jolt terrain heights agree with measured DEM at staged start and target")
	print("EVEREST_BALLISTIC_CANDIDATE ",JSON.stringify(witness))
	if not check(not target.freeze and target.collision_layer==2 and target.is_in_group("everest_nextgen_target") and g.launch(8.,float(chosen.heading)) and g.stage_score==0 and g.hit_ids.is_empty(),"actual named dynamic target active, legal attempt no phantom score"):finish(4);return
	g.tire.freeze=true;g.tire.global_transform=Transform3D(basis,start);g.last_position=start
	g.world.request_chunks(start,velocity);g.targets.sync(start)
	g.director.start_measurement(g.tire);g.director.manual_view=0;g.director.formation_enabled=false;g.director.initialized=false
	# Initial declared close side/rear view, not an after-release cut. The
	# actual stage director has exclusive ownership thereafter.
	var trajectory:=Vector3(velocity.x,0,velocity.z).normalized();var side:=trajectory.cross(Vector3.UP)
	var eye:=start-trajectory*4.5+side*2.0+Vector3.UP*1.5
	eye.y=maxf(eye.y,g.world.height(eye.x,eye.z)+1.)
	g.director.global_position=eye;g.director.look_at(start)
	g.tire.freeze=false;g.tire.linear_velocity=velocity;g.tire.angular_velocity=spin
	g.cinematic_clock_usec=Time.get_ticks_usec()
	var hit:Dictionary={};var hit_frame:=-1;var first_snow:=-1;var pre_clear_count:=0;var before_terrain:=0;var before_drop:=0.;var before_horizontal:=0.;var max_axis_change:=0.;var hit_axis_change:=0.;var target_before:=target.linear_velocity;var target_at_hit:=Vector3.ZERO;var target_vel_peak:=0.;var target_delta_v:=0.;var target_movement:=0.;var pre_v:=velocity;var post_angle:=0.;var actual_hit_pos:=Vector3.ZERO
	var samples:Array[Dictionary]=[];var active_rows:Array[Dictionary]=[];var continue_frames:=0;var ended:=false;var post_path:=0.;var actual_ground:=0;var ground_impulse:=0.;var post_ground:=0;var post_position:=Vector3.ZERO
	var prior_target_vel:=target.linear_velocity;var prior_tire_vel:=velocity;var prior_target_vel2:=prior_target_vel;var prior_tire_vel2:=prior_tire_vel
	for i in 740:
		await physics_frame
		if not is_instance_valid(target):break
		var pos:Vector3=g.tire.global_position;var vel:Vector3=g.tire.linear_velocity;var tvel:=target.linear_velocity;var tpos:=target.global_position
		var axis:Vector3=g.tire.global_basis.z.normalized();max_axis_change=maxf(max_axis_change,axis.angle_to(basis.z.normalized()))
		var clearance:float=pos.y-g.world.height(pos.x,pos.z)-g.radius
		if hit.is_empty():
			if clearance>1.:pre_clear_count+=1
			before_drop=maxf(before_drop,start.y-pos.y);before_horizontal=maxf(before_horizontal,Vector2(start.x-pos.x,start.z-pos.z).length())
		for m in g.tire.surface_manifolds:
			if is_instance_valid(m.collider) and m.collider.is_in_group("everest_snow_surface") and float(m.impulse)>0.:
				actual_ground+=1;ground_impulse=maxf(ground_impulse,float(m.impulse))
				if first_snow<0:first_snow=i
				if hit.is_empty():before_terrain+=1
				else:post_ground+=1
		if hit.is_empty() and g.hit_ids.has(target_id):
			for e:Dictionary in g.score_events:
				if e.event=="physical_target_hit" and e.data.id==target_id and e.data.source=="tire":hit=e.data;break
			if not hit.is_empty():
				hit_frame=i;target_before=prior_target_vel2;target_at_hit=tpos;pre_v=prior_tire_vel2;actual_hit_pos=pos;hit_axis_change=max_axis_change
		if not hit.is_empty():
			target_vel_peak=maxf(target_vel_peak,tvel.length());target_delta_v=maxf(target_delta_v,(tvel-target_before).length());target_movement=maxf(target_movement,tpos.distance_to(target_at_hit))
			if vel.length()>1. and pre_v.length()>1.:post_angle=maxf(post_angle,vel.angle_to(pre_v))
		var seq:ImpactCinematic=g.director.impact_cinematic
		var projected:=Framing.projected(g.director,pos,g.tire.global_basis,g.radius,float(g.spec.width))
		var proj_rect:Rect2=projected.bounds
		var actual_pair:=PairFrame.project(g.director,pos,g.tire.global_basis,g.radius,float(g.spec.width),PairFrame.target_points(target)) if seq.active and seq.paired else {}
		if not roi_sampled and g.hit_ids.has(target_id) and seq.active and seq.paired and actual_pair.get("full",false) and tvel.length()>=2. and tpos.distance_to(chosen.target_start)>=2. and g.snow_releases==0:
			roi_sampled=true
			var roi:=MatchedArt.new()._source_roi(g,g.director,source_mask)
			print("ACTUAL_HEADLESS_HARD_SOURCE_ROI ",JSON.stringify({"positive_count":roi.positive.size(),"negative_count":roi.negative.size(),"tick":i,"tire":LabTrace.vec(pos),"target":LabTrace.vec(tpos),"camera":LabTrace.vec(g.director.global_position),"camera_transform":str(g.director.global_transform),"actual_same_pair_full":actual_pair.full,"headless_geometry_only":true,"hard_source_roi":roi,"mask_sha256":MaterialReview.MASK_SHA}))
		var row:Dictionary={"actual_pair_envelope":actual_pair,"pair_review":g.director.impact_pair_envelope_last.duplicate(true),"impact_review":g.director.impact_frame_review_last.duplicate(true),"tire_height_ratio":proj_rect.size.y,"tick":i,"sim_s":g.elapsed,"p":LabTrace.vec(pos),"v":LabTrace.vec(vel),"axis":LabTrace.vec(axis),"spin":LabTrace.vec(g.tire.angular_velocity),"clearance_m":clearance,"target_p":LabTrace.vec(tpos),"target_v":LabTrace.vec(tvel),"target_freeze":target.freeze,"score":g.stage_score,"hit_count":g.hit_ids.size(),"active":seq.active,"paired":seq.paired,"target_framed":g.director.is_position_in_frustum(tpos),"full_tire":projected.full,"camera":LabTrace.vec(g.director.global_position),"relative_camera":LabTrace.vec(g.director.global_position-pos),"camera_m":g.director.global_position.distance_to(pos),"camera_ground_m":g.director.global_position.y-g.world.height(g.director.global_position.x,g.director.global_position.z),"focal_mm":g.director.optic.focal_mm,"time_factor":Engine.time_scale,"view":g.director.view,"state":g.state}
		samples.append(row)
		if seq.active:active_rows.append(row)
		if hit_frame>=0 and not seq.active and seq.elapsed>=4.0:
			if not ended:post_position=pos;ended=true
			continue_frames+=1;post_path=maxf(post_path,pos.distance_to(post_position))
			if continue_frames>=50:break
		if g.state!="RUNNING":break
		prior_target_vel2=prior_target_vel;prior_target_vel=tvel;prior_tire_vel2=prior_tire_vel;prior_tire_vel=vel
	check(roi_sampled,"actual same paired source ray ROI sampled (not raster)")
	check(not hit.is_empty() and float(hit.get("speed_mps",0.))>=25. and float(hit.get("normal_impulse_ns",0.))>0.,"actual named >=90km/h positive Jolt solver contact")
	check(before_drop>=8. and before_horizontal>=6. and pre_clear_count>=15 and before_terrain==0,"actual unobstructed falling/oblique airborne approach before named hit")
	check(hit_axis_change>.25 and post_angle>.15,"actual rotational change and post-impact velocity deflection")
	check(target_delta_v>=2. and target_movement>=2. and target_vel_peak>=2.,"actual dynamic named target displaced and solver momentum response")
	check(ended and continue_frames>=40 and post_path>=3. and g.state=="RUNNING" and is_equal_approx(Engine.time_scale,1.),"actual completed four-second orbit with live continued physical descent")
	var pair_full:=0;var pair_changed:=0;var pair_verified:=0;var pair_reasons:Dictionary={};var full:=0;var close:=0;var corrected:=0;var corrected_verified:=0;var final_clear:=0;var final_los:=0;var reasons:Dictionary={};var paired:=0;var pair_visible:=0;var min_ground:=INF;var max_angle:=0.;var least_factor:=1.
	if not active_rows.is_empty():
		var first:Array=active_rows[0].relative_camera
		for row in active_rows:
			full+=int(row.full_tire);close+=int(row.tire_height_ratio>=.18 and row.tire_height_ratio<=.90 and row.camera_m<=12.);paired+=int(row.paired);pair_visible+=int(row.paired and row.target_framed);min_ground=minf(min_ground,row.camera_ground_m);least_factor=minf(least_factor,row.time_factor)
			if row.paired:
				pair_full+=int(row.actual_pair_envelope.get("full",false) and float(row.actual_pair_envelope.get("target_height",0.))<=.90)
				if expected_pair and not row.pair_review.is_empty():
					var rp:Dictionary=row.pair_review
					pair_reasons[rp.reason]=int(pair_reasons.get(rp.reason,0))+1
					if rp.get("changed",false):
						pair_changed+=1
						if rp.eye_unchanged and rp.full and rp.after.full:pair_verified+=1
			if expected_review:
				var review:Dictionary=row.impact_review
				if not review.is_empty():
					final_clear+=int(review.actual_final_sphere_clear);final_los+=int(review.actual_subject_los)
					if review.range_corrected:
						corrected+=1
						if review.range_clear and review.actual_eye_matches and review.actual_final_sphere_clear and review.actual_subject_los:corrected_verified+=1
					reasons[review.range_reason]=int(reasons.get(review.range_reason,0))+1
			var q:Array=row.relative_camera;max_angle=maxf(max_angle,absf(Vector2(first[0],first[2]).angle_to(Vector2(q[0],q[2]))))
	check(active_rows.size()>=400 and full>=active_rows.size()*.85 and paired>0 and pair_visible>=paired*.80 and min_ground>.30 and max_angle>=1. and least_factor<=.35,"actual camera full envelope, paired target, angular motion, ground safety and slow factor")
	if expected_review:
		check(close>=active_rows.size()*.70,"strict real >=70% close eye and 18-90% whole subject projection")
		check(corrected>0 and corrected==corrected_verified,"every accepted range correction unchanged in final actual eye, swept/sphere/LOS safe")
		check(final_clear>=active_rows.size()*.95 and final_los>=active_rows.size()*.95,"actual final optional camera safety observed")
	else:
		check(active_rows.all(func(r):return r.impact_review.is_empty()),"default/negative no optional path telemetry")
	if expected_pair:
		check(pair_full>=paired*.80,"strict real complete tire+moving target conservative envelope >=80% of paired rows")
		check(pair_changed>0 and pair_changed==pair_verified,"every accepted actual pair fit complete and existing eye unchanged")
	else:check(active_rows.all(func(r):return r.pair_review.is_empty()),"default/negative no pair envelope camera mutation")
	var summary:Dictionary={"pair_review_active":expected_pair,"pair_full_rows":pair_full,"pair_changed":pair_changed,"pair_verified":pair_verified,"pair_reasons":pair_reasons,"review_active":expected_review,"range_corrected":corrected,"range_corrected_verified":corrected_verified,"final_sphere_clear":final_clear,"final_subject_los":final_los,"range_reasons":reasons,"route":witness,"hit":hit,"hit_frame":hit_frame,"pre_drop_m":before_drop,"pre_horizontal_m":before_horizontal,"pre_clear_rows":pre_clear_count,"pre_terrain_contacts":before_terrain,"actual_hit_position":LabTrace.vec(actual_hit_pos),"pre_hit_axis_change_rad":hit_axis_change,"max_axis_change_rad":max_axis_change,"post_velocity_angle_rad":post_angle,"target_pre_hit_velocity":LabTrace.vec(target_before),"target_max_delta_v":target_delta_v,"target_max_speed":target_vel_peak,"target_movement_m":target_movement,"continued_frames":continue_frames,"post_orbit_path_m":post_path,"total_path_m":g.path_length,"camera_active_rows":active_rows.size(),"camera_full_rows":full,"camera_close_rows":close,"paired":paired,"paired_visible":pair_visible,"camera_min_ground_m":min_ground,"camera_angle_rad":max_angle,"least_factor":least_factor,"actual_ground_contacts":actual_ground,"actual_ground_impulse_peak":ground_impulse,"post_ground_contacts":post_ground,"first_ground_frame":first_snow,"snow_contact_fx":g.snow.contact_fx.snapshot(),"snow_releases":g.snow_releases,"state":g.state,"restored_time_scale":Engine.time_scale,"score":g.stage_score,"errors":failures}
	print("EVEREST_BALLISTIC_ACTUAL ",JSON.stringify(summary))
	print("EVEREST_BALLISTIC_SAMPLES ",JSON.stringify(samples))
	finish(int(failures>0))
