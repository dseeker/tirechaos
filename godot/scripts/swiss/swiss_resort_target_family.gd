extends RefCounted
## Sparse fictional loose resort equipment on actual registered Swiss target
## seats. Reuse authored component meshes/hulls, material resources and Jolt.
## No new geographic survey object, target ID, score, or scripted impulse.
const FLAG:="--swiss-resort-target-family-review"
const RECIPES:PackedStringArray=["snowshoe_pair","wood_toboggan","ski_rack","lift_seat"]
const PER_QUADRANT:=4
const MIN_SEPARATION_M:=160.0
const MIN_RELEASE_GAP_M:=180.0
const HEAVY_RELEASE_GAP_M:=400.0
const Sites=preload("res://scripts/whimsical_target_sites.gd")

static func allowed()->bool:return WorldPreviewProfile.enabled(FLAG)

static func _quadrant(p:Vector2)->int:return (1 if p.x>=0.0 else 0)+(2 if p.y>=0.0 else 0)

static func _release_clear(p:Vector2,recipe:String)->bool:
	var minimum:=HEAVY_RELEASE_GAP_M if recipe=="lift_seat" else MIN_RELEASE_GAP_M
	for release in [Vector2(-10,10),Vector2(-30,-90),Vector2(70,50),SwissTerrain.TRUE_SUMMIT_M,SwissTerrain.SOUTHWEST_RIDGE_M]:
		if p.distance_to(release)<minimum:return false
	return true

static func _context(world:SwissTerrain,spec:Dictionary,recipe:String)->bool:
	var p:Vector2=spec.position
	if spec.get("whimsical",false) or not str(spec.get("resort_recipe","")).is_empty() or spec.category=="rock" or not _release_clear(p,recipe):return false
	if world.outside_map(Vector3(p.x,world.height(p.x,p.y),p.y)) or world.in_lake(p.x,p.y):return false
	var altitude:=world.absolute_elevation(p.x,p.y)
	if world.normal_at(p.x,p.y).y<.94:return false
	var surface:=world.surface_kind(p.x,p.y)
	# Loose rented snow gear on suitable ski slopes; grounded seat/rack
	# near the lower resort zone. Avoid ice (can slide away before contact).
	if recipe in ["snowshoe_pair","wood_toboggan"]:
		return spec.category in ["ski_crate","resort_barrel"] and altitude>=1850. and altitude<=2550. and surface in ["POWDER","GRASS"]
	return spec.category in ["chalet_crate","resort_barrel"] and altitude>=1150. and altitude<=2080. and surface=="GRASS"

static func _bounds_clear(p:Vector2,radius:float,landmarks:Node,world:SwissTerrain)->bool:
	if not is_instance_valid(landmarks):return true
	# Existing authored building collision extents, even when currently
	# parked by the architecture distance gate. No construction relocation.
	for body in landmarks.buildings:
		if not is_instance_valid(body):continue
		var q:=Vector2(body.global_position.x,body.global_position.z)
		if q.distance_to(p)>80.:continue
		for c in body.get_children():
			if not c is CollisionShape3D or c.shape==null:continue
			var center:=Vector2(c.global_position.x,c.global_position.z)
			var extent:=0.0
			if c.shape is BoxShape3D:
				var box:=AABB(-c.shape.size*.5,c.shape.size)
				for i in 8:
					var v:Vector3=c.global_basis*box.get_endpoint(i)
					extent=maxf(extent,Vector2(v.x,v.z).length())
			elif c.shape is ConvexPolygonShape3D:
				for point in c.shape.points:
					var v:Vector3=c.global_basis*point
					extent=maxf(extent,Vector2(v.x,v.z).length())
			else:extent=8.0 # conservative exclusion for uncommon shape type
			if center.distance_to(p)<extent+radius+2.0:return false
	# Original authored tree sites. Additional forest fill already excludes
	# every original target center by 8m and these centers never move.
	var tile:=world._chunk_key(Vector3(p.x,world.height(p.x,p.y),p.y))
	for z in [-1,0,1]:
		for x in [-1,0,1]:
			for site in landmarks.tree_sites.get(tile+Vector2i(x,z),[]):
				var at:Vector3=site.p
				if p.distance_to(Vector2(at.x,at.z))<radius+float(site.radius)+2.0:return false
	return true

