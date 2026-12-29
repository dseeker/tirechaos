extends SceneTree
## Actual release-source-only marketing take. Native viewport readback only.
## No shipping-runtime changes; no automatic editorial acceptance.
const Clock=preload("res://tests/showcase_capture_clock.gd")
const Route=preload("res://tests/showcase_everest_route.gd")
const Fit=preload("res://scripts/impact_framing.gd")
const LensObserver=preload("res://tests/showcase_lens_observer.gd")
const FPS:=30
const N:=150
const TARGET_ID:="EVEREST-TARGET-1474"
const TAKE:="everest-impact"
var release_tag:=""
var source_commit:=""
var output:=""
var trace_path:=""
var route_proof:=false
var camera_type:="formation-drone"
var require_sun:=false
var requested_quality:=2
var request_film_look:=false
var request_contact_shadows:=false
var requested_atmosphere:=0
var scan_requested:=false
var textured_surface_requested:=false
var g:Node3D
var subject:RigidBody3D
var target:RigidBody3D
var camera:Camera3D
var initial_pose:Array=[]
var initial_velocity:Array=[]
var initial_spin:Array=[]
var route_witness:Dictionary={}
var rows:Array[Dictionary]=[]
var errors:Array[String]=[]
var clock:=Clock.new()
var target_initial:=Vector3.ZERO
var quality_actual:Dictionary={}
var settings_values:Dictionary={}
var source_flags:Array=[]
var qualified_event:Dictionary={}
var original_render:=true
var original_scale:=1.
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func need(ok:bool,msg:String)->bool:
	if not ok:errors.append(msg);printerr(msg)
	return ok
func vec(v:Vector3)->Array:return LabTrace.vec(v)
func pose(b:RigidBody3D)->Array:return [vec(b.global_position),vec(b.global_basis.x),vec(b.global_basis.y),vec(b.global_basis.z)]
func snapshot_state()->Dictionary:
	var a:Array=[]
	if is_instance_valid(g.tire):a.append([pose(g.tire),vec(g.tire.linear_velocity),vec(g.tire.angular_velocity)])
	if is_instance_valid(target):a.append([pose(target),vec(target.linear_velocity),vec(target.angular_velocity)])
	return {"state":g.state,"time":g.elapsed,"score":g.stage_score,"hits":g.hit_ids.size(),"bodies":a}
func save_json(path:String,document:Dictionary)->void:
	var f:=FileAccess.open(output.path_join(path),FileAccess.WRITE)
	if f==null:errors.append("Could not save "+path);return
	f.store_string(JSON.stringify(document,"\t")+"\n");f.close()
func trace_events()->Array[Dictionary]:
	var events:Array[Dictionary]=[]
	if not FileAccess.file_exists(trace_path):return events
	for line in FileAccess.get_file_as_string(trace_path).split("\n",false):
		var r=JSON.parse_string(line)
		if r is Dictionary:events.append(r)
	return events
