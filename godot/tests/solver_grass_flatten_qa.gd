extends SceneTree
## Actual named Irish grass contact on exact formal root backend. Local
## staged initial release; real solver, no contact, score or root injection.
var g:Node3D
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func ticks(n:int)->void:
	for i in n:await physics_frame
func root_digest(eco:RegionalGroundEcology)->String:
	# Deterministic source packets at actual source ROI, unchanged by
	# optional material. No frame-dependent streaming schedule assumption.
	var rows:Array=[]
	for key in [Vector2i(-1,-1),Vector2i(-1,0),Vector2i(0,0)]:
		for tier in [1,2]:
			for r in eco.records(key,tier):rows.append(str(r))
		for r in eco.close_records(key):rows.append(str(r))
	var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update("\n".join(rows).to_utf8_buffer());return hash.finish().hex_encode()
func witness(i:int,world:MountainWorld)->void:
	var t:TireDeformableBody=g.tire
	var rows:Array=[]
	for m in t.surface_manifolds:
		if m.collider==world.surface:rows.append({"point":LabTrace.vec(m.point),"class":world.regional_profile.class_at(Vector2(m.point.x,m.point.z)),"impulse":m.impulse,"slip":m.slip,"dt":m.dt,"velocity":LabTrace.vec(m.velocity)})
	print("PHYSICAL ",i," ",JSON.stringify({"position":LabTrace.vec(t.position),"linear":LabTrace.vec(t.linear_velocity),"angular":LabTrace.vec(t.angular_velocity),"score":g.stage_score,"legacy_count":world.trail.run_count,"solver_tick":t.fitting_contact_tick,"manifolds":rows}))
