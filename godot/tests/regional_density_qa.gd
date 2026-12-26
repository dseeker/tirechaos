extends SceneTree
# Real Jolt terrain collision, no decorations or scoring. Profile detail is
# deliberately authored, rather than a claim about survey source resolution.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func frames(n:int)->void:
	for i in n:await physics_frame
func check_profile(profile:RegionalTerrainScale,label:String)->void:
	var old_height:=profile.height(122.5,35.8)
	var old_spacing:=profile.fine_spacing_m
	profile.enable_dense_geometry()
	check(old_spacing==2 and profile.fine_spacing_m==1,label+" explicit 1m opt-in, default2m")
	check(absf(profile.height(122.5,35.8)-old_height)>.00001,label+" actual authored height changed, not interpolation claim")
	var world:=Node3D.new()
	root.add_child(world)
	var body:=StaticBody3D.new()
	body.collision_layer=1
	body.collision_mask=4
	world.add_child(body)
	var stream:=RegionalTerrainStream.new()
	world.add_child(stream)
	stream.configure(world,profile,body,ShaderMaterial.new())
	await frames(2)
	for point in [Vector2(-1.3,1.7),Vector2(.1,-.1),Vector2(158.9,159.1),Vector2(160.1,160.2),Vector2(320.1,-160.3),Vector2(479.6,320.4)]:
		var place:=Vector3(point.x,profile.height(point.x,point.y),point.y)
		stream.sync(place,Vector3(24,0,-13))
		await frames(2)
		for delta in [Vector2.ZERO,Vector2(.13,.21),Vector2(-.18,-.07),Vector2(.47,-.39)]:
			var q:Vector2=point+delta
			var h:=profile.collision_height(q.x,q.y)
			var ray:=PhysicsRayQueryParameters3D.create(Vector3(q.x,h+100,q.y),Vector3(q.x,h-100,q.y),1)
			var hit:=world.get_world_3d().direct_space_state.intersect_ray(ray)
			check(not hit.is_empty() and absf(float(hit.get("position",Vector3.INF).y)-h)<.015,label+" exact real 1m Jolt sample "+str(q))
		var triangle_count:=0
		for data in stream.fine.values():
			var shape:HeightMapShape3D=data.shape.shape
			check(shape.map_width==161 and shape.map_depth==161 and shape.map_data.size()==25921,label+" exact physical 161x161 height posts")
			triangle_count+=(shape.map_width-1)*(shape.map_depth-1)*2
		check(triangle_count==stream.fine.size()*51200 and stream.fine.size()<=6,label+" no skirt collision; measured bounded "+str(triangle_count)+" tris")
	check(stream.peak_fine<=6 and stream.peak_collision_triangles<=307200,label+" measured final budget")
	print("DENSE PROFILE ",label," ",JSON.stringify(stream.snapshot()))
	root.remove_child(world)
	world.queue_free()
	await frames(3)
func run()->void:
	var radial:=DolomiteRadialTerrain.new()
	radial.configure()
	await check_profile(radial,"Dolomite radial")
	var high:=RegionalTerrainScale.new()
	high.configure(1)
	await check_profile(high,"Highland")
	var irish:=IrishRegionalTerrain.new()
	irish.configure()
	await check_profile(irish,"Irish")
	print("REGIONAL DENSITY QA ",checks," checks, ",failures," failures.")
	quit(1 if failures>0 else 0)
