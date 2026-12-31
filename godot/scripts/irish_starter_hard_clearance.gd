class_name IrishStarterHardClearance
extends RefCounted
## Separate opt-in desktop clean-career stage-0 authored-world review.
## No tire-, heading-, route-, score- or contact-dependent placement.
const FLAG:="--irish-starter-hard-clearance"
const NEGATIVE:="--no-irish-starter-hard-clearance"
const ORIGIN:=Vector2(-12.0,0.0)
const OPENING_RADIUS:=30.0
const SHELTER_FLANK:=Vector2(12.0,-36.0)
const HEAVY_WILDLIFE_CLEARANCE:=4.5
const ROCK_HARD_PROTRUSION:=.18
const ROCK_HARD_FOOTPRINT:=.25

static func active(world:Node)->bool:
	if OS.has_feature("web") or OS.has_feature("mobile") or not ExperimentalFeatures.runtime_requested(&"irish_starter_hard_clearance") or not ExperimentalFeatures.unavailable_reason(&"irish_starter_hard_clearance").is_empty():return false
	if not is_instance_valid(world) or not "biome" in world or int(world.get("biome"))!=0 or not "regional_profile" in world:return false
	var profile:Variant=world.get("regional_profile")
	if not profile is IrishRegionalTerrain or profile is IrishMappedTerrain:return false
	var game:=world.get_parent()
	if not is_instance_valid(game) or not "next_gen_career" in game or not "exploration_mode" in game or not "career" in game:return false
	var career:Variant=game.get("career")
	if not bool(game.get("next_gen_career")) or bool(game.get("exploration_mode")) or career==null or int(career.mode)!=CareerProgress.Mode.CAREER:return false
	return ExperimentalFeatures.runtime_requested(&"irish_starter_playfield") and ExperimentalFeatures.unavailable_reason(&"irish_starter_playfield").is_empty()

static func intersects(center:Vector2,footprint:float)->bool:
	return center.distance_to(ORIGIN)<OPENING_RADIUS+maxf(0.0,footprint)
static func heavy_wildlife(kind:int)->bool:
	# The unchanged actual child launch cannot supply these measured stock
	# minimum momentum thresholds. Hare and fox remain real nearby targets.
	return kind in [3,5,6,7]
static func wildlife_seed(kind:int,original:Vector2)->Vector2:
	match kind:
		3:return Vector2(13.0,-28.0)
		5:return Vector2(20.0,-28.0)
		6:return Vector2(11.0,29.0)
	return original
static func hard_rock(protrusion:float,footprint:float)->bool:
	# Near-axle height relative to the real 0.2075m starter radius, with
	# substantial measured projected width. Low buried stones stay.
	return protrusion>=ROCK_HARD_PROTRUSION and footprint>=ROCK_HARD_FOOTPRINT
static func relocation_candidates(site:Vector2,footprint:float)->Array[Vector2]:
	var result:Array[Vector2]=[]
	var forward:=(site-ORIGIN).normalized()
	if forward.length_squared()<.9:forward=Vector2.RIGHT
	# Geometric outward flanks, not observed/live tire trajectories.
	for extra in [1.0,4.0,8.0,12.0]:
		for angle in [0.0,15.0,-15.0,30.0,-30.0,45.0,-45.0,60.0,-60.0]:
			result.append(ORIGIN+forward.rotated(deg_to_rad(angle))*(OPENING_RADIUS+footprint+extra))
	return result

static func _projected_shape(c:CollisionShape3D)->Dictionary:
	if c.disabled or c.shape==null:return {}
	var mesh:=c.shape.get_debug_mesh()
	if mesh==null:return {}
	var box:=mesh.get_aabb()
	var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF)
	for i in 8:
		var p:Vector3=c.global_transform*box.get_endpoint(i)
		var q:=Vector2(p.x,p.z);lo=lo.min(q);hi=hi.max(q)
	if not lo.is_finite() or not hi.is_finite():return {}
	var near:=Vector2(clampf(ORIGIN.x,lo.x,hi.x),clampf(ORIGIN.y,lo.y,hi.y))
	return {"center":[(lo.x+hi.x)*.5,(lo.y+hi.y)*.5],"bounds":[lo.x,lo.y,hi.x,hi.y],"nearest_m":near.distance_to(ORIGIN),"footprint_radius":lo.distance_to(hi)*.5}