func finalize(code:int)->void:
	if is_instance_valid(g) and g.trace.file!=null:g.trace.close()
	var doc:Dictionary={"format":1,"source_commit":source_commit,"release_tag":release_tag,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info().string,"quality":"Ultra / native" if int(quality_actual.get("profile",2))==3 else "High / native","quality_actual":quality_actual,"settings":settings_values,"flags":source_flags,"scene":"res://scenes/everest_nextgen_stage.tscn","world":"Everest / actual 30m DEM","tire":"monster_truck","camera":camera_type,"camera_type":camera_type,"lens_sun_required":require_sun,"lens_effects":LensObserver.aggregate(rows),"requested_visual_settings":{"quality":requested_quality,"film_look":request_film_look,"contact_shadows":request_contact_shadows,"outdoor_atmosphere":requested_atmosphere,"photogrammetry_detail":scan_requested,"textured_surface":textured_surface_requested},"seed":62002,"staged":true,"initial_pose":initial_pose,"initial_velocity":initial_velocity,"initial_spin":initial_spin,"fps":FPS,"frame_size":[1280,720],"frames":rows,"event":qualified_event,"trace":{"path":"runtime.jsonl","sha256":FileAccess.get_sha256(trace_path) if FileAccess.file_exists(trace_path) else ""},"expected_class":TAKE,"route_witness":route_witness,"diagnostics":{"errors":errors,"headless_route_only":route_proof,"actual_capture_clock":clock.snapshot() if not route_proof else {}},"technical_gate_passed":code==0 and not route_proof and errors.is_empty(),"editorial_accepted":false,"availability":"released","camera_timing":"actual unmodified released director (Everest uses native wall time); no gameplay/camera/time override after start"}
	if not output.is_empty() and DirAccess.dir_exists_absolute(output):save_json("route-proof.json" if route_proof else "capture.json",doc)
	clock.restore();paused=false;RenderingServer.render_loop_enabled=original_render;Engine.time_scale=original_scale
	if is_instance_valid(g) and g.career!=null:g.career.cancel()
	print("SHOWCASE ",TAKE," ","PASS" if code==0 and errors.is_empty() else "REJECT"," headless=",route_proof," frames=",rows.size()," event=",qualified_event," errors=",errors)
	quit(code if errors.is_empty() else maxi(code,1))
