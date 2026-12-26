extends SceneTree
## Actual clean career legal launch aimed towards visible field equipment;
## natural lava contact, unchanged heat/drag and physical rest, no staging.
var tests:=0
var failures:=0
var capture_dir:=""
var captured:=0
var reservoir_capture:=false
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func check(ok:bool,msg:String)->void:
	tests+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func snap_actual(g:Node3D,label:String)->void:
	var geo:CalderaLavaGeometry=g.world.caldera_lava_geometry
	if not is_instance_valid(geo):return
	# Actual legal launch, actual physics state, actual follow-camera.
	# Pause only rendering inspection, no teleport or simulated contact.
	paused=true
	geo.drain_pending()
	var spec:Dictionary=g.effective_spec();geo.set_subject(g.tire.global_position,float(spec.radius),float(spec.width))
	var before_tire:Vector3=g.tire.global_position;var before_camera:Transform3D=g.camera.global_transform
	RenderingServer.render_loop_enabled=true
	for enabled in [false,true]:
		if reservoir_capture:geo.reservoir.visible=enabled
		else:geo.visible=enabled
		for i in 3:await RenderingServer.frame_post_draw
		var rc:=root.get_texture().get_image().save_png(capture_dir.path_join(label+("-after" if enabled else "-before")+".png"))
		print("ACTUAL_LAVA_GAMEPLAY ",label," geo=",enabled," save=",rc," tire=",g.tire.global_position," cam=",g.camera.global_position," speed=",g.tire.linear_velocity.length()," heat=",g.heat," score=",g.stage_score," state=",g.state," tiles=",geo.active_tiles.size()," tire_clearance=",geo.exclusion," bubbles=",geo.bubble_node.multimesh.visible_instance_count," vapor=",geo.vapor_node.multimesh.visible_instance_count)
	geo.visible=true
	if reservoir_capture:geo.reservoir.visible=true
	check(g.tire.global_position.distance_to(before_tire)<.00001 and g.camera.global_transform==before_camera,"native comparison holds actual live tire and camera")
	RenderingServer.render_loop_enabled=false
	paused=false;captured+=1

