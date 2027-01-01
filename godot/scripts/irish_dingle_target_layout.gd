class_name IrishDingleTargetLayout
extends RefCounted
const DingleCrest=preload("res://scripts/irish_dingle_launch_crest.gd")
## Independent exact C profile only. No fallback to old Irish locations;
## actual source/physical support and existing actors are authoritative.
const ID:=&"irish_actual_dingle_targets_review"
const Plan=preload("res://scripts/irish_dingle_target_plan.gd")
const CrestPlan=preload("res://scripts/irish_dingle_crest_playfield_plan.gd")
const OPENING:=Vector2(-12.,0.)
const RING_CLEAR_M:=2.80 # existing physical collectible radius2.05 + .75m
const RECIPE_MASS:={"carton":.08,"empty_pail":.26,"watering_can":.31,"enamel_cup":.118}
static func source_world(world:Node)->bool:
	return is_instance_valid(world) and world.has_method("has_actual_dingle_c") and bool(world.call("has_actual_dingle_c"))
static func active(world:Node)->bool:
	if not source_world(world) or not ExperimentalFeatures.runtime_requested(ID) or not ExperimentalFeatures.unavailable_reason(ID).is_empty():return false
	var game:=world.get_parent()
	return is_instance_valid(game) and "next_gen_career" in game and bool(game.next_gen_career) and not bool(game.exploration_mode) and game.career!=null and int(game.career.mode)==CareerProgress.Mode.CAREER
static func crest_active(world:Node)->bool:
	return active(world) and ExperimentalFeatures.unavailable_reason(DingleCrest.FLAG).is_empty() and DingleCrest.active(world.regional_profile,true)
static func _normal(world:MountainWorld,p:Vector2)->Vector3:
	return Vector3(world.surface_fx_height(p.x-.5,p.y)-world.surface_fx_height(p.x+.5,p.y),1.,world.surface_fx_height(p.x,p.y-.5)-world.surface_fx_height(p.x,p.y+.5)).normalized()
static func _support(world:MountainWorld,p:Vector2,radius:float,min_normal:float,min_water:float,source_class:int=-1)->Dictionary:
	if not source_world(world):return {"ok":false,"reason":"actual C source unavailable"}
	var profile:Variant=world.regional_profile
	if profile==null or not profile.has_method("open_site") or not profile.has_method("class_at"):return {"ok":false,"reason":"actual source terrain API missing"}
	if source_class>=0 and int(profile.call("class_at",p))!=source_class:return {"ok":false,"reason":"source class does not match static C plan"}
	var points:Array[Vector2]=[p]
	for fraction:float in [.35,.70,1.]:
		for i in 16:points.append(p+Vector2.from_angle(TAU*float(i)/16.+.21*fraction)*radius*fraction)
	var min_seen:=1.;var min_seen_water:=INF;var max_delta:=0.
	for q in points:
		if not bool(profile.call("open_site",q)) or int(profile.call("class_at",q)) not in [8,12]:return {"ok":false,"reason":"outside dry unambiguous source grass field"}
		var h:=world.surface_fx_height(q.x,q.y)
		if not is_finite(h) or world.outside_map(Vector3(q.x,h,q.y)) or world.in_lake(q.x,q.y) or world.surface_kind(q.x,q.y) not in ["GRASS","DIRT"]:return {"ok":false,"reason":"invalid actual physical ground or wetted surface"}
		var n:=world.normal_at(q.x,q.y);var actual:=_normal(world,q)
		if not n.is_finite() or not actual.is_finite() or minf(n.y,actual.y)<min_normal:return {"ok":false,"reason":"actual physical grade outside safe recipe/gait"}
		var d:float=world.lake_distance(q.x,q.y)
		if is_nan(d) or d<min_water:return {"ok":false,"reason":"actual water clearance"}
		var delta:=absf(world.height(q.x,q.y)-h)
		if delta>.12:return {"ok":false,"reason":"visual/physical source support discrepancy"}
		min_seen=minf(min_seen,minf(n.y,actual.y));min_seen_water=minf(min_seen_water,d);max_delta=maxf(max_delta,delta)
	return {"ok":true,"actual_source_class":int(profile.call("class_at",p)),"actual_support_samples":points.size(),"actual_min_normal_y":min_seen,"actual_min_physical_water_m":min_seen_water if is_finite(min_seen_water) else -1.,"actual_max_height_delta_m":max_delta}