func setup_everest()->bool:
	g=load("res://scenes/everest_nextgen_stage.tscn").instantiate();root.add_child(g);current_scene=g;await ticks(3)
	var p:=CareerProgress.new();p.clean_stars=[3,3,3,3,3,3];p.clean_scores=[2000,3000,3500,4000,4500,5000];p.mastery_stars=[3,3,3,3,3,3]
	p.selected_tire="monster_truck"
	p.records["mastery:irish_meadows:quarry_loader"]={"clears":1,"best_stars":2};p.records["mastery:irish_meadows:mining_truck"]={"clears":1,"best_stars":3}
	g.use_profile(p,CareerProgress.Mode.MASTERY,true);await ticks(5)
	if not need(g.state=="READY" and g.career.read_only and g.selected_tire_id==p.selected_tire and g.world.is_true_scale_everest() and g.trace.file!=null,"Actual true-scale source and read-only tire eligibility required"):return false
	camera=g.director;subject=g.tire
	var dem=EverestTerrain.DEM
	if not need(dem.dimensions==Vector2i(257,257) and dem.spacing_m==30. and dem.elevation_m.size()==66049,"Exact actual geographic DEM dimensions and spacing"):return false
	if not route_proof:
		var terrain:EverestTerrain=g.world
		var shader:ShaderMaterial=terrain.visual_material
		var tex=shader.get_shader_parameter("survey_relief_map")
		var mesh_posts:=0
		var mismatch:=0
		var tiles:=0
		var shared_near:=0
		for k in terrain.coarse:
			var m:MeshInstance3D=terrain.coarse[k]
			if m.mesh==null or m.material_override!=shader:continue
			var vertices:PackedVector3Array=m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			tiles+=1
			mesh_posts+=vertices.size()
			if vertices.size()!=1089:mismatch+=1;continue
			for iz in 33:
				for ix in 33:
					var v:=vertices[iz*33+ix]
					var expected:=Vector3(ix*dem.spacing_m,dem.sample_vertex(int(k.x)*32+ix,int(k.y)*32+iz),iz*dem.spacing_m)
					if not v.is_equal_approx(expected):mismatch+=1
			if terrain.fine.has(k):
				var body:StaticBody3D=terrain.fine[k]
				for n in body.get_children():
					if n is MeshInstance3D and n.mesh==m.mesh:shared_near+=1
		quality_actual["actual_survey_relief"]={"active":terrain.survey_relief_visual,"shader_value":shader.get_shader_parameter("survey_relief_visual"),"texture":tex.resource_path if is_instance_valid(tex) else "","shader":shader.shader.resource_path,"dem":dem.resource_path,"spacing_m":dem.spacing_m,"source_dimensions":[dem.dimensions.x,dem.dimensions.y],"source_unique_posts":dem.elevation_m.size(),"scenic_tiles":tiles,"scenic_post_instances":mesh_posts,"source_post_mismatches":mismatch,"resident_physical_tiles":terrain.fine.size(),"shared_near_meshes":shared_near}
		if not need(terrain.survey_relief_visual and shader.get_shader_parameter("survey_relief_visual")==true and is_instance_valid(tex) and tiles==64 and mesh_posts==69696 and mismatch==0 and shared_near==terrain.fine.size(),"Released survey-relief actual shader texture and 64 scenic meshes must match every measured DEM post without separate near visual geometry"):return false
	target=g.targets.live.get(TARGET_ID)
	# Activate only through the existing actual target field runtime proximity
	# path. Do not write target freeze, transforms, velocities or health.
	if not is_instance_valid(target) or target.freeze:
		for list in g.targets.placements.values():
			for item in list:
				if item.id!=TARGET_ID:continue
				var q:Vector2=item.position;var point:=Vector3(q.x,g.world.height(q.x,q.y)+1.,q.y)
				g.world.request_chunks(point);g.targets.sync(point);await ticks(3)
				target=g.targets.live.get(TARGET_ID);break
			if is_instance_valid(target) and not target.freeze:break
	if not need(is_instance_valid(target) and not target.freeze and is_equal_approx(target.mass,480.0),"Actual registered dynamic source target 1474 required"):return false
	var scan_witness:Dictionary={}
	if scan_requested:
		var collider:=target.get_node_or_null("ScanConvexHull") as CollisionShape3D
		if not need(PhotogrammetryDetail.allowed() and target.has_meta("scan_asset") and is_instance_valid(collider) and collider.shape is ConvexPolygonShape3D and collider.shape.points.size()>=4,"Released optional actual scanned convex rock must replace—not silently fall back to sphere"):return false
		scan_witness={"asset":str(target.get_meta("scan_asset")),"variant":str(target.get_meta("scan_variant")),"source_radius_m":float(target.get_meta("scan_source_radius_m")),"prior_radius_m":float(target.get_meta("scan_previous_radius_m")),"actual_convex_points":collider.shape.points.size(),"actual_mass_kg":target.mass,"actual_target_seat":vec(target.global_position),"visual_mesh_bound":false}
		if not route_proof:
			var mi:=target.get_node_or_null("PhotographicRock") as MeshInstance3D
			if not need(is_instance_valid(mi) and mi.mesh!=null and mi.mesh.get_surface_count()>0 and mi.is_visible_in_tree(),"Actual target native scanned mesh bound"):return false
			var material:=mi.mesh.surface_get_material(0) as StandardMaterial3D
			if not need(material!=null and material.albedo_texture!=null and material.normal_texture!=null and material.roughness_texture!=null,"Actual source scan albedo/normal/roughness maps bound, no flat sphere fallback"):return false
			scan_witness.merge({"visual_mesh_bound":true,"triangles":mi.mesh.get_faces().size()/3,"material":material.resource_path,"albedo":material.albedo_texture.resource_path,"normal":material.normal_texture.resource_path,"roughness":material.roughness_texture.resource_path},true)
	var chosen:=Route.choose(g,target)
	if not need(not chosen.is_empty() and chosen.id==TARGET_ID and chosen.sphere.ok and chosen.cylinder.ok,"Actual measured-relief swept route must meet independent shape preflight"):return false
	var pos:Vector3=chosen.start;var velocity:Vector3=chosen.velocity;var spin:Vector3=chosen.spin;var body_basis:Basis=chosen.basis
	if not need(pos.is_finite() and velocity.is_finite() and spin.is_finite() and chosen.actual_initial_clearance>4. and velocity.length()>=100./3.6,"Real high-speed staged airborne preconditions"):return false
	target_initial=target.global_position
	if not need(g.launch(8.,float(chosen.heading)) and g.stage_score==0 and g.hit_ids.is_empty(),"Real legal launch starts zero awarded hits/score"):return false
	# Only the declared initial developer-stage release changes actor pose.
	subject.freeze=true;subject.global_transform=Transform3D(body_basis,pos);g.last_position=pos
	g.world.request_chunks(pos,velocity);g.targets.sync(pos)
	g.director.start_measurement(subject)
	var choices:=1 if camera_type=="formation-drone" else (3 if camera_type=="skate" else 0)
	for i in choices:
		var key:=InputEventKey.new();key.keycode=KEY_C;key.pressed=true
		g._input(key) # Exact released public Everest handler, not a director state write.
	var trajectory:=Vector3(velocity.x,0,velocity.z).normalized();var side:=trajectory.cross(Vector3.UP);var eye:=pos-trajectory*4.5+side*2.+Vector3.UP*1.5
	eye.y=maxf(eye.y,g.world.height(eye.x,eye.z)+1.);camera.global_position=eye;camera.look_at(pos)
	initial_pose=pose(subject);initial_velocity=vec(velocity);initial_spin=vec(spin)
	route_witness={"id":chosen.id,"target_mass_kg":target.mass,"target_initial":vec(target_initial),"start":vec(pos),"velocity":vec(velocity),"spin":vec(spin),"source_relief":chosen.source_relief,"sphere":chosen.sphere,"cylinder":chosen.cylinder,"initial_clearance_m":chosen.actual_initial_clearance,"preflight_only":true,"staged_not_natural":true,"actual_scan_target":scan_witness}
	return need(g.director.manual_view==choices and g.director.formation_enabled==(choices==1),"Actual released public camera route matches requested shot")
