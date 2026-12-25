class_name DolomiteRadialTargetLayout
extends RefCounted
## Sparse independent sites around every bearing, including lower valleys.
static func generate(p:DolomiteRadialTerrain)->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	var rng:=RandomNumberGenerator.new()
	rng.seed=820130
	for sector in 8:
		var a:=TAU*float(sector)/8.0
		for i in 12:
			var r:=float([22,48,88,150,245,380,550,760,1010,1290,1590,1850][i])
			var q:=p.radial_site(a+rng.randf_range(-.10,.10),r+rng.randf_range(-5.0,5.0))
			if p.normal_at(q.x,q.y).y<.82:continue
			var kind:int=0 if i<4 or i%3==0 else [1,2,4,7][rng.randi_range(0,3)]
			out.append({"site":q,"kind":kind,"light_mass":CareerLightCarton.MASS if kind==0 else 0.0})
	return out
