extends SceneTree
## Known-platform same-host source qualification + full actual legal route.
## Headless baseline/positive witness and native matched inspection use identical
## public launch path. No tire/terrain/score/hazard/runtime mutation.
const Thermal=preload("res://scripts/caldera_lava_photometric_preview.gd")
const DRAW_FRAMES:=12
const CONTACT_STEPS:=[1120,1169]
var g:Node3D
var w:MountainWorld
var out:=""
var arm:=""
var mode:=""
var requested_cpu_index:=-1
var source_id:=""
var platform_id:=""
var site_id:="B3-EXP-00-02"
var site:DescentTarget
var rows:Array[Dictionary]=[]
var route:Array[Dictionary]=[]
var boundaries:Array[Dictionary]=[]
var route_file:FileAccess
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func sha(v:Variant)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(var_to_bytes(v));return h.finish().hex_encode()
func hide_canvas(node:Node)->void:
	if node is CanvasLayer:node.visible=false
	for c in node.get_children():hide_canvas(c)
func physical_shapes()->Dictionary:
	var values:Array[String]=[];var posts:=0;var faces:=0;var grid_tiles:=0;var concave_tiles:=0
	for tile in w.regional_stream.fine.values():
		var shape_node:CollisionShape3D=tile.shape;var shape:=shape_node.shape
		var physical_body:=shape_node.get_parent() as StaticBody3D
		assert(shape!=null and physical_body!=null)
		var mat:=physical_body.physics_material_override
		var collision:=[physical_body.collision_layer,physical_body.collision_mask,mat.friction if mat!=null else null,mat.bounce if mat!=null else null]
		if shape is HeightMapShape3D:
			var grid:=shape as HeightMapShape3D;grid_tiles+=1;posts+=grid.map_data.size();values.append(sha([shape_node.global_transform,shape_node.disabled,collision,"heightmap",grid.map_width,grid.map_depth,grid.map_data]))
		elif shape is ConcavePolygonShape3D:
			var mesh:=shape as ConcavePolygonShape3D;var points:=mesh.get_faces();assert(points.size()%3==0 and points.size()>0);concave_tiles+=1;faces+=points.size()/3;values.append(sha([shape_node.global_transform,shape_node.disabled,collision,"concave",mesh.backface_collision,points]))
		else:assert(false,"Unexpected actual terrain collider shape")
	values.sort();assert(values.size()>0 and grid_tiles+concave_tiles==values.size() and posts+faces>0);return {"sha256":sha(values),"tiles":values.size(),"heightmap_tiles":grid_tiles,"concave_tiles":concave_tiles,"posts":posts,"triangles":faces}
func state(step:int)->Dictionary:
	var p:Vector3=g.tire.position
	return {"step":step,"state":g.state,"position":LabTrace.vec(p),"velocity":LabTrace.vec(g.tire.linear_velocity),"angular_velocity":LabTrace.vec(g.tire.angular_velocity),"clock":g.time,"time_scale":Engine.time_scale,"score":g.stage_score,"path":g.total_path,"distance":g.distance,"heat":g.heat,"contact_count":g.tire.get_contact_count(),"actual_terrain_contact":g.tire.get_colliding_bodies().has(w.surface),"source_sdf":w.regional_profile.lava_signed_distance(p.x,p.z),"mass_kg":g.tire.mass,"frozen":g.tire.freeze}
func pose_values(t:Transform3D)->Array:
	return [LabTrace.vec(t.origin),LabTrace.vec(t.basis.x),LabTrace.vec(t.basis.y),LabTrace.vec(t.basis.z)]
func file_sha(path:String)->String:
	return FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "missing"
func extended_state(step:int)->Dictionary:
	var fine:Array[String]=[]
	for k in w.regional_stream.fine.keys():fine.append(str(k))
	fine.sort()
	var target:Dictionary={"present":is_instance_valid(site)}
	if is_instance_valid(site):
		target["pose"]=pose_values(site.global_transform);target["broken"]=site.broken;target["visible"]=site.visible
	var fx:CalderaVFX=w.caldera_vfx
	return {"solver":state(step),"tire_pose":pose_values(g.tire.global_transform),"tire_inertia":LabTrace.vec(g.tire.inertia),"tire_sleeping":g.tire.sleeping,"tire_collision_layer":g.tire.collision_layer,"tire_collision_mask":g.tire.collision_mask,"hit_ledger":g.career_hits.hits.duplicate(true),"hit_snapshot":g.career_hits.snapshot(),"rest":g.run_rest.snapshot(),"impact_count":g.impact_count,"combo":g.combo,"top_speed":g.top_speed,"surface":w.surface_kind(g.tire.position.x,g.tire.position.z),"target":target,"resident_fine":fine,"fx":{"char":fx.char_damage,"heat":fx.heat_level,"splashes":fx.contact_splashes,"smoke":fx.smoke_emitted,"particle_count":fx.particles.size(),"particle_cap":fx.particle_cap},"world_targets":w.target_count,"world_hazards":w.hazard_count}
