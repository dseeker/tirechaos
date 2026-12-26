class_name IrishRegionalTargetLayout
extends RefCounted
## Broad field of separate cardboard, farm supply, livestock and wildlife
## sites, never repeated triplets or scripted trajectory blockers.
static func generate(p:RegionalTerrainScale)->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	var used:Array[Vector2]=[]
	var r:=RandomNumberGenerator.new()
	r.seed=712706
	# Sparse, genuinely light cartons appropriate for the first 360g tire.
	# There are independent open gaps, without mandatory impacts.
	_add(p,out,used,Vector2(2,-3.8),0,true,3.0)
	for x in [9.0,18.0,29.0,43.0,59.0,79.0,105.0,137.0]:
		var fan:=minf(24.0,4.0+x*.20)
		for j in 3:
			var z:float=lerpf(-fan,fan,float(j)/2.0)+r.randf_range(-2.2,2.2)
			if r.randf()<.17:continue
			_add(p,out,used,Vector2(x+r.randf_range(-2.4,2.4),z),0,true,5.0)
	# Different grazing pockets and farmhouse supplies on natural terrain;
	# milk cow and pig are heavy genuine targets, hare/fox occur on flanks.
	for branch in 3:
		var x:=155.0+float(branch)*12.0
		while x<p.finish_x+65.0:
			var center:=p.catchment(x,branch)
			var z:=center+r.randf_range(-12.0,12.0)
			var pick:=r.randf()
			var kind:=0
			var light:=pick<.52
			if not light:
				kind=1 if pick<.73 else 2
				if pick>.85:
					z+=(-1.0 if r.randf()<.5 else 1.0)*r.randf_range(14.0,36.0)
					kind=[3,4,5,6,7,8][r.randi_range(0,5)]
			_add(p,out,used,Vector2(x+r.randf_range(-9.0,9.0),z),kind,light,9.0)
			x+=39.0
	for i in 14:
		var x:=r.randf_range(80.0,p.finish_x+100.0)
		var z:=p.catchment(x,i%3)+(-1.0 if i%2==0 else 1.0)*r.randf_range(35.0,100.0)
		_add(p,out,used,Vector2(x,z),[3,4,5,6,7,8][i%6],false,14.0)
	return out
static func _add(p:RegionalTerrainScale,out:Array[Dictionary],used:Array[Vector2],site:Vector2,kind:int,light:bool,gap:float)->void:
	if out.size()>=105 or p.outside(Vector3(site.x,p.height(site.x,site.y),site.y)) or p.normal_at(site.x,site.y).y<.85:return
	if used.any(func(old):return old.distance_to(site)<gap):return
	used.append(site)
	out.append({"site":site,"kind":kind,"light_mass":CareerLightCarton.MASS if light else 0.0})
