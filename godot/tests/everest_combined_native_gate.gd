extends SceneTree
## Held editor-only actual current surveyed Everest cinematic take.
## Existing active target and actual physical route; never generate images/effects/scores.
const Progress=preload("res://scripts/career_progress.gd")
const Route=preload("res://tests/everest_ballistic_route.gd")
const Fit=preload("res://scripts/impact_framing.gd")
const Clock=preload("res://tests/deterministic_capture_clock.gd")
const PlumeWitness=preload("res://tests/snow_plume_live_witness.gd")
var plume_witness:=PlumeWitness.new()
var frozen_replay_only:=false
const ArtWitness=preload("res://tests/everest_art_matched_native_witness.gd")
const PairFrame=preload("res://scripts/geographic_pair_framing.gd")
const MaterialReview=preload("res://scripts/everest/everest_dated_snow_material.gd")
const COMPOSITION_SOURCE_SHA="a94711f49319aff66147b4a3947428ad63912934"
var matched_art_only:=false
var mask_file_sha:=""
var mask_file_path:=""
var actual_binding:Dictionary={}
const FPS:=30
const N:=150
const EXPECTED_TARGET:="EVEREST-TARGET-1474"
var g:Node3D
var target:RigidBody3D
var output:=""
var source_sha:=""
var trace_path:=""
var chosen:Dictionary={}
var route:Dictionary={}
var rows:Array[Dictionary]=[]
var errors:Array[String]=[]
var snow_witness:Dictionary={}
var target_witness:Dictionary={}
var capture_clock:=Clock.new()
var original_render:=true
var original_scale:=1.
var previous_developer_clock:=false
var capture_first_frame:=0
var first_target_hit:=false
var prior_target_velocity:=Vector3.ZERO
var target_at_hit:=Vector3.ZERO
var target_v_before:=Vector3.ZERO
var pre_hit_axis:=0.
var pre_drop:=0.
var pre_horizontal:=0.
var pre_clear_rows:=0
var pre_v:=Vector3.ZERO
var post_angle:=0.
var post_orbit_start:=Vector3.ZERO
var post_orbit_move:=0.
var orbit_seen:=false
var orbit_done:=false
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func need(ok:bool,msg:String)->bool:
	if not ok:errors.append(msg);printerr("EVEREST TAKE REJECT ",msg)
	return ok
func events()->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	if not FileAccess.file_exists(trace_path):return result
	for line in FileAccess.get_file_as_string(trace_path).split("\n",false):
		var r=JSON.parse_string(line)
		if r is Dictionary:result.append(r)
	return result
func manifest()->void:
	if output.is_empty() or not DirAccess.dir_exists_absolute(output):return
	var rd:=RenderingServer.get_rendering_device()
	var doc:Dictionary={"source_sha":source_sha,"composition_source_sha":COMPOSITION_SOURCE_SHA,"actual_art_binding":actual_binding,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"device":rd.get_device_name() if rd else "","display":DisplayServer.get_name(),"staged_not_natural":true,"runtime_game_director_after_release":true,"actual_swept_route":route,"actual_target_id":EXPECTED_TARGET,"true_scale_regional_dem":is_instance_valid(g) and g.world.is_true_scale_everest(),"survey_relief_visual":is_instance_valid(g) and g.world.survey_relief_visual,"actual_dem_dimensions":[257,257],"terrain_spacing_m":30.0,"source_current_survey_texture":is_instance_valid(g) and is_instance_valid(g.world.visual_material.get_shader_parameter("survey_relief_map")),"tire_id":"monster_truck","tire_mass_kg":205.0,"fps":FPS,"frame_size":[1280,720],"capture_start_engine_frame":capture_first_frame,"actual_capture_clock":capture_clock.snapshot(),"actual_runtime_events":events(),"target_witness":target_witness,"snow_witness":snow_witness,"physical_witness":{"pre_clear_rows":pre_clear_rows,"pre_drop_m":pre_drop,"pre_horizontal_m":pre_horizontal,"pre_axis_rad":pre_hit_axis,"post_velocity_angle_rad":post_angle,"post_orbit_move_m":post_orbit_move,"actual_orbit_done":orbit_done},"rows":rows,"errors":errors,"verdict":"PASS" if errors.is_empty() else "REJECT"}
	var f:=FileAccess.open(output.path_join("take.json"),FileAccess.WRITE)
	if f:f.store_string(JSON.stringify(doc,"\t")+"\n");f.close()
	else:printerr("Cannot save actual take manifest")
