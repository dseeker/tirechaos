extends SceneTree
var game: Node3D
var assertions:=0
var failures:=0
func _initialize() -> void: call_deferred("run")
func check(ok:bool,label:String) -> void:
	assertions+=1
	if not ok: failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int) -> void:
	for i in n: await physics_frame
func run() -> void:
	for spec in TireSpec.SPECS:
		var mesh:=TireMesh.build_carcass(spec.radius,spec.width,spec.tread)
		var data:=mesh.surface_get_arrays(0)
		var verts: PackedVector3Array=data[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array=data[Mesh.ARRAY_NORMAL]
		var colors: PackedColorArray=data[Mesh.ARRAY_COLOR]
		var ids: PackedInt32Array=data[Mesh.ARRAY_INDEX]
		var edges: Dictionary={}
		var interior_count:=0
		var central_clearance:=1e6
		var inward:=true
		for i in verts.size():
			var p:=verts[i]
			if absf(p.z)<0.02: central_clearance=minf(central_clearance,Vector2(p.x,p.y).length())
			if colors[i].b>0.9 and absf(p.z)<0.02:
				interior_count+=1
				inward=inward and normals[i].dot(Vector3(p.x,p.y,0))<0.0
		for i in range(0,ids.size(),3):
			for j in 3:
				var a:=ids[i+j]
				var b:=ids[i+(j+1)%3]
				var edge:=Vector2i(mini(a,b),maxi(a,b))
				edges[edge]=edges.get(edge,0)+1
		check(edges.values().all(func(n):return n==2),"watertight rubber shell "+spec.name)
		check(central_clearance>spec.radius*0.90 and interior_count>0 and inward,"open interior with inward liner "+spec.name)
	game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	await ticks(6)
	var targets: Array=game.world.targets.get_children()
	var separation:=1000.0
	var species: Dictionary={}
	for i in targets.size():
		var a: DescentTarget=targets[i]
		if a.kind>=3:
			species[a.kind]=true
			check(is_instance_valid(a.animal_animation),"real imported rig "+a.target_id)
		for j in range(i+1,targets.size()): separation=minf(separation,a.position.distance_to(targets[j].position))
	check(separation>4.0,"sparse targets with no triplet packing")
	check(species.size()>=4,"diverse farm and woodland species")
	game.power_slider.value=8
	game.launch()
	await ticks(180)
	check(game.world.trail.run_count>0,"rolling actual terrain contact writes tread marks")
	var gentle:float=game.world.trail.run_peak
	var world: MountainWorld=game.world
	# Staged local fall, real Jolt collision; no direct track or score injection.
	var x:=10.0
	var z:=18.0
	game.tire.position=Vector3(x,world.height(x,z)+6,z)
	game.tire.linear_velocity=Vector3(3,-12,0)
	game.tire.angular_velocity=Vector3(0,0,-12)
	var before:int=world.trail.run_count
	await ticks(8)
	check(world.trail.run_count==before,"no floating track during airborne interval")
	await ticks(100)
	check(world.trail.run_count>before,"landing creates physical-contact imprint")
	check(world.trail.run_peak>gentle,"hard landing creates stronger imprint")
	print("TRACK QA gentle %.3f hard %.3f count %d"%[gentle,world.trail.run_peak,world.trail.run_count])
	print("CARCASS QA %d assertions, %d failures"%[assertions,failures])
	quit(1 if failures>0 else 0)
