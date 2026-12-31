class_name IrishStarterPlayfield
extends RefCounted
## Optional authored early field of genuine light targets. Stable locations
## independent of the selected tire, launch heading, trajectory and score.
## No barriers, rails, guided motion, guaranteed contacts or altered ground.
const SourceProps=preload("res://scripts/irish_starter_source_props.gd")
const PROP_RADIUS_M:=.43
const GROUP_CAPS:=[7,6,6,9]
# Separate irregular approachable pockets, with clear open gaps. Coordinates
# are authored offsets in original game world, not sampled from tire traces.
# Local yaw is only pose; all physics is the existing target/recipe system.
const POCKETS:=[
	[
		[Vector2(-7.3,-1.7),"farm_lath",18.],[Vector2(-6.2,2.1),"empty_pail",-27.],
		[Vector2(-3.4,.15),"carton",10.],[Vector2(-1.3,-3.3),"carton",-25.],
		[Vector2(.5,2.8),"farm_lath",71.],[Vector2(3.6,-.6),"empty_pail",15.],
		[Vector2(6.2,2.4),"carton",-42.],[Vector2(8.4,-1.5),"carton",18.],
		[Vector2(8.7,4.7),"orchard_apple",10.],[Vector2(4.5,-8.2),"loose_field_pebble",0.]
	],
	[
		[Vector2(12.7,-1.4),"farm_lath",34.],[Vector2(14.2,3.8),"carton",-20.],
		[Vector2(16.6,-5.7),"empty_pail",13.],[Vector2(18.7,1.3),"carton",61.],
		[Vector2(21.5,-.2),"farm_lath",-46.],[Vector2(22.8,-11.8),"carton",28.],
		[Vector2(24.3,9.2),"empty_pail",73.],[Vector2(25.5,-5.9),"orchard_apple",0.],
		[Vector2(27.2,2.2),"carton",-35.],[Vector2(18.3,16.9),"farm_lath",22.]
	],
	[
		[Vector2(31.7,.5),"empty_pail",0.],[Vector2(33.4,-12.5),"farm_lath",-23.],
		[Vector2(36.8,5.6),"carton",52.],[Vector2(39.5,-3.4),"carton",15.],
		[Vector2(42.2,8.0),"farm_lath",82.],[Vector2(46.8,-1.1),"carton",-31.],
		[Vector2(49.3,14.4),"empty_pail",12.],[Vector2(53.5,-10.3),"loose_field_pebble",0.],
		[Vector2(39.0,-20.4),"carton",41.],[Vector2(50.5,24.3),"farm_lath",-56.]
	],
	[
		[Vector2(62.1,4.1),"carton",11.],[Vector2(66.9,-12.1),"empty_pail",-31.],
		[Vector2(72.4,10.8),"farm_lath",63.],[Vector2(75.2,-4.7),"carton",-12.],
		[Vector2(83.6,6.6),"carton",29.],[Vector2(88.5,-17.8),"farm_lath",44.],
		[Vector2(96.2,-1.6),"empty_pail",19.],[Vector2(102.8,13.7),"carton",-42.],
		[Vector2(113.4,3.2),"orchard_apple",0.],[Vector2(123.9,-8.8),"farm_lath",72.],
		[Vector2(135.5,15.1),"carton",-50.],[Vector2(145.1,-3.6),"empty_pail",15.]
	]
]
# Second independent authored field: broad geometric aim sectors around the
# original x=-12 launch (inner +/-10, middle +/-25, outside +/-45). Each
# pocket staggers depth and sideways offsets instead of a continuous row.
# No observed tire trajectory was used. Clearances skip, never relocate.
const FAN_CAPS:=[8,8,8,8,5,5,7,5,5]
const FAN_NAMES:=["inner_south","inner_north","middle_south","middle_north","outer_south","outer_north","farmyard_center","outer_south_followthrough","outer_north_followthrough"]
const FAN_POCKETS:=[
	[
		[Vector2(-5.3,-2.8),"carton",22.],
		[Vector2(6.6,-2.1),"carton",-37.],
		[Vector2(15.1,-3.6),"farm_lath",54.],
		[Vector2(25.2,-7.2),"carton",15.],
		[Vector2(-2.2,-1.7),"empty_pail",9.],
		[Vector2(9.2,-3.4),"empty_pail",-23.],
		[Vector2(18.9,-4.8),"carton",42.],
		[Vector2(28.7,-7.9),"farm_lath",71.],
		[Vector2(1.,-2.),"carton",-14.],
		[Vector2(4.,-3.3),"farm_lath",63.],
		[Vector2(11.9,-4.3),"carton",28.],
		[Vector2(22.5,-5.7),"empty_pail",-31.]
	],
	[
		[Vector2(-4.6,2.4),"carton",7.],
		[Vector2(8.7,2.1),"carton",68.],
		[Vector2(16.2,4.1),"farm_lath",-49.],
		[Vector2(26.,6.),"carton",31.],
		[Vector2(-1.5,1.8),"empty_pail",14.],
		[Vector2(10.3,4.7),"empty_pail",-12.],
		[Vector2(19.6,5.3),"carton",-66.],
		[Vector2(29.6,8.),"farm_lath",73.],
		[Vector2(2.4,3.8),"carton",49.],
		[Vector2(5.4,3.8),"farm_lath",-22.],
		[Vector2(13.1,5.7),"carton",17.],
		[Vector2(23.1,7.1),"empty_pail",8.]
	],
	[
		[Vector2(-6.5,-4.5),"carton",40.],
		[Vector2(5.9,-7.7),"carton",-34.],
		[Vector2(15.7,-15.),"carton",63.],
		[Vector2(22.1,-16.2),"carton",-17.],
		[Vector2(-3.5,-6.),"empty_pail",9.],
		[Vector2(8.5,-9.3),"carton",31.],
		[Vector2(18.6,-12.1),"farm_lath",-43.],
		[Vector2(29.5,-20.4),"carton",52.],
		[Vector2(2.7,-10.),"farm_lath",74.],
		[Vector2(10.4,-12.7),"empty_pail",18.],
		[Vector2(25.3,-18.5),"empty_pail",39.],
		[Vector2(28.2,-15.6),"farm_lath",-27.]
	],
	[
		[Vector2(-6.2,4.8),"carton",-38.],
		[Vector2(8.2,8.6),"carton",56.],
		[Vector2(15.1,11.),"carton",-27.],
		[Vector2(25.1,18.3),"carton",19.],
		[Vector2(-2.2,8.5),"empty_pail",0.],
		[Vector2(5.8,10.6),"farm_lath",73.],
		[Vector2(21.2,17.4),"carton",-59.],
		[Vector2(29.7,21.),"carton",37.],
		[Vector2(1.2,9.5),"farm_lath",45.],
		[Vector2(11.3,12.8),"empty_pail",18.],
		[Vector2(18.3,15.2),"farm_lath",-11.],
		[Vector2(28.4,16.9),"empty_pail",-14.]
	],
	[
		[Vector2(-6.8,-7.8),"carton",22.],
		[Vector2(0.5,-13.1),"farm_lath",-40.],
		[Vector2(7.7,-20.4),"carton",58.],
		[Vector2(15.3,-28.3),"carton",-16.],
		[Vector2(-3.8,-10.5),"empty_pail",9.],
		[Vector2(4.5,-17.8),"carton",-49.],
		[Vector2(11.8,-24.7),"farm_lath",62.],
		[Vector2(18.1,-31.),"orchard_apple",0.]
	],
	[
		[Vector2(-7.,7.5),"carton",24.],
		[Vector2(1.,14.4),"farm_lath",-63.],
		[Vector2(9.2,22.),"carton",15.],
		[Vector2(16.,27.5),"carton",48.],
		[Vector2(-3.3,11.2),"empty_pail",8.],
		[Vector2(5.3,17.3),"carton",-38.],
		[Vector2(12.7,25.9),"farm_lath",71.],
		[Vector2(18.6,31.6),"loose_field_pebble",0.]
	]
	, [
		# Irregular farmyard spill beyond the first tee: an open approach,
		# separate staggered objects, and a bypass on either side.
		[Vector2(12.,.1),"carton",29.],
		[Vector2(16.1,-.15),"empty_pail",-19.],
		[Vector2(20.3,1.25),"carton",54.],
		[Vector2(24.4,-1.15),"carton",-23.],
		[Vector2(28.6,.65),"empty_pail",13.],
		[Vector2(34.1,-1.5),"carton",-52.],
		[Vector2(39.4,1.1),"carton",42.],
		[Vector2(16.8,1.6),"carton",7.],
		[Vector2(22.7,-2.0),"empty_pail",-21.],
		[Vector2(30.2,-2.5),"carton",39.],
		[Vector2(36.5,2.7),"carton",-13.]
	], [
		# Beyond the initial wide fan, independent loose supply pockets.
		[Vector2(20.8,-27.5),"carton",15.],
		[Vector2(25.3,-32.8),"empty_pail",-39.],
		[Vector2(29.8,-36.2),"carton",51.],
		[Vector2(35.5,-39.4),"carton",-21.],
		[Vector2(42.8,-44.3),"empty_pail",16.],
		[Vector2(27.5,-25.1),"carton",-35.],
		[Vector2(34.1,-31.2),"carton",58.]
	], [
		[Vector2(21.3,29.8),"carton",-12.],
		[Vector2(25.8,33.7),"empty_pail",41.],
		[Vector2(31.5,36.1),"carton",-58.],
		[Vector2(37.1,39.6),"carton",25.],
		[Vector2(44.2,45.1),"empty_pail",-14.],
		[Vector2(27.1,26.8),"carton",49.],
		[Vector2(34.6,32.4),"carton",-42.]
	]
]

