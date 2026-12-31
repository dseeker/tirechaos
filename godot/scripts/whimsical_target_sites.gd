class_name WhimsicalTargetSites
extends RefCounted
## Sparse optional sites; sample terrain and original authored target
## geography, never recorded/live tire routes or artificial steering.
const Recipes=preload("res://scripts/whimsical_target_recipes.gd")
const C=preload("res://scripts/regional_target_catalog.gd")
static func vertices(parts:Array[Dictionary])->PackedVector3Array:
	var pts:=PackedVector3Array()
	for part in parts:
		var sh:Shape3D=part.shape;var tr:Transform3D=part.transform
		if sh is ConvexPolygonShape3D:
			for q in sh.points:pts.append(tr*q)
		elif sh is BoxShape3D:
			var bounds:=AABB(-sh.size*.5,sh.size)
			for k in 8:pts.append(tr*bounds.get_endpoint(k))
	return pts
static func seat(terrain:Node,p:Vector2,pts:PackedVector3Array,yaw:float)->Dictionary:
	# Use the actual height method of the terrain, not invented elevation.
	var n:Vector3=terrain.normal_at(p.x,p.y)
	var axis:=Vector3(cos(yaw),0,sin(yaw)).slide(n).normalized()
	var basis:=Basis(axis,n,axis.cross(n));var y:=-INF;var bottom:=-INF;var bottom_min:=INF;var radius:=0.
	for vertex in pts:
		var q:=basis*vertex
		radius=maxf(radius,Vector2(q.x,q.z).length())
		var h:float=terrain.surface_fx_height(p.x+q.x,p.y+q.z) if terrain.has_method("surface_fx_height") else terrain.height(p.x+q.x,p.y+q.z)
		var d:=h-q.y;y=maxf(y,d)
		if vertex.y<-.35:bottom=maxf(bottom,d);bottom_min=minf(bottom_min,d)
	if not is_finite(y) or not is_finite(bottom_min):return {}
	return {"transform":Transform3D(basis,Vector3(p.x,y+.006,p.y)),"radius":radius,"seat_spread":bottom-bottom_min,"normal_y":n.y}
static func augment(world:MountainWorld)->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	if not Recipes.allowed():return out
	var occupied:Array[Vector3]=[]
	var anchors:Array[Vector2]=[]
	for target in world.targets.get_children():
		var p:=Vector2(target.position.x,target.position.z)
		occupied.append(Vector3(p.x,p.y,2.1))
		if target is DescentTarget and target.kind<3:anchors.append(p)
	for body in world.scenery.fixed+world.scenery.loose:
		if is_instance_valid(body):occupied.append(Vector3(body.position.x,body.position.z,3.0))
	for body in world.find_children("*","StaticBody3D",true,false):
		if body.is_in_group("scenery_obstacle") or body.is_in_group("terrain_obstacle") or body.is_in_group("field_wall") or body.is_in_group("farm_structure"):
			occupied.append(Vector3(body.global_position.x,body.global_position.z,3.3))
	if is_instance_valid(world.irish_rock_field):
		for rec in world.irish_rock_field.records:
			if is_instance_valid(rec.body):
				var q:Vector3=rec.body.global_position;var extent:Vector3=rec.mesh.get_aabb().size*rec.transform.basis.get_scale();occupied.append(Vector3(q.x,q.z,maxf(extent.x,extent.z)*.5))
	var origin:=Vector2(-12,0);var regional:=world.regional_profile!=null
	for i in Recipes.ids(world.biome).size():
		var id:String=Recipes.ids(world.biome)[i];var parts:=C.build(id);var pts:=vertices(parts)
		var physical_mass:=0.0
		for part in parts:physical_mass+=float(part.mass)
		if pts.is_empty():continue
		var rng:=RandomNumberGenerator.new();rng.seed=612039+world.biome*75691+i*92473
		var desired:=float(55+i*90) if regional else float(34+i*29)
		var ranked:=anchors.duplicate()
		ranked.sort_custom(func(a,b):return absf(origin.distance_to(a)-desired)<absf(origin.distance_to(b)-desired))
		for attempt in 100:
			var a:Vector2=ranked[attempt%mini(ranked.size(),12)] if not ranked.is_empty() else origin+Vector2.from_angle(rng.randf()*TAU)*desired
			var p:=a+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(8.,23. if regional else 13.)
			if origin.distance_to(p)<22. or world.outside_map(Vector3(p.x,world.height(p.x,p.y),p.y)) or world.in_lake(p.x,p.y) or world.surface_kind(p.x,p.y) in ["LAVA","WATER","ICE"]:continue
			if world.regional_profile is IrishMappedTerrain and not world.regional_profile.open_site(p):continue
			var placed:=seat(world,p,pts,rng.randf_range(-PI,PI))
			if placed.is_empty() or placed.normal_y<.82 or placed.seat_spread>.27:continue
			var radius:float=placed.radius
			# The actual authored aggregate and projected footprint, not
			# recipe name or tire path, qualify an opening hard prop.
			if IrishStarterHardClearance.active(world) and physical_mass>=2.0 and radius>=.25 and IrishStarterHardClearance.intersects(p,radius):continue
			if occupied.any(func(q):return p.distance_to(Vector2(q.x,q.y))<radius+q.z+2.3):continue
			var t:=DescentTarget.new();t.kind=0;t.prop_catalog_id=id
			t.target_id="B%d-FUN-%02d"%[world.biome,i];t.name=t.target_id
			t.transform=placed.transform;world.targets.add_child(t);world.target_count+=1
			t.set_meta("whimsical_target",true)
			for v in t.find_children("*","MeshInstance3D",true,false):v.visibility_range_end=300.
			occupied.append(Vector3(p.x,p.y,radius+4.0))
			out.append({"id":t.target_id,"recipe":id,"position":p,"radius":radius,"seat_spread":placed.seat_spread})
			break
	print("WHIMSICAL AUTHORED BIOME ",world.biome," ",out)
	return out
