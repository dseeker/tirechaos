extends SceneTree
# Private offline capture-only harness. Staged position/velocity once before
# release, no post-release body mutation, no contact, event, or score injection.
# Actual game camera, solver, effects and rendering; deterministic 30fps.
const Runtime=preload("res://scripts/career_runtime.gd")
const N:=60
const CRUISE_N:=120
var post_review:Dictionary={}
var g:Node3D
var output:=""
var take:=""
var source_sha:=""
var target_id:=""
var initial:Dictionary={}
var film_arm:="base"
var rows:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func hide_hud()->void:
	for c in g.find_children("*","CanvasLayer",true,false):
		if c is CanvasLayer and not c is CinematicLensFX:c.visible=false
func setup_crate()->bool:
	g=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g);await ticks(6)
	g.career.read_only=true
	for i in 6:
		g.career.progress.clean_stars[i]=3
		g.career.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	if not g._career_set_stage(1,Runtime.Progress.Mode.CAREER):return false
	g._select_tire(9)
	await ticks(6)
	var source_iso:float=g.camera.lens.base_iso
	var requested_iso:float=source_iso*pow(2.0,1.45)
	g.camera.lens.base_iso=requested_iso
	g.world.exposure.exposure_sensitivity=requested_iso
	var chosen:Dictionary={}
	var radius:float=g.effective_spec().radius
	# Prefer true solver-fracturing crate; if none exists on this source
	# map, use an existing destructible catalog prop and its actual solver
	# hit/debris routine, never spawn a target for the take.
	for moving_only:bool in [true,false]:
		for target in g.world.targets.get_children():
			if not target is DescentTarget or target.broken:continue
			if moving_only and (not is_instance_valid(target.moving_body) or target.kind!=0):continue
			if not moving_only and (target.kind>=3 or target.prop_catalog_id.is_empty() or is_instance_valid(target.light_body)):continue
			var body:Node3D=target.moving_body if is_instance_valid(target.moving_body) else target
			var site:=body.global_position
			if g.world.normal_at(site.x,site.z).y<.83:continue
			for heading_deg:float in [0.,15.,-15.,45.,-45.,90.,-90.,180.]:
				var h:=deg_to_rad(heading_deg)
				var direction:=Vector3(cos(h),0,sin(h))
				var p:=site-direction*(radius+5.0)
				p.y=CareerLaunchProfile.seated_y(g.world,p.x,p.z,g.effective_spec(),h)
				if g.world.normal_at(p.x,p.z).y<.83:continue
				var q:=PhysicsRayQueryParameters3D.create(p,site,3)
				var hit:Dictionary=g.world.get_world_3d().direct_space_state.intersect_ray(q)
				if not hit.is_empty() and hit.collider==body:
					chosen={"target":target,"heading_deg":heading_deg,"distance":radius+5.0};break
			if not chosen.is_empty():break
		if not chosen.is_empty():break
	if chosen.is_empty():printerr("No existing crate with clear approach");return false
	var target:DescentTarget=chosen.target
	target_id=target.target_id
	var body:Node3D=target.moving_body if is_instance_valid(target.moving_body) else target
	var heading:=deg_to_rad(float(chosen.heading_deg))
	var forward:=Vector3(cos(heading),0,sin(heading))
	var speed:=24.0
	g.aim_slider.value=chosen.heading_deg;g.power_slider.value=11
	g.launch();await ticks(2)
	if g.stage_score!=0 or not g.career_hits.hits.is_empty() or g.state!="RUNNING":return false
	var spec:Dictionary=g.effective_spec()
	var start:=body.global_position-forward*float(chosen.distance)
	start.y=CareerLaunchProfile.seated_y(g.world,start.x,start.z,spec,heading)
	var velocity:=forward.slide(g.world.normal_at(start.x,start.z)).normalized()*speed
	g.tire.freeze=true;g.tire.global_position=start;g.tire.rotation=Vector3(0,-heading,0)
	g.last_position=start;g.world.sync_region(start,velocity)
	g.camera.manual=DescentCamera.Shot.DIRECTOR;g.camera.shot=DescentCamera.Shot.CHASE;g.camera.shot_age=3.0;g.camera.initialized=false
	g.camera.update_camera(.016,start,velocity,true,g.world)
	g.camera.global_position=start-forward*2.7+forward.cross(Vector3.UP)*4.0+Vector3.UP*2.0
	g.camera.look_at(start.lerp(body.global_position,.35))
	g.camera.apply_cinematic_lens(.016,g.world,36.0,6.0,start,false,"CAPTURE_APPROACH",true)
	g.camera.lens.base_iso=requested_iso
	g.camera.apply_cinematic_lens(.016,g.world,36.0,6.0,start,false,"CAPTURE_APPROACH",true)
	if absf(g.world.exposure.exposure_sensitivity-requested_iso)>.05:printerr("Actual physical lens ISO not retained");return false
	initial={"position":LabTrace.vec(start),"velocity":LabTrace.vec(velocity),"target_position":LabTrace.vec(body.global_position),"target_id":target_id,"target_catalog":target.prop_catalog_id,"target_solver_moving":is_instance_valid(target.moving_body),"camera_exposure_ev_boost":1.45,"source_iso":source_iso,"take_iso":g.world.exposure.exposure_sensitivity,"requested_iso":requested_iso,"tire_id":g.career.selected_id,"mass_kg":g.tire.mass}
	# HUD deliberately remains visible for actual same-run film A/B.
	g.tire.freeze=false;g.tire.linear_velocity=velocity
	g.tire.angular_velocity=g.tire.global_basis.z*(-CareerLaunchProfile.launch_spin(speed,spec.radius))
	g.pre_contact_speed=speed;g.pre_contact_dir=velocity.normalized()
	g.cinematic_clock_usec=Time.get_ticks_usec()
	return true
