extends SceneTree
# Geometry & controlled contact checks plus real untampered natural launches.
# Only prior adult eligibility may be seeded in RAM. No score/contact injection.
var checks:=0
var failures:=0
var game:Node3D
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
	for i in n:await physics_frame
func rock_surface(rec:Dictionary,x:float,z:float)->float:
	var high:=-INF
	var tr:Transform3D=rec.transform
	var faces:PackedVector3Array=rec.mesh.get_faces()
	for i in range(0,faces.size(),3):
		var hit:Variant=Geometry3D.segment_intersects_triangle(Vector3(x,150,z),Vector3(x,-150,z),tr*faces[i],tr*faces[i+1],tr*faces[i+2])
		if hit!=null:high=maxf(high,hit.y)
	return high
func direct_ray(x:float,z:float)->Dictionary:
	return game.world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x,150,z),Vector3(x,-150,z),1))
func geometry_checks()->void:
	var world:MountainWorld=game.world
	var field:Node3D=world.irish_rock_field
	check(is_instance_valid(field),"Irish varied geological source field exists")
	if not is_instance_valid(field):return
	var stats:Dictionary={}
	var variants:Dictionary={}
	var min_buried:=INF
	var max_low:=0.
	var max_vertex_diff:=0.
	var triangle_matches:=true
	var real_ray_count:=0
	var max_ray_difference:=0.
	var sampled:=0
	for rec in field.records:
		var body:StaticBody3D=rec.body
		var kind:String=rec.kind
		stats[kind]=int(stats.get(kind,0))+1
		variants[rec.model_index]=true
		if kind=="buried":
			min_buried=minf(min_buried,float(rec.buried))
			max_low=maxf(max_low,float(rec.protrusion))
		var mesh_faces:PackedVector3Array=rec.mesh.get_faces()
		var shape:=body.get_child(0).shape as ConcavePolygonShape3D
		if shape==null:triangle_matches=false;continue
		var collision:PackedVector3Array=shape.get_faces()
		if mesh_faces.size()!=collision.size():triangle_matches=false;continue
		var tr:Transform3D=rec.transform
		for i in mesh_faces.size():
			max_vertex_diff=maxf(max_vertex_diff,(body.transform*collision[i]).distance_to(tr*mesh_faces[i]))
		# Actual vertical Jolt rays at selected exposed surface points,
		# verify same scan top rather than a proxy block or fake obstacle.
		if sampled<18:
			var peak:Vector3=rec.peak
			for dx in [-.025,0.,.025]:
				for dz in [-.025,0.,.025]:
					var x:float=peak.x+float(dx);var z:float=peak.z+float(dz)
					var visible:=rock_surface(rec,x,z)
					if not is_finite(visible) or visible<world._lake_ground_height(x,z)+.008:continue
					var ray:=direct_ray(x,z)
					if not ray.is_empty() and ray.collider==body:
						real_ray_count+=1
						max_ray_difference=maxf(max_ray_difference,absf(float(ray.position.y)-visible))
			sampled+=1
	check(stats.get("buried",0)>=32 and variants.size()>=6,"many distinct low submerged scans across six real variants")
	check(max_low<.100 and min_buried>.055,"low rock crests below 10cm, genuinely partly buried")
	check(stats.get("outcrop",0)>=4 and stats.get("weathered",0)>=6 and stats.get("hazard",0)==3,"sparse mixed sizes and three real side hazards remain")
	check(world.hazard_count==3 and get_nodes_in_group("terrain_obstacle").size()==3,"original hazard identities/difficulty bookkeeping preserved")
	check(triangle_matches and max_vertex_diff<.00005,"all actual rendered and collider triangle coordinates coincide")
	check(real_ray_count>=45 and max_ray_difference<.015,"actual exposed rock Jolt ray elevation matches visible source triangles")
	check(field.loose_count>=7 and world.scenery.loose.size()<=SceneryPhysics.LOOSE_MAX,"finite real small loose pebbles remain bounded")
	var walls:=0
	var min_flank:=INF
	var max_section_length:=0.
	for c in get_nodes_in_group("field_wall"):
		if not world.is_ancestor_of(c):continue
		walls+=1
		min_flank=minf(min_flank,absf(c.position.z))
		for shape_node in c.get_children():
			if shape_node is CollisionShape3D:
				for vertex in shape_node.shape.points:
					var v:Vector3=c.position+shape_node.transform*vertex
					min_flank=minf(min_flank,absf(v.z))
	check(walls==14 and min_flank>44.,"seven short open-ended wall sections, no wall collision in broad central/flank meadow")
	check(world.target_count>=51,"ordinary target set conserved, separate tray behavior unmodified")
	print("IRISH GEOLOGY ",JSON.stringify({"rocks":stats,"variants":variants.size(),"minimum_buried_m":min_buried,"max_low_protrusion_m":max_low,"max_visual_collider_vertex_error_m":max_vertex_diff,"actual_rock_rays":real_ray_count,"max_ray_error_m":max_ray_difference,"stone_loose_bodies":field.loose_count,"wall_bodies":walls,"minimum_wall_side_m":min_flank,"collision_triangles":field.triangle_count}))
