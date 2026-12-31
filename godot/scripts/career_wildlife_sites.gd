class_name CareerWildlifeSites
extends RefCounted
## Habitat pockets bring a handful of existing licensed rigs into view from
## several launch headings. Existing random sites, physical geography and
## targets stay intact; reuse distant same-species individuals where possible.
## Never place an animal at the straight default starter-tray trajectory.
const FIELDS:=[
	[[3,Vector2(1.0,-6.8)],[6,Vector2(4.0,7.8)],[5,Vector2(14.0,-11.0)],[4,Vector2(-3.0,5.5)],[8,Vector2(19.0,14.0)],[7,Vector2(27.0,-16.0)]],
	[[6,Vector2(2.0,-7.2)],[4,Vector2(-1.0,6.6)],[7,Vector2(13.0,14.0)],[8,Vector2(19.0,-12.0)]],
	[[4,Vector2(5.5,8.0)],[7,Vector2(21.0,-17.0)]],
	[],
	[[4,Vector2(20.0,-12.0)],[7,Vector2(122.0,16.0)]],
	[]
]
const LABELS:=["dairy_cow","mountain_hare","pig","sheep","roe_deer","red_fox"]
const MIN_FOREGROUND_SPACING:=5.6

static func build(world:MountainWorld)->Dictionary:
	var result:Dictionary={"stage":world.biome,"sites":[],"reused":0,"added":0,"bird_crossings":0}
	if world.biome>=FIELDS.size():return result
	if world.regional_profile!=null and world.regional_profile.has_method("highland_survey_snapshot"):return result
	var chosen:Array[Vector2]=[]
	for index in FIELDS[world.biome].size():
		var entry:Array=FIELDS[world.biome][index]
		var kind:int=entry[0]
		var seed:Vector2=entry[1]
		# Preserve actual existing animal IDs by reusing with the original
		# authored seed. Only hard large proxies move to visible flanks.
		var animal:=_reuse(world,kind,seed)
		var search_seed:=IrishStarterHardClearance.wildlife_seed(kind,seed) if IrishStarterHardClearance.active(world) else seed
		var site:=_find(world,search_seed,kind,animal,chosen)
		if not site.is_finite():continue
		if not is_instance_valid(animal):
			animal=DescentTarget.new()
			animal.kind=kind
			animal.target_id="B%d-WILD-%s-%02d"%[world.biome,LABELS[kind-3],index]
			animal.name=animal.target_id
			animal.position=Vector3(site.x,world.height(site.x,site.y)+.53,site.y)
			world.targets.add_child(animal)
			world.wildlife.append(animal)
			world.target_count+=1
			result.added+=1
		else:result.reused+=1
		_place(world,animal,site,index)
		chosen.append(site)
		result.sites.append({"id":animal.target_id,"species":LABELS[kind-3],"position":LabTrace.vec(animal.global_position),"distance_from_launch_m":site.distance_to(Vector2(world.START,0)),"heading_deg":rad_to_deg(atan2(site.y,site.x-world.START))})
	# A few genuinely articulated existing crow actors cross the early sky.
	# Preserve all original IDs and flock count; no extra target grants.
	if world.biome<=1 and not world.birds.is_empty():
		for i in mini(2,world.birds.size()):
			var bird:LivingBird=world.birds[i]
			var x:float=-3.0+float(i)*7.0
			var z:float=-4.5 if i==0 else 6.8
			bird.anchor=Vector3(x,world.height(x,z),z)
			bird.phase=1.2+float(i)*2.1
			bird.orbit=Vector2(5.4+float(i)*1.3,4.8+float(i)*1.1)
			bird.altitude=2.7+float(i)*1.3
			bird.position=bird._flight(0.0)
			bird.previous_position=bird.position
			bird.velocity=(bird._flight(.01)-bird.position)/.01
			bird._animate(0.0,0.0)
			result.bird_crossings+=1
	return result

static func _reuse(world:MountainWorld,kind:int,seed:Vector2)->DescentTarget:
	var result:DescentTarget
	var farthest:=-1.0
	for animal in world.wildlife:
		if not is_instance_valid(animal) or animal.kind!=kind or animal.has_meta("career_wildlife_foreground"):continue
		var d:=Vector2(animal.position.x,animal.position.z).distance_to(seed)
		if d>farthest:farthest=d;result=animal
	return result