func screen_height(b:RigidBody3D)->float:
	# Project normalized logical UV then map to actual validated raster
	# height; no assumed canvas/UI stretch scale or cropped raw pixels.
	var logical:=camera.get_viewport().get_visible_rect().size
	if logical.y<=0.:return 0.
	var lo:=INF;var hi:=-INF
	for child in b.get_children():
		if not child is CollisionShape3D or child.shape==null:continue
		var mesh:Mesh=child.shape.get_debug_mesh()
		if mesh==null:continue
		var aabb:=mesh.get_aabb()
		for x:float in [0.,1.]:
			for y:float in [0.,1.]:
				for z:float in [0.,1.]:
					var p:Vector3=child.global_transform*(aabb.position+aabb.size*Vector3(x,y,z))
					if camera.is_position_behind(p):continue
					var py:=camera.unproject_position(p).y/logical.y
					lo=minf(lo,py);hi=maxf(hi,py)
	return (hi-lo)*720. if is_finite(lo) and is_finite(hi) else 0.
func line_clear(b:RigidBody3D)->bool:
	var q:=PhysicsRayQueryParameters3D.create(camera.global_position,b.global_position,1|2|4,[b.get_rid()])
	return b.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func visible_mesh(b:Node3D)->bool:
	for c in b.find_children("*","MeshInstance3D",true,false):
		if c.is_visible_in_tree() and c.mesh!=null:return true
	return false
func body_row(b:RigidBody3D,radius:float,width:float,terrain_height:float)->Dictionary:
	var axis_y:=absf(b.global_basis.z.normalized().y);var extent:=radius*sqrt(maxf(0.,1.-axis_y*axis_y))+width*.5*axis_y
	var fit:=Fit.projected(camera,b.global_position,b.global_basis,radius,width);var box:Rect2=fit.bounds
	return {"id":str(b.name),"position":vec(b.global_position),"velocity":vec(b.linear_velocity),"speed_mps":b.linear_velocity.length(),"spin":vec(b.angular_velocity),"axis_y":axis_y,"ground_clearance_m":b.global_position.y-terrain_height-extent,"center_framed":camera.is_position_in_frustum(b.global_position),"line_clear":line_clear(b),"full_frame":fit.full,"bounds_uv":[box.position.x,box.position.y,box.end.x,box.end.y],"height_ratio":box.size.y}
