extends SceneTree
## Actual authored molten crossing with stage-owned drag/heat/char/particle effects.
## Developer-staged plausible downhill momentum; not a natural career playthrough.
const Runtime=preload("res://scripts/career_runtime.gd")
const Fit=preload("res://scripts/impact_framing.gd")
const N:=150
const FPS:=30
const SPEED:=20.0
const TIRE_INDEX:=11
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
var tire_spec:Dictionary={}
var tire_mass:=0.0
var ambient_initial:=0
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func require(ok:bool,msg:String)->void:
	if not ok:errors.append(msg);printerr(msg)
func finish(code:int)->void:
	ImpactCinematic.developer_fixed_capture_clock=false;Engine.time_scale=1.0
	if is_instance_valid(g):g.career.cancel();g.trace.close()
	quit(code)
func _chords()->Array[Dictionary]:
	var candidates:Array[Dictionary]=[]
	for i in CalderaRadialRegion.RADIAL_POOLS.size():
		var pool:Vector4=CalderaRadialRegion.RADIAL_POOLS[i];var center:=Vector2(pool.x,pool.y)
		for j in 8:
			var heading:=TAU*float(j)/8.;var direction:=Vector2(cos(heading),sin(heading));var side:=Vector2(-direction.y,direction.x)
			var radius:=1.0/Vector2(side.x/pool.z,side.y/pool.w).length()
			for offset:float in [.65,-.65,.8,-.8,.88,-.88,.92,-.92,.95,-.95]:
				var origin:=center+side*radius*offset
				var first:=INF;var last:=-INF;var ended:=false;var disconnected:=false
				for k in range(-48,49):
					var along:=float(k);var q:=origin+direction*along
					if g.world.surface_kind(q.x,q.y)=="LAVA":
						if ended:disconnected=true;break
						first=minf(first,along);last=maxf(last,along)
					elif first<INF:ended=true
				if disconnected or not is_finite(first) or last-first<12.0 or last-first>22.0:continue
				var start:=origin+direction*(first-6.);var end:=origin+direction*(last+5.)
				if g.world.surface_kind(start.x,start.y)=="LAVA" or g.world.surface_kind(end.x,end.y)=="LAVA":continue
				var hs:float=g.world.height(start.x,start.y);var he:float=g.world.height(end.x,end.y)
				if g.world.normal_at(start.x,start.y).y<.72 or g.world.normal_at(end.x,end.y).y<.65 or he-hs>2.:continue
				var clear_grade:=true;var h_prev:=hs
				for k in 18:
					var q:=start.lerp(end,float(k+1)/18.);var h:float=g.world.height(q.x,q.y)
					if g.world.normal_at(q.x,q.y).y<.65 or h-h_prev>.85:clear_grade=false;break
					h_prev=h
				if not clear_grade:continue
				candidates.append({"pool":i,"origin":origin,"direction":direction,"start":start,"end":end,"first_lava":first,"last_lava":last,"lava_chord_m":last-first,"bank_drop_m":hs-he,"priority":clampf(hs-he,-2.,12.)-absf(last-first-17.)*.35})
	candidates.sort_custom(func(a:Dictionary,b:Dictionary):return float(a.priority)>float(b.priority))
	return candidates
