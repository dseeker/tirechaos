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

static func _add(world:MountainWorld,site:Vector2,id:String)->void:
	var tray:=DescentTarget.new()
	tray.kind=0
	tray.career_light_mass=CareerLightCarton.MASS
	tray.target_id=id
	tray.name=id
	tray.position=Vector3(site.x,world.height(site.x,site.y)+DescentTarget.LIGHT_SIZE.y*.5+.015,site.y)
	tray.rotation.z=atan2(-world.normal_at(site.x,site.y).x,world.normal_at(site.x,site.y).y)
	world.targets.add_child(tray)
