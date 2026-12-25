extends SceneTree
# Natural releases first; staged probes explicitly separate local impact
# conditions from full summit simulation.
var game: Node3D
var assertions:=0
var failures:=0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	assertions+=1
	if not ok: failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func ticks(n: int) -> void:
	for i in n: await physics_frame
func launch_stage(b: int,power:float,aim:float,index:int=0) -> void:
	game.load_stage(b,true)
	await ticks(3)
	game._select_tire(index)
	game.power_slider.value=power
	game.aim_slider.value=aim
	game.launch()
	await ticks(2)
func run() -> void:
	game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	game.practice_mode=true
	await ticks(3)
	await launch_stage(4,12.0,0.0,0)
	var world: MountainWorld=game.world
	check(world.TARN_SITES.size()==4 and world.lake_materials.size()==4,"four individually rendered shallow meltwater sites")
	var levels: Array[float]=[]
	for i in world.TARN_SITES.size():
		var site: Dictionary=world.TARN_SITES[i]
		var center: Vector2=site.center
		var level:=world.water_surface_at(center.x,center.y)
		levels.append(level)
		check(world.water_site_at(center.x,center.y)==i and level>world.height(center.x,center.y),"site %d submerged terrain bed at its own level"%i)
	check(levels[0]>levels[1] and levels[1]>levels[2] and levels[2]>levels[3],"ponds occupy separate mountain elevations")
	check(world.water_site_at(62,0)==-1 and world.water_site_at(98,0)==-1 and world.water_site_at(158,0)==-1,"dry downhill stretches separate all central ponds")
	check(world.finish_x>float(world.TARN_SITES[3].center.x)+float(world.TARN_SITES[3].radii.x)+10.0,"finish is beyond the lower pond")
	var furthest:=0.0
	var max_after_first:=-100.0
	var first_water_x:=-100.0
	var visits: Dictionary={}
	var bounce_seen:=false
	var exit_seen:=false
	var camera_water_seen:=false
	for i in 11500:
		await physics_frame
		var p:Vector3=game.tire.position
		furthest=maxf(furthest,p.x)
		if game.water_entries>0 and first_water_x<-99.0: first_water_x=p.x
		if first_water_x>-99.0: max_after_first=maxf(max_after_first,p.x)
		if game.active_water_site>=0: visits[game.active_water_site]=true
		if game.water_skips>0 and game.tire.linear_velocity.y>1.0: bounce_seen=true
		if visits.size()>0 and not game.in_water and game.active_water_site<0: exit_seen=true
		if game.camera.water_shot and game.camera.shot==DescentCamera.Shot.HERO: camera_water_seen=true
		if game.state=="RESULTS": break
	print("SWISS NORMAL distance ",game.distance," max speed ",game.top_speed," water entries ",game.water_entries," skips ",game.water_skips," sites ",visits.keys()," first entry x ",first_water_x," furthest x ",furthest," end ",game.tire.position)
	check(game.state=="RESULTS","natural Swiss run terminates")
	check(game.water_entries>1 and visits.has(0) and visits.has(1),"natural Swiss summit run reaches separate upper and middle ponds")
	check(bounce_seen and exit_seen and game.water_skips>0,"natural skips create upward velocity and genuine dry exits")
	check(max_after_first-first_water_x>60.0,"natural run continues far downhill after water contact")
	var replay_score:int=game.stage_score
	var saved_lake:Dictionary=game.world.lake_snapshot()
	game.start_replay()
	var replay_has_water:=false
	for sample in game.replay_samples:
		if sample.has("lake") and sample.lake.impacts.size()>0:
			game._apply_frame(sample)
			replay_has_water=game.world.lake_impacts.size()>0 and game.world.lake_render_clock==float(sample.lake.clock)
			break
	check(replay_has_water and game.stage_score==replay_score,"recorded replay restores original water rings without changing score")
	game._play_replay(999.0)
	check(game.world.lake_render_clock==float(saved_lake.clock) and game.stage_score==replay_score,"water replay restores result-state clock and score")
	# Show a second natural release can actually finish beyond the basin.
	# Open geology can deflect some releases to dry branches; test a small
	# set of valid user inputs instead of teleporting to a desired route.
	var reached_all:bool=visits.has(0) and visits.has(1) and visits.has(3) and furthest>=world.finish_x-.1 and world.reached_valley(game.tire.position) and game.state=="RESULTS" and not game.run_failed
	# Natural route sweep on the integrated visual/animation build found the
	# 13 m/s straight Monster release reaches all three central ponds and
	# actually enters the finish valley. Retain every original launch too;
	# the tighter nearby headings sample the continuous player input space.
	for input in [[14.0,0.0,1],[14.0,-1.0,1],[14.0,1.0,1],[13.0,0.0,1],[8.0,2.0,0],[12.0,2.0,1],[12.0,0.0,0]]:
		if reached_all: break
		await launch_stage(4,input[0],input[1],input[2])
		var max_x:float=-20.0
		for j in 11500:
			await physics_frame
			max_x=maxf(max_x,game.tire.position.x)
			if game.state=="RESULTS":break
		reached_all=game.visited_water_sites.has(0) and game.visited_water_sites.has(1) and game.visited_water_sites.has(3) and max_x>=game.world.finish_x-.1 and game.world.reached_valley(game.tire.position) and game.state=="RESULTS" and not game.run_failed
		print("SWISS ALTERNATE RELEASE ",input," ponds ",game.visited_water_sites.keys()," skips ",game.water_skips," max x ",max_x," valley finish ",reached_all)
	check(reached_all,"at least one natural wide-world release visits all three central ponds and reaches finish beyond them")
	check(camera_water_seen,"director sees a real water impact side shot")
	# At each elevation stage one genuine crossing locally, with no scoring or
	# contact flags injected. Previous contact history never carries between runs.
	for site_index in [0,1,2,3]:
		await launch_stage(4,8.0,0.0,0)
		var site: Dictionary=game.world.TARN_SITES[site_index]
		var c:Vector2=site.center
		game.tire.position=Vector3(c.x-2.0,float(site.level)+0.75,c.y)
		game.tire.linear_velocity=Vector3(14,-2,0)
		game.tire.angular_velocity=Vector3(0,0,-28)
		for j in 240:
			await physics_frame
			if game.visited_water_sites.has(site_index): break
		check(game.visited_water_sites.has(site_index) and game.water_skips>0,"real local skip at pond %d"%site_index)
		check(game.stage_score>=200 and game.world.lake_impacts.size()>0,"style score and visual ripple produced from pond %d contact"%site_index)
	# Natural Everest, no position changes. Director should reveal a cliff and
	# hold a finite view aimed at the tire instead of losing it.
	await launch_stage(5,14.0,0.0,1)
	var aerial_seen:=false
	var following_frames:=0
	var framed_frames:=0
	var cam_finite:=true
	var min_camera_clearance:=999.0
	var max_drop:=0.0
	for i in 11500:
		await physics_frame
		var p:Vector3=game.tire.position
		var clearance:float=p.y-game.world.height(p.x,p.z)
		max_drop=maxf(max_drop,clearance)
		if clearance>2.8 and game.tire.linear_velocity.length()>13.0 and game.camera.shot==DescentCamera.Shot.DRONE:
			aerial_seen=true
			following_frames+=1
			if game.camera.is_position_in_frustum(p): framed_frames+=1
		var cp:Vector3=game.camera.position
		cam_finite=cam_finite and cp.is_finite() and game.camera.basis.is_finite()
		min_camera_clearance=minf(min_camera_clearance,cp.y-game.world.height(cp.x,cp.z))
		if game.state=="RESULTS": break
	print("EVEREST NORMAL max speed ",game.top_speed," jumps ",game.jumps," path length ",game.total_path," max clearance ",max_drop," drone frames ",following_frames," framed ",framed_frames," camera min clearance ",min_camera_clearance)
	check(game.state=="RESULTS" and game.top_speed>20 and game.total_path>120 and game.distance>60 and game.jumps>0,"natural Everest extreme run completes with substantial physical path including lateral travel")
	check(aerial_seen and following_frames>12,"automatic wide cliff reveal holds for genuine high-speed airtime")
	check(framed_frames>=following_frames*.95,"director keeps tire within viewport through aerial reveal")
	check(cam_finite and min_camera_clearance>=.60,"camera stays finite and above mountain surface")
	print("ALPINE WATER QA %d assertions, %d failures"%[assertions,failures])
	quit(1 if failures>0 else 0)
