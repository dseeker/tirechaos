extends SceneTree
## Source-only native geographic Swiss sustained powder capture. Actual stage, measured real powder, solver-driven plume and rut overlay.
## Developer-staged physically clear approach, declared momentum; not a natural career playthrough.
const Progress=preload("res://scripts/career_progress.gd")
const Fit=preload("res://scripts/impact_framing.gd")
const FPS:=30
const N:=150
const SPEED:=18.0 # 64.8 km/h staged simulated downhill momentum, not a normal launch-power claim.
var g:Node3D
var output:=""
var source_sha:=""
var trace_path:=""
var rows:Array[Dictionary]=[]
var errors:Array[String]=[]
var route:Dictionary={}
var staged_p:=Vector3.ZERO
var staged_v:=Vector3.ZERO
var staged_spin:=Vector3.ZERO
var capture_first_frame:=0
var capture_tire_id:=""
var capture_mass:=0.0
var capture_radius:=0.0
var capture_width:=0.0
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func require(ok:bool,msg:String)->void:
	if not ok:errors.append(msg);printerr(msg)
func finish(code:int)->void:
	ImpactCinematic.developer_fixed_capture_clock=false;Engine.time_scale=1.0
	if is_instance_valid(g):g.career.cancel();g.trace.close()
	quit(code)
func _powder_routes()->Array[Dictionary]:
	# Real source terrain classified by actual stage material policy, not placed snow or a manufactured slope.
	# Find a continuous 112m powder corridor with measured downhill slope and modest normal variation.
	var candidates:Array[Dictionary]=[]
	for anchor:Vector2 in [SwissTerrain.TRUE_SUMMIT_M,SwissTerrain.SOUTHWEST_RIDGE_M,Vector2(-10,10),Vector2(-30,-90),Vector2(70,50)]:
		if candidates.size()>=8:break
		for ix in range(-4,5):
			if candidates.size()>=8:break
			for iz in range(-4,5):
				if candidates.size()>=8:break
				var start:=anchor+Vector2(ix,iz)*25.0
				if g.world.surface_kind(start.x,start.y)!="POWDER":continue
				var n:Vector3=g.world.normal_at(start.x,start.y)
				if n.y<.78 or n.y>.95:continue
				var downhill:=Vector2(n.x,n.z).normalized()
				if downhill.length_squared()<.9:continue
				for offset:float in [0.0,12.0,-12.0,24.0,-24.0]:
					var dir:=downhill.rotated(deg_to_rad(offset));var finish:=start+dir*112.0
					var h0:float=g.world.height(start.x,start.y);var last_h:=h0;var previous:=n;var variation:=0.0;var grade_sum:=0.0;var continuous:=true
					for k in range(1,29):
						var q:=start+dir*float(k)*4.0;var y:float=g.world.height(q.x,q.y)
						if g.world.outside_map(Vector3(q.x,y,q.y)) or g.world.surface_kind(q.x,q.y)!="POWDER":continuous=false;break
						var normal:Vector3=g.world.normal_at(q.x,q.y)
						var rise:=y-last_h
						if normal.y<.73 or normal.y>.96 or rise>.45 or previous.dot(normal)<.94:continuous=false;break
						variation+=1.0-previous.dot(normal);grade_sum+=normal.y;previous=normal;last_h=y
					if not continuous or h0-last_h<12.0 or h0-last_h>65.0:continue
					candidates.append({"start":start,"end":finish,"direction":dir,"corridor_m":112.0,"measured_downhill_m":h0-last_h,"mean_normal_y":grade_sum/28.0,"normal_variation":variation,"priority":absf(h0-last_h-28.0)*-.1-variation*5.0})
	candidates.sort_custom(func(a:Dictionary,b:Dictionary):return float(a.priority)>float(b.priority))
	return candidates
