extends SceneTree
# Fixture ONLY: inject earned portfolio metadata to expose all tires, then
# instantiate actual runtime tire geometry/collision/inertia and free launch.
# This is NOT a campaign completion, a legendary earning claim, or a score test.
const R=preload("res://scripts/career_runtime.gd")
const L=preload("res://scripts/career_launch_profile.gd")
var failures:=0
var checks:=0
var measurements:Array[Dictionary]=[]
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL "+msg)
	else:print("PASS "+msg)
func _initialize()->void:call_deferred("run")
func run()->void:
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g)
	for i in 3:await physics_frame
	var p:R.Progress=g.career.progress
	p.clean_stars=[3,3,3,3,3,3]
	p.mastery_stars=[3,3,3,3,3,3]
	p.records["mastery:irish_meadows:quarry_loader"]={"clears":1,"best_stars":2}
	p.records["mastery:irish_meadows:mining_truck"]={"clears":1,"best_stars":3}
	check(p.available_tires().size()==15,"fixture exposes all 15 earned tiers")
	check(g._career_set_stage(0,R.Progress.Mode.MASTERY),"fixture mastery stage")
	g.slow_enabled=false
	for i in R.Progress.TIRE_IDS.size():
		var aim_deg:=20.0 if i%2==0 else -20.0
		await case(g,i,aim_deg,150,true)
	# Fully independent broad-heading test on actual Everest terrain. Same
	# tire, same selected speed, three explicit launch headings. The real
	# solver is free to redirect; check trajectories, not scripted paths.
	check(g._career_set_stage(5,R.Progress.Mode.MASTERY),"fixture Everest mastery mountain")
	var ends:Array[Vector3]=[]
	for a in [-50.0,0.0,50.0]:
		var data:Dictionary=await case(g,14,a,360,false)
		ends.append(data.end_position)
	check(ends[0].distance_to(ends[2])>2.0,"Everest opposite wide aim leads to distinct routes")
	var f:=FileAccess.open("user://career_catalog_physics_measurements.json",FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(measurements,"  "))
		f.close()
	print("CAREER CATALOG PHYSICS QA checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)

func case(g:Node3D,i:int,aim_deg:float,ticks:int,verify_catalog:bool)->Dictionary:
	var id:String=R.Progress.TIRE_IDS[i]
	var expected:=R.Art.lookup(id)
	# Each isolated catalog case is a new non-recording launch fixture.
	# Explicitly reset the stage loadout lock rather than bypass it via UI.
	g.career.start_stage()
	g.shots=g.MAX_SHOTS
	g.state="READY"
	g._select_tire(i)
	g.aim_slider.value=aim_deg
	for j in 2:await physics_frame
	var shape:CylinderShape3D=g.tire.get_child(0).shape
	var d:TireContactDeformer=g.tire.deformation
	var section:float=expected.radius-expected.bead_radius
	if verify_catalog:
		check(g.career.selected_id==id and is_equal_approx(g.tire.mass,float(expected.mass)),id+" actual selected mass")
		check(is_equal_approx(shape.radius,float(expected.radius)) and is_equal_approx(shape.height,float(expected.width)),id+" actual envelope")
		check(g.tire.inertia.is_equal_approx(R.ring_inertia(expected)),id+" annular inertia")
		check(d.max_squash*expected.radius<=section*.34+1e-5,id+" section-relative strain cap")
		var pose:Dictionary={"a":Vector4(0,-1,0,d.max_squash),"b":Vector4(0,-1,0,0),"point_a":Vector3(0,-expected.radius,0),"point_b":Vector3.ZERO}
		var bead:=Vector3(0,-float(expected.bead_radius),float(expected.width)*.25)
		check(d.deform_vertex(bead,pose).is_equal_approx(bead),id+" actual bead protected")
	var start:Vector3=g.tire.position
	var required:=L.required_center_height(g.world,start.x,start.z,expected.radius,expected.width,g.aim)
	check(start.y-required>.095,id+" scale-aware clear launch support")
	var vp_size:Vector2=g.get_viewport().get_visible_rect().size
	var box:= projected_box(g,expected)
	check(box.position.x>=0 and box.position.y>=0 and box.end.x<=vp_size.x and box.end.y<=vp_size.y and box.size.y>20,id+" readable launch framing")
	g.power_slider.value=g.power_slider.max_value
	g.launch()
	var v:Vector3=g.tire.linear_velocity
	var forward:=Vector2(cos(g.aim),sin(g.aim))
	check(Vector2(v.x,v.z).normalized().dot(forward)>.85,id+" launch heads toward selected direction")
	var launch_energy:=L.motion_energy(g.tire.mass,g.tire.inertia,v,g.tire.global_basis.inverse()*g.tire.angular_velocity)
	check(launch_energy.total_j>0 and is_finite(launch_energy.total_j),id+" positive finite SI launch energy")
	var max_impulse:=0.0
	var contact_ticks:=0
	var max_speed:=0.0
	var max_spin:=0.0
	for j in ticks:
		await physics_frame
		max_impulse=maxf(max_impulse,d.normal_impulse)
		if d.contact_count>0:contact_ticks+=1
		max_speed=maxf(max_speed,g.tire.linear_velocity.length())
		max_spin=maxf(max_spin,g.tire.angular_velocity.length())
		if g.state!="RUNNING":break
	check(g.tire.position.is_finite() and g.tire.linear_velocity.is_finite() and g.tire.angular_velocity.is_finite(),id+" stable solver")
	check(g.tire.position.distance_to(start)>.05,id+" free dynamic motion")
	check(max_impulse>.0001 and contact_ticks>0,id+" measured real solver contacts")
	check(d.peak_squash<=d.max_squash+1e-5,id+" physical contact shader strain bounded")
	var out:Dictionary={"stage":g.biome,"id":id,"aim_deg":aim_deg,"mass_kg":g.tire.mass,"radius_m":shape.radius,"width_m":shape.height,
		"launch_speed_mps":v.length(),"launch_energy_j":launch_energy.total_j,"momentum_ns":launch_energy.momentum_ns,
		"peak_solver_normal_impulse_ns":max_impulse,"contact_ticks":contact_ticks,"peak_speed_mps":max_speed,"peak_spin_rad_s":max_spin,
		"peak_contact_strain":d.peak_squash,"launch_frame_height_px":box.size.y,"start_position":start,"end_position":g.tire.position,
		"lateral_travel_m":g.tire.position.z-start.z,"drop_m":start.y-g.tire.position.y}
	print("CATALOG ",out)
	measurements.append(out.duplicate())
	g.career.cancel()
	g.tire.freeze=true
	g.state="READY"
	return out

func projected_box(g:Node3D,s:Dictionary)->Rect2:
	var lo:=Vector2(INF,INF)
	var hi:=Vector2(-INF,-INF)
	for i in 24:
		var theta:=TAU*float(i)/24.0
		for z in [-.5,.5]:
			var p:Vector3=g.tire.global_transform*Vector3(cos(theta)*float(s.radius),sin(theta)*float(s.radius),z*float(s.width))
			if g.camera.is_position_behind(p):return Rect2(-1,-1,0,0)
			var xy:Vector2=g.camera.unproject_position(p)
			lo=lo.min(xy)
			hi=hi.max(xy)
	return Rect2(lo,hi-lo)