static func build(world:MountainWorld,protected_rings:Array[Vector3])->Dictionary:
	var report:Dictionary={"accepted":[],"rejected":[],"group_counts":[0,0,0,0],"max_count":28,"placement_static":true,"fan_accepted":[],"fan_rejected":[],"fan_group_counts":[0,0,0,0,0,0,0,0,0],"fan_group_names":FAN_NAMES,"fan_max_count":59,"fan_candidate_count":89}
	if world.biome!=0 or not world.regional_profile is IrishRegionalTerrain or world.regional_profile is IrishMappedTerrain:return report
	var index:=0
	var bounds_cache:Dictionary={}
	var obstacles:Array[Node]=world.get_tree().get_nodes_in_group("terrain_obstacle")
	var ramps:Array[Node]=world.get_tree().get_nodes_in_group("trick_ramp")
	var source_rings:Array=[]
	for ring in protected_rings:source_rings.append(LabTrace.vec(ring))
	report["original_protected_ring_centers"]=source_rings
	report["actual_existing_ramp_count"]=ramps.filter(func(b):return world.is_ancestor_of(b)).size()
	for group:int in POCKETS.size():
		for recipe:Array in POCKETS[group]:
			var p:Vector2=recipe[0]
			var id:="B0-STARTER-%02d"%index
			index+=1
			if int(report.group_counts[group])>=GROUP_CAPS[group]:
				report.rejected.append({"id":id,"site":[p.x,p.y],"reason":"authored pocket cap"});continue
			var why:=clearance_reason(world,p,bounds_cache,obstacles,protected_rings,ramps)
			if not why.is_empty():
				report.rejected.append({"id":id,"site":[p.x,p.y],"reason":why});continue
			var t:=DescentTarget.new();t.kind=0;t.career_light_mass=CareerLightCarton.MASS
			t.target_id=id;t.name=id
			# Recipe is merely a pre-add design label. Separate independently
			# qualified physics flag owns whether it remains a real carton.
			var actual_recipe:=SourceProps.replacement(str(recipe[1]),p,index-1,false)
			t.set_meta("irish_yielding_recipe",actual_recipe)
			t.set_meta("irish_starter_group",group)
			t.position=Vector3(p.x,world.surface_fx_height(p.x,p.y)+DescentTarget.LIGHT_SIZE.y*.5+.015,p.y)
			var n:=world.normal_at(p.x,p.y)
			var yaw:=deg_to_rad(float(recipe[2]))
			var f:=Vector3(sin(yaw),0,cos(yaw)).slide(n).normalized()
			if f.length_squared()>.1:t.basis=Basis(n.cross(f).normalized(),n,f)
			world.targets.add_child(t)
			world.regional_cartons.append(t)
			world.target_count+=1
			report.group_counts[group]=int(report.group_counts[group])+1
			report.accepted.append({"id":id,"site":[p.x,p.y],"recipe":actual_recipe,"yaw_deg":recipe[2],"normal_y":n.y,"group":group,"actual_position":LabTrace.vec(t.global_position)})
	# The original source loop, caps, placements and report remain exact.
	# New deterministic field is strictly appended afterwards.
	var fan_index:=0
	for group:int in FAN_POCKETS.size():
		for recipe:Array in FAN_POCKETS[group]:
			var p:Vector2=recipe[0]
			var id:="B0-STARTER-FAN-%02d"%fan_index
			fan_index+=1
			if int(report.fan_group_counts[group])>=FAN_CAPS[group]:
				report.fan_rejected.append({"id":id,"site":[p.x,p.y],"reason":"authored fan pocket cap"});continue
			if group<6 and absf(p.y)<1.6:
				report.fan_rejected.append({"id":id,"site":[p.x,p.y],"reason":"existing central starter corridor kept open"});continue
			var why:=clearance_reason(world,p,bounds_cache,obstacles,protected_rings,ramps,true)
			if not why.is_empty():
				report.fan_rejected.append({"id":id,"site":[p.x,p.y],"reason":why});continue
			var t:=DescentTarget.new();t.kind=0;t.career_light_mass=CareerLightCarton.MASS
			t.target_id=id;t.name=id
			var actual_recipe:=SourceProps.replacement(str(recipe[1]),p,fan_index-1,true)
			t.set_meta("irish_yielding_recipe",actual_recipe)
			t.set_meta("irish_starter_group",4+group)
			t.set_meta("irish_starter_fan_group",str(FAN_NAMES[group]))
			t.position=Vector3(p.x,world.surface_fx_height(p.x,p.y)+DescentTarget.LIGHT_SIZE.y*.5+.015,p.y)
			var n:=world.normal_at(p.x,p.y)
			var yaw:=deg_to_rad(float(recipe[2]))
			var f:=Vector3(sin(yaw),0,cos(yaw)).slide(n).normalized()
			if f.length_squared()>.1:t.basis=Basis(n.cross(f).normalized(),n,f)
			world.targets.add_child(t)
			world.regional_cartons.append(t)
			world.target_count+=1
			report.fan_group_counts[group]=int(report.fan_group_counts[group])+1
			report.fan_accepted.append({"id":id,"site":[p.x,p.y],"recipe":actual_recipe,"yaw_deg":recipe[2],"normal_y":n.y,"group":group,"group_name":FAN_NAMES[group],"actual_position":LabTrace.vec(t.global_position)})
	report["total_accepted_count"]=report.accepted.size()+report.fan_accepted.size()
	return report