func _seat(p:Vector2,dir:Vector2)->float:
	# Same sampled cylinder footprint support as actual Swiss stage/verified shoreline fixture.
	var top:float=g.world.height(p.x,p.y)+capture_radius
	var axis:=Vector2(-dir.y,dir.x)
	for i in 13:
		var theta:=lerpf(-PI*.5,PI*.5,float(i)/12.)
		for side in [-.5,-.25,0.,.25,.5]:
			var q:=p+dir*capture_radius*sin(theta)+axis*capture_width*float(side)
			top=maxf(top,g.world.height(q.x,q.y)+capture_radius*cos(theta))
	return top+.12
func _prepare_route()->bool:
	var candidates:=_powder_routes();print("SWISS SNOW TAKE actual qualified powder corridors=",candidates.size())
	for i in mini(3,candidates.size()):
		var candidate:Dictionary=candidates[i];var p:Vector2=candidate.start;var dir:Vector2=candidate.direction
		var start:=Vector3(p.x,_seat(p,dir),p.y);var flat:=Vector3(dir.x,0,dir.y)
		if g.world.outside_map(start) or not start.is_finite():continue
		var destination:Vector2=candidate.end
		if g.world.outside_map(Vector3(destination.x,g.world.height(destination.x,destination.y)+capture_radius,destination.y)):continue
		g.tire.freeze=true;g.tire.global_position=start;g.tire.rotation.y=atan2(-flat.z,flat.x)
		g.world.request_chunks(start,flat*SPEED);g.targets.sync(start);g.landmarks.sync(start)
		await ticks(4)
		var shape:CollisionShape3D
		for child in g.tire.get_children():
			if child is CollisionShape3D:shape=child;break
		if shape==null:return false
		var space:PhysicsDirectSpaceState3D=g.world.get_world_3d().direct_space_state
		var placement:=PhysicsShapeQueryParameters3D.new();placement.shape=shape.shape;placement.transform=shape.global_transform;placement.collision_mask=1|2;placement.exclude=[g.tire.get_rid()]
		if not space.intersect_shape(placement,8).is_empty():continue
		# Reject authored prop blockers along the staged corridor. Terrain itself remains authoritative.
		var end:Vector2=candidate.end;var aim_end:=Vector3(end.x,g.world.height(end.x,end.y)+capture_radius,end.y)
		var obstacle:=PhysicsRayQueryParameters3D.create(start,aim_end,2);obstacle.exclude=[g.tire.get_rid()]
		if not space.intersect_ray(obstacle).is_empty():continue
		route=candidate;staged_p=start
		staged_v=flat.slide(g.world.normal_at(p.x,p.y)).normalized()*SPEED
		staged_spin=Vector3.UP.cross(flat)*CareerLaunchProfile.launch_spin(SPEED,capture_radius)
		return true
	return false
func _press_c()->void:
	var key:=InputEventKey.new();key.keycode=KEY_C;key.pressed=true;g._unhandled_input(key)
