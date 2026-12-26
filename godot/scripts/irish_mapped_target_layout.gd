class_name IrishMappedTargetLayout
extends RefCounted
## Authored game objects only; source landcover constrains their seats.
static func generate(p:IrishMappedTerrain)->Array[Dictionary]:
	var out:Array[Dictionary]=[];var used:Array[Vector2]=[]
	var r:=RandomNumberGenerator.new();r.seed=712706
	for dist in [11.0,18.0,30.0,44.0,57.0,79.0,104.0,138.0]:
		for offset in [-.29,0.0,.29]:
			var q:Vector2=p.START+Vector2.from_angle(p.LAUNCH_AIM+float(offset))*float(dist)
			_add(p,out,used,q,0,true,3.8)
	for i in 2000:
		if out.size()>=105:break
		var q:=Vector2(r.randf_range(p.minimum.x+8,p.maximum.x-8),r.randf_range(p.minimum.y+8,p.maximum.y-8))
		if q.distance_to(p.START)<145:continue
		var k:=i%9
		_add(p,out,used,q,k,k==0,15.0)
	return out
static func _add(p:IrishMappedTerrain,out:Array[Dictionary],used:Array[Vector2],site:Vector2,kind:int,light:bool,gap:float)->void:
	if not p.open_site(site) or p.normal_at(site.x,site.y).y<.85:return
	if used.any(func(old):return old.distance_to(site)<gap):return
	used.append(site)
	out.append({"site":site,"kind":kind,"light_mass":CareerLightCarton.MASS if light else 0.0})