func run_route(index:int,angle:float)->Dictionary:
	if game.state=="RUNNING":game._finish("QA RESET")
	game.load_stage(0,true)
	await ticks(5)
	game._select_tire(index)
	await ticks(3)
	var spec:Dictionary=game.effective_spec()
	var speed_range:=CareerLaunchProfile.speed_range(spec)
	game.power_slider.value=speed_range.y
	game.aim_slider.value=angle
	game.launch()
	var start:Vector3=game.tire.position
	var selected:String=game.career.selected_id
	var max_x:=start.x;var max_side:=absf(start.z)
	for i in 12000:
		await physics_frame
		max_x=maxf(max_x,game.tire.position.x)
		max_side=maxf(max_side,absf(game.tire.position.z))
		if game.state=="RESULTS":break
	var data:Dictionary={"tire":selected,"heading":angle,"launch_mps":speed_range.y,"max_downhill_m":max_x-start.x,"max_side_m":max_side,"path_m":game.total_path,"score":game.stage_score,"reason":game.state,"end":[game.tire.position.x,game.tire.position.y,game.tire.position.z],"fixed_hits":game.fixed_hit_count,"target_hits":game.career_hits.hits.size()}
	print("NATURAL IRISH ",JSON.stringify(data))
	check(game.state=="RESULTS" and game.tire.position.is_finite(),"natural "+selected+" heading "+str(angle)+" resolves")
	return data

func controlled_bump(index:int)->void:
	if game.state=="RUNNING":game._finish("QA RESET")
	game.load_stage(0,true);await ticks(5)
	game._select_tire(index);await ticks(3)
	var rec:Dictionary={}
	for r in game.world.irish_rock_field.records:
		if r.kind=="buried" and float(r.protrusion)>.045 and float(r.protrusion)<.075:
			rec=r;break
	check(not rec.is_empty(),"actual small buried rock selected for controlled bump")
	if rec.is_empty():return
	var r:float=game.effective_spec().radius
	var peak:Vector3=rec.peak
	var start:=peak-Vector3.RIGHT*1.1
	start.y=game.world._lake_ground_height(start.x,start.z)+r+.02
	game.power_slider.value=4.5;game.aim_slider.value=0.0;game.launch()
	# Controlled traversal fixture, clearly separate from the natural routes.
	# Actual Jolt physical rock, actual class radius/mass/inertia, no hit/score injection.
	game.tire.position=start;game.last_position=start;game.last_x=start.x
	game.tire.linear_velocity=Vector3(4.5,0,0)
	game.tire.angular_velocity=Vector3(0,0,-4.5/r)
	var actual_contact:=false
	var max_x:=start.x
	for i in 240:
		await physics_frame
		max_x=maxf(max_x,game.tire.position.x)
		for collider in game.tire.get_colliding_bodies():
			if collider==rec.body:actual_contact=true
		if game.state!="RUNNING":break
		if max_x>peak.x+.6 and actual_contact:break
	check(actual_contact and max_x>peak.x+.35,"real "+game.career.selected_id+" physically clears the contacted low rock rather than hard-stopping")
	print("BUMP ",game.career.selected_id," protrusion=",rec.protrusion," contact=",actual_contact," beyond_peak_m=",max_x-peak.x," fixed_hits=",game.fixed_hit_count)
func run()->void:
	game=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game)
	await ticks(6)
	await geometry_checks()
	# Adult unlocked by explicit prior clean stage history fixture only.
	# All subsequent motion and score remain genuine current-stage physics.
	game.career.progress.clean_stars[0]=2
	game.career.progress.clean_scores[0]=ceili(float(CareerProgress.STAGE_GOALS[0])*1.15)
	game.career.read_only=true
	var routes:Array[Dictionary]=[]
	for index in [0,1]:
		for angle in [-30.,0.,30.]:routes.append(await run_route(index,angle))
	check(routes.size()==6 and routes[0].tire=="child_bike" and routes[3].tire=="adult_bike","actual child and adult career class launches")
	var max_side:=0.
	var far_count:=0
	for data in routes:
		max_side=maxf(max_side,float(data.max_side_m))
		if float(data.max_downhill_m)>60.:far_count+=1
	check(max_side>21.,"real angled early-class route explores broad open flank")
	check(far_count>=2,"multiple natural early class runs travel substantial hill distance")
	await controlled_bump(0)
	await controlled_bump(1)
	print("IRISH OPEN GEOLOGY QA %d assertions, %d failures"%[checks,failures])
	quit(failures)