func setup_cruise()->bool:
	g=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g);await ticks(6)
	g.career.read_only=true
	for i in 6:
		g.career.progress.clean_stars[i]=3
		g.career.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	if not g._career_set_stage(1,Runtime.Progress.Mode.CAREER):return false
	g._select_tire(6)
	await ticks(6)
	g.slow_enabled=false;g.aim_slider.value=0.0;g.power_slider.value=g.power_slider.max_value
	var p:Vector3=g.tire.global_position
	g.launch();await ticks(2)
	initial={"position":LabTrace.vec(p),"velocity":LabTrace.vec(g.tire.linear_velocity),"tire_id":g.career.selected_id,"mass_kg":g.tire.mass,"power":g.power_slider.value,"heading":g.aim_slider.value,"normal_legal_launch":true}
	return g.state=="RUNNING"
func setup_everest()->bool:
	var runtime:=CareerRuntime.new();runtime.read_only=true
	for i in 6:
		runtime.progress.clean_stars[i]=3
		runtime.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	runtime.progress.selected_tire="tractor";runtime.selected_id="tractor"
	set_meta("everest_stage_runtime",runtime)
	g=load("res://scenes/everest_nextgen_stage.tscn").instantiate()
	root.add_child(g);await ticks(6)
	if not is_instance_valid(g.tire) or g.state!="READY":return false
	var summit:Vector3=g.world.summit_position()
	var origin:=summit
	var dir:=Vector3.RIGHT
	var best:=INF
	# Search the actual surveyed grid for a steep, uninterrupted descending
	# trajectory with a plausible physical ground contact late in this take.
	for radius_m:float in [60.,90.,120.,150.,180.,240.,300.]:
		for angle_deg in range(0,360,15):
			var a:=deg_to_rad(float(angle_deg))
			var f:=Vector3(cos(a),0,sin(a))
			var p:=summit+f*radius_m
			p.y=g.world.height(p.x,p.z)
			var ahead:=p+f*105.0
			var drop:float=p.y-g.world.height(ahead.x,ahead.z)
			var score:=absf(drop-55.0)+radius_m*.025
			if drop>30.0 and drop<95.0 and score<best:
				best=score;origin=p;dir=f
	if best==INF:printerr("No descending DEM approach");return false
	origin.y+=34.0+g.radius
	var v:=dir*31.0+Vector3.DOWN*11.0
	if not g.launch(10.0,90.0):return false
	g.tire.freeze=true;g.tire.position=origin;g.tire.rotation=Vector3(.32,atan2(-dir.z,dir.x),.24)
	g.world.request_chunks(origin,v);g.targets.sync(origin)
	g.last_position=origin
	g.director.start_measurement(g.tire);g.director.initialized=false
	g.tire.freeze=false;g.tire.linear_velocity=v
	g.tire.angular_velocity=Vector3.UP.cross(dir)*CareerLaunchProfile.launch_spin(31.0,g.radius)+dir*3.4+Vector3.UP*1.6
	g.director.track(g.world,g.tire,g.radius,.033333,true)
	g.cinematic_clock_usec=Time.get_ticks_usec()
	initial={"position":LabTrace.vec(origin),"velocity":LabTrace.vec(v),"altitude_m":g.world.altitude_m(origin.y),"tire_id":g.career.selected_id,"mass_kg":g.tire.mass,"terrain_start_y":g.world.height(origin.x,origin.z),"staged_clearance_m":34.0}
	hide_hud()
	return true