func _prepare()->bool:
	var candidates:=_chords();print("CALDERA TAKE actual authored chord candidates=",candidates.size())
	for i in mini(3,candidates.size()):
		var c:Dictionary=candidates[i];var p:Vector2=c.start;var dir:Vector2=c.direction;var h:=dir.angle()
		var start:=Vector3(p.x,CareerLaunchProfile.seated_y(g.world,p.x,p.y,tire_spec,h),p.y);var flat:=Vector3(dir.x,0,dir.y)
		var dest:Vector2=c.end;var end:=Vector3(dest.x,g.world.height(dest.x,dest.y)+float(tire_spec.radius),dest.y)
		if not start.is_finite() or g.world.outside_map(start) or g.world.outside_map(end):continue
		g.tire.freeze=true;g.tire.global_position=start;g.tire.rotation=Vector3(0,-h,0)
		g.world.sync_region(start,flat*SPEED);await ticks(4)
		var shape:CollisionShape3D
		for child in g.tire.get_children():
			if child is CollisionShape3D:shape=child;break
		if shape==null:return false
		var space:PhysicsDirectSpaceState3D=g.world.get_world_3d().direct_space_state
		var placement:=PhysicsShapeQueryParameters3D.new();placement.shape=shape.shape;placement.transform=shape.global_transform;placement.collision_mask=1|2;placement.exclude=[g.tire.get_rid()]
		if not space.intersect_shape(placement,8).is_empty():continue
		var obstacle:=PhysicsRayQueryParameters3D.create(start,end,2);obstacle.exclude=[g.tire.get_rid()]
		if not space.intersect_ray(obstacle).is_empty():continue
		route=c;staged_p=start
		staged_v=flat.slide(g.world.normal_at(p.x,p.y)).normalized()*SPEED
		staged_spin=g.tire.global_basis.z*(-CareerLaunchProfile.launch_spin(SPEED,float(tire_spec.radius)))
		return true
	return false
func _press_c()->void:
	var key:=InputEventKey.new();key.keycode=KEY_C;key.pressed=true;g._unhandled_input(key)
func _particle_witness(cam:Camera3D,fx:CalderaVFX,p:Vector3)->Dictionary:
	# Actual runtime MultiMesh entries, separate tire smoke from ambient vent vapor.
	var counts:=[0,0];var visible:=[0,0,0];var total:=[0,0,0];var peak_px:=[0.,0.,0.]
	for a in fx.particles:
		var kind:int=a.kind;var bucket:=0 if kind!=0 else 1;var index:int=counts[bucket];counts[bucket]+=1
		var batch:=fx.smoke if bucket==0 else fx.molten
		if index>=batch.multimesh.visible_instance_count:continue
		total[kind]+=1
		var tr:=batch.multimesh.get_instance_transform(index);var point:=batch.to_global(tr.origin)
		if batch.multimesh.get_instance_color(index).a<.05 or not batch.is_visible_in_tree() or not cam.is_position_in_frustum(point):continue
		if kind!=2 and point.distance_to(p)>(5.0 if kind==1 else 3.0):continue
		var x:Vector2=cam.unproject_position(point);var y:Vector2=cam.unproject_position(point+cam.global_basis.y*tr.basis.y.length());var px:=x.distance_to(y)
		if px<(1.0 if kind==0 else 3.0):continue
		visible[kind]+=1;peak_px[kind]=maxf(peak_px[kind],px)
	return {"actual_counts":total,"projected":visible,"peak_px":peak_px,"contact_splashes":fx.contact_splashes,"smoke_emitted":fx.smoke_emitted,"ambient_bursts":fx.bubble_bursts-ambient_initial,"native_haze_visible":is_instance_valid(fx.haze) and fx.haze.is_visible_in_tree()}
