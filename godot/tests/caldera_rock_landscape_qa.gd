extends SceneTree
# Actual Jolt ray tests against the visible scanned rock meshes, not a
# rendered-only screenshot or manually constructed collision placeholder.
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
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g);await ticks(4)
	for i in 6:g.career.progress.clean_stars[i]=2 if i<3 else 0
	check(g._career_set_stage(3,CareerProgress.Mode.CAREER),"legal Caldera career stage")
	await ticks(6)
	var field:CalderaRockLandscape=g.world.caldera_rock_landscape
	check(is_instance_valid(field),"actual volcanic landscape inserted in live world")
	if not is_instance_valid(field):quit(1);return
	var m:=field.snapshot()
	print("CALDERA SCAN ROCKS ",JSON.stringify(m))
	check(m.solid_count>=25 and m.solid_count<=field.MAX_SOLID,"substantial bounded physical outcrop population")
	check(m.near>=15 and m.mid>=5,"actual crater and mid-flank geometry")
	check(m.triangles<=field.MAX_TRIANGLES,"bounded actual matching collision tri budget")
	check(m.mean_exposed_sample_ratio>=.48 and m.mean_exposed_sample_ratio<=.80,"actual transformed scan sample exposure near terrain surface")
	check(field.placements.all(func(d):return d.embedded_ratio>=.15 and d.exposed_ratio>=.30),"every rock intersects supporting terrain rather than floating or buried")
	check(field.meshes.all(func(mesh):return is_instance_valid(mesh)),"all five actual scanned mesh types available")
	var variants:Dictionary={}
	var matches:=0
	var safe:=0
	var rays:=0
	var scanned_pbr:=0
	for d in field.placements:
		var body:StaticBody3D=d.body
		var visual:MeshInstance3D=d.visual
		var shape:CollisionShape3D=d.shape
		var scale:float=d.factor
		var original:PackedVector3Array=visual.mesh.get_faces()
		var physical:PackedVector3Array=(shape.shape as ConcavePolygonShape3D).get_faces()
		var eq:=physical.size()==original.size() and visual.position.is_equal_approx(shape.position) and visual.scale.is_equal_approx(Vector3.ONE*scale)
		if eq and not physical.is_empty():
			for j in [0,physical.size()/2,physical.size()-1]:
				eq=eq and physical[j].is_equal_approx(original[j]*scale)
		if eq:matches+=1
		var p:Vector2=d.p
		if not g.world.regional_profile.is_lava(p.x,p.y) and p.distance_to(Vector2(-12,0))>6.5:safe+=1
		variants[d.sku]=true
		var material:BaseMaterial3D=visual.material_override
		if d.sku<3 and material is StandardMaterial3D and material.albedo_texture!=null and material.normal_enabled and material.normal_texture!=null and material.roughness_texture!=null and material.ao_enabled and material.ao_texture!=null:
			scanned_pbr+=1
		if rays<12:
			# Query a real exposed triangle through its actual world position.
			# Backface triangle flag and exact face geometry make this valid
			# without assumptions on scan shape or orientation.
			for i in range(0,physical.size()-2,57):
				var a:Vector3=shape.global_transform*physical[i]
				var b:Vector3=shape.global_transform*physical[i+1]
				var c:Vector3=shape.global_transform*physical[i+2]
				var mid:Vector3=(a+b+c)/3.0
				if mid.y<g.world.surface_fx_height(mid.x,mid.z)+.55:continue
				var n:Vector3=(b-a).cross(c-a).normalized()
				if n.length()<.5:continue
				var query:=PhysicsRayQueryParameters3D.create(mid+n*.16,mid-n*.16,1)
				query.hit_back_faces=true
				var hit:=root.world_3d.direct_space_state.intersect_ray(query)
				if not hit.is_empty() and hit.collider==body:
					rays+=1;break
	check(matches==m.solid_count,"every substantial outcrop collider matches actual scan vertex and scale")
	check(safe==m.solid_count,"solid outcrops excluded from active lava and immediate crown")
	check(variants.size()>=4,"diverse actual scan geometry")
	check(scanned_pbr>=10,"actual scanned color/normal/packed roughness/AO bindings (%d)"%scanned_pbr)
	check(rays>=5,"actual Jolt hits on exposed scanned rock triangle surfaces (%d)"%rays)
	check(m.vents>=3 and field.vent_points.all(func(p):return g.world.regional_profile.is_lava(p.x,p.z)),"local fumarole vents on actual SDF lava")
	g._select_tire(5);g.slow_enabled=false;g.aim_slider.value=90.0;g.power_slider.value=g.power_slider.max_value
	g.launch();await ticks(30)
	check(g.state=="RUNNING" and g.tire.position.x> -10.0,"ordinary inward real launch preserved")
	for i in 1800:
		await physics_frame
		if g.state!="RUNNING" or g.heat>.12:break
	check(g.heat>.12 and g.total_path>50.0,"actual inward lava impact remains accessible")
	print("CALDERA GEOLOGY REAL RUN pos=",LabTrace.vec(g.tire.position)," path=",g.total_path," heat=",g.heat)
	print("CALDERA GEOLOGY QA %d assertions, %d failures"%[checks,failures])
	quit(1 if failures else 0)
