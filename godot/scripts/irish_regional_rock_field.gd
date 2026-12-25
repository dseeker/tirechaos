class_name IrishRegionalRockField
extends IrishRockField
## Inherit verified true mesh geometry, low buried stones, safe site
## checking and actual collisions; expand sparse sites to wider flanks.
func build()->void:
	super.build()
	if meshes.size()<6:return
	var profile:RegionalTerrainScale=world.regional_profile
	if profile==null:return
	for i in 18:
		var x:=90.0+float(i)*44.0+rng.randf_range(-10,10)
		var z:=profile.catchment(x,i%3)+rng.randf_range(-30.0,30.0)
		var p:=Vector2(x,z)
		if not _safe_site(p,3.8):continue
		if i%6==0:
			_anchor(p,meshes.size()-1,Vector3(.75,.49,.92),.20,"regional weathered")
		else:
			_anchor(p,i%6,Vector3(rng.randf_range(.27,.65),rng.randf_range(.14,.32),rng.randf_range(.23,.71)),rng.randf_range(.028,.075),"regional buried")
	_flush()