func everest_row()->Dictionary:
	var r:=body_row(subject,g.radius,float(g.spec.width),g.world.height(subject.global_position.x,subject.global_position.z));r["path_m"]=g.path_length;r["elapsed"]=g.elapsed;r["score"]=g.stage_score;r["hits"]=g.hit_ids.keys();r["camera_view"]=g.director.manual_view;r["camera_actual"]=g.director.telemetry().get("camera","");r["camera_clearance_m"]=camera.global_position.y-g.world.height(camera.global_position.x,camera.global_position.z);r["lens"]=g.director.optic.snapshot();r["impact_active"]=g.director.impact_cinematic.active;r["impact_elapsed"]=g.director.impact_cinematic.elapsed
	if is_instance_valid(target):
		var px:=screen_height(target);var visible:=camera.is_position_in_frustum(target.global_position) and px>=8. and px<648. and line_clear(target) and (route_proof or visible_mesh(target))
		r["target"]={"id":TARGET_ID,"position":vec(target.global_position),"velocity":vec(target.linear_velocity),"displacement_m":target.global_position.distance_to(target_initial),"visible_projected":visible,"height_px":px}
	if is_instance_valid(g.snow.contact_fx):
		r["snow"]=g.snow.contact_fx.snapshot();r["textured_snow"]=g.snow.contact_fx.textured_snapshot()
	return r
func capture_one(i:int)->bool:
	if not need(is_instance_valid(subject) and is_instance_valid(camera),"Actual subject/camera missing"):return false
	var r:Dictionary={"index":i,"physics_tick":Engine.get_physics_frames(),"process_frame":Engine.get_process_frames(),"time_scale":Engine.time_scale,"camera_pose":[vec(camera.global_position),vec(camera.global_basis.x),vec(camera.global_basis.y),vec(camera.global_basis.z)],"camera_fov":camera.fov,"logical_viewport":[camera.get_viewport().get_visible_rect().size.x,camera.get_viewport().get_visible_rect().size.y],"observation":everest_row(),"lens_effects":LensObserver.read(camera,g.lens_fx,g.director.optic.snapshot())}
	if not route_proof:
		var im:=root.get_texture().get_image();var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME);var primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		if not need(im!=null and not im.is_empty() and im.get_size()==Vector2i(1280,720) and draws>0 and primitives>0,"Actual rendered 720p frame/draws failed %d"%i):return false
		var path:="frame_%04d.png"%i
		if not need(im.save_png(output.path_join(path))==OK,"PNG write failed"):return false
		r["path"]=path;r["sha256"]=FileAccess.get_sha256(output.path_join(path));r["draw_calls"]=draws;r["primitives"]=primitives;r["actual_framebuffer"]=[im.get_width(),im.get_height()]
	rows.append(r);return true
