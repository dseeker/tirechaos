class_name IrishMappedHabitat
extends RegionalUplandLandscape
## Map-constrained representative plants/rocks; not individual surveyed plants.
var hedge_art:IrishMappedHedgeArt
var woodline_art:IrishMappedWoodlineArt
func configure(land:MountainWorld,detailed:bool)->bool:
	if not super.configure(land,detailed):return false
	if not "--mapped-art-legacy" in OS.get_cmdline_user_args():
		hedge_art=IrishMappedLeafHedgeArt.new() if "--mapped-hedge-leaf-hlod" in OS.get_cmdline_user_args() else IrishMappedHedgeArt.new()
		hedge_art.name="MappedHedgeArt"
		add_child(hedge_art)
		if not hedge_art.configure(self):
			remove_child(hedge_art);hedge_art.queue_free();hedge_art=null
	if IrishMappedWoodlineArt.allowed(WebProfile.compatibility()):
		var candidate:=IrishMappedWoodlineArt.new()
		candidate.name="MappedWoodlineArt"
		add_child(candidate)
		if candidate.configure(self):woodline_art=candidate
		else:remove_child(candidate);candidate.queue_free()
	return true
func sync(position:Vector3,velocity:Vector3=Vector3.ZERO,force:=false)->void:
	super.sync(position,velocity,force)
	if is_instance_valid(woodline_art):woodline_art.sync(Vector2(position.x,position.z),force)
func step(delta:float,tire:Vector3,motion:float)->void:
	super.step(delta,tire,motion)
	if is_instance_valid(woodline_art):
		var camera:=get_viewport().get_camera_3d()
		if is_instance_valid(camera):woodline_art.sync(Vector2(camera.global_position.x,camera.global_position.z))
func _author_macro()->void:
	var mapped:=profile as IrishMappedTerrain
	var r:=RandomNumberGenerator.new();r.seed=151009
	var i:=0
	for site in mapped.manifest.sites:
		if site[2]=="hedge":continue
		var q:=Vector2(float(site[0]),float(site[1]))
		if mapped.class_at(q)!=int(site[3]):continue
		var sku:=0 if site[2]=="tree" else 4+r.randi_range(0,2)
		if site[2]=="tree" and int(site[3])==9:sku=2
		var d:=_plan(sku,q,r.randf_range(.85,1.52),r.randf()*TAU,"mapped woodland" if site[2]=="tree" else "mapped exposed stone",floori(q.x),floori(q.y),i)
		if not d.is_empty():_append(d)
		i+=1
func _author_scrub()->void:
	var mapped:=profile as IrishMappedTerrain
	var r:=RandomNumberGenerator.new();r.seed=713005
	# Leafy mapped hedge canopy is traversable; no continuous rigid barrier.
	for site in mapped.manifest.sites:
		if site[2]!="hedge":continue
		var q:=Vector2(float(site[0]),float(site[1]))
		if mapped.class_at(q)==5 and not "--mapped-art-legacy" in OS.get_cmdline_user_args() and mapped.manifest.has("hedges"):continue
		if not mapped.class_at(q) in [5,6] or not Rect2(profile.minimum+Vector2.ONE*3,profile.dimensions()-Vector2.ONE*6).has_point(q):continue
		if q.distance_to(START)<8.0:continue
		var variant:=r.randi_range(0,1)
		var box:=scrub_sources[variant].get_aabb()
		var basis:=Basis(Vector3.UP,r.randf()*TAU).scaled(Vector3.ONE*r.randf_range(1.0,1.8))
		var h:=world.surface_fx_height(q.x,q.y)
		var origin:=Vector3(q.x,h-.016,q.y)-basis*Vector3(box.get_center().x,box.position.y,box.get_center().z)
		var key:=_tile(q,SCRUB_TILE)
		if not scrub_cells.has(key):scrub_cells[key]=[]
		scrub_cells[key].append({"variant":variant,"pose":Transform3D(basis,origin),"ground":q,"height":h})
		scrub_instance_count+=1
func _author_mature()->void:pass
func _author_grove_extension()->void:pass
func snapshot()->Dictionary:
	var data:=super.snapshot()
	data["mapped_hedges"]=hedge_art.snapshot() if is_instance_valid(hedge_art) else {}
	if is_instance_valid(woodline_art):data["mapped_woodlines"]=woodline_art.snapshot()
	return data