# Measure actual MultiMesh world positions, not scatter-generator predictions.
var veg_prior:Dictionary={}
var veg_previous_camera:=Vector3.INF
var veg_rows:Array[Dictionary]=[]
func planar_distance(a:Vector3,b:Vector3)->float:return Vector2(a.x-b.x,a.z-b.z).length()
func turf_roots(cam:Camera3D)->Dictionary:
	var landscape:RegionalUplandLandscape=g.world.regional_upland_landscape
	if not is_instance_valid(landscape) or not is_instance_valid(landscape.ground_ecology):return {}
	var ec:RegionalGroundEcology=landscape.ground_ecology
	var result:Dictionary={}
	for layer in [0,1]:
		var live:Dictionary=ec.live if layer==0 else ec.close_live
		for key in live:
			for node:MultiMeshInstance3D in live[key].nodes:
				if not is_instance_valid(node) or not node.is_visible_in_tree():continue
				var mm:MultiMesh=node.multimesh
				for i in mm.instance_count:
					var root_p:Vector3=node.global_transform*mm.get_instance_transform(i).origin
					if planar_distance(root_p,cam.global_position)>24.0:continue
					var id:="%d:%d:%d:%d"%[layer,roundi(root_p.x*1000.),roundi(root_p.y*1000.),roundi(root_p.z*1000.)]
					var frustum:=cam.is_position_in_frustum(root_p+Vector3.UP*.1)
					var coverage:=1.0
					if ec.has_method("_stable_ranges") and bool(ec.get("stable_stream")):
						var c:Color=mm.get_instance_custom_data(i)
						var limits:Vector2=ec.call("_stable_ranges",clampi(roundi(c.a*2.0),0,2))
						var remain:=1.0-smoothstep(limits.x,limits.y,planar_distance(root_p,cam.global_position))
						coverage=smoothstep(c.b*.60,c.b*.60+.40,remain)
					result[id]={"p":root_p,"lod":str(node.name),"visible":frustum and coverage>=.34,"frustum":frustum,"coverage_estimate":coverage}
	return result
func vegetation_sample(i:int,cam:Camera3D)->Dictionary:
	var eco:RegionalGroundEcology=g.world.regional_upland_landscape.ground_ecology
	var cur:=turf_roots(cam)
	var p:=cam.global_position
	var out:Dictionary={"frame":i,"camera":LabTrace.vec(p),"ecology":eco.snapshot(),"stream_center":[eco.center.x,eco.center.y],"cell_roots":{},"roots_near":[],"pop":{}}
	for key in eco.close_live:
		var d:Dictionary=eco.close_live[key]
		out.cell_roots[str(key)]=d.count
	for id in cur:
		var q:Vector3=cur[id].p
		if planar_distance(q,p)<=12.0:out.roots_near.append([id,LabTrace.vec(q),cur[id].lod,cur[id].visible,cur[id].coverage_estimate])
	for radius:float in [3.,6.,12.]:
		var before:=0;var after:=0;var added:=0;var removed:=0;var near_visible_added:=0;var near_visible_removed:=0;var lod_changed:=0
		for id in cur:
			var q:Vector3=cur[id].p
			if planar_distance(q,p)>radius:continue
			after+=1
			if not veg_previous_camera.is_finite() or planar_distance(q,veg_previous_camera)>radius:continue
			if not veg_prior.has(id):added+=1;near_visible_added+=int(bool(cur[id].visible))
			elif str(cur[id].lod)!=str(veg_prior[id].lod):lod_changed+=1
		for id in veg_prior:
			var q:Vector3=veg_prior[id].p
			if planar_distance(q,veg_previous_camera)>radius:continue
			before+=1
			if planar_distance(q,p)>radius:continue
			if not cur.has(id):removed+=1;near_visible_removed+=int(bool(veg_prior[id].visible))
		out.pop[str(int(radius))]={"prior":before,"current":after,"added_common":added,"removed_common":removed,"visible_added":near_visible_added,"visible_removed":near_visible_removed,"lod_changed":lod_changed}
	veg_prior=cur;veg_previous_camera=p
	veg_rows.append(out)
	if i%5==0:print("ACTUAL VEGETATION ",JSON.stringify({"frame":i,"pop":out.pop,"ecology":out.ecology,"center":out.stream_center}))
	return out