func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--geometry-gameplay-dir="):capture_dir=arg.trim_prefix("--geometry-gameplay-dir=")
		if arg.begins_with("--reservoir-gameplay-dir="):capture_dir=arg.trim_prefix("--reservoir-gameplay-dir=");reservoir_capture=true
	if not capture_dir.is_empty() and DisplayServer.get_name()!="headless":
		DirAccess.make_dir_recursive_absolute(capture_dir);RenderingServer.render_loop_enabled=false
	else:capture_dir=""
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(4)
	for i in 3:g.career.progress.clean_stars[i]=2
	check(g._career_set_stage(3,CareerProgress.Mode.CAREER),"actual earned clean Caldera stage")
	await ticks(4);g._select_tire(5);g.slow_enabled=false
	var w:MountainWorld=g.world;var fx:CalderaVFX=w.caldera_vfx
	var enabled:=CalderaLavaArt.active(w.regional_profile)
	check(w.ground_material.get_shader_parameter("caldera_lava_art")==enabled and w.ground_material.get_shader_parameter("caldera_lava_refined")==CalderaLavaArt.refined(w.regional_profile) and w.ground_material.get_shader_parameter("caldera_lava_ropy")==CalderaLavaArt.ropy(w.regional_profile) and w.ground_material.get_shader_parameter("caldera_lava_radiance")==CalderaLavaArt.radiance(w.regional_profile) and fx.coherent_lava==enabled,"exact opted-in actual shader and cosmetic VFX binding")
	check(fx.get_child_count()==(2 if fx.low_budget else 3),"VFX remains cosmetic pool only")
	check(is_instance_valid(w.caldera_lava_geometry)==CalderaLavaGeometry.active(w.regional_profile),"geometry exact opt-in with prior modes preserved")
	var r:CalderaLavaReservoir=w.caldera_lava_geometry.reservoir if is_instance_valid(w.caldera_lava_geometry) else null
	check(is_instance_valid(r)==CalderaLavaReservoir.active(w.regional_profile),"reservoir exact opt-in with prior modes preserved")
	if is_instance_valid(r):check(r.valid and r.find_children("*","CollisionObject3D",true,false).is_empty(),"validated actual free surface has no physical bodies")
	var site:=w.targets.get_node_or_null("B3-EXP-00-02") as DescentTarget
	if site==null:quit(4);return
	var aim:=Vector2(site.position.x,site.position.z)-CalderaRadialRegion.START_RIM
	g.aim_slider.value=fposmod(rad_to_deg(aim.angle())+90.,360.)
	g.power_slider.value=g.power_slider.max_value;g.launch()
	var reservoir_positions:=0;var reservoir_moving:=false;var reservoir_ray:=false;var reservoir_ray_depth:=0.
	var peak_heat:=0.;var ray_ok:=false;var ray_error:=INF;var heat_ticks:=0;var overheat_rolling:=false;var lava_positions:=0
	for i in 24000:
		await physics_frame
		peak_heat=maxf(peak_heat,g.heat)
		if g.heat>0.:heat_ticks+=1
		if g.heat>.9 and g.state=="RUNNING" and not g.tire.freeze and g.tire.linear_velocity.length()>.05:overheat_rolling=true
		var p:Vector3=g.tire.position
		if is_instance_valid(r) and r.contains_world_xz(Vector2(p.x,p.z)):
			reservoir_positions+=1
			if g.state=="RUNNING" and g.tire.linear_velocity.length()>.05 and g.heat>.6:
				reservoir_moving=true
				if reservoir_capture and not capture_dir.is_empty() and captured==0:await snap_actual(g,"actual-reservoir-crossing")
			if not reservoir_ray:
				var y:=w.surface_fx_height(p.x,p.z)
				var q:=PhysicsRayQueryParameters3D.create(Vector3(p.x,r.level+1.,p.z),Vector3(p.x,y-1.,p.z),1);q.exclude=[g.tire.get_rid()]
				var hit:=w.get_world_3d().direct_space_state.intersect_ray(q)
				if not hit.is_empty() and hit.collider==w.surface:
					reservoir_ray_depth=r.level-hit.position.y;reservoir_ray=absf(hit.position.y-y)<.035 and reservoir_ray_depth>.005 and reservoir_ray_depth<.21
		if w.surface_kind(p.x,p.z)=="LAVA":
			lava_positions+=1
			if not reservoir_capture and not capture_dir.is_empty() and (g.state=="RUNNING" and ((captured==0 and g.heat>0.) or (captured==1 and g.heat>.6))):
				await snap_actual(g,"actual-contact-%d"%captured)
			if not ray_ok:
				var y:=w.surface_fx_height(p.x,p.z)
				var query:=PhysicsRayQueryParameters3D.create(Vector3(p.x,y+3,p.z),Vector3(p.x,y-3,p.z),1);query.exclude=[g.tire.get_rid()]
				var hit:=w.get_world_3d().direct_space_state.intersect_ray(query)
				if not hit.is_empty() and hit.collider==w.surface:
					ray_error=absf(hit.position.y-y);ray_ok=ray_error<.035
		if g.state!="RUNNING":break
	check(g.career_hits.hits.has(site.target_id),"actual legal normal target contact retained")
	check(ray_ok and lava_positions>0,"actual physical lava Jolt ray and authoritative height agree")
	check(peak_heat>.9 and overheat_rolling and heat_ticks>0,"genuine overheat while moving, no scripted thermal termination")
	check(fx.char_damage==1.0 and fx.heat_level==1.0 and fx.contact_splashes>0 and fx.smoke_emitted>0,"actual heat/charring/contact visual response retained")
	check(g.state=="RESULTS" and g.run_rest.snapshot().rest_seconds>=1.99,"actual natural sustained physical rest terminal reached")
	check(fx.particles.size()<=fx.particle_cap,"bounded visual effects")
	if not capture_dir.is_empty():check(captured==(1 if reservoir_capture else 2),"actual live heated gameplay capture milestones")
	if is_instance_valid(r):
		check(reservoir_positions>0 and reservoir_moving and reservoir_ray,"actual legal heated rolling inside validated planar basin, Jolt still original floor")
		print("LAVA_RESERVOIR_CONTACT ",JSON.stringify({"actual_positions":reservoir_positions,"moving_heated":reservoir_moving,"original_jolt_depth_m":reservoir_ray_depth,"plane_level":r.level}))
	var result:Dictionary={"state":g.state,"path":g.total_path,"distance":g.distance,"duration":g.time,"score":g.stage_score,"hits":g.career_hits.hits.keys(),"position":LabTrace.vec(g.tire.position),"rest":g.run_rest.snapshot(),"heat":g.heat,"peak_heat":peak_heat,"heat_ticks":heat_ticks,"lava_positions":lava_positions,"ray_error":ray_error,"char_damage":fx.char_damage,"contact_splashes":fx.contact_splashes,"smoke_emitted":fx.smoke_emitted}
	print("LAVA_ART_PHYSICAL ",JSON.stringify(result))
	print("LAVA_ART_VFX ",JSON.stringify({"mode":enabled,"ambient_bursts":fx.bubble_bursts,"pool":fx.particle_cap,"alive":fx.particles.size()}))
	print("CALDERA LAVA ART MOTION QA ",tests," checks, ",failures," failures")
	quit(int(failures>0))