static func _shapes(body:CollisionObject3D)->Array[Dictionary]:
	var list:Array[Dictionary]=[]
	for c in body.get_children():
		if c is CollisionShape3D:
			var row:=_projected_shape(c)
			if not row.is_empty():list.append(row)
	return list

static func inventory(world:Node)->Dictionary:
	## Read-only actual geometry audit: conservative projected shape AABBs.
	## A broad-phase near shape is not proof of a hit or a trajectory.
	var rows:Array[Dictionary]=[]
	var hard_inside:Array[String]=[]
	var all_target_ids:Array[String]=[]
	var all_physical_ids:Array[String]=[]
	for node in world.get("targets").get_children():
		var target:=node as DescentTarget
		if target==null:continue
		all_target_ids.append(target.target_id)
		var category:="light_yielding" if target.career_light_mass>0.0 else ("heavy_wildlife" if heavy_wildlife(target.kind) else ("small_yield_candidate" if target.kind>=3 else "hard_equipment"))
		var shapes:=_shapes(target);var nearest:=INF
		for row in shapes:nearest=minf(nearest,float(row.nearest_m))
		var active_collision:bool=target.collision_layer!=0 and not shapes.is_empty()
		var hard:bool=category in ["heavy_wildlife","hard_equipment"]
		var origin:=Vector2(target.global_position.x,target.global_position.z)
		var gait_safe:=not heavy_wildlife(target.kind) or not intersects(Vector2(target.graze_origin.x,target.graze_origin.z),HEAVY_WILDLIFE_CLEARANCE)
		if hard and active_collision and (nearest<OPENING_RADIUS or not gait_safe):hard_inside.append(target.target_id)
		if nearest<OPENING_RADIUS+8.0 or origin.distance_to(ORIGIN)<OPENING_RADIUS+8.0 or target.has_meta("career_wildlife_foreground"):
			rows.append({"id":target.target_id,"category":category,"kind":target.kind,"origin":[origin.x,origin.y],"active_collision":active_collision,"nearest_m":nearest if is_finite(nearest) else -1.0,"shapes":shapes,"gait_clearance":gait_safe,"mass_kg":target.physical_animal_mass() if target.kind>=3 else (target.career_light_mass if target.career_light_mass>0.0 else target.prop_mass)})
	for node in world.find_children("*","StaticBody3D",true,false):
		var b:=node as StaticBody3D
		if b==null:continue
		if not (b.is_in_group("terrain_obstacle") or b.is_in_group("scenery_obstacle") or b.is_in_group("farm_structure") or b.is_in_group("field_wall")):continue
		if b.collision_layer==0:continue
		var shapes:=_shapes(b)
		if shapes.is_empty():continue
		all_physical_ids.append(String(b.name))
		var nearest:=INF;var radius:=0.0
		for row in shapes:
			nearest=minf(nearest,float(row.nearest_m));radius=maxf(radius,float(row.footprint_radius))
		var category:="hard_static"
		if b.has_meta("rock_protrusion_m") and not hard_rock(float(b.get_meta("rock_protrusion_m")),radius):category="low_buried_rock"
		if category=="hard_static" and nearest<OPENING_RADIUS:hard_inside.append(String(b.name))
		if nearest<OPENING_RADIUS+8.0 or b.has_meta("starter_hard_original_site"):
			rows.append({"id":String(b.name),"category":category,"origin":[b.global_position.x,b.global_position.z],"nearest_m":nearest,"shapes":shapes,"original_site":LabTrace.vec(Vector3(b.get_meta("starter_hard_original_site",Vector2.ZERO).x,0.0,b.get_meta("starter_hard_original_site",Vector2.ZERO).y)) if b.has_meta("starter_hard_original_site") else [],"relocation_unresolved":bool(b.get_meta("starter_hard_clearance_unresolved",false))})
	all_target_ids.sort();all_physical_ids.sort();hard_inside.sort()
	return {"active":active(world),"origin":[ORIGIN.x,ORIGIN.y],"radius_m":OPENING_RADIUS,"rows":rows,"hard_shape_ids_inside":hard_inside,"all_target_ids":all_target_ids,"all_physical_ids":all_physical_ids,"actual_geometry_only":true,"gameplay_qualified":false}