func boundary(label:String,step:int)->Dictionary:
	return {"label":label,"actual":extended_state(step),"physical_shapes":physical_shapes()}
func record(step:int)->Dictionary:
	var actual:=extended_state(step)
	route.append(actual);route_file.store_line(JSON.stringify(actual))
	if step%16==0:route_file.flush()
	return actual
func environment()->Dictionary:
	var e:=w.env;var sun:DirectionalLight3D
	for c in w.get_children():
		if c is DirectionalLight3D:sun=c;break
	assert(sun!=null)
	return {"sky_intensity":e.background_intensity,"sky_energy":e.background_energy_multiplier,"ambient_source":e.ambient_light_source,"ambient_energy":e.ambient_light_energy,"fog_mode":e.fog_mode,"fog_density":e.fog_density,"fog_color":str(e.fog_light_color),"fog_light_energy":e.fog_light_energy,"tonemap":e.tonemap_mode,"exposure":e.tonemap_exposure,"glow_enabled":e.glow_enabled,"glow_intensity":e.glow_intensity,"sun_lux":sun.light_intensity_lux,"sun_transform":str(sun.global_transform),"sun_color":str(sun.light_color)}
func hit(cam:Camera3D,at:Vector2)->Vector3:
	var o:=cam.project_ray_origin(at);var d:=cam.project_ray_normal(at)
	var query:=PhysicsRayQueryParameters3D.create(o,o+d*45.0,7)
	var a:=g.get_world_3d().direct_space_state.intersect_ray(query)
	if a.is_empty() or a.collider!=w.surface:return Vector3.INF
	var p:Vector3=a.position
	if absf(p.y-w.surface_fx_height(p.x,p.z))>.035:return Vector3.INF
	return p
func local_field(p:Vector3,clock:float,footprint:float)->Vector4:
	var q:=Vector2(p.x,p.z);return CalderaLavaArt.ropy_field(q,w.regional_profile.lava_signed_distance(q.x,q.y),clock,footprint)
func source_roi(cam:Camera3D,clock:float,raster:Vector2)->Array[Dictionary]:
	# Actual projected Jolt source pixels only. Fixed screen grid determined
	# before viewing candidate outputs. No semantic image-based selection.
	# Three neighboring rays estimate actual geometric pixel footprint.
	var result:Array[Dictionary]=[]
	var logical:=cam.get_viewport().get_visible_rect();assert(logical.size.x>0 and logical.size.y>0 and raster.x==960 and raster.y==540)
	var scale:=logical.size/raster
	for y in range(72,521,12):
		for x in range(24,937,12):
			var at:=logical.position+Vector2(x+.5,y+.5)*scale;var p:=hit(cam,at)
			if not p.is_finite():continue
			var a:=hit(cam,at+Vector2.RIGHT*scale);var b:=hit(cam,at+Vector2.DOWN*scale)
			if not a.is_finite() or not b.is_finite():continue
			var reproj:=cam.unproject_position(p);var reproj_error:=reproj.distance_to(at);assert(reproj_error<.1)
			var footprint:=maxf(Vector2(p.x-a.x,p.z-a.z).length(),Vector2(p.x-b.x,p.z-b.z).length())
			if footprint<=.00001 or footprint>.8:continue
			var sd:float=w.regional_profile.lava_signed_distance(p.x,p.z)
			var fa:=local_field(a,clock,footprint);var fb:=local_field(b,clock,footprint);var f:=local_field(p,clock,footprint)
			var clazz:="";var q:=Vector2(p.x,p.z);var candidate:=Thermal.emission(q,sd,clock,footprint,f);var original:=CalderaLavaArt.liquid_skin(q,clock,footprint,f)*1880.
			if sd>2.5 and w.regional_profile.lava_signed_distance(a.x,a.z)>2.0 and w.regional_profile.lava_signed_distance(b.x,b.z)>2.0:
				assert(candidate==Vector3.ZERO);clazz="dry_control"
			elif sd<-.5 and f.x==0.0 and fa.x==0.0 and fb.x==0.0:
				# True old/new emitted skin zero; bloom may spill in pixels, so
				# report separately and never pretend the dry surface emitted.
				assert(candidate==Vector3.ZERO and original==Vector3.ZERO);clazz="opaque_crust_control"
			elif sd<-.5 and f.x>.22 and fa.x>.12 and fb.x>.12 and Thermal.dot_luma(candidate)>Thermal.dot_luma(original)*2.+100.:
				clazz="positive_skin"
			if not clazz.is_empty():result.append({"pixel":[x,y],"class":clazz,"source_world":LabTrace.vec(p),"source_sdf":sd,"neighbor_sdf":[w.regional_profile.lava_signed_distance(a.x,a.z),w.regional_profile.lava_signed_distance(b.x,b.z)],"footprint":footprint,"field_x":f.x,"neighbor_field_x":[fa.x,fb.x],"logical_ray_at":[at.x,at.y],"logical_reprojected":[reproj.x,reproj.y],"logical_roundtrip_error_px":reproj_error,"old_model_luma":Thermal.dot_luma(original),"new_model_luma":Thermal.dot_luma(candidate)})
	return result