func finish(code:int)->void:
	if is_instance_valid(g):g.trace.close()
	if not frozen_replay_only and not matched_art_only:manifest()
	capture_clock.restore();ImpactCinematic.developer_fixed_capture_clock=previous_developer_clock;Engine.time_scale=original_scale;RenderingServer.render_loop_enabled=original_render
	if is_instance_valid(g):g.career.cancel()
	quit(code)
func _mesh_visible(body:Node3D)->bool:
	for node in body.find_children("*","MeshInstance3D",true,false):
		if node is MeshInstance3D and node.mesh!=null and node.is_visible_in_tree():return true
	return false
func _project_height(cam:Camera3D,body:RigidBody3D)->float:
	var low:=INF;var high:=-INF
	for child in body.get_children():
		if not child is CollisionShape3D:continue
		var extent:=Vector3.ZERO
		if child.shape is BoxShape3D:extent=child.shape.size*.5
		elif child.shape is SphereShape3D:extent=Vector3.ONE*child.shape.radius
		else:continue
		for x:float in [-1.,1.]:
			for y:float in [-1.,1.]:
				for z:float in [-1.,1.]:
					var corner:Vector3=child.global_transform*(extent*Vector3(x,y,z))
					if cam.is_position_behind(corner):return 0.
					var py:=cam.unproject_position(corner).y;low=minf(low,py);high=maxf(high,py)
	return high-low if is_finite(high) and is_finite(low) else 0.
func _snow(cam:Camera3D)->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for body:RigidBody3D in g.snow.chunks:
		if not is_instance_valid(body) or body.freeze or body.mass<=0.:continue
		var id:=str(body.get_instance_id());var p:=body.global_position
		var origin:Vector3=body.get_meta("snow_origin",p);var distance:=p.distance_to(origin);var speed:=body.linear_velocity.length()
		var px:=_project_height(cam,body);var visible:=_mesh_visible(body) and cam.is_position_in_frustum(p) and px>=3.0 and px<=648.
		var w:Dictionary=snow_witness.get(id,{"name":str(body.name),"mass_kg":body.mass,"origin":LabTrace.vec(origin),"max_distance_m":0.,"max_speed_mps":0.,"visible_frames":0,"max_projected_height_px":0.})
		w.max_distance_m=maxf(w.max_distance_m,distance);w.max_speed_mps=maxf(w.max_speed_mps,speed);w.max_projected_height_px=maxf(w.max_projected_height_px,px)
		if visible:w.visible_frames+=1
		snow_witness[id]=w
		result.append({"id":id,"position":LabTrace.vec(p),"velocity":LabTrace.vec(body.linear_velocity),"distance_m":distance,"mesh_visible":visible,"height_px":px})
	return result
