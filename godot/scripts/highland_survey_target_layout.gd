class_name HighlandSurveyTargetLayout
extends RefCounted
## New survey pilot's authored sparse target sites, independently sampled
## from actual measured shelves, open gaps and all eight compass sectors.
## No placement fitted to a live/recorded tire route or score threshold.
static func fixed_sites(profile:RegionalTerrainScale)->Dictionary:
	# Production uses exactly this independently audited source layout.
	var out:Dictionary={}
	var used:Array[Vector2]=[]
	var rng:=RandomNumberGenerator.new();rng.seed=8720+167
	for i in 48:
		var theta:=TAU*float(i%8)/8.+rng.randf_range(-.15,.15)
		var limit:float=profile.call("radial_limit",theta,25.)
		var radius:=lerpf(170.,limit*.86,float(i/8)/5.)+rng.randf_range(-18.,18.)
		var size:=rng.randf_range(.65,1.39)
		var q:Vector2=profile.call("safe_radial_site",theta,radius,.68,25.,10.)
		if not q.is_finite() or used.any(func(old):return old.distance_to(q)<12.):continue
		used.append(q);out[i]={"p":q,"radius":size,"sector":i%8}
	return out

static func generate(profile:RegionalTerrainScale,fixed:Array[Vector3]=[])->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	var used:Array[Vector2]=[]
	var r:=RandomNumberGenerator.new();r.seed=334721
	# Genuine small supply cartons on the safe measured shoulder, 12
	# headings with varied spacings and no compulsory contact.
	for i in 12:
		var theta:=TAU*float(i)/12.
		for radius in [10.,21.,36.,58.,85.]:
			var a:=theta+r.randf_range(-.10,.10)
			var p:Vector2=profile.call("safe_radial_site",a,float(radius)+r.randf_range(-2.,2.),.80,-1.0,5.)
			_add(profile,out,used,fixed,p,0,CareerLightCarton.MASS,3.8, i*8/12)
	# Broad real measured lower shelves and catchment flanks. Wildlife
	# only where the actual lower slope is moderate; no summit cattle.
	for sector in 8:
		var a:=TAU*float(sector)/8.
		var limit:float=profile.call("radial_limit",a,30.)
		for i in 12:
			var theta:=a+r.randf_range(-.20,.20)
			var radius:=lerpf(120.,limit*.90,float(i)/11.)+r.randf_range(-12.,12.)
			var p:Vector2=profile.call("safe_radial_site",theta,radius,.79,25.,10.)
			if not p.is_finite():continue
			var abs_height:float=profile.call("absolute_elevation",p.x,p.y)
			var light:=i%4==0
			var wildlife:=not light and abs_height<530. and i%6==4 and profile.normal_at(p.x,p.y).y>.86
			var kind:int=([4,6][sector%2] if wildlife else (0 if light else 1+i%2))
			_add(profile,out,used,fixed,p,kind,CareerLightCarton.MASS if light else 0.,14. if not light else 8.,sector)
	return out
static func _add(profile:RegionalTerrainScale,out:Array[Dictionary],used:Array[Vector2],fixed:Array[Vector3],p:Vector2,kind:int,mass:float,gap:float,sector:int)->void:
	if out.size()>=150 or not p.is_finite() or profile.outside(Vector3(p.x,0.,p.y)):return
	if used.any(func(old):return old.distance_to(p)<gap):return
	for b in fixed:
		if p.distance_to(Vector2(b.x,b.y))<b.z+2.2:return
	used.append(p);out.append({"position":p,"kind":kind,"light_mass":mass,"source_sector":sector})