static func _clear(p:Vector2,radius:float,inventory:Dictionary,rings:Array[Vector3],prior:Array)->String:
	if not inventory.missing.is_empty():return "existing actual shape geometry missing"
	for body in inventory.bounds:
		var lo:Vector2=body.lo;var hi:Vector2=body.hi;var nearest:=Vector2(clampf(p.x,lo.x,hi.x),clampf(p.y,lo.y,hi.y))
		if p.distance_to(nearest)<radius+.55:return "existing actual collision "+str(body.id)
	for item in prior:
		if p.distance_to(Vector2(item.center))<maxf(2.10,radius+float(item.radius)+.65):return "existing selected full physical footprint "+str(item.id)
	for ring in rings:
		if p.distance_to(Vector2(ring.x,ring.z))<radius+RING_CLEAR_M:return "existing actual collectible approach"
	return ""
static func ground_ring_plan(world:MountainWorld)->Dictionary:
	var result:Dictionary={"centers":[],"heading":0.,"rejected":[],"source_sha256":Plan.SOURCE_SHA256}
	if not active(world):return result
	var inventory:=IrishWildlifePockets._inventory(world);var accepted:Array[Vector3]=[]
	var sites:Array=CrestPlan.RINGS if crest_active(world) else Plan.RINGS
	for p:Vector2 in sites:
		var support:=_support(world,p,RING_CLEAR_M,.90,4.)
		var reason:=_clear(p,RING_CLEAR_M,inventory,[],[])
		if not support.ok or not reason.is_empty():result.rejected.append({"site":[p.x,p.y],"reason":support.get("reason",reason)});continue
		accepted.append(Vector3(p.x,world.surface_fx_height(p.x,p.y)+1.15,p.y))
	# One complete coherent ring sequence only; never orphan a partial route.
	if accepted.size()!=sites.size():return result
	var a:Vector3=accepted[0];var b:Vector3=accepted[-1]
	result.heading=atan2(b.z-a.z,b.x-a.x);result.centers=accepted
	return result
static func _register_bounds(target:DescentTarget,inventory:Dictionary)->bool:
	var bounds:Array[Dictionary]=[]
	for node in target.find_children("*","CollisionShape3D",true,false):
		var c:=node as CollisionShape3D
		if c==null or c.disabled or c.shape==null:continue
		var owner:=c.get_parent() as PhysicsBody3D
		if owner==null or owner.collision_layer==0:continue
		var b:=IrishWildlifePockets._projected_bounds(c)
		if b.is_empty():return false
		b["id"]=target.target_id;bounds.append(b)
	if bounds.is_empty():return false
	inventory.bounds.append_array(bounds)
	return true
static func _prop_actual_support(world:MountainWorld,target:DescentTarget)->Dictionary:
	var count:=0;var min_gap:=INF
	for node in target.find_children("*","CollisionShape3D",true,false):
		var c:=node as CollisionShape3D
		if c==null or c.disabled or c.shape==null:continue
		var body:=c.get_parent() as PhysicsBody3D
		if body==null or body.collision_layer==0:continue
		var mesh:=c.shape.get_debug_mesh()
		if mesh==null:return {"ok":false,"reason":"actual prop collision mesh missing"}
		for v in mesh.get_faces():
			var p:Vector3=c.global_transform*v
			var h:=world.surface_fx_height(p.x,p.z)
			if not is_finite(h):return {"ok":false,"reason":"actual collision footprint leaves source map"}
			min_gap=minf(min_gap,p.y-h);count+=1
	return {"ok":count>0 and min_gap>=-.035 and min_gap<=.070,"actual_collision_vertices":count,"actual_min_ground_gap_m":min_gap if is_finite(min_gap) else -1.}