static func clearance_reason(world:MountainWorld,p:Vector2,bounds_cache:Dictionary,obstacles:Array[Node],protected_rings:Array[Vector3],ramps:Array[Node],fan_cluster:bool=false,excluded_target:DescentTarget=null)->String:
	if p.distance_to(Vector2(world.START,0.))<4.2:return "clear original launch aperture"
	# Preserve actual existing optional route layout and ramp access. The
	# original challenge planner runs first, and never sees these additions.
	for ring in protected_rings:
		if p.distance_to(Vector2(ring.x,ring.z))<CampaignChallenges.RING_RADIUS+.75:return "original optional ring approach"
	for ramp in ramps:
		if ramp is Node3D and world.is_ancestor_of(ramp) and not body_clear(ramp,p,PROP_RADIUS_M+.65,bounds_cache):return "original actual skill ramp"
	for delta:Vector2 in [Vector2.ZERO,Vector2.RIGHT*PROP_RADIUS_M,Vector2.LEFT*PROP_RADIUS_M,Vector2.UP*PROP_RADIUS_M,Vector2.DOWN*PROP_RADIUS_M]:
		var q:=p+delta
		var h:=world.surface_fx_height(q.x,q.y)
		if not is_finite(h) or world.outside_map(Vector3(q.x,h,q.y)) or world.in_lake(q.x,q.y):return "invalid playable ground"
		if world.surface_kind(q.x,q.y) in ["WATER","LAVA","ICE","BASALT"] or world.normal_at(q.x,q.y).y<.85:return "unsafe physical source ground"
	for t in world.targets.get_children():
		if not t is DescentTarget or t==excluded_target:continue
		var other:=Vector2(t.global_position.x,t.global_position.z)
		var gap:=3.2 if t.kind>=3 else ((1.20 if fan_cluster else 1.75) if t.career_light_mass>0. else 2.6)
		if p.distance_to(other)<gap or not body_clear(t,p,PROP_RADIUS_M+.25,bounds_cache):return "existing target "+t.target_id
	if is_instance_valid(world.scenery):
		for b in world.scenery.fixed:
			if p.distance_to(Vector2(b.global_position.x,b.global_position.z))<1.9 or not body_clear(b,p,PROP_RADIUS_M+.4,bounds_cache):return "existing fixed scenery"
		for b in world.scenery.loose:
			if p.distance_to(Vector2(b.global_position.x,b.global_position.z))<1.4 or not body_clear(b,p,PROP_RADIUS_M+.25,bounds_cache):return "existing loose scenery"
	if is_instance_valid(world.irish_rock_field):
		for record in world.irish_rock_field.records:
			var b:Node3D=record.body
			var span:Vector3=record.mesh.get_aabb().size*record.transform.basis.get_scale()
			if p.distance_to(Vector2(b.global_position.x,b.global_position.z))<maxf(span.x,span.z)*.5+PROP_RADIUS_M+.4 or not body_clear(b,p,PROP_RADIUS_M+.4,bounds_cache):return "existing authored rock"
	if is_instance_valid(world.farm_props):
		for shelter in world.farm_props.shelter_sites():
			if p.distance_to(shelter)<4.7:return "existing farm shelter"
		for b in world.farm_props.get_children():
			if b is StaticBody3D and not body_clear(b,p,PROP_RADIUS_M+.55,bounds_cache):return "existing farm collision"
	for b in obstacles:
		if b is Node3D and world.is_ancestor_of(b) and not body_clear(b,p,PROP_RADIUS_M+.4,bounds_cache):return "existing terrain obstacle"
	return ""

static func body_clear(body:Node3D,p:Vector2,margin:float,bounds_cache:Dictionary)->bool:
	# Synchronous source construction: geometry does not move between these
	# candidate reads. Cache actual collision bounds once per stable body.
	var key:=body.get_instance_id()
	if not bounds_cache.has(key):
		var bounds:Array[AABB]=[]
		for child in body.find_children("*","CollisionShape3D",true,false):
			var c:=child as CollisionShape3D
			if not is_instance_valid(c) or c.disabled or not is_instance_valid(c.shape):continue
			var mesh:=c.shape.get_debug_mesh()
			if not is_instance_valid(mesh):continue
			bounds.append(c.global_transform*mesh.get_aabb())
		bounds_cache[key]=bounds
	for b:AABB in bounds_cache[key]:
		var end:=b.end
		var nearest:=Vector2(clampf(p.x,b.position.x,end.x),clampf(p.y,b.position.z,end.z))
		if p.distance_to(nearest)<margin:return false
	return true