static func _find(world:MountainWorld,seed:Vector2,kind:int,ignore:DescentTarget,chosen:Array[Vector2])->Vector2:
	# Deterministic nearest-safe grid; no random drift/lanes and no changes
	# to surrounding structures. Limit fallback to the intended habitat.
	var candidates:Array[Vector2]=[seed]
	for ring in range(1,7):
		for bearing in 12:
			candidates.append(seed+Vector2.from_angle(float(bearing)*TAU/12.0+float(ring)*.17)*float(ring))
	for p in candidates:
		if _safe(world,p,kind,ignore,chosen):return p
	return Vector2.INF

static func _safe(world:MountainWorld,p:Vector2,kind:int,ignore:DescentTarget,chosen:Array[Vector2])->bool:
	if IrishStarterHardClearance.active(world) and IrishStarterHardClearance.heavy_wildlife(kind) and IrishStarterHardClearance.intersects(p,IrishStarterHardClearance.HEAVY_WILDLIFE_CLEARANCE):return false
	if p.x<world.START+4.0 or world.outside_map(Vector3(p.x,world.height(p.x,p.y),p.y)) or absf(p.y)<4.0 or world.in_lake(p.x,p.y):return false
	var surface:=world.surface_kind(p.x,p.y)
	if surface in ["LAVA","WATER","ICE","BASALT"]:return false
	if kind!=4 and surface=="POWDER":return false
	if world.normal_at(p.x,p.y).y<(.85 if kind in [3,5,6,7] else .80):return false
	for other in chosen:
		if p.distance_to(other)<MIN_FOREGROUND_SPACING:return false
	for target in world.targets.get_children():
		if target==ignore:continue
		var d:=p.distance_to(Vector2(target.position.x,target.position.z))
		if d<(5.5 if target.kind>=3 else 2.65):return false
	for body in world.scenery.fixed:
		var q:=Vector2(body.global_position.x,body.global_position.z)
		var k:String=body.get_meta("scenery_kind","")
		if p.distance_to(q)<(2.6 if k=="tree" or k=="timber" else 1.9):return false
	for body in world.scenery.loose:
		if p.distance_to(Vector2(body.global_position.x,body.global_position.z))<1.6:return false
	for body in world.get_tree().get_nodes_in_group("terrain_obstacle"):
		if world.is_ancestor_of(body) and p.distance_to(Vector2(body.global_position.x,body.global_position.z))<3.0:return false
	if is_instance_valid(world.irish_rock_field):
		for record in world.irish_rock_field.records:
			var pose:Transform3D=record.transform
			var span:Vector3=record.mesh.get_aabb().size*pose.basis.get_scale()
			var b:Node3D=record.body
			if p.distance_to(Vector2(b.global_position.x,b.global_position.z))<maxf(span.x,span.z)*.5+1.3:return false
	if is_instance_valid(world.farm_props):
		for shelter in world.farm_props.shelter_sites():
			if p.distance_to(shelter)<4.7:return false
		for child in world.farm_props.get_children():
			if child is StaticBody3D and child.is_in_group("field_wall") and p.distance_to(Vector2(child.global_position.x,child.global_position.z))<2.8:return false
	# Approximate early terrain visibility from the launch viewpoint, using
	# the true authored heightfield. Don't relocate to hidden dips.
	if p.distance_to(Vector2(world.START,0))<45.0:
		var eye:=Vector3(world.START-3.0,world.height(world.START,0)+3.0,0.0)
		var center:=Vector3(p.x,world.height(p.x,p.y)+DescentTarget.ANIMAL_SIZES[kind-3].y*.60,p.y)
		for i in range(1,12):
			var v:=eye.lerp(center,float(i)/12.0)
			if world.height(v.x,v.z)>v.y-.12:return false
	return true

static func _place(world:MountainWorld,animal:DescentTarget,p:Vector2,index:int)->void:
	var normal:=world.normal_at(p.x,p.y)
	# Broadside viewer silhouette on opening head-up idle, then regular
	# grazing/locomotion and per-hoof terrain IK take over naturally.
	var yaw:=.15+float(index%3)*.61+(PI if index%2!=0 else 0.0)
	animal.position=Vector3(p.x,world.height(p.x,p.y),p.y)+normal*.53
	animal.rotation=Vector3(0,yaw,atan2(-normal.x,normal.y))
	animal.graze_origin=animal.position
	animal.graze_rotation=animal.rotation
	animal.graze_phase=7.1+float(index%4)*.52
	animal.gait_last_time=-1.0
	animal.gait_animation_time=-1.0
	animal.set_meta("career_wildlife_foreground",true)
	if is_instance_valid(animal.animal_animation) and animal.animal_animation.has_animation("idle"):animal._set_animal_clip("idle",float(index)*.16)
	animal.graze(0.0)
