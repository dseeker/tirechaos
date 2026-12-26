class_name FreeExplorePlacement
extends RefCounted
## The map is a planner, not a terrain editor. Confirmation asks the actual
## resident physics surface; no coordinate is ever accepted while rolling.
const SCENE="res://scenes/descent_explore.tscn"
const RUNTIME_META="free_explore_runtime"
const STAGE_META="free_explore_stage"
const MAX_SLOPE_DEG:=42.0
const MIN_NORMAL_Y:=0.7431448

static func bounds(world:Node3D)->Rect2:
	if world.has_method("physical_bounds"):
		var b:Array=world.call("physical_bounds")
		return Rect2(Vector2(b[0],b[2]),Vector2(b[1]-b[0],b[3]-b[2]))
	var dem:Resource=EverestTerrain.DEM if world is EverestTerrain else SwissTerrain.DEM
	return Rect2(dem.origin_m,Vector2(dem.dimensions-Vector2i.ONE)*dem.spacing_m)

static func ground(world:Node3D,p:Vector2)->float:
	return float(world.call("surface_fx_height",p.x,p.y)) if world.has_method("surface_fx_height") else float(world.call("height",p.x,p.y))

static func altitude(world:Node3D,y:float)->float:
	return float(world.call("altitude_m",y)) if world.has_method("altitude_m") else y

static func unsafe(world:Node3D,p:Vector2,spec:Dictionary)->String:
	if not p.is_finite() or spec.is_empty():return "Invalid launch coordinates."
	var radius:=float(spec.radius);var width:=float(spec.width)
	var margin:=maxf(radius,width*.5)+1.0
	if not bounds(world).grow(-margin).has_point(p):return "Outside the playable terrain or too close to its edge."
	for offset in [Vector2.ZERO,Vector2.RIGHT*radius,Vector2.LEFT*radius,Vector2.UP*radius,Vector2.DOWN*radius]:
		var q:Vector2=p+offset;var y:=ground(world,q)
		if not is_finite(y) or bool(world.call("outside_map",Vector3(q.x,y,q.y))):return "No valid terrain at this point."
		if world.has_method("surface_kind"):
			var kind:String=world.call("surface_kind",q.x,q.y)
			if kind in ["LAVA","WATER"]:return "Cannot seat the tire in water or lava. Choose nearby solid ground."
		var normal:Vector3=world.call("normal_at",q.x,q.y)
		if not normal.is_finite() or normal.y<MIN_NORMAL_Y:return "Too steep to stage a tire safely (over 42°). Choose a gentler ledge."
	return ""

static func seat_y(world:Node3D,p:Vector2,spec:Dictionary,east_angle:float)->float:
	var r:=float(spec.radius);var w:=float(spec.width)
	var forward:=Vector2(cos(east_angle),sin(east_angle));var axis:=Vector2(-forward.y,forward.x)
	var top:=ground(world,p)+r
	for i in 13:
		var theta:=lerpf(-PI*.5,PI*.5,float(i)/12.)
		for j in [-.5,-.25,0.,.25,.5]:
			var q:=p+forward*r*sin(theta)+axis*w*float(j)
			top=maxf(top,ground(world,q)+r*cos(theta))
	return top+.15

static func sync(world:Node3D,p:Vector2)->void:
	var focus:=Vector3(p.x,ground(world,p),p.y)
	if world.has_method("sync_region"):world.call("sync_region",focus)
	elif world.has_method("request_chunks"):world.call("request_chunks",focus)

static func sync_site(game:Node3D,world:Node3D,p:Vector2)->void:
	sync(world,p)
	var focus:=Vector3(p.x,ground(world,p),p.y)
	for property in ["targets","landmarks"]:
		if property in game:
			var node:Variant=game.get(property)
			if is_instance_valid(node) and node.has_method("sync"):node.call("sync",focus)

static func is_ground(world:Node3D,body:Object)->bool:
	if body==null:return false
	if world is MountainWorld:return body==world.surface
	if body is Node:return body.is_in_group("everest_snow_surface") or body.is_in_group("swiss_snow_surface")
	return false

static func validate(game:Node3D,world:Node3D,p:Vector2,spec:Dictionary,east_angle:float)->Dictionary:
	if game.get("state")!="READY" or not game.get("career").exploring():return {"ok":false,"reason":"Placement is only available before releasing the tire."}
	var reason:=unsafe(world,p,spec)
	if not reason.is_empty():return {"ok":false,"reason":reason}
	# Only the selected point is streamed; no all-map physics expansion.
	var previous:Vector3=game.tire.global_position
	sync_site(game,world,p)
	await game.get_tree().physics_frame
	await game.get_tree().physics_frame
	if not is_instance_valid(game) or not is_instance_valid(world) or game.get("state")!="READY" or not game.get("career").exploring():return {"ok":false,"reason":"Launch changed while checking ground."}
	var y:=ground(world,p)
	var space:=world.get_world_3d().direct_space_state
	var ray:=PhysicsRayQueryParameters3D.create(Vector3(p.x,y+80.0,p.y),Vector3(p.x,y-80.0,p.y),1)
	var hit:=space.intersect_ray(ray)
	if hit.is_empty() or not is_ground(world,hit.get("collider")):
		sync_site(game,world,Vector2(previous.x,previous.z));return {"ok":false,"reason":"The physical ground is obstructed or is not resident. Choose a clear point."}
	var normal:Vector3=hit.normal;var actual:Vector3=hit.position
	if normal.y<MIN_NORMAL_Y or absf(actual.y-y)>maxf(.75,float(spec.radius)*.5):
		sync_site(game,world,Vector2(previous.x,previous.z));return {"ok":false,"reason":"The exact collision surface is too steep or uneven here."}
	var seat:=Vector3(p.x,maxf(seat_y(world,p,spec,east_angle),actual.y+float(spec.radius)+.15),p.y)
	var cylinder:=CylinderShape3D.new();cylinder.radius=float(spec.radius);cylinder.height=float(spec.width)
	var shape:=PhysicsShapeQueryParameters3D.new();shape.shape=cylinder;shape.collision_mask=1|2|8
	shape.exclude=[game.tire.get_rid()];shape.transform=Transform3D(Basis(Vector3.UP,-east_angle)*Basis(Vector3.RIGHT,PI*.5),seat)
	if not space.intersect_shape(shape,1).is_empty():
		sync_site(game,world,Vector2(previous.x,previous.z));return {"ok":false,"reason":"The tire does not fit freely on this landing spot. Move the marker a little."}
	return {"ok":true,"position":seat,"ground_y":actual.y,"normal_y":normal.y,"point":p}

# Heading can be adjusted after placement; recheck the physical collision
# envelope at the actual launch pose before opening the solver attempt.
static func release_safe(game:Node3D,world:Node3D,p:Vector2,spec:Dictionary,east_angle:float)->String:
	var reason:=unsafe(world,p,spec)
	if not reason.is_empty():return reason
	var seat:=Vector3(p.x,seat_y(world,p,spec,east_angle),p.y)
	var cylinder:=CylinderShape3D.new();cylinder.radius=float(spec.radius);cylinder.height=float(spec.width)
	var q:=PhysicsShapeQueryParameters3D.new();q.shape=cylinder;q.collision_mask=1|2|8;q.exclude=[game.tire.get_rid()]
	q.transform=Transform3D(Basis(Vector3.UP,-east_angle)*Basis(Vector3.RIGHT,PI*.5),seat)
	return "This heading is obstructed. Adjust aim or choose another launch point." if not world.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty() else ""
