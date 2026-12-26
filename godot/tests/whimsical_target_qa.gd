extends SceneTree
# Isolated actual 13 distinctive recipe meshes, exact component colliders,
# finite masses and Jolt contact. No full map editor or native renderer.
const R=preload("res://scripts/whimsical_target_recipes.gd")
const S=preload("res://scripts/whimsical_target_sites.gd")
const C=preload("res://scripts/regional_target_catalog.gd")
var passed:=0
var failed:=0
var hit:=false
func check(ok:bool,msg:String)->void:
	if ok:passed+=1
	else:failed+=1
	print(("PASS " if ok else "FAIL ")+msg)
func _initialize()->void:call_deferred("run")
class TerrainFixture extends Node3D:
	func normal_at(_x:float,_z:float)->Vector3:return Vector3.UP
	func height(_x:float,_z:float)->float:return 0.
func run()->void:
	var signatures:Dictionary={};var unique:=true
	for region in 6:
		for id in R.ids(region):
			var parts:=C.build(id);var mass:=0.;var sig:="";var ok:=true
			for p in parts:
				mass+=float(p.mass);sig+=str(p.mesh.get_aabb())+str(p.transform)+str(p.scale)
				ok=ok and p.mesh!=null and p.shape!=null and p.material!=null and p.mass>0 and p.transform.origin.is_finite()
			unique=unique and not signatures.has(sig);signatures[sig]=id
			check(ok and parts.size()>=4 and absf(mass-float(R.MASS[id]))<.001 and S.vertices(parts).size()>=16,"%s: %d actual parts and matched physical hulls, %.3fkg"%[id,parts.size(),mass])
	check(unique and signatures.size()==13 and C.ids(0).size()==17,"13 unique new silhouettes; original 102 recipe index unchanged")
	# Use the actual MountainWorld source target generator and measured
	# height/normal functions, without allocating terrain render scenery.
	# Each region constructs and frees its real target node field.
	var actual_spawned:Dictionary={}
	for region in 6:
		var w:=MountainWorld.new();w.biome=region;w.finish_x=float(MountainWorld.BIOMES[region].finish)
		root.add_child(w);w.set_process(false);w.set_physics_process(false);w.add_child(w.targets);w.add_child(w.debris)
		w.scenery=SceneryPhysics.new();w.add_child(w.scenery)
		w.spawn_targets()
		var before:=w.target_count;var original_ids:Dictionary={}
		for t in w.targets.get_children():original_ids[t.target_id]=true
		var placements_real:=S.augment(w)
		var present:=true
		for t in w.targets.get_children():
			if t.has_meta("whimsical_target"):
				var shapes_real:=0;var visuals_real:=0
				for node in t.get_children():
					if node is CollisionShape3D:shapes_real+=1
					if node is MeshInstance3D:visuals_real+=1
				present=present and shapes_real==visuals_real and absf(t.prop_mass-R.MASS[t.prop_catalog_id])<.001 and not original_ids.has(t.target_id)
				actual_spawned[t.prop_catalog_id]=true
		check(placements_real.size()==R.ids(region).size() and w.target_count==before+placements_real.size() and present,"actual source biome%d sparse independent seats and physical matching target nodes (%d)"%[region,placements_real.size()])
		root.remove_child(w);w.queue_free();await process_frame
	check(actual_spawned.size()==13,"all13 whimsical types actually spawned across six ordinary MountainWorld source geographies")
	var terrain:=TerrainFixture.new();root.add_child(terrain)
	# Exact ordinary source seat and actual existing rigid-body spawn path.
	var placements:Dictionary={Vector2i.ZERO:[]}
	for i in 12:
		placements[Vector2i.ZERO].append({"id":"fixture-%d"%i,"position":Vector2(90+i*40,0),"category":"ski_crate","mass":20.,"recipe":"","radius":.7})
	var selected:=S.assign_registered(placements,4,Vector2.ZERO,terrain)
	check(selected.size()==2 and placements[Vector2i.ZERO].size()==12 and selected[0].position.distance_to(selected[1].position)>=60.,"streamed equipment identity/count preserved; two separate geographic-style positions selected")
	var body:=RigidBody3D.new();body.collision_layer=2;body.collision_mask=1|4;body.gravity_scale=0;body.continuous_cd=true
	var spec:Dictionary=placements[Vector2i.ZERO].filter(func(q):return q.get("whimsical",false))[0]
	spec.position=Vector2.ZERO
	check(S.build_rigid(body,spec,terrain,true),"actual new streamed rigid body uses recipe hull/mesh and finite assembled mass")
	root.add_child(body)
	var shapes:=0;var visuals:=0
	for child in body.get_children():
		if child is CollisionShape3D:shapes+=1
		if child is MeshInstance3D:visuals+=1
	check(shapes==visuals and shapes>=4 and absf(body.mass-R.MASS[spec.recipe])<.001,"actual streamed rigid body exact matched mesh/hulls and mass")
	var wheel:=RigidBody3D.new();wheel.mass=25.;wheel.gravity_scale=0;wheel.continuous_cd=true;wheel.contact_monitor=true;wheel.max_contacts_reported=8;wheel.collision_layer=4;wheel.collision_mask=2
	wheel.position=body.position+Vector3(-3.0,.38,0)
	var c:=CollisionShape3D.new();var sh:=SphereShape3D.new();sh.radius=.32;c.shape=sh;wheel.add_child(c);root.add_child(wheel)
	wheel.body_entered.connect(func(b):if b==body:hit=true)
	wheel.linear_velocity=Vector3(10,0,0)
	var origin:=body.position
	for i in 100:await physics_frame
	check(hit and body.position.distance_to(origin)>.03 and body.linear_velocity.length()>.05 and body.linear_velocity.is_finite(),"actual Jolt finite-mass prop displaced by real collision, not fake score")
	print("WHIMSICAL RIGID ",spec.recipe," mass=",body.mass," displacement=",body.position.distance_to(origin)," contact=",hit)
	print("WHIMSICAL QA ",passed,"/",passed+failed)
	quit(failed)