func snap(label:String,step:int,eye:Vector3,target:Vector3,vfov:float,need_roi:bool)->void:
	# Freeze actual scene only while taking the fixed inspection views; no
	# solver state or target position edits. Restore camera exactly afterward.
	var before:=state(step);var before_extended:=extended_state(step);var before_shapes:=physical_shapes();var env:=environment();var clock:float=w.ground_material.get_shader_parameter("wind_clock")
	var cam:DescentCamera=g.camera;var old_transform:=cam.global_transform;var old_attrs:=cam.attributes;var old_fov:=cam.fov;var old_near:=cam.near;var old_far:=cam.far
	paused=true
	eye.y=maxf(eye.y,w.height(eye.x,eye.z)+1.2);cam.global_position=eye;cam.look_at(target,Vector3.UP)
	var physical:CameraAttributesPhysical=w.exposure.duplicate();physical.frustum_focal_length=12.0/tan(deg_to_rad(vfov*.5));physical.frustum_near=.12;physical.frustum_far=4500.0;physical.frustum_focus_distance=CinematicLens.hyperfocal_m(physical.frustum_focal_length,physical.exposure_aperture);cam.attributes=physical
	RenderingServer.render_loop_enabled=true
	for i in DRAW_FRAMES:await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image();assert(image!=null and not image.is_empty() and image.get_size()==Vector2i(960,540));var file:=out.path_join(label+".png");assert(image.save_png(file)==OK)
	var logical:=cam.get_viewport().get_visible_rect();var raster:=Vector2(image.get_size());var scale:=logical.size/raster
	var probes:Array[Dictionary]=source_roi(cam,clock,raster) if need_roi else []
	var counts:Dictionary={}
	for p in probes:counts[p["class"]]=int(counts.get(p["class"],0))+1
	if need_roi:assert(int(counts.get("positive_skin",0))>=5 and int(counts.get("opaque_crust_control",0))>=5 and int(counts.get("dry_control",0))>=5)
	var row:Dictionary={"label":label,"solver":before,"physical_shapes":before_shapes,"environment":env,"shader_clock":clock,"eye":LabTrace.vec(cam.global_position),"target":LabTrace.vec(target),"camera_forward":LabTrace.vec(-cam.global_basis.z),"physical_focal_mm":physical.frustum_focal_length,"physical_vertical_fov_deg":physical.get_fov(),"focus_m":physical.frustum_focus_distance,"aperture":physical.exposure_aperture,"shutter":physical.exposure_shutter_speed,"iso":physical.exposure_sensitivity,"ev100":log(physical.exposure_aperture*physical.exposure_aperture*physical.exposure_shutter_speed*100.0/physical.exposure_sensitivity)/log(2.0),"width":image.get_width(),"height":image.get_height(),"logical_viewport":[logical.position.x,logical.position.y,logical.size.x,logical.size.y],"raster_to_logical_scale":[scale.x,scale.y],"sha256":FileAccess.get_sha256(file),"source_roi_counts":counts,"source_roi":probes}
	assert(before==state(step) and before_extended==extended_state(step) and physical_shapes()==before_shapes and environment()==env and clock==float(w.ground_material.get_shader_parameter("wind_clock")))
	cam.attributes=old_attrs;cam.fov=old_fov;cam.near=old_near;cam.far=old_far;cam.global_transform=old_transform;assert(cam.global_transform==old_transform and cam.attributes==old_attrs and cam.fov==old_fov and cam.near==old_near and cam.far==old_far);RenderingServer.render_loop_enabled=false;paused=false
	rows.append(row);print("CALDERA_THERMAL_NATIVE_VIEW ",label," actual_source_roi=",counts," hash=",row.sha256)
