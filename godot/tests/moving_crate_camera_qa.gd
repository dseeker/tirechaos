extends SceneTree
# Integrated actual crate contact; staged approach and read-only tire access.
# No target/contact/score injection. Baseline witness explicitly expects the
# pre-fix missing panel attachment; candidate contract expects all six.
const Runtime=preload("res://scripts/career_runtime.gd")
var g:Node3D
var checks:=0
var failures:=0
var before:=false
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
	for i in n:await physics_frame
func _choose_crate()->Dictionary:
	var radius:=float(g.effective_spec().radius)
	for target in g.world.targets.get_children():
		if not target is DescentTarget or not is_instance_valid(target.moving_body) or target.kind!=0 or target.broken:continue
		var body:RigidBody3D=target.moving_body
		var site:=body.global_position
		if g.world.normal_at(site.x,site.z).y<.83:continue
		for heading_deg:float in [0.,15.,-15.,45.,-45.,90.,-90.,180.]:
			var h:=deg_to_rad(heading_deg)
			var direction:=Vector3(cos(h),0,sin(h))
			var p:=site-direction*(radius+2.4)
			p.y=CareerLaunchProfile.seated_y(g.world,p.x,p.z,g.effective_spec(),h)
			if g.world.normal_at(p.x,p.z).y<.83:continue
			var q:=PhysicsRayQueryParameters3D.create(p,site,3)
			var hit:Dictionary=g.world.get_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty() and hit.collider==body:return {"target":target,"heading_deg":heading_deg,"distance":radius+2.4}
	return {}
func run()->void:
	before="--expect-before" in OS.get_cmdline_user_args()
	print("QA stage: instantiate")
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(6)
	g.career.read_only=true
	for i in 6:
		g.career.progress.clean_stars[i]=3
		g.career.progress.clean_scores[i]=2000+i*500
	print("QA stage: career profile")
	check(g._career_set_stage(0,Runtime.Progress.Mode.CAREER),"actual Irish stage selected read-only")
	g._select_tire(9)
	await ticks(6)
	check(g.career.selected_id=="heavy_truck" and g.tire.mass>10.,"actual heavy truck tyre")
	var chosen:=_choose_crate()
	check(not chosen.is_empty(),"existing authored moving crate and clear physical approach")
	if chosen.is_empty():quit(1);return
	var target:DescentTarget=chosen.target
	var body:CareerMovableProp=target.moving_body
	var id:String=target.target_id
	var h:=deg_to_rad(float(chosen.heading_deg))
	var forward:=Vector3(cos(h),0,sin(h))
	g.aim_slider.value=chosen.heading_deg;g.power_slider.value=11
	g.launch();await ticks(2)
	check(g.stage_score==0 and g.career_hits.hits.is_empty(),"score and target ledger untouched before staged approach")
	var spec:Dictionary=g.effective_spec()
	var start:=body.global_position-forward*float(chosen.distance)
	start.y=CareerLaunchProfile.seated_y(g.world,start.x,start.z,spec,h)
	g.tire.global_position=start;g.tire.rotation=Vector3(0,-h,0)
	var v:=forward.slide(g.world.normal_at(start.x,start.z)).normalized()*16.
	g.tire.linear_velocity=v;g.tire.angular_velocity=g.tire.global_basis.z*(-CareerLaunchProfile.launch_spin(16.,spec.radius))
	g.pre_contact_speed=16.;g.pre_contact_dir=v.normalized()
	g.camera.initialized=false
	print("QA stage: actual physical approach to ",id," from ",start," actual speed ",v.length())
	for i in 500:
		await physics_frame
		if g.impact_cinematic.active or g.state!="RUNNING":break
	var seq:ImpactCinematic=g.impact_cinematic
	check(seq.active and g.career_hits.hits.has(id) and target.broken,"actual solver crate fracture and accepted score starts orbit")
	if not seq.active or not target.broken:quit(1);return
	check(g.world.debris.get_child_count()>=6 and body.retired,"actual six physical panels and retired shell")
	check(seq.bodies.size()==(0 if before else 6),"baseline missing / candidate tracks six actual released panels")
	if not before:check(seq.trigger_id==id and seq.bodies.all(func(n):return n is RigidBody3D and n.get_parent()==g.world.debris),"candidate stable hit identity and actual moving bodies")
	var origin:=seq.origin
	var max_follow:=0.;var min_factor:=1.;var max_rel:=0.
	var start_offset:Vector3=g.camera.global_position-g.tire.global_position
	for i in 900:
		await process_frame
		if not seq.active:break
		max_follow=maxf(max_follow,seq.last_target.distance_to(origin))
		min_factor=minf(min_factor,Engine.time_scale)
		max_rel=maxf(max_rel,(g.camera.global_position-g.tire.global_position).distance_to(start_offset))
	var follow:Dictionary=g.camera.skate.snapshot()
	check(not seq.active and seq.elapsed==4. and g.camera.manual==DescentCamera.Shot.DIRECTOR and g.camera.shot==DescentCamera.Shot.SKATE and follow.get("active",false) and follow.get("framed",false) and g.camera.is_position_in_frustum(g.tire.global_position) and is_equal_approx(Engine.time_scale,1.),"actual four-second automatic orbit returns to active framed default Skate follow")
	check(min_factor<=.35 and max_rel>1.,"actual visible camera movement and slow-motion recovery")
	if not before:check(max_follow>.4,"tracked centroid actually follows displaced panels, not retired shell")
	print("ACTUAL CRATE CAMERA QA target=",id," mode=",("baseline" if before else "candidate")," target_displacement_m=",max_follow," rel_camera_move_m=",max_rel," min_factor=",min_factor)
	if not before:
		# Run the actual production profile, not a copied formula.
		var fx:Script=load("res://scripts/impact_spectacle.gd")
		var small:Dictionary=fx.call("profile",10.,4.,true,.205)
		var large:Dictionary=fx.call("profile",300.,40.,false,.55)
		check(small.dust_alpha<.25 and small.dust_quad_m<.25 and small.chips>=30 and small.streaks>=10,"small real tire gets translucent scale-referenced dust and retained chips")
		check(large.dust_alpha<.25 and large.dust_quad_m>small.dust_quad_m and large.chips>=small.chips,"heavy real impact retained dramatic material-scaled FX")
	print("MOVING CRATE CAMERA QA ",checks-failures,"/",checks," failures=",failures)
	quit(1 if failures>0 else 0)