func run()->void:
	g=load("res://scenes/descent.tscn").instantiate();root.add_child(g);g.practice_mode=true;await ticks(5);g.slow_enabled=false
	var world:MountainWorld=g.world
	check(world.regional_profile is IrishMappedTerrain,"real named mapped Irish formal runtime")
	check(is_instance_valid(world.regional_upland_landscape) and is_instance_valid(world.regional_upland_landscape.ground_ecology),"existing real regional grass ecology")
	if not is_instance_valid(world.regional_upland_landscape) or not is_instance_valid(world.regional_upland_landscape.ground_ecology):quit(1);return
	var eco:RegionalGroundEcology=world.regional_upland_landscape.ground_ecology
	var enabled:=WorldPreviewProfile.enabled("--solver-grass-flatten")
	var bridge:RefCounted=eco.solver_flatten
	check((bridge!=null)==enabled,"optional grass-only binding and explicit negative")
	var old_mats:=0;var new_mats:=0
	for material in eco.mats:
		if material.shader.resource_path.ends_with("regional_ground_ecology_solver_flatten.gdshader"):new_mats+=1
		elif material.shader.resource_path.ends_with("regional_ground_ecology.gdshader"):old_mats+=1
	check(old_mats>0 and (new_mats>0)==enabled and old_mats+new_mats==eco.mats.size(),"other foliage retains exact original shader; legacy all unchanged")
	print("ROOT SOURCE ",root_digest(eco)," mats ",old_mats,"/",new_mats)
	var site:=Vector2(-13,-1)
	check(world.regional_profile.class_at(site)==1,"actual mapped improved grass launch ROI")
	g._select_tire(1);g.launch();await ticks(2)
	var spec:Dictionary=g.effective_spec();var n:=world.normal_at(site.x,site.y)
	var p:=Vector3(site.x,CareerLaunchProfile.seated_y(world,site.x,site.y,spec,0)+.35,site.y)
	var v:=Vector3.RIGHT.slide(n).normalized()*9.0-n*3.0
	g.tire.global_position=p;g.last_position=p;g.last_x=p.x;g.tire.rotation=Vector3.ZERO;g.tire.linear_velocity=v;g.tire.angular_velocity=Vector3.ZERO
	world.sync_region(p,v);world.trail.reset_run()
	var first:Dictionary={};var first_point:=Vector2.ZERO;var unsupported_writes:=0;var previous_stamps:=0
	if bridge!=null:previous_stamps=int(bridge.atlas.stats.stamps)
	for i in 100:
		await physics_frame;witness(i,world)
		if bridge!=null:
			var a:RefCounted=bridge.atlas;var stamps:int=a.stats.stamps
			if stamps>previous_stamps:
				if bridge.solver_tick==g.tire.fitting_contact_tick:
					var eligible:=false
					for m in g.tire.surface_manifolds:
						if m.collider==world.surface and float(m.impulse)>0.0 and bridge.habitat(Vector2(m.point.x,m.point.z)):eligible=true
					if not eligible:unsupported_writes+=1
				if first.is_empty() and not a.stats.last.is_empty():
					first=a.stats.last.duplicate(true);first_point=Vector2(first.point[0],first.point[2]);var d:=Vector2(first.direction[0],first.direction[1]);var side:=Vector2(-d.y,d.x)
					first["center_amount"]=a.amount_at(first_point);first["outside_amount"]=a.amount_at(first_point+side*float(first.width_m)*1.5)
			previous_stamps=stamps
			print("ATLAS ",i," ",JSON.stringify(bridge.snapshot()))
		if g.state!="RUNNING":break
	if bridge!=null:
		check(bridge.atlas.stats.contacts>3 and bridge.atlas.stats.stamps>0 and not first.is_empty(),"actual positive solver grass footprints")
		check(unsupported_writes==0,"no actual aligned unsupported solver stamp")
		if not first.is_empty():
			check(first.center_amount>.05 and first.outside_amount==0.0 and first.center_delta_m>.02,"nonzero actual contact center, clear outside width, not tire-body center")
			print("FIRST FOOTPRINT ",JSON.stringify(first))
	# Explicit real air release: after solver overlap drains, no new writes.
	g.tire.global_position+=Vector3.UP*5;g.last_position=g.tire.global_position;g.tire.linear_velocity=Vector3(2,0,0);await ticks(3)
	var air_before:int=bridge.atlas.stats.stamps if bridge!=null else 0
	var air_pixels:int=bridge.atlas.stats.pixels if bridge!=null else 0
	for i in 8:await physics_frame;witness(100+i,world)
	if bridge!=null:
		check(bridge.atlas.stats.stamps==air_before and bridge.atlas.stats.pixels==air_pixels,"actual airborne interval creates no stamp or atlas pixel")
		var clock_before:float=bridge.atlas.now
		g._toggle_pause();await ticks(20)
		check(bridge.atlas.now==clock_before and bridge.atlas.stats.stamps==air_before,"actual game pause freezes atlas clock and stamps")
		g._toggle_pause()
	if enabled and not first.is_empty():
		# Stop the staged run; existing result-state life clock continues
		# while no active solver observation can add a stamp. Not career QA.
		if g.state=="RUNNING":g._finish("RUN COMPLETE")
		g._cancel_auto_return("fixture")
		var a:RefCounted=bridge.atlas;var t0:float=a.now;var amount0:float=a.amount_at(first_point)
		for i in 1100:
			await physics_frame
			if a.now-t0>=9.0:break
		var mid:float=a.amount_at(first_point)
		for i in 1100:
			await physics_frame
			if a.now-t0>=17.0:break
		var end:float=a.amount_at(first_point)
		check(mid<amount0 and end<=.001 and a.stats.stamps==air_before,"actual unpaused result-state clock recovers solver footprint without new stamps")
		print("RECOVERY ",JSON.stringify({"initial":amount0,"mid":mid,"end":end,"elapsed":a.now-t0,"stamps":a.stats.stamps,"page_present":a.pages.has(a._key(first_point))}))
	print("SOLVER GRASS FLATTEN QA ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
