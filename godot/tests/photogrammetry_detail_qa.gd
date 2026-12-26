extends SceneTree
## Scoped actual imported GLBs/PBR and a real Jolt collision witness.
## No full terrain, no render/GPU performance claim.
class Ground extends Node3D:
	var tilted:=false
	var biome:=1
	func height(x:float,z:float)->float:return (.12*x-.07*z) if tilted else 0.0
	func surface_fx_height(x:float,z:float)->float:return height(x,z)
	func normal_at(_x:float,_z:float)->Vector3:return Vector3(-.12,1.,.07).normalized() if tilted else Vector3.UP
	func absolute_elevation(_x:float,_z:float)->float:return 1400.0
	func surface_kind(x:float,_z:float)->String:return "LAVA" if x>64. else "DIRT"

var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
	if ok:passed+=1;print("PASS ",label)
	else:failed+=1;push_error("FAIL "+label)
func _initialize()->void:
	call_deferred("_run")
func _id_for(asset:String)->String:
	var palette:=PhotogrammetryDetail.provider_palette(5,7000.)
	for i in 200:
		var id:="REGRESSION-ROCK-%04d"%i
		if palette[posmod(id.hash(),palette.size())].asset==asset:return id
	return ""

func _imported_material(id:String)->Material:
	var packed:=load("res://assets/models/"+id+".glb") as PackedScene
	var node:=packed.instantiate();var mat:Material
	for mi:MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):
		if mi.mesh!=null:mat=mi.mesh.surface_get_material(0);break
	node.free();return mat