func _snap(i:int)->void:
	var cam:EverestScaleDirector=g.director;var seq:ImpactCinematic=cam.impact_cinematic
	if not need(is_instance_valid(target) and not target.freeze,"Actual tracked dynamic target remains live"):return
	var p:Vector3=g.tire.global_position;var vel:Vector3=g.tire.linear_velocity;var axis:Vector3=g.tire.global_basis.z.normalized()
	var binding:=_binding()
	if not need(binding.get("active",false),"Actual selected composed snow shader, guarded external mask and live radial target child remain active"):return
	var target_pos:=target.global_position;var target_vel:=target.linear_velocity
	var clearance:float=p.y-g.world.height(p.x,p.z)-g.radius
	var actual_hit:bool=g.hit_ids.has(EXPECTED_TARGET)
	if not first_target_hit:
		var start:Vector3=chosen.start
		pre_hit_axis=maxf(pre_hit_axis,axis.angle_to(chosen.basis.z.normalized()))
		pre_drop=maxf(pre_drop,start.y-p.y);pre_horizontal=maxf(pre_horizontal,Vector2(start.x-p.x,start.z-p.z).length())
		if clearance>1.:pre_clear_rows+=1
		if actual_hit:
			first_target_hit=true;target_at_hit=target_pos;target_v_before=prior_target_velocity
			target_witness["hit_pos"]=LabTrace.vec(target_pos);target_witness["before_velocity"]=LabTrace.vec(target_v_before)
		else:pre_v=vel
	if actual_hit:
		if vel.length()>1. and pre_v.length()>1.:post_angle=maxf(post_angle,vel.angle_to(pre_v))
		target_witness["max_displacement_m"]=maxf(float(target_witness.get("max_displacement_m",0.)),target_pos.distance_to(target_at_hit))
		target_witness["max_delta_v_mps"]=maxf(float(target_witness.get("max_delta_v_mps",0.)),target_vel.distance_to(target_v_before))
	if seq.active:orbit_seen=true
	if orbit_seen and not seq.active and seq.elapsed>=4.:
		if not orbit_done:post_orbit_start=p;orbit_done=true
		post_orbit_move=maxf(post_orbit_move,p.distance_to(post_orbit_start))
	var envelope:=Fit.projected(cam,p,g.tire.global_basis,g.radius,float(g.spec.width));var bounds:Rect2=envelope.bounds
	var target_px:=_project_height(cam,target);var target_visible:=cam.is_position_in_frustum(target_pos) and _mesh_visible(target) and target_px>=8. and target_px<=648.
	if actual_hit and target_visible:target_witness["visible_frames"]=int(target_witness.get("visible_frames",0))+1
	var sphere:=cam.skate.sphere_query(cam,cam.global_position);sphere.collision_mask=31
	var sphere_clear:=cam.get_world_3d().direct_space_state.intersect_shape(sphere,8).is_empty()
	var actual_los:=cam.skate.visible(cam,g.world,Callable(),p,cam.global_position)
	var target_los:=cam.skate.visible(cam,g.world,Callable(),target_pos,cam.global_position)
	var chunks:=_snow(cam)
	var plumes:Array[Dictionary]=[]
	for fx:GPUParticles3D in g.snow.powder:
		if is_instance_valid(fx):plumes.append({"amount":fx.amount,"emitting":fx.emitting,"mesh_visible":fx.is_visible_in_tree(),"framed":cam.is_position_in_frustum(fx.global_position),"position":LabTrace.vec(fx.global_position)})
	var live_plume:=plume_witness.observe(g.snow.powder,cam,i,g.elapsed)
	var im:=root.get_texture().get_image();var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME);var primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	if not need(im!=null and not im.is_empty() and im.get_size()==Vector2i(1280,720) and draws>0 and primitives>0,"Actual 720p viewport pixels and draw counters"):return
	var path:=output.path_join("frame_%04d.png"%i)
	if not need(im.save_png(path)==OK,"Actual raw PNG saved"):return
	rows.append({"frame":i,"logical_seconds":float(i)/FPS,"engine_process_frame":Engine.get_process_frames(),"physics_tick":Engine.get_physics_frames(),"time_factor":Engine.time_scale,"sim_seconds":g.elapsed,"state":g.state,"tire":LabTrace.vec(p),"velocity":LabTrace.vec(vel),"axis":LabTrace.vec(axis),"angular_velocity":LabTrace.vec(g.tire.angular_velocity),"clearance_m":clearance,"camera":LabTrace.vec(cam.global_position),"relative_camera":LabTrace.vec(cam.global_position-p),"camera_distance_m":cam.global_position.distance_to(p),"camera_ground_clearance_m":cam.global_position.y-g.world.height(cam.global_position.x,cam.global_position.z),"camera_sphere_clear_all_bodies":sphere_clear,"actual_subject_los":actual_los,"target_los":target_los,"camera_shot":cam.view,"actual_tire_full":envelope.full,"tire_height_ratio":bounds.size.y,"bounds":[bounds.position.x,bounds.position.y,bounds.size.x,bounds.size.y],"target_pos":LabTrace.vec(target_pos),"target_velocity":LabTrace.vec(target_vel),"target_visible":target_visible,"target_height_px":target_px,"actual_target_hit":actual_hit,"impact_active":seq.active,"impact_elapsed":seq.elapsed,"impact_paired":seq.paired,"impact_id":seq.trigger_id,"focal_mm":cam.optic.focal_mm,"optic":cam.optic.snapshot(),"camera_review":cam.impact_frame_review_last.duplicate(true),"score":g.stage_score,"hits":g.hit_ids.keys(),"snow_releases":g.snow_releases,"snow_contact_fx":g.snow.contact_fx.snapshot(),"snow_chunks":chunks,"actual_art_binding":binding,"actual_pair_envelope":PairFrame.project(cam,p,g.tire.global_basis,g.radius,float(g.spec.width),PairFrame.target_points(target)) if seq.active and seq.paired else {},"snow_plumes":plumes,"snow_plume_live_witness":live_plume,"scene_lens_layer_visible":is_instance_valid(g.lens_fx) and g.lens_fx.visible,"scene_lens_pass_visible":is_instance_valid(g.lens_fx) and is_instance_valid(g.lens_fx.rect) and g.lens_fx.rect.visible,"draw_calls":draws,"primitives":primitives,"sha256":FileAccess.get_sha256(path)})
	prior_target_velocity=target_vel