func _snap(i:int)->void:
	var cam:DescentCamera=g.camera;var p:Vector3=g.tire.global_position;var fx:CalderaVFX=g.world.caldera_vfx
	var fit:=Fit.projected(cam,p,g.tire.global_basis,float(tire_spec.radius),float(tire_spec.width));var box:Rect2=fit.bounds
	var im:=root.get_texture().get_image();var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME);var primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	if im==null or im.is_empty() or im.get_size()!=Vector2i(1280,720) or draws<=0 or primitives<=0:require(false,"Missing real 720p frame %d"%i);return
	var path:=output.path_join("frame_%04d.png"%i)
	if im.save_png(path)!=OK:require(false,"PNG write failed %d"%i);return
	var impulse:=0.0;var contact_count:=0;var surface:String=g.world.surface_kind(p.x,p.z)
	for m:Dictionary in g.tire.surface_manifolds:
		if m.collider==g.world.surface and float(m.impulse)>0.:
			contact_count+=1;impulse+=float(m.impulse)
	var y:float=g.world.surface_fx_height(p.x,p.z);var ray:=PhysicsRayQueryParameters3D.create(Vector3(p.x,y+3,p.z),Vector3(p.x,y-3,p.z),1);ray.exclude=[g.tire.get_rid()]
	var hit:Dictionary=g.world.get_world_3d().direct_space_state.intersect_ray(ray);var ray_error:=absf(float(hit.position.y)-y) if not hit.is_empty() and hit.collider==g.world.surface else 999.
	var geo:CalderaLavaGeometry=g.world.caldera_lava_geometry;var res:CalderaLavaReservoir=geo.reservoir if is_instance_valid(geo) else null
	var skate:Dictionary=cam.skate.snapshot()
	rows.append({"frame":i,"logical_seconds":float(i)/FPS,"engine_process_frame":Engine.get_process_frames(),"physics_tick":Engine.get_physics_frames(),"game_time":g.time,"time_factor":Engine.time_scale,"tire":LabTrace.vec(p),"speed_mps":g.tire.linear_velocity.length(),"velocity":LabTrace.vec(g.tire.linear_velocity),"angular_velocity":LabTrace.vec(g.tire.angular_velocity),"path_m":g.total_path,"state":g.state,"surface":surface,"clearance_m":p.y-g.world.height(p.x,p.z)-float(tire_spec.radius),"heat_contact_seconds":g.heat,"overheat_warning":g.heat_warning,"thermal_char_shader":float(g.rubber.get_shader_parameter("thermal_char")),"thermal_heat_shader":float(g.rubber.get_shader_parameter("thermal_heat")),"char_damage":fx.char_damage,"heat_level":fx.heat_level,"jolt_surface_contacts":contact_count,"jolt_surface_impulse_ns":impulse,"jolt_height_error_m":ray_error,"vfx":_particle_witness(cam,fx,p),"optional_bubble_instances":geo.bubble_node.multimesh.visible_instance_count if is_instance_valid(geo) else 0,"optional_vapor_instances":geo.vapor_node.multimesh.visible_instance_count if is_instance_valid(geo) else 0,"visual_reservoir_contains_tire":is_instance_valid(res) and res.valid and res.contains_world_xz(Vector2(p.x,p.z)),"camera_shot":cam.shot,"camera":LabTrace.vec(cam.global_position),"camera_distance_m":cam.global_position.distance_to(p),"camera_ground_clearance_m":cam.global_position.y-g.world.height(cam.global_position.x,cam.global_position.z),"camera_sphere_clear":skate.get("camera_sphere_clear",false),"tire_in_frame":fit.full,"tire_height_ratio":box.size.y,"bounds":[box.position.x,box.position.y,box.size.x,box.size.y],"mass_kg":g.tire.mass,"radius_m":float(g.effective_spec().radius),"score":g.stage_score,"rest":g.run_rest.snapshot(),"draw_calls":draws,"primitives":primitives,"sha256":FileAccess.get_sha256(path)})
func _read_events()->Array[Dictionary]:
	var events:Array[Dictionary]=[]
	if not FileAccess.file_exists(trace_path):return events
	for line in FileAccess.get_file_as_string(trace_path).split("\n",false):
		var record=JSON.parse_string(line)
		if record is Dictionary:events.append(record)
	return events