func _run()->void:
	var expected:={"rock_09":1,"rock_moss_set_02":7,"tree_stump_01":1,"dry_branches_medium_01":3,"dead_tree_trunk":1}
	var all_triangles:=0
	for asset in expected:
		var pair_list:=PhotogrammetryDetail.variants(asset)
		check(pair_list.size()==expected[asset],asset+" source variant count")
		for pair in pair_list:
			var near:Mesh=pair.near;var far:Mesh=pair.far
			var near_tri:=near.get_faces().size()/3;var far_tri:=far.get_faces().size()/3
			all_triangles+=near_tri+far_tri
			check(near_tri>far_tri and near_tri<=3600 and far_tri<=700,asset+" "+pair.variant+" bounded actual triangular LODs")
			check(near.get_aabb().size.distance_to(far.get_aabb().size)<.001 and absf(near.get_aabb().position.y)<.001,asset+" "+pair.variant+" metric silhouette bounds and bottom pivot")
			var material:=near.surface_get_material(0) as StandardMaterial3D
			check(material!=null and material.albedo_texture!=null and material.normal_enabled and material.normal_texture!=null and material.roughness_texture!=null,asset+" "+pair.variant+" real imported photographed PBR maps")
			if asset!="rock_moss_set_02":check(material!=null and material.ao_enabled and material.ao_texture!=null,asset+" authored packed AO map")
	print("TOTAL imported triangle count all near+far variants ",all_triangles)
	check(all_triangles<20000,"small bounded scan library")
	var bare:=PhotogrammetryDetail.provider_palette(5,7000.)
	var bare_ids:Array=[]
	for pair in bare:
		bare_ids.append(pair.asset)
		var near:Mesh=pair.near;var far:Mesh=pair.far
		var m:=near.surface_get_material(0) as StandardMaterial3D
		check(near.get_faces().size()/3<=4000 and far.get_faces().size()/3<=330, pair.asset+" high-altitude LOD triangle limits")
		check(near.get_aabb().size.distance_to(far.get_aabb().size)<.001 and near.get_aabb().position.distance_to(far.get_aabb().position)<.001, pair.asset+" same actual close and distant silhouette bounds")
		check(m!=null and m.albedo_texture!=null and m.normal_texture!=null and m.roughness_texture!=null and far.surface_get_material(0)==m, pair.asset+" authentic shared PBR material across both tiers")
		if pair.asset in ["boulder_01","rock_07"]:
			var original:=_imported_material("boulder" if pair.asset=="boulder_01" else "caldera_angular_stone") as StandardMaterial3D
			check(original!=null and original.albedo_texture==m.albedo_texture and original.normal_texture==m.normal_texture and original.roughness_texture==m.roughness_texture,pair.asset+" reuses exact original source texture resources")
	check(bare_ids==["rock_09","boulder_01","rock_07"],"three distinct licensed bare-rock geometries, no moss above treeline")
	var lowland:=PhotogrammetryDetail.provider_palette(4,1550.)
	check(lowland.size()==7 and lowland[0].asset=="rock_moss_set_02","seven genuine moss variants kept for lowland")
	check(not PhotogrammetryDetail.allowed(PackedStringArray([])) and PhotogrammetryDetail.allowed(PackedStringArray(["--photogrammetry-detail"])) and not PhotogrammetryDetail.allowed(PackedStringArray(["--photogrammetry-detail","--no-photogrammetry-detail"])),"explicit desktop-only opt-in and opt-out")
	var ground:=Ground.new();root.add_child(ground)
	ground.tilted=true
	var spec:={"id":_id_for("rock_09"),"position":Vector2(12.,-7.),"mass":18.0,"radius":.7,"category":"rock"}
	var dry:=RigidBody3D.new();dry.mass=spec.mass;dry.freeze=true
	check(PhotogrammetryDetail.attach_target_rock(dry,spec,ground,true,5),"actual high-altitude source geometry is bound to target")
	root.add_child(dry)
	check(dry.get_meta("scan_asset")=="rock_09" and is_equal_approx(dry.mass,18.0),"source uses bare rock, exact supplied mass")
	var transformed:MeshInstance3D=dry.get_node("PhotographicRock")
	var shape:ConvexPolygonShape3D=dry.get_node("ScanConvexHull").shape
	var maximum:=0.0;var gap:=INF
	for v in shape.points:
		maximum=maxf(maximum,v.length())
		var q:=dry.transform*v
		gap=minf(gap,q.y-ground.height(q.x,q.z))
	check(maximum<=float(spec.radius)+.0001 and maximum>=float(spec.radius)-.0001,"scan convex hull contained in prior sphere")
	check(gap>.018 and gap<.026,"actual hull footprint seated at minimum nonpenetrating slope gap")
	var visual_bound:=transformed.transform*transformed.mesh.get_aabb()
	var hull_bound:=AABB(shape.points[0],Vector3.ZERO)
	for v in shape.points:hull_bound=hull_bound.expand(v)
	check(visual_bound.size.distance_to(hull_bound.size)<.004 and visual_bound.position.distance_to(hull_bound.position)<.004,"collision hull extent matches actual rendered source mesh")
	var low:=RigidBody3D.new();low.mass=spec.mass
	check(PhotogrammetryDetail.attach_target_rock(low,spec,ground,false,4) and low.get_meta("scan_asset")=="rock_moss_set_02" and low.get_node_or_null("PhotographicRock")==null,"Swiss below treeline uses verified mossy source; headless collision does not require visuals")
	low.free()
	dry.queue_free()
	ground.tilted=false
	var rec:=PhotogrammetryDetail.microclast_records(ground,1,Vector2i(1,2),Vector3.ZERO,64.)
	var again:=PhotogrammetryDetail.microclast_records(ground,1,Vector2i(1,2),Vector3.ZERO,64.)
	var stable:=rec.size()==again.size();var kind_set:Dictionary={}
	for i in rec.size():
		var a:Dictionary=rec[i];var b:Dictionary=again[i]
		stable=stable and a.key==b.key and a.pose.is_equal_approx(b.pose) and float(a.exposed_height)<=.025
		kind_set[a.key]=true
	check(stable and rec.size()>0 and rec.size()<=PhotogrammetryDetail.MAX_SCATTER_PER_TILE and kind_set.size()>1,"map cell clasts are deterministic tiny varied geometries within budget")
	check(PhotogrammetryDetail.microclast_records(ground,3,Vector2i(2,2),Vector3(128,0,0),64.).is_empty(),"no cosmetic stones on explicit lava")
	var bare_clasts:=PhotogrammetryDetail.microclast_records(ground,2,Vector2i(2,2),Vector3.ZERO,64.)
	var bare_set:Dictionary={};var bare_triangles:=0
	for d in bare_clasts:
		bare_set[d.key]=true;bare_triangles+=d.mesh.get_faces().size()/3
	check(bare_set.size()==3 and bare_clasts.size()<=PhotogrammetryDetail.MAX_SCATTER_PER_TILE and bare_triangles<=PhotogrammetryDetail.MAX_SCATTER_TRIANGLES_PER_TILE,"actual bare-rock scatter uses all three shapes within count and triangle budget")
	print("BARE CLASTS count=",bare_clasts.size()," triangles=",bare_triangles," variants=",bare_set.keys())
	var group:=Node3D.new();root.add_child(group)
	check(PhotogrammetryDetail.add_microclast_batches(ground,1,Vector2i(1,2),Vector3.ZERO,64.,group)==rec.size(),"actual multimesh instance count matches stable source placements")
	var group_count:=0;var only_visual:=true
	for n in group.get_children():
		only_visual=only_visual and n is MultiMeshInstance3D
		group_count+=n.multimesh.instance_count
	check(only_visual and group_count==rec.size(),"tiny clasts batch only; substantial geometry tested physically instead")
	# Relay a physical moving contact into the genuine imported rock hull.
	var floor:=StaticBody3D.new();floor.collision_layer=1;floor.collision_mask=2|4
	var box:=BoxShape3D.new();box.size=Vector3(20.,1.,20.)
	var floor_shape:=CollisionShape3D.new();floor_shape.shape=box;floor.add_child(floor_shape)
	root.add_child(floor);floor.position.y=-.5
	for asset in ["rock_09","boulder_01","rock_07"]:
		var target:=RigidBody3D.new();target.mass=18.0;target.freeze=true;target.collision_layer=2;target.collision_mask=1|4
		var mat:=PhysicsMaterial.new();mat.friction=.5;target.physics_material_override=mat
		spec.position=Vector2.ZERO;spec.id=_id_for(asset)
		check(PhotogrammetryDetail.attach_target_rock(target,spec,ground,false,5) and target.get_meta("scan_asset")==asset,"physical terrain witness uses production "+asset+" scan helper")
		root.add_child(target)
		var start:=target.position
		target.freeze=false
		var mover:=RigidBody3D.new();mover.mass=30.0;mover.collision_layer=4;mover.collision_mask=1|2;mover.continuous_cd=true
		mover.contact_monitor=true;mover.max_contacts_reported=8
		var contact_shape:=CollisionShape3D.new();var sphere:=SphereShape3D.new();sphere.radius=.28;contact_shape.shape=sphere;mover.add_child(contact_shape)
		root.add_child(mover);mover.position=Vector3(-2.2,.30,0.0);mover.linear_velocity=Vector3(12.0,0.,0.)
		var touched:=false
		for _tick in 125:
			await physics_frame
			if target in mover.get_colliding_bodies():touched=true
		var travel:=Vector2(target.position.x-start.x,target.position.z-start.z).length()
		print("JOLT ",asset," physical hull contact observed=",touched," target displacement_m=",travel," target mass=",target.mass," remaining probe speed=",mover.linear_velocity.length())
		check(touched and travel>.06 and is_equal_approx(target.mass,18.),"actual moving probe transfers momentum into matching "+asset+" hull")
		target.queue_free();mover.queue_free()
		await process_frame
	print("PHOTOGRAMMETRY DETAIL QA ",passed,"/",passed+failed)
	quit(0 if failed==0 else 1)
