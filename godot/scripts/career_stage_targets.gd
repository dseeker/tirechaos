class_name CareerStageTargets
extends RefCounted
## Small, empty farm cartons fitted to the actual light tire mass. These are
## separate isolated sites, not visible rails or altered terrain.
const SITES: Array[Vector2]=[
	Vector2(-6.0,0.0),Vector2(-3.8,-1.0),Vector2(-1.6,1.35),
	Vector2(5.5,-2.5),Vector2(9.0,2.1),Vector2(15.0,-3.6),
	Vector2(22.0,4.0),Vector2(34.0,-5.0),Vector2(47.0,4.8),
	Vector2(64.0,-7.2),Vector2(78.0,8.0),Vector2(91.0,-8.5)]
static func build(world:MountainWorld)->int:
	if world.biome>1:return 0
	if world.regional_profile!=null and world.regional_profile.has_method("highland_survey_snapshot"):return world.regional_cartons.size()
	if world.regional_profile and world.biome==1:return _build_highland(world)
	if world.regional_profile is IrishRegionalTerrain:
		return _build_regional_irish(world)
	if world.regional_profile:
		return world.targets.get_children().filter(func(target):return target.career_light_mass>0.0).size()
	var count:=0
	# Convert only early reachable wooden crate sites, not every heavy prop.
	# Keep stable target IDs, world position and target count.
	for old in world.targets.get_children():
		if old.kind!=0 or old.position.x>25.0 or absf(old.position.z)>11.0:continue
		var id:String=old.target_id
		var site:=Vector2(old.position.x,old.position.z)
		world.targets.remove_child(old)
		old.queue_free()
		_add(world,site,id)
		count+=1
	# The original launch barrel is deliberately reachable but cannot
	# yield to a 360-g carcass. Replace just this starter-stage obstacle
	# with a real small breakable tray; other full-size props stay rigid.
	var starter:=world.targets.get_node_or_null("B%d-SITE-00"%world.biome) as DescentTarget
	if is_instance_valid(starter):
		var pos:=starter.position
		var id:=starter.target_id
		world.targets.remove_child(starter)
		starter.queue_free()
		_add(world,Vector2(pos.x,pos.z),id)
		count+=1
	for site in SITES:
		if world.in_lake(site.x,site.y) or world.normal_at(site.x,site.y).y<.85:continue
		var nearby:=false
		for other in world.targets.get_children():
			if Vector2(other.position.x,other.position.z).distance_to(site)<1.9:
				nearby=true
				break
		if nearby:continue
		_add(world,site,"B%d-LIGHT-%02d"%[world.biome,count])
		count+=1
		world.target_count+=1
	return count

# Actual legal launch fan observations: shallow +/-8 degree releases travel
# through separate open farm paths between the original widely scattered
# sites. Fill only a few of those empty pockets with visible, real 180g
# produce cartons; no rows, barriers, aim magnetism or score bonuses.
# Stable IDs are separate from authored B0-SITE identities. Existing
# rocks/scenery already exist here, so clearance includes their actual shape.
const IRISH_FAN_SITES: Array[Vector2]=[
	Vector2(24.0,-4.55),Vector2(22.0,4.65),Vector2(13.0,-2.80),
	Vector2(51.5,-7.3),Vector2(54.5,8.0),Vector2(34.5,11.8)]
static func _build_regional_irish(world:MountainWorld)->int:
	for i in IRISH_FAN_SITES.size():
		var p:=IRISH_FAN_SITES[i]
		if world.in_lake(p.x,p.y) or world.normal_at(p.x,p.y).y<.85:continue
		if world.targets.get_children().any(func(t):return Vector2(t.position.x,t.position.z).distance_to(p)<3.0):continue
		if world.scenery.fixed.any(func(t):return Vector2(t.position.x,t.position.z).distance_to(p)<1.9):continue
		if world.scenery.loose.any(func(t):return Vector2(t.position.x,t.position.z).distance_to(p)<1.4):continue
		var clear:=true
		if is_instance_valid(world.irish_rock_field):
			for record in world.irish_rock_field.records:
				var pos:Vector3=record.body.global_position
				var span:Vector3=record.mesh.get_aabb().size*record.transform.basis.get_scale()
				if p.distance_to(Vector2(pos.x,pos.z))<maxf(span.x,span.z)*.5+1.0:clear=false;break
		if not clear:continue
		_add(world,p,"B0-FAN-%02d"%i)
		world.target_count+=1
	return world.regional_cartons.size()

# Restored original Highland extra approachable targets; actual modern
# movable cartons use the shared streamed-terrain parking service.
static func _build_highland(world:MountainWorld)->int:
	var count:=0
	var starter:=world.targets.get_node_or_null("B1-SITE-00") as DescentTarget
	if is_instance_valid(starter):
		var pos:=starter.position
		var id:=starter.target_id
		world.targets.remove_child(starter)
		starter.queue_free()
		_add(world,Vector2(pos.x,pos.z),id)
		count+=1
	var sites:Array[Vector2]=[Vector2(-6,3),Vector2(-2,-4),Vector2(8,5),Vector2(16,-7),Vector2(29,9),Vector2(51,-11),Vector2(83,14),Vector2(123,-17),Vector2(185,19),Vector2(260,-34),Vector2(390,52),Vector2(510,-70)]
	for site in sites:
		if world.in_lake(site.x,site.y) or world.normal_at(site.x,site.y).y<.85:continue
		var nearby:=false
		for other in world.targets.get_children():
			if Vector2(other.position.x,other.position.z).distance_to(site)<1.9:nearby=true;break
		if nearby:continue
		_add(world,site,"B1-LIGHT-%02d"%count)
		count+=1
		world.target_count+=1
	return count
static func _add(world:MountainWorld,site:Vector2,id:String)->void:
	var tray:=DescentTarget.new()
	tray.kind=0
	tray.career_light_mass=CareerLightCarton.MASS
	tray.target_id=id
	tray.name=id
	tray.position=Vector3(site.x,(world.surface_fx_height(site.x,site.y) if world.regional_profile else world.height(site.x,site.y))+DescentTarget.LIGHT_SIZE.y*.5+.015,site.y)
	tray.rotation.z=atan2(-world.normal_at(site.x,site.y).x,world.normal_at(site.x,site.y).y)
	world.targets.add_child(tray)
	if world.regional_profile:world.regional_cartons.append(tray)