func run()->void:
	var args:=OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--thermal-capture-dir="):out=arg.trim_prefix("--thermal-capture-dir=")
		elif arg.begins_with("--thermal-arm="):arm=arg.trim_prefix("--thermal-arm=")
		elif arg.begins_with("--thermal-qualification-mode="):mode=arg.trim_prefix("--thermal-qualification-mode=")
		elif arg.begins_with("--selected-cpu-index="):requested_cpu_index=arg.trim_prefix("--selected-cpu-index=").to_int()
		elif arg.begins_with("--source-qualification-id="):source_id=arg.trim_prefix("--source-qualification-id=")
		elif arg.begins_with("--source-platform-id="):platform_id=arg.trim_prefix("--source-platform-id=")
	if out.is_empty() or arm not in ["baseline","positive"] or mode not in ["headless","native"] or source_id.length()!=64 or platform_id.length()!=64:quit(2);return
	if mode=="headless" and (DisplayServer.get_name()!="headless" or requested_cpu_index!=-1):quit(2);return
	if mode=="native" and (requested_cpu_index<0 or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan" or not bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false))):quit(2);return
	assert((Thermal.FLAG in args)==(arm=="positive") and (Thermal.NEGATIVE in args)==(arm=="baseline"))
	for f in ["--v04-world-preview","--caldera-eroded","--caldera-lava-art","--caldera-lava-art-refined","--caldera-lava-ropy","--caldera-lava-ropy-radiance"]:assert(f in args)
	assert("--caldera-lava-geometry" not in args and "--caldera-lava-reservoir" not in args and "--surface-fx-textured" not in args)
	DirAccess.make_dir_recursive_absolute(out)
	var save_before:=file_sha(CareerProgress.SAVE_PATH);assert(save_before=="missing")
	route_file=FileAccess.open(out.path_join("solver-rows.jsonl"),FileAccess.WRITE);assert(route_file!=null)
	if mode=="native":RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(4)
	for i in 3:g.career.progress.clean_stars[i]=2
	assert(g._career_set_stage(3,CareerProgress.Mode.CAREER));await ticks(4);g._select_tire(5);g.slow_enabled=false
	w=g.world;assert(w.regional_profile is CalderaErodedRegion and Thermal.active(w.regional_profile)==(arm=="positive") and bool(w.ground_material.get_shader_parameter("caldera_lava_photometry"))==(arm=="positive") and not is_instance_valid(w.caldera_lava_geometry) and not w.caldera_vfx.textured)
	site=w.targets.get_node_or_null(site_id) as DescentTarget;assert(site!=null and site.target_id==site_id);var aim:=Vector2(site.position.x,site.position.z)-CalderaRadialRegion.START_RIM;g.aim_slider.value=fposmod(rad_to_deg(aim.angle())+90.,360.);g.power_slider.value=g.power_slider.max_value;hide_canvas(root)
	var initial_env:Dictionary=environment() if mode=="native" else {}
	boundaries.append(boundary("READY",-1))
	if mode=="native":
		var crater:=CalderaRadialRegion.CRATER;var center:=Vector3(crater.x,w.surface_fx_height(crater.x,crater.y),crater.y)
		await snap("01-wide-crater-ready",-1,center+Vector3(-105,90,90),center+Vector3.UP*2.0,55.0,false)
		assert(boundary("READY",-1)==boundaries[0])
	g.launch();assert(g.state=="RUNNING")
	var peak_heat:=0.;var ray_ok:=false;var ray_error:=INF;var heat_ticks:=0;var overheat_rolling:=false;var lava_positions:=0
	for step in 24000:
		await physics_frame
		record(step)
		peak_heat=maxf(peak_heat,g.heat)
		if g.heat>0.:heat_ticks+=1
		if g.heat>.9 and g.state=="RUNNING" and not g.tire.freeze and g.tire.linear_velocity.length()>.05:overheat_rolling=true
		var p:Vector3=g.tire.position
		if w.surface_kind(p.x,p.z)=="LAVA":
			lava_positions+=1
			if not ray_ok:
				var y:=w.surface_fx_height(p.x,p.z);var query:=PhysicsRayQueryParameters3D.create(Vector3(p.x,y+3,p.z),Vector3(p.x,y-3,p.z),1);query.exclude=[g.tire.get_rid()]
				var hit_row:=w.get_world_3d().direct_space_state.intersect_ray(query)
				if not hit_row.is_empty() and hit_row.collider==w.surface:
					ray_error=absf(hit_row.position.y-y);ray_ok=ray_error<.035
		if step in CONTACT_STEPS:
			assert(g.state=="RUNNING" and g.heat>=.59 and g.tire.get_colliding_bodies().has(w.surface) and w.regional_profile.lava_signed_distance(p.x,p.z)<-4.9 and g.tire.linear_velocity.length()>.05)
			var label:="02-legal-moving-heat" if step==CONTACT_STEPS[0] else "03-legal-sustained-heat"
			var observed:=boundary(label,step);boundaries.append(observed)
			if mode=="native":
				await snap(label,step,p+Vector3(4.0,1.8,2.6),p+Vector3.DOWN*.18,55.0,true)
				assert(boundary(label,step)==observed)
		if g.state!="RUNNING":break
	route_file.flush();route_file.close()
	boundaries.append(boundary("RESULTS",route.size()-1))
	# Existing actual legal motion and supported-rest gates remain mandatory.
	assert(g.career_hits.hits.has(site_id) and ray_ok and lava_positions>0 and peak_heat>.9 and overheat_rolling and heat_ticks>0)
	var fx:=w.caldera_vfx
	assert(fx.char_damage==1.0 and fx.heat_level==1.0 and fx.contact_splashes>0 and fx.smoke_emitted>0 and fx.particles.size()<=fx.particle_cap)
	assert(g.state=="RESULTS" and g.run_rest.snapshot().rest_seconds>=1.99 and route.size()==1561 and boundaries.size()==4)
	if mode=="native":assert(rows.size()==3)
	else:assert(rows.is_empty())
	var result:Dictionary={"state":g.state,"path":g.total_path,"distance":g.distance,"duration":g.time,"score":g.stage_score,"hits":g.career_hits.hits.keys(),"position":LabTrace.vec(g.tire.position),"rest":g.run_rest.snapshot(),"heat":g.heat,"peak_heat":peak_heat,"heat_ticks":heat_ticks,"lava_positions":lava_positions,"ray_error":ray_error,"char_damage":fx.char_damage,"contact_splashes":fx.contact_splashes,"smoke_emitted":fx.smoke_emitted}
	var report:Dictionary={"arm":arm,"mode":mode,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"display":DisplayServer.get_name(),"adapter":RenderingServer.get_video_adapter_name(),"requested_cpu_index":requested_cpu_index,"draw_frames_each":DRAW_FRAMES if mode=="native" else 0,"actual_legal_contact_only":true,"thermal_material_actual":bool(w.ground_material.get_shader_parameter("caldera_lava_photometry")),"shared_particle_mode":w.caldera_vfx.textured,"source_qualification_sha256":source_id,"platform_sha256":platform_id,"physics_hz":Engine.physics_ticks_per_second,"shader":w.ground_material.shader.resource_path,"tire_inertia":LabTrace.vec(g.tire.inertia),"solver_rows":route.size(),"solver_raw_sha256":FileAccess.get_sha256(out.path_join("solver-rows.jsonl")),"boundaries":boundaries,"physical_result":result,"save_before":save_before,"save_after":file_sha(CareerProgress.SAVE_PATH),"initial_native_environment":initial_env,"terminal_native_environment":environment() if mode=="native" else {},"rows":rows}
	var file:=FileAccess.open(out.path_join("report.json"),FileAccess.WRITE);assert(file!=null);file.store_string(JSON.stringify(report,"\t")+"\n");file.close()
	if mode=="native":
		RenderingServer.render_loop_enabled=true;await RenderingServer.frame_post_draw;g.queue_free();await process_frame;await RenderingServer.frame_post_draw
	else:
		g.queue_free();await process_frame
	quit(0)
