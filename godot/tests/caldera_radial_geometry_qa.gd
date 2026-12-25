extends SceneTree
# Geometry and actual Jolt raycast seams. No simulated full-run claim.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	var profile:=CalderaRadialRegion.new()
	profile.configure()
	check(profile.radial_launch and profile.dimensions()==Vector2(4480,4480),"actual radial metre-scale bounds")
	check(profile.coarse_spacing_m==32,"bounded radial distant draw mesh")
	var dense:bool="--caldera-dense" in OS.get_cmdline_user_args()
	check(profile.dense_geometry==dense and profile.fine_spacing_m==(1 if dense else 2),"explicit collision detail mode; default remains unchanged")
	if dense:
		var baseline:=CalderaRadialRegion.new()
		baseline.configure()
		baseline.dense_geometry=false
		baseline.fine_spacing_m=2
		check(is_equal_approx(profile.height(-12,0),baseline.height(-12,0)),"identical stable launch crown")
		check(is_equal_approx(profile.height(50,0),baseline.height(50,0)),"identical crater floor and pool")
		var changed:=0
		var biggest:=0.0
		for i in 41:
			var x:float=-240.0-i*3.14
			var z:float=46.5+i*2.7
			var delta:=absf(profile.height(x,z)-baseline.height(x,z))
			if delta>.001:changed+=1
			biggest=maxf(biggest,delta)
		check(changed>12 and biggest<=.24,"authored weathered basalt relief physically changes safe terrain but stays below24cm")
		print("CALDERA DENSE CHANGE samples=",changed," maximum_delta_m=",biggest)

	var start:=Vector3(-12,profile.height(-12,0),0)
	var crater:=Vector3(50,profile.height(50,0),0)
	check(start.y>crater.y+50.0,"actual crater-rim summit above floor")
	check(profile.is_lava(crater.x,crater.z) and not profile.is_lava(start.x,start.z),"crater pool hazard, safe rim")
	for i in 8:
		var theta:float=-PI*.5+TAU*i/8.0
		var p:=start+Vector3(cos(theta)*500,0,sin(theta)*500)
		check(profile.height(p.x,p.z)<start.y-65.0,"physical downhill surface in compass sector %d"%i)
		var dest:=profile.destination_positions()[i]
		check(profile.destination(dest)==i and not profile.outside(dest),"valid radial valley destination %d"%i)
	var terrain:=Node3D.new();root.add_child(terrain)
	var surface:=StaticBody3D.new();surface.collision_layer=1;terrain.add_child(surface)
	var stream:=RegionalTerrainStream.new();terrain.add_child(stream)
	stream.configure(terrain,profile,surface,null)
	for q in [Vector2(-12,0),Vector2(50,0),Vector2(-160,0),Vector2(0,-320),Vector2(160,318),Vector2(-1120,-640),Vector2(1440,1120),Vector2(-330.37,80.61),Vector2(-159.75,79.18),Vector2(-160.25,79.18),Vector2(-639.82,-479.77),Vector2(-640.18,-480.24)]:
		var h:=profile.collision_height(q.x,q.y)
		stream.sync(Vector3(q.x,h,q.y))
		await ticks(2)
		var ray:=PhysicsRayQueryParameters3D.create(Vector3(q.x,h+5,q.y),Vector3(q.x,h-5,q.y),1)
		var hit:=root.world_3d.direct_space_state.intersect_ray(ray)
		check(not hit.is_empty() and hit.collider==surface and absf(float(hit.position.y)-h)<.025,"true streamed Jolt ray height at "+str(q))
	check(stream.peak_fine<=(6 if dense else 10),"local collision residency bounded")
	if dense:
		check(stream.peak_collision_triangles<=307200,"six metre tile collision triangle cap")
		for tile in stream.fine.values():
			check(tile.shape.shape is HeightMapShape3D,"actual native metre heightmap collider")
	print("CALDERA STREAM METRICS ",JSON.stringify(stream.snapshot()))
	print("CALDERA RADIAL GEOMETRY QA %d assertions, %d failures"%[checks,failures])
	quit(1 if failures else 0)