func _binding()->Dictionary:
	var shader:ShaderMaterial=g.world.visual_material
	var mask:Texture2D=shader.get_shader_parameter("dated_snow_class_prior")
	var result:Dictionary={"active":false,"mask_file_sha256":mask_file_sha,"material_shader":shader.shader.resource_path,"active_mask_meta":g.world.get_meta("dated_snow_material_active",false),"mask_size":[mask.get_width(),mask.get_height()] if mask!=null else [],"target_id":str(target.get_meta("target_id")) if is_instance_valid(target) else ""}
	if not is_instance_valid(target):return result
	for child in target.get_children():
		if not child is MeshInstance3D or not child.has_meta("everest_radial_source") or not child.mesh is ArrayMesh or not child.material_override is StandardMaterial3D:continue
		var m:=child.material_override as StandardMaterial3D
		result["target_live_visible_child"]=child.is_visible_in_tree() and child.is_inside_tree()
		result["target_radial_source"]=child.get_meta("everest_radial_source")
		result["target_index_count"]=child.mesh.surface_get_array_index_len(0)
		result["target_maps"]=[m.albedo_texture.resource_path if m.albedo_texture else "",m.normal_texture.resource_path if m.normal_texture else "",m.roughness_texture.resource_path if m.roughness_texture else ""]
		result["active"]=g.director.impact_pair_envelope_review and g.director.impact_frame_review and result.active_mask_meta and result.material_shader==MaterialReview.CANDIDATE and result.mask_file_sha256==MaterialReview.MASK_SHA and result.mask_size==[769,769] and result.target_id==EXPECTED_TARGET and result.target_live_visible_child and result.target_radial_source=="rock_09" and result.target_index_count==3840 and result.target_maps==["res://assets/terrain/marble_cliff_03_albedo.jpg","res://assets/terrain/marble_cliff_03_normal.jpg","res://assets/terrain/marble_cliff_03_roughness.jpg"] and not PhotogrammetryDetail.allowed()
		break
	return result
func _body_pose(body:RigidBody3D)->Dictionary:
	return {"transform":str(body.global_transform),"velocity":LabTrace.vec(body.linear_velocity),"angular_velocity":LabTrace.vec(body.angular_velocity),"sleeping":body.sleeping,"frozen":body.freeze}
func _frozen_state()->Dictionary:
	var all:Dictionary={}
	for id in g.targets.live:
		var body:RigidBody3D=g.targets.live[id]
		if is_instance_valid(body):all["target:"+str(id)]=_body_pose(body)
	for body:RigidBody3D in g.snow.chunks:
		if is_instance_valid(body):all["snow:"+str(body.get_instance_id())]=_body_pose(body)
	return {"tire":_body_pose(g.tire),"target_and_chunks":all,"camera_transform":str(g.director.global_transform),"camera_fov":g.director.fov,"optic":g.director.optic.snapshot(),"score":g.stage_score,"hits":g.hit_ids.keys(),"state":g.state,"sim_seconds":g.elapsed,"time_factor":Engine.time_scale,"snow_releases":g.snow_releases,"snow_contact_fx":g.snow.contact_fx.snapshot()}