func _probe_candidate(cam:Camera3D,node:GeometryInstance3D,mesh:Mesh,pose:Transform3D,screen:Vector2,instance:int=-1)->Dictionary:
	if not is_instance_valid(mesh):return {}
	var a:=mesh.get_aabb()
	if a.size.length()>40.0:return {}
	var pworld:=pose*a.get_center()
	if cam.is_position_behind(pworld):return {}
	var rect:=Rect2(cam.unproject_position(pworld),Vector2.ZERO)
	for x in [0.,1.]:
		for y in [0.,1.]:
			for z in [0.,1.]:
				var c:=pose*(a.position+a.size*Vector3(x,y,z))
				if cam.is_position_behind(c):return {}
				rect=rect.expand(cam.unproject_position(c))
	if not rect.grow(6.0).has_point(screen) or rect.get_area()>25000.0:return {}
	var mat:Material=node.material_override
	if mat==null and mesh.get_surface_count()>0:mat=mesh.surface_get_material(0)
	var material:Dictionary={}
	if mat is BaseMaterial3D:
		material={"albedo":str(mat.albedo_color),"emission":str(mat.emission),"texture":mat.albedo_texture.resource_path if is_instance_valid(mat.albedo_texture) else ""}
	elif mat is ShaderMaterial:material={"shader":mat.shader.resource_path}
	return {"node":str(node.get_path()),"mesh":mesh.get_class(),"mesh_path":mesh.resource_path,"source":node.scene_file_path,"instance":instance,"world":LabTrace.vec(pworld),"mesh_dimensions":LabTrace.vec(a.size),"screen_rect":[rect.position.x,rect.position.y,rect.size.x,rect.size.y],"screen_distance":rect.get_center().distance_to(screen),"material":material}

func _actual_gold_probe(cam:Camera3D,i:int)->void:
	var actual_pixel:=Vector2(350.,346.) if i==35 else Vector2(1115.,448.)
	var visible_size:=cam.get_viewport().get_visible_rect().size
	var screen:=actual_pixel*visible_size/Vector2(1280.,720.)
	var candidates:Array[Dictionary]=[]
	var root_node:Node=g
	for node:MeshInstance3D in root_node.find_children("*","MeshInstance3D",true,false):
		if not node.is_visible_in_tree() or not is_instance_valid(node.mesh):continue
		var candidate:=_probe_candidate(cam,node,node.mesh,node.global_transform,screen)
		if not candidate.is_empty():candidates.append(candidate)
	for node:MultiMeshInstance3D in root_node.find_children("*","MultiMeshInstance3D",true,false):
		if not node.is_visible_in_tree() or not is_instance_valid(node.multimesh):continue
		var mm:=node.multimesh
		for j in mm.instance_count:
			var candidate:=_probe_candidate(cam,node,mm.mesh,node.global_transform*mm.get_instance_transform(j),screen,j)
			if not candidate.is_empty():candidates.append(candidate)
	candidates.sort_custom(func(a,b):return float(a.screen_distance)<float(b.screen_distance))
	var ray:=cam.project_ray_normal(screen)
	var hit:=cam.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position,cam.global_position+ray*500.0,1|2|4|8))
	var ray_record:Dictionary={"position":LabTrace.vec(hit.position),"body":str(hit.collider.get_path()),"shape":hit.shape} if not hit.is_empty() else {}
	var f:=FileAccess.open(output.path_join("gold-probe-%d.json"%i),FileAccess.WRITE)
	f.store_string(JSON.stringify({"actual_frame":i,"actual_pixel":[actual_pixel.x,actual_pixel.y],"logical_viewport":[visible_size.x,visible_size.y],"tire_projected":[cam.unproject_position(g.tire.global_position).x,cam.unproject_position(g.tire.global_position).y],"screen":[screen.x,screen.y],"camera":LabTrace.vec(cam.global_position),"direction":LabTrace.vec(-cam.global_basis.z),"tire":LabTrace.vec(g.tire.global_position),"score":g.stage_score,"actual_decorative_groups":get_nodes_in_group(ImpactSpectacle.GROUP).size(),"ray":ray_record,"candidates":candidates},"\t"))
	f.close()
	print("ACTUAL GOLD SCREEN PROBE ",i," ",candidates.size()," ",ray_record)

