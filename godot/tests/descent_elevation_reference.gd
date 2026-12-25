extends SceneTree
## Real-reference heightfield verify: source metadata/variation, mesh/solid
## sampling agreement, intact terrain bounds and water levels, and seamless
## scenic continuation. The existing suites exercise complete scored runs.
var tests:=0
var failures:=0
func _initialize()->void: call_deferred("run")
func check(ok:bool,label:String)->void:
	tests+=1
	if not ok: failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func run()->void:
	for stage in range(6):
		var world:=MountainWorld.new()
		root.add_child(world)
		world.build(stage,false)
		await physics_frame
		await physics_frame
		var field:Resource=world._elevation_reference()
		if stage!=3:
			check(field!=null and field.elevation.size()==489*353 and field.source_name.contains("Copernicus"),"stage %d licensed source field embedded"%stage)
			var a:float=field.sample(31.3,-52.7)
			var b:float=field.sample(31.3,52.7)
			check(is_finite(a) and is_finite(b) and absf(a-b)>0.1,"stage %d natural asymmetric source cross-section"%stage)
			if stage==0:
				var different:=false
				for x in [20.0,45.0,70.0,110.0]:
					different=different or absf(world._reference_cross_relief(x,-40)-world._reference_cross_relief(x,40))>0.3
				check(different,"stage %d genuine non-repeated physical lateral variation"%stage)
		else:
			check(field==null,"Caldera authored volcanic relief kept")
		var matched:=true
		for p in [Vector2(-20.9,-51.2),Vector2(37.8,56.9),Vector2(75.4,-67.1),Vector2(131.2,75.2)]:
			var q:=PhysicsRayQueryParameters3D.create(Vector3(p.x,500,p.y),Vector3(p.x,-250,p.y),1)
			var result:=world.get_world_3d().direct_space_state.intersect_ray(q)
			if result.is_empty(): matched=false
			else:
				matched=matched and result.collider==world.surface and absf(float(result.position.y)-world._lake_ground_height(p.x,p.y))<0.03
		check(matched,"stage %d visible terrain triangle equals actual collision height"%stage)
		var seamless:=true
		for x in [0.0,70.0,200.0]:
			for z in [-120.0,120.0]:
				var at:=world.height(x,z)
				seamless=seamless and absf(at-world._distant_height(x,z))<0.001
		check(seamless,"stage %d scenic and physical edge elevations coincide"%stage)
		check(not world.outside_map(Vector3(15,10,110)) and world.outside_map(Vector3(15,10,123)),"stage %d open-map boundary unchanged"%stage)
		if stage==4:
			for i in MountainWorld.TARN_SITES.size():
				var site:Dictionary=MountainWorld.TARN_SITES[i]
				check(world.water_site_at(site.center.x,site.center.y)==i and is_equal_approx(world.water_surface_at(site.center.x,site.center.y),site.level),"original Swiss tarn %d water level and bed"%i)
		world.queue_free()
		await process_frame
	print("ELEVATION REFERENCE QA %d assertions, %d failures"%[tests,failures])
	quit(failures)
