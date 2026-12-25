extends SceneTree
const R=preload("res://scripts/career_runtime.gd")
var checks:=0
var bad:=0
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:bad+=1
	print(("PASS " if ok else "FAIL ")+msg)
func _initialize()->void:call_deferred("run")
func run()->void:
	var signatures:Dictionary={}
	for region in 6:
		for id in RegionalTargetCatalog.ids(region):
			var parts:=RegionalTargetCatalog.build(id)
			var sig:=""
			var mass:=0.0
			var valid_parts:=true
			for part in parts:
				mass+=part.mass
				valid_parts=valid_parts and part.mass>0 and part.shape!=null and part.mesh!=null and part.material!=null and part.transform.origin.is_finite()
				sig+=str(part.mesh.get_aabb())+str(part.transform)+str(part.scale)
			check(parts.size()>=2 and valid_parts and mass>0 and is_finite(mass) and absf(mass-RegionalTargetCatalog.ASSEMBLED_KG[id])<.001 and not signatures.has(sig),"%s: %d authored parts, %.2f kg and unique geometry"%[id,parts.size(),mass])
			signatures[sig]=id
	check(signatures.size()==102,"102 unique assembled geometry signatures, not palette swaps")
	var globally_placed:Dictionary={}
	for region in 6:
		var w:=MountainWorld.new()
		root.add_child(w)
		w.build(region,false)
		var seen:Dictionary={}
		var matched:=true
		for t in w.targets.get_children():
			if t is DescentTarget and not t.prop_catalog_id.is_empty():
				seen[t.prop_catalog_id]=true
				globally_placed[t.prop_catalog_id]=true
				var shapes:=0
				var visuals:=0
				for c in t.get_children():
					if c is CollisionShape3D:shapes+=1;matched=matched and c.shape!=null
					if c is MeshInstance3D:visuals+=1
				matched=matched and shapes==visuals and shapes==t.prop_pieces.size()
		check(seen.size()==RegionalTargetCatalog.ids(region).size() and matched and w.target_count>=51 and w.target_count<=60,"Biome%d actual %d sparse placements, %d distinct new recipes, matched mesh/hulls"%[region,w.target_count,seen.size()])
		root.remove_child(w)
		w.queue_free()
		await physics_frame
	check(globally_placed.size()==102,"all 102 actual placed regional target types across maps")
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g)
	for i in 3:await physics_frame
	var p:R.Progress=g.career.progress
	p.clean_stars=[3,3,3,3,3,3]
	p.mastery_stars=[3,3,3,3,3,3]
	g._career_set_stage(0,R.Progress.Mode.MASTERY)
	g._select_tire(9)
	g.slow_enabled=false
	g.launch()
	await physics_frame
	for recipe in ["milk_churn","watering_can"]:
		var t:DescentTarget
		for candidate in g.world.targets.get_children():
			if candidate is DescentTarget and candidate.prop_catalog_id==recipe:t=candidate;break
		check(is_instance_valid(t),"actual career target found: "+recipe)
		if is_instance_valid(t):
			var pos:=t.global_position
			var forward:=Vector3.RIGHT
			g.tire.global_position=pos-forward*3.0+Vector3.UP*.20
			g.tire.linear_velocity=forward*16.0
			g.tire.angular_velocity=Vector3(0,0,-12)
			for frame in 180:
				await physics_frame
				if t.broken:break
			check(t.broken,"actual solver tire contact breaks regional target: "+recipe)
			if t.broken:
				var a:Dictionary=g.last_career_prop_impact
				check(not a.is_empty() and a.momentum_error_ns<.1 and a.post_translation_j<=a.initial_translation_j+.1,"finite-mass impact budget")
				var sum_mass:=0.0
				var count:=0
				for c in g.world.debris.get_children():
					if c is RigidBody3D and c.get_meta("regional_source","")==t.target_id:sum_mass+=c.mass;count+=1
				check(count==t.prop_pieces.size() and absf(sum_mass-t.prop_mass)<.1,"released original pieces plus matched mass")
				print("REGIONAL PHYSICS recipe=",recipe," score=",g.stage_score," mass=",sum_mass," original=",t.prop_mass," parts=",count," budget=",a)
	g.career.cancel()
	root.remove_child(g);g.queue_free()
	await physics_frame
	var dem:=EverestTerrain.new()
	root.add_child(dem)
	var field:=EverestTargetField.new()
	root.add_child(field)
	field.configure(dem,true)
	var seen_dem:Dictionary={}
	for k in field.placements:
		for spec in field.placements[k]:
			if not str(spec.recipe).is_empty() and not seen_dem.has(spec.recipe):
				var body:=field._spawn(spec)
				var shapes:=0
				var visuals:=0
				for child in body.get_children():
					if child is CollisionShape3D:shapes+=1
					if child is MeshInstance3D:visuals+=1
				check(shapes==visuals and shapes>2 and body.get_meta("target_recipe")==spec.recipe and is_equal_approx(body.mass,RegionalTargetCatalog.ASSEMBLED_KG[spec.recipe]),"DEM actual registered recipe "+spec.recipe)
				seen_dem[spec.recipe]=true
	check(seen_dem.size()==RegionalTargetCatalog.ids(5).size(),"all geographic Everest expedition recipes instantiated at registered DEM sites")
	root.remove_child(field);field.queue_free()
	root.remove_child(dem);dem.queue_free()
	await physics_frame
	print("REGIONAL CATALOG checks=",checks," failures=",bad)
	quit(1 if bad else 0)
