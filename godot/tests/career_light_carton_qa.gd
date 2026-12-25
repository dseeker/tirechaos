extends SceneTree
## Real contacts: eligibility is staged for adult/car; contact approach is
## explicitly staged at an actual placed carton. No score/impulse injection.
const Runtime=preload("res://scripts/career_runtime.gd")
var g:Node3D
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func ticks(n:int)->void:
	for i in n:await physics_frame
func stage(id:int,heading_deg:float,speed:float)->void:
	if g.state=="RUNNING":g._finish("RUN COMPLETE")
	g._cancel_auto_return("fixture stage")
	check(g._career_set_stage(0,Runtime.Progress.Mode.CAREER),"new actual stage loaded")
	g._select_tire(id)
	check(g.career.selected_id==Runtime.Progress.TIRE_IDS[id],"requested eligible class selected")
	await ticks(5)
	g.slow_enabled=false
	var t:DescentTarget=g.world.targets.get_node_or_null("B0-LIGHT-01")
	if not is_instance_valid(t) or not is_instance_valid(t.light_body):
		for obj in g.world.targets.get_children():
			if is_instance_valid(obj.light_body):t=obj;break
	var body:CareerLightCarton=t.light_body
	var initial_center:=body.global_position
	check(body is RigidBody3D and is_equal_approx(body.mass,.18) and t.collision_layer==0 and body.collision_layer==2,"finite 180g carton; no static duplicate collider")
	check(body.inertia.is_equal_approx(CareerLightCarton.shell_inertia()) and (body.get_child(0).shape as BoxShape3D).size.is_equal_approx(CareerLightCarton.SIZE),"matched carton shell inertia and full outside envelope")
	g.power_slider.value=speed
	g.aim_slider.value=heading_deg
	g.launch()
	await ticks(2)
	var h:=deg_to_rad(heading_deg)
	var forward:=Vector3(cos(h),0,sin(h))
	var p:=initial_center-forward*1.35
	var spec:Dictionary=g.effective_spec()
	p.y=CareerLaunchProfile.seated_y(g.world,p.x,p.z,spec,h)
	g.tire.global_position=p
	g.tire.rotation=Vector3(0,-h,0)
	g.tire.linear_velocity=forward.slide(g.world.normal_at(p.x,p.z)).normalized()*speed
	g.tire.angular_velocity=g.tire.global_basis.z*(-CareerLaunchProfile.launch_spin(speed,spec.radius))
	g.pre_contact_speed=speed
	g.pre_contact_dir=g.tire.linear_velocity.normalized()
	var max_y:=0.0
	var start_time:float=g.time
	for i in 180:
		await physics_frame
		if t.broken:break
	var impact:Dictionary=g.last_career_prop_impact.duplicate(true)
	check(t.broken and not t.visible and body.collision_layer==0,"actual solver hit breaks carton and removes intact collision")
	check(impact.get("target","")==t.target_id and float(impact.get("impact_impulse_ns",0.0))>0.0,"real solver manifold or CCD-contact body impulse, no synthetic event")
	if impact.is_empty():return
	check(absf(float(impact.fragment_mass_kg)-.18)<.00001,"all six physical panels conserve carton mass")
	check(float(impact.fragment_momentum_error_ns)<.0001 and absf(impact.fragment_release_energy_j-impact.body_post_energy_j)<.001,"release preserves momentum and rigid-shell post-contact energy")
	check(impact.has("tire_spin_before") and impact.has("tire_spin"),"pre/post tire spin recorded")
	var hit_count:int=g.career_hits.hits.size()
	var hit_position:Vector3=g.tire.global_position
	var hit_impacts:int=g.impact_count
	var displaced:=0.0
	for i in 90:
		await physics_frame
		max_y=maxf(max_y,g.tire.global_position.y-g.world.height(g.tire.position.x,g.tire.position.z)-float(spec.radius))
		for chunk in g.world.debris.get_children():
			if String(chunk.name).begins_with("Fragment_"):displaced=maxf(displaced,chunk.global_position.distance_to(initial_center))
		if g.state!="RUNNING":break
	var advance:float=(g.tire.global_position-hit_position).dot(forward)
	check(displaced>.25,"actual released panel displacement >25cm")
	check(advance>.30 or g.tire.linear_velocity.dot(forward)<-.2,"tire continues or rebounds naturally after carton, not held on an immovable box")
	check(g.career_hits.hits.has(t.target_id) and hit_count>=1 and hit_impacts>=1,"one credited target ID and impact")
	check(float(impact.get("relative_speed_mps",0.0))>=1.2,"meaningful approach speed at contact")
	print("CARTON_CASE ",g.career.selected_id," heading=",heading_deg," requested=",speed," actual_t=",g.time-start_time," advance=",advance," fragment_travel=",displaced," clearance_peak=",max_y," evidence=",JSON.stringify(impact))
	if g.state=="RUNNING":g._finish("RUN COMPLETE")
	g._cancel_auto_return("fixture stage")
	var final_score:int=g.stage_score
	var final_hit_count:int=g.career_hits.hits.size()
	g.start_replay()
	check(g.replaying,"actual replay starts after contact")
	g._play_replay(999)
	check(not g.replaying and not t.visible and body.collision_layer==0 and g.stage_score==final_score and g.career_hits.hits.size()==final_hit_count,"replay restores outcome, no collision or score duplication")
func run()->void:
	var mild:=ImpactSpectacle.profile(.1,.1,false)
	var huge:=ImpactSpectacle.profile(100000.0,10000.0,false)
	var lite:=ImpactSpectacle.profile(100000.0,10000.0,true)
	check(mild.chips>=30 and mild.dust>=28 and mild.streaks>=10,"dramatic minimum visual effect even for lightweight impact")
	check(huge.intensity>mild.intensity and huge.chips>mild.chips and huge.dust>mild.dust,"heavier contact visually escalates")
	check(huge.chips<=90 and huge.dust<=80 and huge.streaks<=28 and lite.chips<=32 and lite.dust<=25 and lite.streaks<=12,"bounded native and reduced Compatibility FX budgets")
	check(mild.visual_only and huge.visual_only and lite.visual_only,"VFX never affects physics or awards points")
	g=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g)
	await ticks(8)
	# Explicit qualification only, not a played campaign.
	g.career.progress.clean_stars.assign([2,2,2,0,0,0])
	g.career.progress.clean_scores.assign([1265,2013,2875,0,0,0])
	await stage(0,18.0,11.0)
	await stage(1,15.0,11.0)
	await stage(4,-20.0,12.0)
	print("CAREER CARTON QA %d assertions, %d failures"%[checks,failures])
	quit(1 if failures>0 else 0)
