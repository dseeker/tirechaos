extends SceneTree
## Actual natural summit rolling, explicit local soil and boulder approaches.
## No force, impact event, score or ground-contact injection; gameplay
## applies its normal solver response while FX only observes.
var g:Node3D
var checks:=0
var failures:=0
var samples:Dictionary={}
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func ticks(n:int)->void:
	for i in n:await physics_frame
func observe_frames(n:int)->void:
	for i in n:
		await physics_frame
		var fx:TireTerrainFX=g.terrain_fx
		if fx.live:
			var m:Dictionary=fx.metrics
			var kind:String=m.surface
			if not samples.has(kind):samples[kind]={"frames":0,"max_speed":0.0,"max_slip":0.0,"max_load":0.0,"positive_patch_frames":0,"valid":true}
			var s:Dictionary=samples[kind]
			s.frames+=1
			s.max_speed=maxf(s.max_speed,m.speed_mps)
			s.max_slip=maxf(s.max_slip,m.slip_mps)
			s.max_load=maxf(s.max_load,m.load_ratio)
			if m.solver_patch_ns>0:s.positive_patch_frames+=1
			var d:=Vector3(m.eject_direction[0],m.eject_direction[1],m.eject_direction[2])
			s.valid=s.valid and m.grounded and m.visual_only and d.dot(g.tire.linear_velocity.slide(g.world.normal_at(g.tire.position.x,g.tire.position.z)))<0.1
		if g.state!="RUNNING":break
func run()->void:
	var minimum:=TireTerrainFX.profile("GRASS",1,0,1,false)
	var stronger:=TireTerrainFX.profile("DIRT",16,7,3,false)
	var reduced:=TireTerrainFX.profile("DIRT",16,7,3,true)
	check(minimum.visual_strength>.5 and stronger.visual_strength>minimum.visual_strength,"strong grass minimum and mud response scales with speed/slip/load")
	check(stronger.clumps==0 and stronger.dust==42 and reduced.clumps==0 and reduced.dust==22 and stronger.backend=="dust_billboard_only","no opaque rolling clumps; original bounded fine dust budgets preserved")
	check(TireTerrainFX.profile("LAVA",20,8,2,false).is_empty() and TireTerrainFX.profile("POWDER",20,8,2,false).is_empty() and TireTerrainFX.profile("WATER",20,8,2,false).is_empty(),"snow/lava/water remain separate effect systems")
	check(TireTerrainFX.profile("DIRT",.2,0,1,true).is_empty() and TireTerrainFX.profile("GRASS",20,8,0,true).is_empty(),"no spray at rest or unloaded contact")
	g=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g)
	await ticks(7)
	g.slow_enabled=false
	g.launch()
	await observe_frames(650)
	check(samples.has("GRASS") and samples.GRASS.frames>=10,"actual default tire rolls with continuous grassy contact ejecta")
	if g.state=="RUNNING":g._finish("RUN COMPLETE")
	g._cancel_auto_return("fixture");g.load_stage(0,true)
	await ticks(5)
	# Select an actual contiguous dirt patch from the same world material
	# query and test a physical roll across the slope. No texture override.
	var site:=Vector2(INF,INF)
	for x in range(12,80,2):
		for z in range(-43,44,2):
			if g.world.surface_kind(x,z)=="DIRT" and g.world.surface_kind(x+1.5,z)=="DIRT" and g.world.normal_at(x,z).y>.86:
				site=Vector2(x,z);break
		if site.is_finite():break
	check(site.is_finite(),"actual dirt/mud surface found in Irish map")
	g.launch();await ticks(2)
	var spec:Dictionary=g.effective_spec()
	g.tire.global_position=Vector3(site.x,CareerLaunchProfile.seated_y(g.world,site.x,site.y,spec,0),site.y)
	g.tire.rotation=Vector3.ZERO
	g.tire.linear_velocity=Vector3.RIGHT.slide(g.world.normal_at(site.x,site.y)).normalized()*8
	g.tire.angular_velocity=Vector3(0,0,-CareerLaunchProfile.launch_spin(8,spec.radius))
	await observe_frames(110)
	check(samples.has("DIRT") and samples.DIRT.frames>5,"actual material-specific dirt/mud ejecta while solver rolls")
	for k in samples:
		check(samples[k].valid and samples[k].positive_patch_frames>0,"actual "+k+" contact patches and backward world-space ejecta")
	print("TERRAIN SPRAY REAL ",JSON.stringify(samples))
	if g.state=="RUNNING":
		g.tire.global_position+=Vector3.UP*5
		g.tire.linear_velocity=Vector3(2,0,0)
		await ticks(5)
		check(not g.terrain_fx.live,"airborne tire immediately stops ground emission")
		g._toggle_pause()
		check(not g.terrain_fx.live,"manual pause stops ground emitter")
		g._toggle_pause()
		g._finish("RUN COMPLETE")
	check(not g.terrain_fx.live,"result stops sustained emission")
	# Existing regression's real Caldera fixed-rock approach in legacy scene.
	# This only probes hard rock, not lava/snow environmental VFX.
	root.remove_child(g);g.queue_free()
	await ticks(5)
	g=load("res://scenes/descent.tscn").instantiate();root.add_child(g)
	await ticks(5);g.load_stage(3,true);await ticks(4)
	var rock:StaticBody3D=g.get_tree().get_nodes_in_group("terrain_obstacle")[0]
	g.power_slider.value=8;g.launch();await ticks(2)
	g.tire.position=rock.position+Vector3(-1.5,3.8,0)
	g.last_position=g.tire.position
	g.tire.linear_velocity=Vector3(4.5,-10,0)
	g.tire.angular_velocity=Vector3(0,0,-25)
	await ticks(100)
	check(g.fixed_hit_count>0 and g.terrain_fx.last_rock_time>=0,"actual boulder deflection emits art-only rubber flecks")
	print("TERRAIN FX QA %d assertions, %d failures"%[checks,failures])
	quit(1 if failures>0 else 0)
