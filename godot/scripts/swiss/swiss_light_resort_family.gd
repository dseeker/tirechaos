extends RefCounted
## Independent second light rental/maintenance family; previous 64 gear
## assignments retain priority and exact identities. Existing Swiss source
## target locations and original registration mass/category/radius unchanged.
const FLAG:="--swiss-light-resort-gear-review"
const Art=preload("res://scripts/swiss/swiss_light_resort_art.gd")
const Previous=preload("res://scripts/swiss/swiss_resort_target_family.gd")
const Sites=preload("res://scripts/whimsical_target_sites.gd")
const PER_QUADRANT:=2
const MIN_SEPARATION:=160.
static func allowed()->bool:return WorldPreviewProfile.enabled(FLAG)
static func _quadrant(p:Vector2)->int:return (1 if p.x>=0.0 else 0)+(2 if p.y>=0.0 else 0)

static func _context(world:SwissTerrain,spec:Dictionary,id:String)->bool:
	var p:Vector2=spec.position
	if spec.category=="rock" or spec.get("whimsical",false) or not str(spec.get("resort_recipe","")).is_empty() or not str(spec.get("light_resort_recipe","")).is_empty():return false
	var minimum:=350. if id=="ski_tuning_bench" else (220. if id=="snow_shovel_rack" else 180.)
	for release in [Vector2(-10,10),Vector2(-30,-90),Vector2(70,50),SwissTerrain.TRUE_SUMMIT_M,SwissTerrain.SOUTHWEST_RIDGE_M]:
		if p.distance_to(release)<minimum:return false
	if world.outside_map(Vector3(p.x,world.height(p.x,p.y),p.y)) or world.in_lake(p.x,p.y) or world.normal_at(p.x,p.y).y<.94:return false
	var alt:=world.absolute_elevation(p.x,p.y);var kind:=world.surface_kind(p.x,p.y)
	match id:
		"ski_boots":return alt>=1500. and alt<=2400. and kind in ["GRASS","POWDER"] and spec.category in ["ski_crate","chalet_crate"]
		"trail_poles":return alt>=1750. and alt<=2550. and kind in ["GRASS","POWDER"] and spec.category in ["ski_crate","resort_barrel"]
		"snow_shovel_rack":return alt>=1300. and alt<=2150. and kind in ["GRASS","POWDER"] and spec.category in ["chalet_crate","resort_barrel"]
		"ski_tuning_bench":
			if kind!="GRASS" or alt<1150. or alt>1950. or spec.category not in ["chalet_crate","resort_barrel"]:return false
			# Authentic topography but fictional authored village locations:
			# a portable workbench belongs near a valley resort, not summit.
			return not world.valley_tag(Vector3(p.x,world.height(p.x,p.y),p.y)).is_empty()
	return false

static func assign_registered(placements:Dictionary,world:SwissTerrain,landmarks:Node,previous:Array[Dictionary])->Array[Dictionary]:
	var selected:Array[Dictionary]=[]
	if not allowed():return selected
	var occupied:Array[Vector2]=[]
	for info in previous:occupied.append(info.position)
	var candidates:Array[Dictionary]=[]
	for tile in placements:
		for spec in placements[tile]:
			if spec.category!="rock" and not spec.get("whimsical",false) and str(spec.get("resort_recipe","")).is_empty():candidates.append(spec)
	for id in Art.IDS:
		var pts:=Sites.vertices(Art.build(id))
		if pts.is_empty():continue
		candidates.sort_custom(func(a,b):
			var ah:=str(a.id,"/light/",id).hash();var bh:=str(b.id,"/light/",id).hash()
			return str(a.id)<str(b.id) if ah==bh else ah<bh)
		var counts:=[0,0,0,0]
		for spec in candidates:
			var p:Vector2=spec.position;var quadrant:=_quadrant(p)
			if counts[quadrant]>=PER_QUADRANT or not _context(world,spec,id):continue
			if occupied.any(func(other):return p.distance_to(other)<MIN_SEPARATION):continue
			var at:=Sites.seat(world,p,pts,float(posmod(str(spec.id).hash(),360))*PI/180.)
			if at.is_empty() or at.normal_y<.94 or at.seat_spread>.18 or at.radius>1.0 or not Previous._bounds_clear(p,at.radius,landmarks,world):continue
			spec.light_resort_recipe=id;spec.light_resort_mass=float(Art.KG[id])
			selected.append({"id":spec.id,"recipe":id,"position":p,"category":spec.category,"original_mass_kg":spec.mass,"assembly_mass_kg":spec.light_resort_mass,"support_spread_m":at.seat_spread,"radius_m":at.radius})
			occupied.append(p);counts[quadrant]+=1
			if counts==[PER_QUADRANT,PER_QUADRANT,PER_QUADRANT,PER_QUADRANT]:break
	return selected

static func build_rigid(body:RigidBody3D,spec:Dictionary,world:SwissTerrain,visual:bool,landmarks:Node)->bool:
	var id:=str(spec.get("light_resort_recipe",""))
	if not allowed() or id not in Art.IDS:return false
	var p:Vector2=spec.position;var parts:=Art.build(id)
	var at:=Sites.seat(world,p,Sites.vertices(parts),float(posmod(str(spec.id).hash(),360))*PI/180.)
	if parts.is_empty() or at.is_empty() or at.normal_y<.90 or at.seat_spread>.24 or at.radius>1.0 or world.in_lake(p.x,p.y) or world.surface_kind(p.x,p.y)=="ICE" or not Previous._bounds_clear(p,at.radius,landmarks,world):return false
	var mass:=0.;var center:=Vector3.ZERO
	for part in parts:
		mass+=float(part.mass);center+=Vector3(part.component_center)*float(part.mass)
		var c:=CollisionShape3D.new();c.shape=part.shape;c.transform=part.transform;body.add_child(c)
		if visual:
			var m:=MeshInstance3D.new();m.mesh=part.mesh;m.material_override=part.material;m.transform=part.transform;m.scale=part.scale;body.add_child(m)
	body.mass=mass;body.center_of_mass_mode=RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM;body.center_of_mass=center/mass
	body.transform=at.transform
	body.set_meta("target_recipe",id);body.set_meta("light_resort_gear",true)
	body.set_meta("light_resort_original_mass_kg",spec.mass);body.set_meta("light_resort_support_spread_m",at.seat_spread)
	return true