func _dem_ray(point:Vector3)->bool:
	var h:float=g.world.height(point.x,point.z)
	var q:=PhysicsRayQueryParameters3D.create(Vector3(point.x,h+80.,point.z),Vector3(point.x,h-80.,point.z),1)
	var hit:Dictionary=g.world.get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty() and hit.collider.is_in_group("everest_snow_surface") and absf(float(hit.position.y)-h)<.04
func _candidate()->Dictionary:
	# The qualified actual nearest active named body must be present. Do not
	# silently search a new visual target after a native mismatch.
	var body:RigidBody3D=g.targets.live.get(EXPECTED_TARGET)
	if is_instance_valid(body) and not body.freeze:return Route.choose(g,body)
	for list in g.targets.placements.values():
		for item in list:
			if item.id!=EXPECTED_TARGET:continue
			var q:Vector2=item.position;var point:=Vector3(q.x,g.world.height(q.x,q.y)+1.,q.y)
			g.world.request_chunks(point);g.targets.sync(point);await ticks(3)
			body=g.targets.live.get(EXPECTED_TARGET)
			if is_instance_valid(body) and not body.freeze:return Route.choose(g,body)
	return {}
func run()->void:
	original_render=RenderingServer.render_loop_enabled;original_scale=Engine.time_scale;previous_developer_clock=ImpactCinematic.developer_fixed_capture_clock
	var args:=OS.get_cmdline_user_args()
	frozen_replay_only="--snow-plume-frozen-replay" in args
	matched_art_only="--everest-art-matched-diagnostic" in args
	if frozen_replay_only and matched_art_only:quit(2);return
	var pack:=""
	for arg in args:
		if arg.begins_with(MaterialReview.DIR):
			if not pack.is_empty():quit(2);return
			pack=arg.trim_prefix(MaterialReview.DIR)
	if not pack.is_empty():
		mask_file_path=pack.path_join("everest-april2024-qualified-snow-class-prior.png");mask_file_sha=FileAccess.get_sha256(mask_file_path)
	for a in args:
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
		if a.begins_with("--capture-source-sha="):source_sha=a.trim_prefix("--capture-source-sha=")
		if a.begins_with("--trace="):trace_path=a.trim_prefix("--trace=")
	if DisplayServer.get_name()=="headless" or not OS.has_feature("editor") or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan" or RenderingServer.get_rendering_device()==null:printerr("Everest native shot requires actual displayed Forward+/Vulkan");quit(2);return
	var re:=RegEx.new();re.compile("^[0-9a-f]{40}$")
	if output.is_empty() or re.search(source_sha)==null or trace_path!=output.path_join("runtime.jsonl") or DirAccess.dir_exists_absolute(output):quit(2);return
	for flag:String in ["--capture-mode","--capture-stage=5","--true-scale-everest","--everest-survey-relief","--everest-impact-framing-review","--film-focus","--film-grade","--trace-stride=1","--everest-impact-pair-envelope-review","--everest-target-radial-art-review",MaterialReview.FEATURE]:
		if not flag in args:quit(2);return
	if "--baseline-world-preview" in args or "--no-everest-survey-relief" in args or "--no-everest-impact-framing-review" in args or "--no-everest-impact-pair-envelope-review" in args or "--no-everest-target-radial-art-review" in args or MaterialReview.NEGATIVE in args or "--photogrammetry-detail" in args or mask_file_sha!=MaterialReview.MASK_SHA:quit(2);return
	if DirAccess.make_dir_recursive_absolute(output)!=OK:quit(2);return
	RenderingServer.render_loop_enabled=false
	ImpactCinematic.developer_fixed_capture_clock=true;Engine.time_scale=1.
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("reduce_motion",false,false)
	g=load("res://scenes/everest_nextgen_stage.tscn").instantiate();root.add_child(g);await ticks(3)
	var p:=Progress.new();p.clean_stars=[3,3,3,3,3,3];p.clean_scores=[2000,3000,3500,4000,4500,5000];p.mastery_stars=[3,3,3,3,3,3];p.selected_tire="monster_truck"
	p.records["mastery:irish_meadows:quarry_loader"]={"clears":1,"best_stars":2};p.records["mastery:irish_meadows:mining_truck"]={"clears":1,"best_stars":3}
	g.use_profile(p,Progress.Mode.MASTERY,true);await ticks(5)
	if not need(g.state=="READY" and g.visual and g.career.read_only and g.selected_tire_id=="monster_truck" and is_equal_approx(g.tire.mass,205.) and g.world.is_true_scale_everest() and g.world.survey_relief_visual and g.director.impact_frame_review and Engine.physics_ticks_per_second==120 and g.trace.file!=null,"Actual current regional measured native terrain and optional framing source active"):finish(3);return
	var dem=EverestTerrain.DEM
	if not need(dem.dimensions==Vector2i(257,257) and dem.spacing_m==30. and dem.elevation_m.size()==66049 and is_instance_valid(g.world.visual_material.get_shader_parameter("survey_relief_map")),"Actual surveyed real map/texture binding"):finish(3);return
	chosen=await _candidate()
	if not need(not chosen.is_empty() and chosen.id==EXPECTED_TARGET and chosen.target_mass==480.0,"Exact already-qualified actual dynamic target and real swept route"):finish(4);return
	target=chosen.target
	actual_binding=_binding()
	if not need(actual_binding.get("active",false),"Actual live named radial MeshInstance child with real PBR material and source-guarded dated snow shader"):finish(3);return
	var start:Vector3=chosen.start;var velocity:Vector3=chosen.velocity;var spin:Vector3=chosen.spin;var basis:Basis=chosen.basis
	route={"dem_ray_start":_dem_ray(start),"dem_ray_target":_dem_ray(target.global_position),"id":chosen.id,"category":chosen.target_category,"target_mass_kg":chosen.target_mass,"target_initial":LabTrace.vec(chosen.target_start),"target_initial_velocity":LabTrace.vec(chosen.target_velocity),"start":LabTrace.vec(start),"velocity":LabTrace.vec(velocity),"spin":LabTrace.vec(spin),"initial_axis":LabTrace.vec(basis.z.normalized()),"heading":chosen.heading,"initial_clearance_m":chosen.actual_initial_clearance,"source_relief":chosen.source_relief,"sphere":chosen.sphere,"cylinder":chosen.cylinder,"actual_named_swept_contact":chosen.sphere.ok and chosen.cylinder.ok}
	# Require exact qualified geometric launch within source numerical tolerance;
	# native target settling may differ, reject rather than silently substitute.
	if not need(_dem_ray(start) and _dem_ray(target.global_position) and start.distance_to(Vector3(-48.2651634,3663.8796387,-192.8679199))<.25 and velocity.distance_to(Vector3(-5.9746604,-22.,-21.1731777))<.1 and spin.distance_to(Vector3(-25.4334736,7.1056366,4.0596828))<.15 and _mesh_visible(target),"Actual native route/asset agrees with qualified regional headless source"):finish(4);return
	if not need(not target.freeze and g.launch(8.,float(chosen.heading)) and g.stage_score==0 and g.hit_ids.is_empty(),"Legal actual launch/ledger, no phantom hit or score"):finish(4);return
	g.tire.freeze=true;g.tire.global_transform=Transform3D(basis,start);g.last_position=start
	g.world.request_chunks(start,velocity);g.targets.sync(start)
	g.director.start_measurement(g.tire);g.director.manual_view=0;g.director.formation_enabled=false;g.director.initialized=false
	var trajectory:=Vector3(velocity.x,0,velocity.z).normalized();var side:=trajectory.cross(Vector3.UP);var eye:=start-trajectory*4.5+side*2.+Vector3.UP*1.5
	eye.y=maxf(eye.y,g.world.height(eye.x,eye.z)+1.)
	g.director.global_position=eye;g.director.look_at(start)
	for layer in g.find_children("*","CanvasLayer",true,false):
		if layer!=g.lens_fx:layer.visible=false
	if is_instance_valid(g.hud):g.hud.visible=false
	paused=true
	RenderingServer.render_loop_enabled=true
	if not need(capture_clock.begin(),"Actual editor QA120Hz capture clock available"):finish(4);return
	for i in Clock.WARM_LIMIT:
		await process_frame
		var witness:=capture_clock.sample_process(g)
		await RenderingServer.frame_post_draw
		capture_clock.complete_frame(witness,true)
		if capture_clock.ready():break
	print("EVEREST_CAPTURE_WARMUP ",JSON.stringify(capture_clock.snapshot()))
	if not need(capture_clock.ready(),"Actual paused preflight three stable30fps/four tick/1x frames"):finish(4);return
	paused=false;g.tire.freeze=false;g.tire.linear_velocity=velocity;g.tire.angular_velocity=spin
	g.cinematic_clock_usec=Time.get_ticks_usec();prior_target_velocity=target.linear_velocity;pre_v=velocity
	for i in N:
		await process_frame
		if i==0:capture_first_frame=Engine.get_process_frames()
		var witness:=capture_clock.sample_process(g)
		await RenderingServer.frame_post_draw
		if not need(capture_clock.complete_frame(witness,false),"Actual postdraw clock/cadence mismatch %d"%i):break
		if matched_art_only:
			var seq:ImpactCinematic=g.director.impact_cinematic
			var envelope:=PairFrame.project(g.director,g.tire.global_position,g.tire.global_basis,g.radius,float(g.spec.width),PairFrame.target_points(target))
			if g.hit_ids.has(EXPECTED_TARGET) and seq.active and seq.paired and envelope.full and target.linear_velocity.length()>=2. and target.global_position.distance_to(chosen.target_start)>=2. and g.snow.powder.is_empty():
				var matched:Dictionary=await ArtWitness.new().capture(self,g,target,output.path_join("matched-art-separate-replay"),_frozen_state,mask_file_path)
				g.trace.close()
				var proof:=FileAccess.open(output.path_join("matched-art-separate-replay/source.json"),FileAccess.WRITE)
				if proof:
					proof.store_string(JSON.stringify({"source_sha":source_sha,"composition_source_sha":COMPOSITION_SOURCE_SHA,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"display":DisplayServer.get_name(),"separate_replay":true,"route":route,"actual_art_binding":actual_binding,"runtime_sha256":FileAccess.get_sha256(trace_path),"capture_clock":capture_clock.snapshot()},"\t")+"\n");proof.close()
				else:matched.accepted_source=false
				print("SEPARATE MATCHED ART REPLAY ",JSON.stringify(matched));finish(0 if matched.accepted_source else 5);return
		elif frozen_replay_only:
			var witness_rows:=plume_witness.observe(g.snow.powder,g.director,i,g.elapsed)
			for live:Dictionary in witness_rows:
				if not live.qualified or live.amount!=190:continue
				for fx:GPUParticles3D in g.snow.powder:
					if not is_instance_valid(fx) or str(fx.get_instance_id())!=live.id:continue
					var replay_result:Dictionary=await plume_witness.frozen_a_off_a(self,fx,g.director,output.path_join("frozen-separate-replay"),_frozen_state)
					g.trace.close()
					var proof:=FileAccess.open(output.path_join("frozen-separate-replay/source.json"),FileAccess.WRITE)
					if proof:
						proof.store_string(JSON.stringify({"source_sha":source_sha,"composition_source_sha":COMPOSITION_SOURCE_SHA,"actual_art_binding":actual_binding,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"display":DisplayServer.get_name(),"separate_replay":true,"route":route,"live":live,"runtime_sha256":FileAccess.get_sha256(trace_path),"capture_clock":capture_clock.snapshot()},"\t")+"\n");proof.close()
					else:replay_result.accepted_source=false
					print("SEPARATE FROZEN PLUME REPLAY ",JSON.stringify(replay_result))
					finish(0 if replay_result.accepted_source else 5);return
		else:_snap(i)
		if not errors.is_empty():break
	if frozen_replay_only or matched_art_only:
		printerr("No actual eligible frozen separate replay")
		finish(5);return
	g.trace.close()
	var raw:=events();var hit:Dictionary={};var release:Dictionary={};var contact:Dictionary={};var exit_orbit:Dictionary={}
	for r:Dictionary in raw:
		var d:Dictionary=r.data
		if r.event=="physical_target_hit" and d.id==EXPECTED_TARGET and d.source=="tire":hit=d
		if r.event=="snow_contact" and float(d.impulse_ns)>0.:contact=d
		if r.event=="snow_avalanche_release" and float(d.impulse_ns)>0.:release=d
		if r.event=="impact_cinematic_exit" and is_equal_approx(float(d.elapsed_real_s),4.):exit_orbit=d
	need(rows.size()==N and capture_clock.complete(N),"150 actual distinct native720p frames,5s and600 advancing actual ticks")
	need(not hit.is_empty() and float(hit.get("speed_mps",0.))>=25. and float(hit.get("normal_impulse_ns",0.))>0. and pre_clear_rows>=3 and pre_drop>=8. and pre_horizontal>=6. and pre_hit_axis>.25 and post_angle>.15,"Actual named high-speed airborne shock, physical wobble and deflection")
	need(float(target_witness.get("max_delta_v_mps",0.))>=2. and float(target_witness.get("max_displacement_m",0.))>=2. and int(target_witness.get("visible_frames",0))>=3,"Actual moving live rock with real visible physical response")
	need(not contact.is_empty() and not release.is_empty() and int(release.get("chunks",0))>=3 and g.snow.contact_fx.burst_count>0 and g.snow.contact_fx.emitted_powder>0 and g.snow.contact_fx.rut_count>0,"Actual positive terrain/snow impulse, physical avalanche and continuous snow FX")
	var visible_snow:=0
	for w:Dictionary in snow_witness.values():
		if w.max_distance_m>=.10 and w.max_speed_mps>=.30 and w.visible_frames>=2:visible_snow+=1
	need(visible_snow>=3,"At least three independently tracked physical snow chunks actually move and remain visible")
	var active:Array[Dictionary]=[];var unique:Dictionary={};var close:=0;var full:=0;var pair:=0;var pair_visible:=0;var pair_full:=0;var min_ground:=INF;var min_factor:=1.;var actual_safe:=0;var max_angle:=0.;var plume_visible:=0
	for r in rows:
		unique[r.sha256]=true
		if r.impact_active:
			active.append(r);min_factor=minf(min_factor,r.time_factor);min_ground=minf(min_ground,r.camera_ground_clearance_m)
			full+=int(r.actual_tire_full);close+=int(r.camera_distance_m<=12. and r.tire_height_ratio>=.18 and r.tire_height_ratio<=.90)
			actual_safe+=int(r.camera_sphere_clear_all_bodies and r.actual_subject_los)
			pair+=int(r.impact_paired);pair_visible+=int(r.impact_paired and r.target_visible and r.target_los);pair_full+=int(r.impact_paired and r.actual_pair_envelope.get("full",false) and float(r.actual_pair_envelope.get("target_height",1.))<=.90)
		for fx:Dictionary in r.snow_plumes:
			if fx.emitting and fx.mesh_visible and fx.framed and fx.amount>0:plume_visible+=1;break
	if not active.is_empty():
		var a:Array=active[0].relative_camera
		for r in active:
			var b:Array=r.relative_camera;max_angle=maxf(max_angle,absf(Vector2(a[0],a[2]).angle_to(Vector2(b[0],b[2]))))
	need(unique.size()>=N*.97 and active.size()>=112 and active.size()<=122 and min_factor<=.35 and max_angle>=1. and not exit_orbit.is_empty() and orbit_done and is_equal_approx(Engine.time_scale,1.) and post_orbit_move>=1. and g.state=="RUNNING","Actual complete four-second live orbit, continued physical run and normal time")
	need(full>=active.size()*.85 and close>=active.size()*.70 and pair>0 and pair_visible>=pair*.80 and pair_full>=pair*.80 and actual_safe>=active.size()*.95 and min_ground>.30,"Strict actual close/full/paired body, rock and camera sphere/terrain LOS gate")
	need(plume_witness.qualified_frames().size()>=2,"Actual one-shot live AABB beyond mesh padding, projected in actual at least two postdraw raw frames; independent provenance/pixel review still required")
	print("EVEREST_NATIVE_TAKE ", "PASS" if errors.is_empty() else "REJECT"," frames=",rows.size()," close=",close," full=",full," paired=",pair_visible,"/",pair," chunks=",visible_snow," old_birth_flag_frames=",plume_visible," live_extent_frames=",plume_witness.qualified_frames().size())
	finish(int(not errors.is_empty()))