func snap(i:int)->bool:
	var p:Vector3=g.tire.global_position
	var cam:Camera3D=g.director if take=="everest" else g.camera
	var v:Vector3=g.tire.linear_velocity
	if i!=35 and i!=89:return true
	_actual_gold_probe(cam,i)
	var img:=root.get_texture().get_image()
	if img==null or img.is_empty() or img.get_size()!=Vector2i(1280,720):
		printerr("Incorrect actual viewport ",img.get_size() if img else Vector2i.ZERO);return false
	var name:="frame_%04d.png"%i
	if img.save_png(output.path_join(name))!=OK:return false
	var spec_radius:float=g.radius if take=="everest" else g.effective_spec().radius
	var projected:=cam.unproject_position(p).distance_to(cam.unproject_position(p+cam.global_basis.x*spec_radius))*2.0
	var row:={"frame":i,"tire":LabTrace.vec(p),"velocity":LabTrace.vec(v),"spin":LabTrace.vec(g.tire.angular_velocity),"score":g.stage_score,"state":g.state,"camera":LabTrace.vec(cam.global_position),"framed":cam.is_position_in_frustum(p),"diameter_px":projected,"clearance_m":p.y-g.world.height(p.x,p.z)-spec_radius,"sha256":FileAccess.get_sha256(output.path_join(name))}
	if take=="everest":
		row["simulation_s"]=g.elapsed
		row["hits"]=g.physical_hits
		row["director"]=g.director.telemetry()
	else:
		row["simulation_s"]=g.time
		row["actual_iso"]=g.world.exposure.exposure_sensitivity
		row["physical_lens"]=g.camera.lens_snapshot()
		row["film_fx"]=g.lens_fx.snapshot()
		row["camera_direction"]=LabTrace.vec(-g.camera.global_basis.z)
		if take=="crate" and absf(float(row.actual_iso)-float(initial.requested_iso))>.05:printerr("Lens exposure drift: ",row.actual_iso);return false
		row["hits"]=g.career_hits.hits.size()
		row["target_hit"]=g.career_hits.hits.has(target_id)
		row["cinematic"]=g.impact_cinematic.snapshot(cam,p)
		var fragments:Array=[]
		for body in g.world.debris.get_children():
			if body is RigidBody3D:fragments.append({"position":LabTrace.vec(body.global_position),"velocity":LabTrace.vec(body.linear_velocity),"framed":cam.is_position_in_frustum(body.global_position)})
		row["fragments"]=fragments
		row["particle_groups"]=get_nodes_in_group(ImpactSpectacle.GROUP).size()
		var gusts:Array=[]
		var decorative:Array=[]
		for burst in get_nodes_in_group(ImpactSpectacle.GROUP):
			if burst is ImpactSpectacle and is_instance_valid(burst.ring_material):
				var raw_tint:Variant=burst.ring_material.get_shader_parameter("tint")
				var tint:Color=raw_tint if raw_tint is Color else Color.WHITE
				gusts.append({"opacity":burst.ring_material.get_shader_parameter("opacity"),"tint":[tint.r,tint.g,tint.b],"phase":burst.ring_material.get_shader_parameter("phase")})
				decorative.append(burst.actual_chip_sprite.duplicate(true))
		row["actual_dust_gusts"]=gusts
		row["actual_decorative_chips"]=decorative
		row["draws"]=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		row["primitives"]=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		if is_instance_valid(g.terrain_fx):
			row["rolling_ground_dust"]=g.terrain_fx.rolling_dust_snapshot()
			row["source_surface_texture"]=g.terrain_fx.textured_snapshot()
	if take in ["crate","cruise"]:vegetation_sample(i,cam)
	rows.append(row)
	if i%10==0:print("ACTUAL TRAILER ",JSON.stringify(row))
	return true
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
		if a.begins_with("--take="):take=a.trim_prefix("--take=")
		if a.begins_with("--film-arm="):film_arm=a.trim_prefix("--film-arm=")
		if a.begins_with("--capture-source-sha="):source_sha=a.trim_prefix("--capture-source-sha=")
	if output.is_empty() or source_sha.length()!=40 or not take in ["crate","cruise"] or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or not "--trailer-fixed-clock" in OS.get_cmdline_user_args():quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings")
	settings.set_value("quality",2,false);settings.set_value("reduce_motion",false,false);settings.set_value("contact_shadows",false,false)
	settings.set_value("film_look",take=="crate",false)
	if take=="cruise":
		if not await setup_cruise():quit(3);return
	else:
		if not await setup_crate():quit(4);return
	RenderingServer.render_loop_enabled=true
	for i in 90:
		await process_frame
		await RenderingServer.frame_post_draw
		if not snap(i):quit(5);return
		if g.state!="RUNNING":printerr("Run terminated at frame ",i," ",g.state);quit(6);return
	if take=="cruise":
		var path:=float(g.path_length) if "path_length" in g else Vector3(initial.position[0],initial.position[1],initial.position[2]).distance_to(g.tire.global_position)
		post_review["path_m"]=path
	if false and take=="cruise":
		var e:=InputEventKey.new();e.pressed=true;e.keycode=KEY_R;g._unhandled_input(e);await ticks(4)
		post_review["normal_reset_ready"]=g.state=="READY"
		post_review["reset_ecology"]=g.world.regional_upland_landscape.ground_ecology.snapshot()
		if g.state!="READY":quit(7);return
		var pre:Dictionary=g.world.regional_upland_landscape.ground_ecology.snapshot()
		settings.set_value("quality",0,false);await ticks(4);settings.set_value("quality",2,false);await ticks(4)
		post_review["quality_restored"]=settings.values.get("quality")==2
		post_review["quality_ecology_before"]=pre;post_review["quality_ecology_after"]=g.world.regional_upland_landscape.ground_ecology.snapshot()
		g.trace.close();g.queue_free();await ticks(4)
		set_meta(FreeExplorePlacement.STAGE_META,1)
		g=load(FreeExplorePlacement.SCENE).instantiate();root.add_child(g);await ticks(10)
		var selected:Dictionary=Runtime.Art.lookup("suv")
		var bounds:=FreeExplorePlacement.bounds(g.world)
		var placements:Array[Dictionary]=[]
		for uv in [Vector2(.23,.35),Vector2(.74,.67)]:
			var q:Vector2=bounds.position+bounds.size*uv
			var checked:Dictionary={}
			for offset in [Vector2.ZERO,Vector2(12.,0.),Vector2(-12.,0.),Vector2(0.,12.),Vector2(0.,-12.),Vector2(24.,0.)]:
				var site:Vector2=q+offset
				if not FreeExplorePlacement.unsafe(g.world,site,selected).is_empty():continue
				checked=await g.explore_place(site,"suv")
				if checked.get("ok",false):break
			if not checked.get("ok",false):break
			await process_frame
			await RenderingServer.frame_post_draw
			var eco:RegionalGroundEcology=g.world.regional_upland_landscape.ground_ecology
			var actual:=turf_roots(g.camera)
			var n:=0
			for r in actual.values():
				if planar_distance(r.p,g.camera.global_position)<=6.0:n+=1
			placements.append({"ok":true,"tire":LabTrace.vec(g.tire.global_position),"camera":LabTrace.vec(g.camera.global_position),"actual_near6":n,"ecology":eco.snapshot()})
			var im:=root.get_texture().get_image();im.save_png(output.path_join("teleport-%d.png"%placements.size()))
		post_review["actual_free_explore_placements"]=placements
		post_review["actual_free_explore_ready"]=g.state=="READY"
	var f:=FileAccess.open(output.path_join("take.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"source_sha":source_sha,"take":take,"initial":initial,"staged":take=="crate","post_review":post_review,"texture_only":ImpactContactAtlas.enabled(),"vegetation_optin":"--stable-regional-ground-stream" in OS.get_cmdline_user_args(),"film_arm":film_arm,"game_camera":true,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"fps":30,"physics_hz":Engine.physics_ticks_per_second,"rows":rows},"\t")+"\n")
	f.close();g.trace.close()
	var vf:=FileAccess.open(output.path_join("vegetation-world-roots.json"),FileAccess.WRITE)
	vf.store_string(JSON.stringify({"source_sha":source_sha,"actual_solver":true,"take":take,"post_review":post_review,"rows":veg_rows},"\t"))
	vf.close()
	quit(0)