func _manifest(events:Array[Dictionary])->void:
	var rd:=RenderingServer.get_rendering_device();var route_record:Dictionary={}
	for k in route:
		var v=route[k];route_record[k]=[v.x,v.y] if v is Vector2 else v
	var doc:Dictionary={"source_sha":source_sha,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"device":rd.get_device_name() if rd else RenderingServer.get_video_adapter_name(),"staged_not_natural":true,"staged_start":LabTrace.vec(staged_p),"staged_velocity":LabTrace.vec(staged_v),"staged_spin":LabTrace.vec(staged_spin),"actual_route":route_record,"tire":tire_spec,"tire_mass_kg":tire_mass,"fps":FPS,"frame_size":[1280,720],"runtime_game_director_after_release":true,"heat_units":"accumulated qualifying contact seconds, not temperature","thermal_melting":"visual-only rubber shader sag/charring; no physical melt","actual_runtime_events":events,"rows":rows,"errors":errors,"verdict":"PASS" if errors.is_empty() else "REJECT"}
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
	ImpactCinematic.developer_fixed_capture_clock=true;Engine.time_scale=1.0;RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("reduce_motion",false,false)
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);current_scene=g;await ticks(6)
	g.career.read_only=true;var p:Runtime.Progress=g.career.progress
	p.clean_stars=[3,3,3,3,3,3];p.clean_scores=[2000,3000,3500,4000,4500,5000];p.mastery_stars=[3,3,3,3,3,3]
	if not g._career_set_stage(3,Runtime.Progress.Mode.MASTERY):require(false,"Actual Caldera mastery unavailable");_manifest(_read_events());finish(3);return
	g._select_tire(TIRE_INDEX);await ticks(6)
	tire_spec=g.effective_spec();tire_mass=g.tire.mass
	if not g.career.read_only or g.state!="READY" or g.trace.file==null or g.career.selected_id!=Runtime.Progress.TIRE_IDS[TIRE_INDEX] or tire_mass<200.0 or not g.world.regional_profile is CalderaErodedRegion or not CalderaLavaArt.refined(g.world.regional_profile):require(false,"Actual eligible Monster Truck and refined authored Caldera environment required");_manifest(_read_events());finish(3);return
	var mat:ShaderMaterial=g.world.ground_material
	for uniform in ["caldera_lava_art","caldera_lava_refined","caldera_lava_ropy","caldera_lava_radiance"]:
		require(bool(mat.get_shader_parameter(uniform)),"Actual requested ground shader binding "+uniform)
	require(is_instance_valid(g.world.caldera_lava_geometry) and is_instance_valid(g.world.caldera_vfx) and g.world.caldera_vfx.coherent_lava,"Actual native molten geometry and stage VFX")
	if not errors.is_empty() or not await _prepare():require(false,"No actual measured clear lava chord");_manifest(_read_events());finish(4);return
	var dir:Vector2=route.direction;g.aim_slider.value=fposmod(rad_to_deg(dir.angle())+90.,360.);g.power_slider.value=g.power_slider.max_value;g.slow_enabled=false;g.launch()
	if g.state!="RUNNING" or g.stage_score!=0 or not g.career_hits.hits.is_empty():require(false,"Actual attempt with no phantom score/hits");_manifest(_read_events());finish(4);return
	g.tire.freeze=true;g.tire.global_position=staged_p;g.tire.rotation=Vector3(0,-dir.angle(),0);g.last_position=staged_p;g.last_x=staged_p.x
	g.camera.initialized=false;g.camera.shot=DescentCamera.Shot.LAUNCH;g.camera.update_camera(.016,staged_p,Vector3.ZERO,false,g.world);g.camera.manual=DescentCamera.Shot.DIRECTOR
	for i in 8:_press_c()
	if g.camera.manual!=DescentCamera.Shot.SKATE:require(false,"Public C did not select close actual Skate");_manifest(_read_events());finish(4);return
	for c in g.find_children("*","CanvasLayer",true,false):
		if not c is CinematicLensFX:c.visible=false
	paused=true;RenderingServer.render_loop_enabled=true
	for i in 2:
		await process_frame
		await RenderingServer.frame_post_draw
	require(absf(g.get_process_delta_time()-1.0/FPS)<.002,"Actual --fixed-fps 30 game process delta")
	if not errors.is_empty():_manifest(_read_events());finish(4);return
	ambient_initial=g.world.caldera_vfx.bubble_bursts
	paused=false;g.tire.freeze=false;g.tire.linear_velocity=staged_v;g.tire.angular_velocity=staged_spin;g.pre_contact_speed=SPEED;g.pre_contact_dir=staged_v.normalized()
	for i in N:
		await process_frame;await RenderingServer.frame_post_draw;_snap(i)
		if not errors.is_empty():break
	g.trace.close();var events:=_read_events();var overheat:=false
	for e:Dictionary in events:
		if e.get("event","")=="lava_overheat" and float(e.get("data",{}).get("seconds",0.))>.9:overheat=true
	var first_frame:=-1;var last_tick:=-1;var advanced:=0;var unique:Dictionary={};var dry_before:=0;var hot_contact:=0;var first_heat_path:=-1.0;var real_overheat:=0;var molten_visible:=0;var smoke_visible:=0;var vapor_visible:=0;var full:=0;var close:=0;var clear:=0;var skate:=0;var peak_char:=0.0
	for r in rows:
		if first_frame<0:first_frame=r.engine_process_frame
		require(r.engine_process_frame==first_frame+r.frame,"Every process frame captured exactly once")
		if last_tick>=0 and r.physics_tick>last_tick:advanced+=1
		last_tick=r.physics_tick;unique[r.sha256]=true
		if first_heat_path<0. and r.surface!="LAVA" and r.heat_contact_seconds<=0.:dry_before+=1
		elif first_heat_path<0. and r.heat_contact_seconds>0.:first_heat_path=r.path_m
		if r.surface=="LAVA" and r.heat_contact_seconds>0. and r.jolt_surface_contacts>0 and r.jolt_surface_impulse_ns>0. and r.jolt_height_error_m<.035:hot_contact+=1
		if r.state=="RUNNING" and r.heat_contact_seconds>.9 and r.speed_mps>.05 and r.thermal_heat_shader>.95 and r.overheat_warning:real_overheat+=1
		peak_char=maxf(peak_char,r.thermal_char_shader)
		if r.tire_in_frame and r.vfx.projected[0]>=2:molten_visible+=1
		if r.tire_in_frame and r.vfx.projected[1]>=2 and r.thermal_heat_shader>.5:smoke_visible+=1
		if r.vfx.projected[2]>=1:vapor_visible+=1
		if r.tire_in_frame:full+=1
		if r.tire_height_ratio>=.10 and r.tire_height_ratio<=.90 and r.camera_distance_m<=11.0:close+=1
		if r.camera_sphere_clear and r.camera_ground_clearance_m>.20:clear+=1
		if r.camera_shot==DescentCamera.Shot.SKATE:skate+=1
		require(is_equal_approx(r.mass_kg,tire_mass) and is_equal_approx(r.radius_m,float(tire_spec.radius)),"No physical mass/radius melt is claimed or introduced")
		require(is_equal_approx(r.time_factor,1.0),"Actual normal continuous time")
	var fx:CalderaVFX=g.world.caldera_vfx;var rested:Dictionary=g.run_rest.snapshot()
	var continued:bool=g.state=="RUNNING" and not g.tire.freeze and g.tire.linear_velocity.length()>.05
	var natural_rest:bool=g.state=="RESULTS" and float(rested.rest_seconds)>=1.99 and (rested.supported or rested.sleeping)
	require(rows.size()==N and unique.size()>=N*.97 and advanced>=N*.90,"150 distinct actual consecutive 720p frames and physically advancing ticks")
	require(dry_before>=3 and hot_contact>=5 and real_overheat>=3 and overheat and peak_char>=.95,"Actual dry approach, Jolt supported authored lava contact and runtime hot rolling event/char")
	require(fx.contact_splashes>=2 and fx.smoke_emitted>=5 and fx.bubble_bursts>ambient_initial and molten_visible>=3 and smoke_visible>=6 and vapor_visible>=1,"Actual projected separate molten/smoke/vapor response (not occlusion proof)")
	require(first_heat_path>=0. and g.total_path-first_heat_path>=3.0 and (continued or natural_rest),"Actual onward physical travel or legitimate supported natural rest, never heat-scripted termination")
	require(full>=N*.85 and close>=N*.70 and clear>=N*.90 and skate>=N*.95,"Actual close manual Skate and readable full tire")
	_manifest(events);print("CALDERA LAVA TRAILER TAKE ","PASS" if errors.is_empty() else "REJECT"," frames=",rows.size()," contacts=",hot_contact," hot=",real_overheat," char=",peak_char," molten/smoke/vapor=",molten_visible,"/",smoke_visible,"/",vapor_visible," continuation=",continued," rest=",natural_rest)
	finish(0 if errors.is_empty() else 1)