func _snow_witness(cam:Camera3D,p:Vector3)->Dictionary:
	# Read the actual pooled billboard/flake instances, created only by SnowContactFX solver contacts.
	var fx:SnowContactFX=g.snow
	var real_clouds:=0;var visible_clouds:=0;var visible_flakes:=0;var visible_lateral_m:=0.0;var visible_height_m:=0.0;var peak_px:=0.0
	var rolling_dir:Vector3=g.tire.linear_velocity;rolling_dir.y=0.0;rolling_dir=rolling_dir.normalized()
	var side:=rolling_dir.cross(Vector3.UP)
	for node in [fx.powder_instances,fx.flake_instances]:
		if not is_instance_valid(node) or node.multimesh==null:continue
		var mm:MultiMesh=node.multimesh;var powder:bool=node==fx.powder_instances
		if powder:real_clouds=mm.visible_instance_count
		for i in mm.visible_instance_count:
			if mm.get_instance_color(i).a<.05:continue
			var tr:=mm.get_instance_transform(i);var point:Vector3=node.to_global(tr.origin)
			if not cam.is_position_in_frustum(point):continue
			var extent:float=maxf(tr.basis.x.length(),tr.basis.y.length())
			var px:float=cam.unproject_position(point).distance_to(cam.unproject_position(point+cam.global_basis.y*extent))
			if px<2.0:continue
			if powder:
				visible_clouds+=1;peak_px=maxf(peak_px,px)
				visible_lateral_m=maxf(visible_lateral_m,absf((point-p).dot(side)))
				visible_height_m=maxf(visible_height_m,point.y-g.world.height(point.x,point.z))
			else:visible_flakes+=1
	var trail_vertices:=0;var peak_shoulder_m:=0.0;var trail_near_tire:=false;var actual_footprint_width_m:=0.0
	var powder_shader:="";var rut_shader:="";var rut_map:=""
	if is_instance_valid(fx.powder_instances) and fx.powder_instances.multimesh!=null and fx.powder_instances.multimesh.mesh is QuadMesh:
		var material:Material=fx.powder_instances.multimesh.mesh.material
		if material is ShaderMaterial and material.shader!=null:powder_shader=material.shader.resource_path
	if is_instance_valid(fx.rut_material):
		if fx.rut_material.shader!=null:rut_shader=fx.rut_material.shader.resource_path
		var tex=fx.rut_material.get_shader_parameter("powder_map")
		if tex is Texture2D:rut_map=tex.resource_path
	# Inspect latest real rut overlay geometry, downsampled only for the witness. Collision displacement remains zero.
	if not fx.marks.is_empty():
		var mark:MeshInstance3D=fx.marks.back()
		if is_instance_valid(mark) and mark.mesh!=null and mark.mesh.get_surface_count()>0:
			var arrays:=mark.mesh.surface_get_arrays(0);var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];trail_vertices=vertices.size()
			if vertices.size()>=SnowContactFX.NARROW:
				var a:Vector3=mark.to_global(vertices[vertices.size()-SnowContactFX.NARROW]);var b:Vector3=mark.to_global(vertices[vertices.size()-1]);actual_footprint_width_m=Vector2(a.x,a.z).distance_to(Vector2(b.x,b.z))
			for i in range(maxi(0,vertices.size()-42),vertices.size()):
				var v:Vector3=mark.to_global(vertices[i]);peak_shoulder_m=maxf(peak_shoulder_m,v.y-g.world.height(v.x,v.z))
				if Vector2(v.x,v.z).distance_to(Vector2(p.x,p.z))<5.0 and cam.is_position_in_frustum(v):trail_near_tire=true
	var contact_count:=0;var impulse_sum:=0.0
	for m in g.tire.surface_manifolds:
		if is_instance_valid(m.collider) and m.collider.is_in_group(SwissTerrain.COLLISION_GROUP) and float(m.impulse)>0.0 and fx.kind_at(m.point)=="POWDER":contact_count+=1;impulse_sum+=float(m.impulse)
	return {"snapshot":fx.snapshot(),"actual_current_powder_manifolds":contact_count,"actual_current_powder_impulse_ns":impulse_sum,"actual_powder_cloud_instances":real_clouds,"projected_visible_powder_clouds":visible_clouds,"projected_visible_flakes":visible_flakes,"visible_lateral_spread_m":visible_lateral_m,"visible_height_over_ground_m":visible_height_m,"peak_projected_cloud_px":peak_px,"actual_rut_mesh_vertices":trail_vertices,"actual_rut_shoulder_relief_m":peak_shoulder_m,"rut_near_tire_projected":trail_near_tire,"actual_footprint_width_m":actual_footprint_width_m,"powder_billboard_shader":powder_shader,"rut_shader":rut_shader,"rut_powder_texture":rut_map,"visual_only_collision_displacement_zero":true}