static func _discard(world:MountainWorld,target:DescentTarget)->void:
	world.targets.remove_child(target);target.free()
static func build(world:MountainWorld,rings:Array[Vector3])->Dictionary:
	var report:Dictionary={"active":active(world),"source_sha256":Plan.SOURCE_SHA256,"source_polygon_raw_sha256":Plan.SOURCE_POLYGON_RAW_SHA256,"source_only_candidates":true,"actual_props":[],"actual_animals":[],"rejected":[],"prior_target_count":world.target_count,"prior_wildlife_count":world.wildlife.size(),"no_trajectory_input":true}
	if not report.active:return report
	# The separate C world must start with no legacy authored actor placements.
	if world.target_count!=0 or world.targets.get_child_count()!=0 or not world.wildlife.is_empty():report.rejected.append({"reason":"unexpected legacy target inventory; no new actors added"});return report
	var inventory:=IrishWildlifePockets._inventory(world);var prior:Array=[]
	report["initial_actual_physical_shapes"]=inventory.bounds.size();report["missing_shape_geometry"]=inventory.missing
	if not inventory.missing.is_empty():return report
	var crest:=crest_active(world)
	var opening:=DingleCrest.origin(crest,OPENING)
	var props:Array=Plan.PROPS
	var animals:Array=Plan.ANIMALS
	if crest:
		props=CrestPlan.PROPS.duplicate()
		for row:Array in Plan.PROPS:
			if int(row[1])>=9:props.append(row)
		animals=Plan.ANIMALS.duplicate()
		animals.append_array(CrestPlan.ANIMALS)
	report["actual_crest"]=crest
	report["actual_crest_launch"]=DingleCrest.snapshot(world.regional_profile,crest,0.)
	report["expected_candidate_props"]=props.size();report["expected_candidate_animals"]=animals.size()
	for row:Array in props:
		var id:String=row[0];var p:Vector2=row[3];var recipe:String=row[5];var radius:float=row[6]
		var support:=_support(world,p,radius+.38,.88,3.,int(row[4]))
		var reason:=_clear(p,radius,inventory,rings,prior)
		if p.distance_to(opening)<4.2:reason="protected launch aperture"
		if not support.ok or not reason.is_empty() or not RECIPE_MASS.has(recipe):report.rejected.append({"id":id,"site":[p.x,p.y],"reason":support.get("reason",reason)});continue
		var target:=DescentTarget.new();target.name=id;target.target_id=id;target.kind=0;target.career_light_mass=CareerLightCarton.MASS
		target.set_meta("dingle_actual_placement",true);target.set_meta("dingle_actual_recipe",recipe);target.set_meta("dingle_source_class",row[4]);target.set_meta("dingle_source_polygon",row[8]);target.set_meta("irish_yielding_recipe",recipe)
		var n:=world.normal_at(p.x,p.y);var yaw:=deg_to_rad(float(row[7]));var f:=Vector3(sin(yaw),0,cos(yaw)).slide(n).normalized()
		target.position=Vector3(p.x,world.surface_fx_height(p.x,p.y),p.y)+n*(CareerLightCarton.SIZE.y*.5+.015)
		if f.length_squared()>.1:target.basis=Basis(n.cross(f).normalized(),n,f)
		world.targets.add_child(target);target.force_update_transform()
		var actual:RigidBody3D=target.light_body if recipe=="carton" else target.moving_body
		var qualified:=is_instance_valid(actual) and is_equal_approx(actual.mass,float(RECIPE_MASS[recipe]))
		if qualified:
			qualified=bool(actual.get("physical_recipe")=="starter_flat_pack") if recipe=="carton" else (actual is IrishYieldingProp and str(actual.get("recipe_id"))==recipe)
		var seat:=_prop_actual_support(world,target) if qualified else {"ok":false,"reason":"qualified actual recipe/body missing"}
		if not qualified or not seat.ok or not _register_bounds(target,inventory):
			report.rejected.append({"id":id,"reason":seat.get("reason","actual prop bottom support or physical shape failed"),"seat":seat});_discard(world,target);continue
		world.regional_cartons.append(target);world.target_count+=1;prior.append({"id":id,"center":p,"radius":radius})
		report.actual_props.append({"id":id,"pocket":row[1],"member":row[2],"site":[p.x,p.y],"actual_position":LabTrace.vec(actual.global_position),"recipe":recipe,"actual_mass_kg":actual.mass,"authored_source_polygon":row[8],"actual_source_visual_sha":str(actual.get("source_visual_hash")) if actual is IrishYieldingProp else "", "source_support":support,"actual_seat":seat})
	for row:Array in animals:
		var id:String=row[0];var p:Vector2=row[3];var kind:int=row[5];var radius:=IrishWildlifePockets.footprint(kind)
		var support:=_support(world,p,radius,.91 if kind in [3,5,6,7] else .88,4.,int(row[4]));var reason:=_clear(p,radius,inventory,rings,prior)
		if crest:
			var delta:=p-opening;var f:=Vector2.from_angle(deg_to_rad(DingleCrest.BASE_YAW_DEG))
			if delta.length()<38.+radius or (delta.length()<120. and delta.dot(f)<105. and absf(delta.cross(f))<24.+radius):reason="protected crest field and full gait aperture"
		elif p.x<38. or p.distance_to(OPENING)<38.+radius or (p.x<105. and absf(p.y)<24.+radius):reason="protected beginner field and full gait aperture"
		if not support.ok or not reason.is_empty():report.rejected.append({"id":id,"site":[p.x,p.y],"reason":support.get("reason",reason)});continue
		var model_path:String="res://assets/models/"+DescentTarget.ANIMAL_MODELS[kind-3]+".glb"
		if not ResourceLoader.exists(model_path) or not load(model_path) is PackedScene:report.rejected.append({"id":id,"reason":"licensed source rig unavailable"});continue
		var animal:=DescentTarget.new();animal.name=id;animal.target_id=id;animal.kind=kind;animal.position=Vector3(p.x,world.surface_fx_height(p.x,p.y)+.53,p.y)
		animal.set_meta("dingle_actual_placement",true);animal.set_meta("dingle_source_class",row[4]);animal.set_meta("dingle_source_polygon",row[6]);animal.set_meta("dingle_fauna_pocket",row[1]);world.targets.add_child(animal)
		if not is_instance_valid(animal.animal_model) or not is_instance_valid(animal.animal_skeleton) or not is_instance_valid(animal.animal_animation):report.rejected.append({"id":id,"reason":"actual licensed skeletal actor failed"});_discard(world,animal);continue
		IrishWildlifePockets._place(world,animal,p,int(row[1]),int(row[2]));animal.force_update_transform()
		if not _register_bounds(animal,inventory):report.rejected.append({"id":id,"reason":"actual animal collision missing"});_discard(world,animal);continue
		world.wildlife.append(animal);world.target_count+=1;prior.append({"id":id,"center":p,"radius":radius})
		report.actual_animals.append({"id":id,"pocket":row[1],"member":row[2],"site":[p.x,p.y],"actual_position":LabTrace.vec(animal.global_position),"kind":kind,"authored_source_polygon":row[6],"actual_mass_kg":animal.physical_animal_mass(),"actual_gait_radius_m":radius,"licensed_rig":model_path,"source_support":support})
	report.actual_target_count=world.target_count;report.actual_wildlife_count=world.wildlife.size()
	return report
