extends SceneTree
# Measured meso-height deltas and exact Jolt physical ray parity.
# No generated terrain appearance presented as a screenshot.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func ticks(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	var base:=CalderaRadialRegion.new()
	base.configure();base.enable_dense_geometry();base.rugged_geology=false
	var p:=CalderaRadialRegion.new()
	p.configure();p.enable_rugged_geology()
	check(p.radial_launch and p.dimensions()==Vector2(4480,4480) and p.fine_spacing_m==1,"actual 4.48km radial terrain and 1m true physical grid")
	var max_delta:=-INF
	var min_delta:=INF
	var substantial:=0
	var protected:=0
	var max_protected:=0.0
	var max_hazard_diff:=0.0
	var strongest:=Vector2.ZERO
	for x in range(-2160,2161,32):
		for z in range(-2160,2161,32):
			var d:=p.height(x,z)-base.height(x,z)
			if d>max_delta:max_delta=d;strongest=Vector2(x,z)
			min_delta=minf(min_delta,d)
			if absf(d)>2.0:substantial+=1
			var h:=p.lava_signed_distance(x,z)
			max_hazard_diff=maxf(max_hazard_diff,absf(h-base.lava_signed_distance(x,z)))
			if h<=12.0 or Vector2(x,z).distance_to(CalderaRadialRegion.START_RIM)<=26.0:
				protected+=1;max_protected=maxf(max_protected,absf(d))
	check(max_delta>8.0 and min_delta< -5.0 and substantial>500,"substantial real massif relief, not centimetre noise")
	check(protected>100 and max_protected<.0001 and max_hazard_diff==0.0,"all sampled protected lava/crown heights and hazard geometry identical")
	var old_horizon_max:=-INF
	var new_horizon_max:=-INF
	var boundary_step:=0.0
	for k in range(-2240,2241,160):
		for q in [Vector2(3520,k),Vector2(-3520,k),Vector2(k,3520),Vector2(k,-3520)]:
			old_horizon_max=maxf(old_horizon_max,base.height(q.x,q.y))
			new_horizon_max=maxf(new_horizon_max,p.height(q.x,q.y))
		for q in [Vector2(2240,k),Vector2(-2240,k),Vector2(k,2240),Vector2(k,-2240)]:
			var step:Vector2=q+Vector2(signf(q.x) if absf(q.x)>=2240 else 0.0,signf(q.y) if absf(q.y)>=2240 else 0.0)*.05
			boundary_step=maxf(boundary_step,absf(p.height(step.x,step.y)-p.height(q.x,q.y)))
	check(old_horizon_max>600.0 and new_horizon_max<350.0 and boundary_step<.4,"visual exterior bowl wall replaced by lower continuous skyline; no physical boundary discontinuity")
	print("RUGGED CALDERA HORIZON ",JSON.stringify({"old_max_m":old_horizon_max,"new_max_m":new_horizon_max,"max_boundary_step_5cm_m":boundary_step}))
	var crater_max:=0.0
	var crater_changed:=0
	for r in range(29,63,2):
		for i in 72:
			var a:=TAU*float(i)/72.0
			var q:=CalderaRadialRegion.CRATER+Vector2(cos(a),sin(a))*float(r)
			var delta:=absf(p.height(q.x,q.y)-base.height(q.x,q.y))
			crater_max=maxf(crater_max,delta)
			if delta>1.0:crater_changed+=1
	check(crater_max>2.5 and crater_changed>100,"actual newly eroded inner crater-wall gullies and shelves")
	for x in range(-37,14,2):
		for z in range(-25,26,2):
			if Vector2(x,z).distance_to(CalderaRadialRegion.START_RIM)<=26.0:
				max_protected=maxf(max_protected,absf(p.height(x,z)-base.height(x,z)))
	check(max_protected<.0001,"complete actual 26m launch crown unchanged")
	for sector in 8:
		var q:=p.route_point(500.0,sector)
		check(p.height(q.x,q.y)<p.height(-12,0)-65.0,"real downhill terrain sector "+str(sector))
		var dest:=p.destination_positions()[sector]
		check(p.destination(dest)==sector and not p.outside(dest),"valid physical valley sector "+str(sector))
	print("RUGGED CALDERA RELIEF ",JSON.stringify({"positive_m":max_delta,"negative_m":min_delta,"samples_over_2m":substantial,"hazard_protected_samples":protected,"protected_max_delta":max_protected,"crater_wall_max_m":crater_max,"crater_wall_samples_over_1m":crater_changed,"strongest":str(strongest)}))
	var terrain:=Node3D.new();root.add_child(terrain)
	var surface:=StaticBody3D.new();surface.collision_layer=1;terrain.add_child(surface)
	var stream:=RegionalTerrainStream.new();terrain.add_child(stream)
	stream.configure(terrain,p,surface,null)
	for q in [Vector2(-12,0),Vector2(50,0),Vector2(19.34,38.2),Vector2(-160.2,0),Vector2(-159.8,.1),Vector2(-330.37,80.61),Vector2(-639.82,-479.77),Vector2(-640.18,-480.24),strongest,strongest+Vector2(.23,.44),Vector2(900.2,520.4)]:
		var h:=p.collision_height(q.x,q.y)
		stream.sync(Vector3(q.x,h,q.y))
		await ticks(2)
		var ray:=PhysicsRayQueryParameters3D.create(Vector3(q.x,h+20,q.y),Vector3(q.x,h-20,q.y),1)
		var hit:=root.world_3d.direct_space_state.intersect_ray(ray)
		check(not hit.is_empty() and hit.collider==surface and absf(float(hit.position.y)-h)<.025,"true exact rugged Jolt grid "+str(q))
	check(stream.peak_fine<=6 and stream.peak_collision_triangles<=307200,"bounded real collision residency")
	print("RUGGED CALDERA STREAM ",JSON.stringify(stream.snapshot()))
	print("CALDERA RUGGED GEOMETRY QA ",checks," checks, ",failures," failures.")
	quit(1 if failures>0 else 0)