func _snap(i:int)->void:
	var cam:EverestScaleDirector=g.director;var p:Vector3=g.tire.global_position
	var fit:=Fit.projected(cam,p,g.tire.global_basis,capture_radius,capture_width);var rect:Rect2=fit.bounds
	var im:=root.get_texture().get_image();var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME);var primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	if im==null or im.is_empty() or im.get_size()!=Vector2i(1280,720) or draws<=0 or primitives<=0:require(false,"Missing real 720p frame %d"%i);return
	var file:=output.path_join("frame_%04d.png"%i)
	if im.save_png(file)!=OK:require(false,"PNG write failed %d"%i);return
	var origin:Vector2=route.start;var dir:Vector2=route.direction;var along:float=(Vector2(p.x,p.z)-origin).dot(dir)
	var eye:=cam.global_position;var ground_clearance:float=eye.y-g.world.height(eye.x,eye.z)
	var skate:Dictionary=cam.skate.snapshot()
	rows.append({"frame":i,"logical_seconds":float(i)/FPS,"engine_process_frame":Engine.get_process_frames(),"physics_tick":Engine.get_physics_frames(),"simulation_seconds":g.elapsed,"time_factor":Engine.time_scale,"tire":LabTrace.vec(p),"speed_mps":g.tire.linear_velocity.length(),"velocity":LabTrace.vec(g.tire.linear_velocity),"angular_velocity":LabTrace.vec(g.tire.angular_velocity),"path_m":g.path_length,"along_corridor_m":along,"altitude_m":g.world.altitude_m(p.y),"state":g.state,"surface":g.world.surface_kind(p.x,p.z),"tire_in_frame":fit.full,"tire_height_ratio":rect.size.y,"bounds":[rect.position.x,rect.position.y,rect.size.x,rect.size.y],"camera":LabTrace.vec(eye),"camera_distance_m":eye.distance_to(p),"camera_ground_clearance_m":ground_clearance,"camera_view":cam.view,"camera_sphere_clear":skate.get("camera_sphere_clear",false),"scene_lens_overlay_visible":is_instance_valid(g.lens_fx) and g.lens_fx.visible,"optic_profile":cam.optic.profile,"snow":_snow_witness(cam,p),"score":g.stage_score,"hit_ids":g.hit_ids.keys(),"draw_calls":draws,"primitives":primitives,"sha256":FileAccess.get_sha256(file)})