func verify_capture()->bool:
	if not need(rows.size()==N,"Exactly 150 observed consecutive frames required"):return false
	var uniq:Dictionary={};var full:=0;var close:=0;var action:=0;var air:=0;var stable:=0;var post_move:=0.;var relative_angle:=0.;var first_relative:=Vector3.ZERO
	var expected_camera:=0;var orbit_frames:=0;var least_scale:=1.
	var first_pos:=Vector3.ZERO;var last_pos:=Vector3.ZERO
	for row in rows:
		var i:int=row.index
		if i>0:
			if not need(row.process_frame==rows[i-1].process_frame+1 and row.physics_tick>rows[i-1].physics_tick,"Actual consecutive advancing capture frame IDs"):return false
		if not route_proof:uniq[row.sha256]=true
		var o:Dictionary=row.observation
		if o.full_frame and o.line_clear:full+=1
		if o.height_ratio>=.12 and o.height_ratio<=.90:close+=1
		if o.camera_clearance_m>.3 and (is_equal_approx(row.time_scale,1.) or camera_type=="impact-orbit"):stable+=1
		if camera_type=="formation-drone" and o.camera_view==1 and o.camera_actual=="FORMATION DRONE":expected_camera+=1
		if camera_type=="skate" and o.camera_view==3 and o.camera_actual=="SKATE CAM":expected_camera+=1
		if camera_type=="impact-orbit" and o.impact_active:
			orbit_frames+=1;least_scale=minf(least_scale,row.time_scale)
		if o.speed_mps>=15.:action+=1
		if o.ground_clearance_m>1.:air+=1
		if o.has("target"):post_move=maxf(post_move,o.target.displacement_m)
		var p:=Vector3(o.position[0],o.position[1],o.position[2]);var c:Array=row.camera_pose[0];var rel:=Vector3(c[0],c[1],c[2])-p
		if i==0:first_relative=rel;first_pos=p
		last_pos=p
		relative_angle=maxf(relative_angle,absf(Vector2(rel.x,rel.z).angle_to(Vector2(first_relative.x,first_relative.z))))
	if not route_proof:
		need(clock.complete(N) and uniq.size()>=N*.98,"Actual 5s/600 physics ticks and >=98% distinct native PNGs")
		need(full>=N*.75 and close>=N*.50 and stable>=N*.90,"Actual full/close projected subject and stable camera/time; still requires visual review")
	var first_tick:int=rows.front().physics_tick;var last_tick:int=rows.back().physics_tick
	var events:=trace_events()
	for e in events:
		if int(e.physics_tick)<first_tick or int(e.physics_tick)>last_tick:continue
		var d:Dictionary=e.get("data",{})
		if e.event=="physical_target_hit" and str(d.get("id",""))==TARGET_ID and d.get("source","")=="tire" and float(d.get("speed_mps",0.))>=25. and float(d.get("normal_impulse_ns",0.))>0.:
			qualified_event={"seq":int(e.seq),"physics_tick":int(e.physics_tick),"name":str(e.event)};break
	need(not qualified_event.is_empty(),"No real qualified event visible in the bounded capture window")
	var pre_drop:=0.;var pre_horizontal:=0.;var pre_wobble:=0.;var both:=0
	var event_tick:=int(qualified_event.get("physics_tick",-1));var start:=Vector3(initial_pose[0][0],initial_pose[0][1],initial_pose[0][2]);var start_axis:=Vector3(initial_pose[3][0],initial_pose[3][1],initial_pose[3][2])
	for row in rows:
		var o:Dictionary=row.observation;var p:=Vector3(o.position[0],o.position[1],o.position[2])
		if row.physics_tick<event_tick:
			pre_drop=maxf(pre_drop,start.y-p.y);pre_horizontal=maxf(pre_horizontal,Vector2(start.x-p.x,start.z-p.z).length());pre_wobble=maxf(pre_wobble,absf(float(o.axis_y)-absf(start_axis.y)))
		if o.full_frame and o.line_clear and o.get("target",{}).get("visible_projected",false) and absf(float(row.physics_tick-event_tick))<=72.:both+=1
	route_witness["actual_pre_hit_drop_m"]=pre_drop;route_witness["actual_pre_hit_horizontal_m"]=pre_horizontal;route_witness["actual_pre_hit_axis_y_change"]=pre_wobble;route_witness["actual_projected_contact_pair_frames"]=both
	need(air>=3 and post_move>=2. and action>=10 and pre_drop>=8. and pre_horizontal>=6. and pre_wobble>=.08,"Real staged airborne drop, lateral travel, physical wobble, moving target and speed")
	if not route_proof:
		need(both>=5,"Actual visible projected tire/target pair close to real hit, no blocked center ray")
		need(first_pos.distance_to(last_pos)>5. and relative_angle>.10,"Actual moving subject and changing released camera perspective")
		var effects:=LensObserver.aggregate(rows)
		if camera_type=="impact-orbit":
			need(orbit_frames>=108 and orbit_frames<=125 and least_scale<=.35 and is_equal_approx(rows.back().time_scale,1.) and effects.depth_of_field.active,"Actual released slow orbit duration, restored time and selective physical lens")
		else:need(expected_camera>=N*.9,"Actual requested public camera view persists, no fake post-render crop")
		need(effects.film_noise.active,"Actual native film grade shader grain branch bound/active")
		if camera_type=="skate":need(effects.distortion.active and effects.chromatic_aberration.active,"Actual skate distortion/fringe uniforms active")
		if require_sun:need(effects.sun_flare.active and effects.lens_dirt.active,"Actual solar on-sensor/probe + native lens-dirt uniforms active; visible raster still reviewed")
		if textured_surface_requested:
			var witnessed:=0
			for row in rows:
				var snow:Dictionary=row.observation.get("textured_snow",{})
				if snow.get("enabled",false) and (int(snow.get("visible_powder",0))+int(snow.get("visible_grains",0)))>0:witnessed+=1
			need(witnessed>0,"Actual native textured snow contact particles observed; not only requested flag")
	return errors.is_empty()