static func assign_registered(placements:Dictionary,world:SwissTerrain,landmarks:Node=null)->Array[Dictionary]:
	var selected:Array[Dictionary]=[]
	if not allowed():return selected
	var candidates:Array[Dictionary]=[]
	for tile in placements:
		for spec in placements[tile]:
			if spec.category!="rock" and not spec.get("whimsical",false):candidates.append(spec)
	for recipe in RECIPES:
		var vertices:=Sites.vertices(RegionalTargetCatalog.build(recipe))
		if vertices.is_empty():continue
		# Stable recipe-specific order over immutable registered IDs, not a
		# recorded route, camera position, player aim or tire trajectory.
		candidates.sort_custom(func(a,b):
			var ah:=str(a.id,"/",recipe).hash();var bh:=str(b.id,"/",recipe).hash()
			return str(a.id)<str(b.id) if ah==bh else ah<bh)
		var counts:=[0,0,0,0]
		for spec in candidates:
			var p:Vector2=spec.position
			var quadrant:=_quadrant(p)
			if counts[quadrant]>=PER_QUADRANT or not _context(world,spec,recipe):continue
			if selected.any(func(other):return p.distance_to(Vector2(other.position))<MIN_SEPARATION_M):continue
			var yaw:=float(posmod(str(spec.id).hash(),360))*PI/180.
			var at:=Sites.seat(world,p,vertices,yaw)
			if at.is_empty() or at.normal_y<.94 or at.seat_spread>.18 or at.radius>1.25 or not _bounds_clear(p,at.radius,landmarks,world):continue
			# Original id, category, radius, position and registration mass
			# remain exact; optional assembly mass is separate, not hidden.
			spec.resort_recipe=recipe
			spec.resort_mass=float(RegionalTargetCatalog.ASSEMBLED_KG[recipe])
			selected.append({"id":spec.id,"recipe":recipe,"position":p,"category":spec.category,"original_mass_kg":spec.mass,"assembly_mass_kg":spec.resort_mass,"support_spread_m":at.seat_spread,"radius_m":at.radius})
			counts[quadrant]+=1
			if counts==[PER_QUADRANT,PER_QUADRANT,PER_QUADRANT,PER_QUADRANT]:break
	return selected

static func build_rigid(body:RigidBody3D,spec:Dictionary,world:SwissTerrain,visual:bool,landmarks:Node=null)->bool:
	var recipe:=str(spec.get("resort_recipe",""))
	if not allowed() or recipe not in RECIPES:return false
	body.set_meta("resort_requested_recipe",recipe)
	var parts:=RegionalTargetCatalog.build(recipe)
	var p:Vector2=spec.position
	# Fine surveyed terrain may now be physical where the original seat was
	# registered at 10m resolution. Recheck actual current physical height
	# and fail closed to the unchanged original generic target if unsuitable.
	var at:=Sites.seat(world,p,Sites.vertices(parts),float(posmod(str(spec.id).hash(),360))*PI/180.)
	if parts.is_empty() or at.is_empty() or at.normal_y<.90 or at.seat_spread>.24 or at.radius>1.25 or world.in_lake(p.x,p.y) or world.surface_kind(p.x,p.y)=="ICE" or not _bounds_clear(p,at.radius,landmarks,world):return false
	var mass:=0.0;var center:=Vector3.ZERO
	for part in parts:
		mass+=float(part.mass);center+=part.transform.origin*float(part.mass)
		var c:=CollisionShape3D.new();c.shape=part.shape;c.transform=part.transform;body.add_child(c)
		if visual:
			var mi:=MeshInstance3D.new();mi.mesh=part.mesh;mi.material_override=part.material;mi.transform=part.transform;mi.scale=part.scale;body.add_child(mi)
	body.mass=mass
	# Real approximate component mass center; Jolt computes compound inertia.
	# Original target friction/bounce/layers remain, no impulses or velocities.
	body.center_of_mass_mode=RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	body.center_of_mass=center/mass
	body.transform=at.transform
	body.set_meta("target_recipe",recipe)
	body.set_meta("resort_gear",true)
	body.set_meta("resort_support_spread_m",at.seat_spread)
	body.set_meta("resort_original_mass_kg",spec.mass)
	return true
