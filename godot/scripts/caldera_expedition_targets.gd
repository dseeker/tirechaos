class_name CalderaExpeditionTargets
extends RefCounted
## Optional fixed field of ordinary finite-mass catalog equipment. Placement
## is deterministic from the terrain, occupancy, and independent spatial
## strata only; no trajectory or player-state samples enter this file.
const FLAG:="--caldera-expedition-targets"
const EQUIPMENT: Array[String]=["road_barricade","equipment_trolley","warning_cones","sample_canisters","field_generator","fire_watch_cabinet","survey_battery_cart","hose_manifold","radiator_stack","portable_fan"]
const NEAR_BANDS: Array[Vector2]=[Vector2(11.5,15.8),Vector2(19.0,26.0),Vector2(33.0,49.0)]
const OUTER_BANDS: Array[Vector2]=[Vector2(145,235),Vector2(295,430),Vector2(540,730),Vector2(830,1080),Vector2(1220,1450),Vector2(1570,1820)]
const MAX_TARGETS:=80 # 24 independent rim sites + 48 outer sites, reserved headroom.
static func enabled(world:MountainWorld)->bool:
	return world.regional_profile is CalderaErodedRegion and WorldPreviewProfile.enabled(FLAG)

static func build(world:MountainWorld)->Array[Dictionary]:
	var profile:=world.regional_profile as CalderaErodedRegion
	var occupied:Array[Vector3]=[]
	for t in world.targets.get_children():occupied.append(Vector3(t.position.x,t.position.z,1.8))
	for body in world.scenery.fixed:occupied.append(Vector3(body.position.x,body.position.z,3.0))
	for body in world.scenery.loose:occupied.append(Vector3(body.position.x,body.position.z,2.0))
	for body in world.find_children("*","StaticBody3D",true,false):
		if body.is_in_group("terrain_obstacle"):
			occupied.append(Vector3(body.global_position.x,body.global_position.z,float(body.radius_m)+2.0 if body is VoxelSnowOutcrop else 3.2))
	var rocks:=world.caldera_rock_landscape
	if is_instance_valid(rocks):
		for placement in rocks.placements:
			occupied.append(Vector3(placement.p.x,placement.p.y,placement.radius))
		if is_instance_valid(rocks.distributed):
			for placement in rocks.distributed.plans:
				occupied.append(Vector3(placement.p.x,placement.p.y,placement.radius))
	var out:Array[Dictionary]=[]
	# One separate site in each compass octant and distance band. Near sites
	# remain sparse; at least ~3m between actual equipment silhouettes.
	for band in NEAR_BANDS.size():
		for sector in 8:
			_author(world,profile,out,occupied,band,sector,NEAR_BANDS[band],true)
	# Independent survey/catchment stations across the entire massif, not a
	# continuation of a launch guide. No density adapts to recorded runs.
	for band in OUTER_BANDS.size():
		for sector in 8:
			_author(world,profile,out,occupied,band+NEAR_BANDS.size(),sector,OUTER_BANDS[band],false)
	return out