func run()->void:
	original_render=RenderingServer.render_loop_enabled;original_scale=Engine.time_scale
	var selected:=""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--showcase-take="):selected=a.trim_prefix("--showcase-take=")
		elif a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
		elif a.begins_with("--capture-source-sha="):source_commit=a.trim_prefix("--capture-source-sha=")
		elif a.begins_with("--capture-release-tag="):release_tag=a.trim_prefix("--capture-release-tag=")
		elif a.begins_with("--trace="):trace_path=a.trim_prefix("--trace=")
		elif a=="--showcase-headless-route-proof":route_proof=true
		elif a.begins_with("--showcase-camera="):camera_type=a.trim_prefix("--showcase-camera=")
		elif a=="--showcase-require-sun":require_sun=true
		elif a.begins_with("--showcase-quality="):requested_quality=a.trim_prefix("--showcase-quality=").to_int()
		elif a=="--showcase-film-look":request_film_look=true
		elif a=="--showcase-contact-shadows":request_contact_shadows=true
		elif a.begins_with("--showcase-atmosphere="):requested_atmosphere=a.trim_prefix("--showcase-atmosphere=").to_int()
		elif a.begins_with("--"):source_flags.append(a)
	scan_requested="--photogrammetry-detail" in source_flags
	textured_surface_requested="--surface-fx-textured" in source_flags
	var re:=RegEx.new();re.compile("^[0-9a-f]{40}$")
	var tag:=RegEx.new();tag.compile("^v[0-9]+\\.[0-9]+\\.[0-9]+(?:-[A-Za-z0-9.]+)?$")
	if selected!=TAKE or camera_type not in ["formation-drone","skate","impact-orbit"] or requested_quality not in [2,3] or requested_atmosphere not in [0,1,2] or output.is_empty() or trace_path!=output.path_join("runtime.jsonl") or re.search(source_commit)==null or tag.search(release_tag)==null or DirAccess.dir_exists_absolute(output) or not OS.has_feature("editor") or Engine.physics_ticks_per_second!=120 or "--v04-world-preview" not in source_flags or "--baseline-world-preview" in source_flags or "--trace-stride=1" not in source_flags:
		printerr("Exact isolated release source/tag and explicit take/trace/released world profile required");quit(2);return
	if route_proof!=(DisplayServer.get_name()=="headless") or (not route_proof and (RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan" or RenderingServer.get_rendering_device()==null)):
		printerr("Native capture requires actual displayed Forward+/Vulkan; headless only explicit route proof");quit(2);return
	if DirAccess.make_dir_recursive_absolute(output)!=OK:quit(2);return
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",requested_quality,false);settings.set_value("reduce_motion",false,false);settings.set_value("film_look",request_film_look,false);settings.set_value("contact_shadows",request_contact_shadows,false);settings.set_value("outdoor_atmosphere",requested_atmosphere,false);settings_values=settings.values.duplicate()
	quality_actual={"profile":int(settings.values.quality),"render_scale":root.scaling_3d_scale,"msaa_3d":int(root.msaa_3d),"taa":root.use_taa,"screen_space_aa":int(root.screen_space_aa),"lens_strength":float(settings.values.lens_strength),"film_grade_requested":FilmLookPolicy.request("grade"),"film_focus_requested":FilmLookPolicy.request("focus")}
	var ready:=await setup_everest()
	if not ready:finalize(4);return
	quality_actual.merge({"render_scale":root.scaling_3d_scale,"msaa_3d":int(root.msaa_3d),"taa":root.use_taa,"screen_space_aa":int(root.screen_space_aa)},true)
	if not route_proof:
		var sun:DirectionalLight3D
		for child in g.get_children():
			if child is DirectionalLight3D:sun=child;break
		var pilot:=g.get_node_or_null("OutdoorAtmospherePilot")
		var survey_occlusion=bool(g.world.visual_material.get_shader_parameter("survey_sun_occlusion"))
		quality_actual["actual_survey_sun_occlusion"]=survey_occlusion
		quality_actual["actual_atmosphere_node"]=is_instance_valid(pilot)
		if is_instance_valid(pilot):quality_actual["actual_atmosphere_state"]=pilot.latest.duplicate(true)
		quality_actual["actual_sun"]={"lux":sun.light_intensity_lux,"shadow_enabled":sun.shadow_enabled,"contact_shadows":sun.shadow_contact_shadows_allow,"angular_distance":sun.light_angular_distance,"direction":vec(sun.global_basis.z)} if is_instance_valid(sun) else {}
		if not need(int(settings.values.quality)==requested_quality and bool(settings.values.film_look)==request_film_look and bool(settings.values.contact_shadows)==request_contact_shadows and int(settings.values.outdoor_atmosphere)==requested_atmosphere,"Actual requested current release visual settings retained"):finalize(4);return
		quality_actual["actual_surveyed_cinema_lighting"]=DesktopVisualQuality.surveyed_enabled() and is_instance_valid(sun) and sun.has_meta(DesktopVisualQuality.SURVEYED_META)
		if request_contact_shadows and not need(quality_actual.actual_surveyed_cinema_lighting and is_instance_valid(sun) and sun.shadow_contact_shadows_allow,"Actual native surveyed lighting and contact-shadow runtime setting applied"):finalize(4);return
		if textured_surface_requested and not need(is_instance_valid(g.snow.contact_fx) and g.snow.contact_fx.textured_snapshot().get("enabled",false) and g.snow.contact_fx.textured_snapshot().get("particle_geometry","")=="quad atlas","Released actual textured snow contact backend active"):finalize(4);return
		if requested_atmosphere>0 and not need(is_instance_valid(pilot) and not survey_occlusion,"Actual active atmosphere disables obsolete baked survey-sun occlusion"):finalize(4);return
		for layer in root.find_children("*","CanvasLayer",true,false):
			if not layer is CinematicLensFX:layer.visible=false
		var before:=snapshot_state();paused=true;RenderingServer.render_loop_enabled=true
		if not need(clock.begin(),"Actual native editor fixed-step capture clock unavailable"):finalize(4);return
		for i in Clock.WARM_LIMIT:
			await process_frame;var witness:=clock.sample_process(g);await RenderingServer.frame_post_draw;clock.complete_frame(witness,true)
			if clock.ready():break
		if not need(clock.ready() and before==snapshot_state(),"Actual stable cadence and unchanged physical state during render preflight"):finalize(4);return
		paused=false
	subject.freeze=false;subject.linear_velocity=Vector3(initial_velocity[0],initial_velocity[1],initial_velocity[2]);subject.angular_velocity=Vector3(initial_spin[0],initial_spin[1],initial_spin[2]);g.cinematic_clock_usec=Time.get_ticks_usec()
	for i in N:
		await process_frame
		if not route_proof:
			var witness:=clock.sample_process(g);await RenderingServer.frame_post_draw
			if not need(clock.complete_frame(witness,false),"Actual post-draw capture cadence mismatch %d"%i):break
		if not capture_one(i):break
	g.trace.close()
	var ok:=verify_capture();finalize(0 if ok else 1)
