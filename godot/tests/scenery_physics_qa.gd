extends SceneTree
# Controlled local approach placements into real in-bounds landscape objects.
# No event/score injection; ordinary Jolt collision and game telemetry path.
var failures:=0
var checks:=0
var game:Node3D
func check(ok:bool,msg:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func _initialize()->void:call_deferred("run")
func steps(n:int)->void:
	for i in n:await physics_frame
func launch_at(point:Vector3,v:Vector3)->void:
	if game.state=="RUNNING":game._finish("QA RESET")
	game.prepare()
	await steps(3)
	game.power_slider.value=8.0
	game.launch()
	game.tire.position=point
	game.last_position=point
	game.last_x=point.x
	game.tire.linear_velocity=v
	game.tire.angular_velocity=Vector3.ZERO
func run()->void:
	game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	game.slow_enabled=false
	await steps(5)
	var scenery:SceneryPhysics=game.world.scenery
	var rocks:Array[StaticBody3D]=[]
	var trees:Array[StaticBody3D]=[]
	for b in scenery.fixed:
		if b.get_meta("scenery_kind")=="rock":rocks.append(b)
		elif b.get_meta("scenery_kind")=="tree":trees.append(b)
	check(rocks.size()>15 and trees.size()>15,"previously cosmetic reachable rocks and tree trunks now physical")
	check(scenery.loose.size()>0 and scenery.loose.size()<=SceneryPhysics.LOOSE_MAX,"finite massed loose rock budget")
	var rock:StaticBody3D=rocks.filter(func(b):return b.position.x<game.world.finish_x-20.0)[0]
	check(rock.get_child(0).shape is ConcavePolygonShape3D and rock.has_meta("rock_peak"),"Irish anchored rock is exact aligned render triangle scan shape")
	var exposed_peak:Vector3=rock.get_meta("rock_peak")
	await launch_at(exposed_peak+Vector3.UP*2.7,Vector3(0,-11,0))
	var rock_hit:=false
	var max_impulse:=0.0
	for i in 100:
		await physics_frame
		if game.last_impact_kind=="STONE IMPACT":
			rock_hit=true
			max_impulse=maxf(max_impulse,game.last_impulse)
		if game.state!="RUNNING":break
	check(rock_hit and max_impulse>1.0,"actual tire contact with previously decorative rock produces measured impulse")
	print("ROCK IMPULSE NS ",max_impulse)
	var tree:StaticBody3D=trees[0]
	var faces:PackedVector3Array=tree.get_child(0).shape.get_faces()
	var min_y:=INF
	for p in faces:min_y=minf(min_y,p.y)
	var sum:=Vector3.ZERO
	var n:=0
	for p in faces:
		if p.y<min_y+0.35:
			sum+=tree.transform*p
			n+=1
	var center:=sum/float(n)
	check(n>10 and tree.get_child(0).shape is ConcavePolygonShape3D,"actual trunk triangles exclude leaves")
	# Low horizontal approach positioned from source trunk coordinates.
	var start:=center-Vector3.RIGHT*1.65
	start.y=game.world.height(start.x,start.z)+0.5
	await launch_at(start,Vector3(10,0,0))
	var tree_hit:=false
	var tree_impulse:=0.0
	for i in 90:
		await physics_frame
		if game.last_impact_kind=="TREE TRUNK IMPACT":
			tree_hit=true
			tree_impulse=maxf(tree_impulse,game.last_impulse)
		if game.state!="RUNNING":break
	check(tree_hit and tree_impulse>1.0,"actual tire collides with real scanned trunk")
	print("TREE IMPULSE NS ",tree_impulse)
	var movable:=scenery.loose.filter(func(b):return b.position.x<game.world.finish_x-20.0)
	movable.sort_custom(func(a,b):return a.mass<b.mass)
	var loose:RigidBody3D=movable[0]
	var before:=loose.position
	var approach:=before+Vector3(-0.45,1.3,0)
	await launch_at(approach,Vector3(3.5,-8.0,0.0))
	var displacement:=0.0
	var loose_hit:=false
	for i in 150:
		await physics_frame
		displacement=maxf(displacement,loose.position.distance_to(before))
		if game.last_impact_kind=="STONE IMPACT":loose_hit=true
		if game.state!="RUNNING":break
	check(loose_hit and displacement>0.015,"loose stone receives real coupled motion")
	print("LOOSE kg ",loose.mass," motion m ",displacement)
	var snap:=scenery.snapshot()
	scenery.freeze_motion(true)
	check(loose.freeze,"pause/results freeze stone")
	scenery.restore(snap)
	check(loose.transform==snap[str(loose.name)],"replay snapshot restores physical stone transform")
	scenery.freeze_motion(false)
	check(not loose.freeze,"continue resumes physical stones")
	print("SCENERY QA ",checks," checks, ",failures," failures. rocks ",rocks.size()," trees ",trees.size()," loose ",scenery.loose.size())
	quit(1 if failures>0 else 0)