static func assign_registered(placements:Dictionary,region:int,origin:Vector2,terrain:Node)->Array[Dictionary]:
	# Actual Swiss/Everest streaming sites already passed source eligibility.
	# Change only two independent existing equipment recipes, preserve IDs,
	# category score and all placement positions. Original Everest recipe
	# coverage is retained by selecting a duplicate occurrence only.
	var out:Array[Dictionary]=[]
	if not Recipes.allowed():return out
	var candidates:Array[Dictionary]=[]
	var counts:Dictionary={}
	for k in placements:
		for spec in placements[k]:
			if spec.category in ["crate","ski_crate","chalet_crate","resort_barrel"]:
				candidates.append(spec)
				var old:=str(spec.get("recipe",""));counts[old]=int(counts.get(old,0))+1
	for i in Recipes.ids(region).size():
		var recipe:String=Recipes.ids(region)[i]
		var pts:=vertices(C.build(recipe))
		var target_dist:=float(160+i*290)
		candidates.sort_custom(func(a,b):return absf(origin.distance_to(a.position)-target_dist)<absf(origin.distance_to(b.position)-target_dist))
		for spec in candidates:
			var old:=str(spec.get("recipe",""))
			if spec.get("whimsical",false) or origin.distance_to(spec.position)<85.:continue
			if region==5 and int(counts.get(old,0))<2:continue
			if out.any(func(rec):return Vector2(rec.position).distance_to(spec.position)<60.):continue
			var at:=seat(terrain,spec.position,pts,float(abs(str(spec.id).hash())%360)*PI/180.)
			if at.is_empty() or at.normal_y<.72 or at.seat_spread>.38:continue
			spec.recipe=recipe;spec.whimsical=true;counts[old]=int(counts.get(old,0))-1
			out.append({"id":spec.id,"recipe":spec.recipe,"position":spec.position,"previous_recipe":old,"category":spec.category})
			break
	print("WHIMSICAL STREAMED REGION ",region," ",out)
	return out
static func build_rigid(body:RigidBody3D,spec:Dictionary,terrain:Node,visual:bool)->bool:
	var id:=str(spec.get("recipe",""))
	if not Recipes.has(id):return false
	var parts:=C.build(id);var p:Vector2=spec.position;var pos:=seat(terrain,p,vertices(parts),float(abs(str(spec.id).hash())%360)*PI/180.)
	if parts.is_empty() or pos.is_empty() or pos.normal_y<.68 or pos.seat_spread>.6:return false
	var mass:=0.
	for part in parts:
		mass+=float(part.mass)
		var c:=CollisionShape3D.new();c.shape=part.shape;c.transform=part.transform;body.add_child(c)
		if visual:
			var mi:=MeshInstance3D.new();mi.mesh=part.mesh;mi.material_override=part.material;mi.transform=part.transform;mi.scale=part.scale;body.add_child(mi)
	body.mass=mass;body.transform=pos.transform
	body.set_meta("target_recipe",id);body.set_meta("whimsical_target",true)
	return true