static func _author(world:MountainWorld,profile:CalderaRegion,out:Array[Dictionary],occupied:Array[Vector3],band:int,sector:int,interval:Vector2,near:bool)->void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=451023+band*89563+sector*61937
	var id:=EQUIPMENT[(band*3+sector*7)%EQUIPMENT.size()]
	var parts:=RegionalTargetCatalog.build(id)
	if parts.is_empty():return
	var points:=PackedVector3Array()
	for part in parts:
		var shape:Shape3D=part.shape
		var tr:Transform3D=part.transform
		if shape is ConvexPolygonShape3D:
			for q in shape.points:points.append(tr*q)
		else:
			var box:=part.mesh.get_aabb() as AABB
			for i in 8:points.append(tr*box.get_endpoint(i))
	for attempt in 30:
		var radius:=rng.randf_range(interval.x,interval.y)
		var theta:=TAU*sector/8.0+rng.randf_range(-.30,.30)
		var p:=CalderaRadialRegion.START_RIM+Vector2.from_angle(theta)*radius if near else (profile.call("route_point",radius,(sector+2)%8,rng.randf_range(-42.0,42.0)) as Vector2)
		var y:=world.surface_fx_height(p.x,p.y)
		if world.outside_map(Vector3(p.x,y,p.y)) or profile.lava_signed_distance(p.x,p.y)<4.0:continue
		var n:=Vector3(world.surface_fx_height(p.x-.4,p.y)-world.surface_fx_height(p.x+.4,p.y),.8,world.surface_fx_height(p.x,p.y-.4)-world.surface_fx_height(p.x,p.y+.4)).normalized()
		if n.y<(.73 if near else .80):continue
		var yaw:=theta+PI*.5+rng.randf_range(-.65,.65)
		var axis:=Vector3(cos(yaw),0,sin(yaw)).slide(n).normalized()
		var basis:=Basis(axis,n,axis.cross(n))
		var footprint:=0.0
		var seat:=-INF
		var base_seat_min:=INF
		for vertex in points:
			var q:=basis*vertex
			footprint=maxf(footprint,Vector2(q.x,q.z).length())
			var support:=world.surface_fx_height(p.x+q.x,p.y+q.z)-q.y
			seat=maxf(seat,support)
			if vertex.y<-.39:base_seat_min=minf(base_seat_min,support)
		if seat-base_seat_min>.24:continue # no floating unsupported feet on rocks
		if occupied.any(func(other):return p.distance_to(Vector2(other.x,other.y))<footprint+other.z+(.9 if near else 2.2)):continue
		if out.size()>=MAX_TARGETS:return
		var target:=DescentTarget.new()
		target.kind=0 # same ordinary equipment classification / score rules as crate sites
		target.prop_catalog_id=id
		target.target_id=("B3-PITON-%02d-%02d" if profile is PitonSurveyRegion else ("B3-SURVEY-%02d-%02d" if profile is KilaueaSurveyRegion else "B3-EXP-%02d-%02d"))%[band,sector]
		target.name=target.target_id
		target.transform=Transform3D(basis,Vector3(p.x,seat-.018,p.y))
		world.targets.add_child(target)
		world.target_count+=1
		for visual in target.find_children("*","MeshInstance3D",true,false):
			visual.visibility_range_end=260.0 if WebProfile.compatibility() else 420.0
			visual.visibility_range_end_margin=30.0
		occupied.append(Vector3(p.x,p.y,footprint+1.5))
		out.append({"id":target.target_id,"catalog":id,"position":p,"band":band,"sector":sector,"near":near,"radius_m":footprint,"normal_y":n.y,"lava_clearance_m":profile.lava_signed_distance(p.x,p.y),"seat_spread_m":seat-base_seat_min})
		return

# Same ordinary finite-mass equipment and seating process, independently
# stratified about the measured rim; invalid steep/off-map sites rejected.
static func build_survey(world:MountainWorld,profile:KilaueaSurveyRegion)->Array[Dictionary]:
	var occupied:Array[Vector3]=[]
	var out:Array[Dictionary]=[]
	for band in NEAR_BANDS.size():
		for sector in 8:_author(world,profile,out,occupied,band,sector,NEAR_BANDS[band],true)
	for band in OUTER_BANDS.size():
		for sector in 8:_author(world,profile,out,occupied,band+NEAR_BANDS.size(),sector,OUTER_BANDS[band],false)
	return out

# Same ordinary finite-mass catalog and independent band/sector seating,
# never recorded-path matching or changed score rules.
static func build_piton(world:MountainWorld,profile:PitonSurveyRegion)->Array[Dictionary]:
	var occupied:Array[Vector3]=[]
	var out:Array[Dictionary]=[]
	for band in NEAR_BANDS.size():
		for sector in 8:_author(world,profile,out,occupied,band,sector,NEAR_BANDS[band],true)
	for band in OUTER_BANDS.size():
		for sector in 8:_author(world,profile,out,occupied,band+NEAR_BANDS.size(),sector,OUTER_BANDS[band],false)
	return out
