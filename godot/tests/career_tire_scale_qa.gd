extends SceneTree
## Eligibility-only fixture; natural user launch and actual solver contact.
const R=preload("res://scripts/career_runtime.gd")
var checks:=0
var failures:=0
func check(ok:bool,msg:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func cow_near(g:Node3D)->DescentTarget:
	var nearest:DescentTarget
	var distance:=INF
	for a in g.world.wildlife:
		if a.kind!=3:continue
		if a.has_meta("career_wildlife_foreground"):return a
		var d:=Vector2(a.position.x-g.world.START,a.position.z).length()
		if d<distance:distance=d;nearest=a
	return nearest
func frame(g:Node3D)->float:
	var s:Dictionary=g.effective_spec()
	var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF)
	for i in 36:
		var theta:=TAU*float(i)/36.0
		for z in [-.5,.5]:
			var p:Vector3=g.tire.global_transform*Vector3(cos(theta)*float(s.radius),sin(theta)*float(s.radius),z*float(s.width))
			if g.camera.is_position_behind(p):return -1
			var xy:Vector2=g.camera.unproject_position(p);lo=lo.min(xy);hi=hi.max(xy)
	var vp:Vector2=g.get_viewport().get_visible_rect().size
	check(lo.x>=0 and lo.y>=0 and hi.x<=vp.x and hi.y<=vp.y,"actual tire entirely in ready camera")
	return hi.y-lo.y
func run()->void:
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	await ticks(10)
	var p:R.Progress=g.career.progress
	p.clean_stars=[3,3,3,3,3,3];p.mastery_stars=[3,3,3,3,3,3]
	p.records["mastery:irish_meadows:quarry_loader"]={"clears":1,"best_stars":2}
	p.records["mastery:irish_meadows:mining_truck"]={"clears":1,"best_stars":3}
	check(g._career_set_stage(0,R.Progress.Mode.MASTERY),"eligibility-only Irish mastery fixture")
	g.aim_slider.value=0.0;g._select_tire(0);await ticks(90)
	var small_eye:Vector3=g.camera.global_position
	var small_fov:float=g.camera.fov
	var small_height:=frame(g)
	check(is_equal_approx(g.tire.mass,.36),"actual selected child bike mass")
	g._select_tire(14);await ticks(90)
	var large_height:=frame(g)
	check(is_equal_approx(g.tire.mass,4700.0) and is_equal_approx(g.effective_spec().radius,2.0145),"actual selected Michelin-scale giant mass and radius")
	check(small_eye.distance_to(g.camera.global_position)<.02 and is_equal_approx(small_fov,g.camera.fov),"identical world launch camera eye and lens")
	check(small_height>0 and large_height/small_height>7.5,"giant retains physical visual contrast rather than normalized screen size")
	print("SCALE READY child_px=",small_height," giant_px=",large_height," ratio=",large_height/small_height," camera=",g.camera.global_position)
	var got_cow:=false
	for offset in [0.,-5.,5.,-12.,12.,-20.,20.]:
		if g.state=="RUNNING":
			g.career.cancel();g.tire.freeze=true;g.state="READY"
		g._cancel_auto_return("fixture independent trial")
		if not g._career_set_stage(0,R.Progress.Mode.MASTERY):break
		g._select_tire(14);await ticks(5)
		var cow:=cow_near(g)
		if not is_instance_valid(cow):break
		var origin:Vector3=g.tire.global_position
		var delta:=cow.global_position-origin
		var heading:float=rad_to_deg(atan2(delta.z,delta.x))+float(offset)
		g.aim_slider.value=heading;g.power_slider.value=4.0;g.slow_enabled=false
		await ticks(4)
		print("NATURAL COW TRY target=",cow.target_id," cow=",cow.global_position," launch=",g.tire.global_position," heading=",heading)
		g.launch()
		for tick in 1600:
			await physics_frame
			if cow.broken or g.state!="RUNNING":break
		if cow.broken:
			var m:Dictionary=g.last_wildlife_momentum.duplicate()
			print("NATURAL COW CONTACT ",m," pos=",g.tire.global_position," score=",g.stage_score)
			if m.get("target","")!=cow.target_id:continue
			got_cow=true
			check(is_equal_approx(m.get("animal_mass",0.0),680.0) and is_equal_approx(m.get("tire_mass",0.0),4700.0),"natural contact used actual adult cow and giant tire masses")
			check(float(m.momentum_error)<.05 and float(m.energy_after_j)<=float(m.energy_before_j)+1.0,"finite two-body impulse conserves momentum and dissipates energy")
			check(m.tire_after.length()>m.tire_before.length()*.65 and m.tire_after.dot(m.tire_before)>0.0,"giant rolls onward rather than rebounds from adult cow")
			check(cow.collision_layer==0 and is_instance_valid(cow.ragdoll) and g.career_hits.hits.has(cow.target_id),"actual physical cow ragdoll and unique contact ledger")
			var hit:Vector3=g.tire.global_position
			await ticks(100)
			check(g.tire.global_position.distance_to(hit)>1.0 and g.state=="RUNNING","real solver continues after cow contact")
			print("COW CONTINUATION metres=",g.tire.global_position.distance_to(hit))
			break
	check(got_cow,"natural normal launch reaches cow contact with no staged transform")
	print("CAREER TIRE SCALE QA checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