func _manifest()->void:
	var rd:=RenderingServer.get_rendering_device();var route_record:Dictionary={}
	if not route.is_empty():
		for k in route:
			var v=route[k];route_record[k]=[v.x,v.y] if v is Vector2 else v
	var doc:Dictionary={"source_sha":source_sha,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"device":rd.get_device_name() if rd else RenderingServer.get_video_adapter_name(),"staged_not_natural":true,"actual_geographic_swiss":true,"staged_start":LabTrace.vec(staged_p),"staged_velocity":LabTrace.vec(staged_v),"staged_spin":LabTrace.vec(staged_spin),"actual_route":route_record,"tire_id":capture_tire_id,"tire_mass_kg":capture_mass,"fps":FPS,"capture_start_engine_frame":capture_first_frame,"movie_writer_path":Engine.get_write_movie_path(),"frame_size":[1280,720],"runtime_game_director_after_release":true,"actual_runtime_events":g.events if is_instance_valid(g) else [],"score_events":g.score_events if is_instance_valid(g) else [],"rows":rows,"errors":errors,"verdict":"PASS" if errors.is_empty() else "REJECT"}
	var f:=FileAccess.open(output.path_join("take.json"),FileAccess.WRITE)
	if f==null:require(false,"Manifest write failed");return
	f.store_string(JSON.stringify(doc,"\t")+"\n");f.close()
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--capture-source-sha="):source_sha=arg.trim_prefix("--capture-source-sha=")
		if arg.begins_with("--trace="):trace_path=arg.trim_prefix("--trace=")
	if output.is_empty() or source_sha.length()!=40 or trace_path!=output.path_join("runtime.jsonl") or not OS.has_feature("editor") or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan":finish(2);return
	if DirAccess.dir_exists_absolute(output) or DirAccess.make_dir_recursive_absolute(output)!=OK:finish(2);return
	ImpactCinematic.developer_fixed_capture_clock=true;Engine.time_scale=1.0
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("reduce_motion",false,false)
	g=load("res://scenes/swiss_nextgen_stage.tscn").instantiate();root.add_child(g);current_scene=g;await ticks(3)
	var profile:=Progress.new();profile.clean_stars=[3,3,3,3,3,3];profile.mastery_stars=[3,3,3,3,3,3];profile.selected_tire="monster_truck"
	g.use_profile(profile,Progress.Mode.MASTERY,true);await ticks(5)
	if g.state!="READY" or not g.career.read_only or not g.world.is_true_scale_swiss() or g.selected_tire_id!="monster_truck" or g.trace.file==null or g.trace.stride!=1:require(false,"Actual geographic Swiss legal Monster fixture unavailable");_manifest();finish(3);return
	capture_tire_id=g.selected_tire_id;capture_mass=g.tire.mass;capture_radius=g.radius;capture_width=g.spec.width
	if not await _prepare_route():require(false,"No measured physically clear continuous powder corridor");_manifest();finish(4);return
	var flat:Vector2=route.direction;var heading:=fposmod(rad_to_deg(atan2(flat.x,-flat.y)),360.0)
	var release_speed:=CareerLaunchProfile.speed_range(g.spec).y
	# The real launch establishes the normal actual career attempt; staged position and velocity supplied before the next physics tick.
	if not g.launch(release_speed,heading) or g.stage_score!=0 or not g.hit_ids.is_empty():require(false,"Staged release must start with zero actual hits/score");_manifest();finish(4);return
	g.tire.freeze=true;g.tire.global_position=staged_p;g.tire.rotation.y=atan2(-flat.y,flat.x);g.last_position=staged_p
	g.director.start_measurement(g.tire);g.director.ready_ground_view(g.world,g.tire,capture_radius,1.0/FPS,Vector3(flat.x,0,flat.y))
	# Select real manual Skate through the public C control (three cycles), not a new camera or pose after release.
	for i in 3:_press_c()
	if g.director.manual_view!=3 or g.director.formation_enabled:require(false,"Actual public C did not select close manual Skate");_manifest();finish(4);return
	for c in g.find_children("*","CanvasLayer",true,false):
		if not c is CinematicLensFX:c.visible=false
	paused=true;RenderingServer.render_loop_enabled=true
	for i in 2:
		await process_frame
		await RenderingServer.frame_post_draw
	require(absf(g.get_process_delta_time()-1.0/FPS)<.002,"Run with actual --fixed-fps 30 game process delta")
	if not errors.is_empty():_manifest();finish(4);return
	paused=false;g.tire.freeze=false;g.tire.linear_velocity=staged_v;g.tire.angular_velocity=staged_spin
	for i in N:
		await process_frame
		if i==0:capture_first_frame=Engine.get_process_frames()
		await RenderingServer.frame_post_draw;_snap(i)
		if not errors.is_empty():break
	var full:=0;var close:=0;var skate_count:=0;var clear_count:=0;var near_ground:=0;var unique:Dictionary={};var first_frame:=-1;var last_tick:=-1;var advanced:=0
	var powder_frames:=0;var contact_frames:=0;var plume_pair_frames:=0;var trail_pair_frames:=0;var peak_clouds:=0;var peak_spread:=0.0;var peak_spray_height:=0.0;var peak_shoulder:=0.0;var fresh_run:=0;var longest_fresh_run:=0;var previous_powder:=0;var previous_emit:=0;var peak_footprint:=0.0;var authentic_materials:=false
	for row in rows:
		if first_frame<0:first_frame=row.engine_process_frame
		require(row.engine_process_frame==first_frame+row.frame,"Every actual process frame captured exactly once")
		if last_tick>=0 and row.physics_tick>last_tick:advanced+=1
		last_tick=row.physics_tick;unique[row.sha256]=true
		if row.tire_in_frame:full+=1
		if row.tire_height_ratio>=.18 and row.tire_height_ratio<=.90 and row.camera_distance_m<=11.0:close+=1
		if row.camera_view==EverestScaleDirector.View.SKATE:skate_count+=1
		if row.camera_sphere_clear and row.camera_ground_clearance_m>.20:clear_count+=1
		if row.camera_ground_clearance_m>=.25 and row.camera_ground_clearance_m<=1.50:near_ground+=1
		if row.surface=="POWDER":powder_frames+=1
		var snow:Dictionary=row.snow;var snap:Dictionary=snow.snapshot
		if snow.actual_current_powder_manifolds>0 and snow.actual_current_powder_impulse_ns>0.0:contact_frames+=1
		if int(snap.powder_contacts)>previous_powder and int(snap.powder_emitted)>previous_emit:
			fresh_run+=1;longest_fresh_run=maxi(longest_fresh_run,fresh_run)
		else:fresh_run=0
		previous_powder=int(snap.powder_contacts);previous_emit=int(snap.powder_emitted)
		peak_clouds=maxi(peak_clouds,snow.projected_visible_powder_clouds);peak_spread=maxf(peak_spread,snow.visible_lateral_spread_m);peak_spray_height=maxf(peak_spray_height,snow.visible_height_over_ground_m);peak_shoulder=maxf(peak_shoulder,snow.actual_rut_shoulder_relief_m)
		if row.tire_in_frame and snow.projected_visible_powder_clouds>=15:plume_pair_frames+=1
		if row.tire_in_frame and snow.rut_near_tire_projected and snow.actual_rut_mesh_vertices>0:trail_pair_frames+=1
		peak_footprint=maxf(peak_footprint,snow.actual_footprint_width_m)
		authentic_materials=authentic_materials or (snow.powder_billboard_shader=="res://shaders/snow_contact_powder.gdshader" and snow.rut_shader=="res://shaders/snow_contact_rut.gdshader" and snow.rut_powder_texture=="res://assets/terrain/snow_02_albedo.jpg")
	var final_snow:Dictionary=g.snow.snapshot()
	require(rows.size()==N and unique.size()>=N*.97 and advanced>=N*.90,"150 distinct actual 720p frames and physically advancing ticks")
	require(powder_frames>=N*.80 and contact_frames>=30 and int(final_snow.powder_contacts)>=80 and int(final_snow.powder_emitted)>=120 and longest_fresh_run>=10 and float(final_snow.peak_pressure_pa)>0.0 and float(final_snow.peak_emission_rate)>=60.0,"Sustained fresh powder from actual positive solver contact and pressure, not pre-existing particles")
	require(plume_pair_frames>=60 and peak_clouds>=24 and peak_spread>=.8 and peak_spray_height>=.45,"Actual pooled textured powder projected visibly beside full tire across sustained shot (not raster occlusion proof)")
	require(int(final_snow.rut_count)>=20 and float(final_snow.max_visual_depth_m)>=.035 and peak_shoulder>=.025 and trail_pair_frames>=30 and authentic_materials and peak_footprint>=capture_width*.8 and peak_footprint<=capture_width*2.0 and float(final_snow.collision_displacement_m)==0.0,"Physical footprint contacts drive actual visible rut/shoulder geometry; no false collision deformation claim")
	require(not rows.is_empty() and g.state=="RUNNING" and g.path_length>=30.0 and float(rows.back().along_corridor_m)>=25.0 and float(rows[0].altitude_m)-float(rows.back().altitude_m)>=3.0 and g.tire.linear_velocity.length()>=3.0,"Actual continuing downhill roll, no forced stop or teleport")
	require(full>=N*.85 and close>=N*.70 and skate_count>=N*.95 and clear_count>=N*.90 and near_ground>=N*.70 and is_equal_approx(Engine.time_scale,1.0),"Close low actual Skate with full tire, real camera safety and continuous normal time")
	_manifest();print("SWISS SNOW TRAILER TAKE ","PASS" if errors.is_empty() else "REJECT"," powder_contact_frames=",contact_frames," fresh_run=",longest_fresh_run," projected_plume_pairs=",plume_pair_frames," projected_trail_pairs=",trail_pair_frames," path=",g.path_length," frames=",rows.size())
	finish(0 if errors.is_empty() else 1)
