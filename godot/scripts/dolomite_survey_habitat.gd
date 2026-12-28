class_name DolomiteSurveyHabitat
extends DolomiteAlpineLandscape
## Actual imagery/forest-group/slope driven whole-map placement; never read
## observed tire trajectories or capture poses. Preserve measured DTM.
var source_canopy_plans:=0
var source_talus_plans:=0
var surveyed_targets:=0
var rock_classes:Dictionary={}
var forest_groups:Dictionary={}
var dense_forest:DolomiteSurveyDenseForest
var mapped_plateau:DolomiteMappedPlateau
var plateau_rock_plans:=0
var plateau_gravel_clusters:=0
var scrub_root_mask_requested:=false
var scrub_root_mask_active:=false
var scrub_root_mask_evaluated:=0
var scrub_root_mask_rejected:=0
func configure(land:MountainWorld,detailed:bool)->bool:
	if not DolomiteSurveyArt.initialize():return false
	scrub_root_mask_requested=scrub_root_mask_request()
	scrub_root_mask_active=scrub_root_mask_effective(land)
	# Genuine mapped building bodies precede original habitat occupancy so
	# physical trees and stones cannot overlap their actual footprint.
	if DolomiteMappedPlateau.allowed():
		mapped_plateau=DolomiteMappedPlateau.new();mapped_plateau.name="SchlernMappedPlateau";add_child(mapped_plateau)
		if not mapped_plateau.configure(land):remove_child(mapped_plateau);mapped_plateau.queue_free();mapped_plateau=null
	if not super.configure(land,detailed):return false
	if DolomiteSurveyDenseForest.allowed():
		dense_forest=DolomiteSurveyDenseForest.new();dense_forest.name="SchlernSurveyDenseForest";add_child(dense_forest)
		if not dense_forest.configure(self,detailed):remove_child(dense_forest);dense_forest.queue_free();dense_forest=null
	return true

static func add_survey_sites(w:MountainWorld)->int:
	# Gameplay prop sites are original fictional alpine installations on
	# surveyed accessible shelf geography, not mapped real buildings. Grid
	# jitters independent of trajectories; open areas remain between them.
	if not DolomiteSurveyArt.initialize():return 0
	var p:=w.regional_profile as DolomiteSurveyTerrain
	if p==null:return 0
	var count:=0
	var reserved:Array[Vector2]=[]
	for t in w.targets.get_children():reserved.append(Vector2(t.position.x,t.position.z))
	for n in w.find_children("*","StaticBody3D",true,false):
		if n.is_in_group("terrain_obstacle") or n.is_in_group("scenery_obstacle"):reserved.append(Vector2(n.position.x,n.position.z))
	for tier in 2:
		var step:=95 if tier==0 else 240
		var extent:=1050 if tier==0 else 2450
		for x in range(-extent,extent,step):
			for z in range(-extent,extent,step):
				var rng:=RandomNumberGenerator.new();rng.seed=724137+tier*91181+x*73856093+z*19349663
				var q:=Vector2(x,z)+Vector2(rng.randf_range(-.37,.37),rng.randf_range(-.37,.37))*step
				var r:=q.distance_to(Vector2(-12,0));var n:=p.normal_at(q.x,q.y)
				if r<55.0 or (tier==1 and r<1050.0) or (tier==0 and r>1050.0) or n.y<.85:continue
				var h:=p.absolute_elevation(q.x,q.y);var cov:=DolomiteSurveyArt.sample(q)
				if h>2530 or cov.r>.58 or rng.randf()>(.68 if tier==0 else .44):continue
				var clear:=true
				for old in reserved:
					if q.distance_squared_to(old)<7.0*7.0:clear=false;break
				if not clear:continue
				# Existing catalog packs and empty light storage cartons. Actual
				# score, thresholds and rigid contact semantics unchanged.
				var kind:=rng.randi_range(0,2)
				var light:=CareerLightCarton.MASS if kind==0 and rng.randf()<.48 else 0.0
				w._add_site(q.x,q.y,kind,light)
				var target:=w.targets.get_child(w.targets.get_child_count()-1)
				for mi in target.find_children("*","MeshInstance3D",true,false):
					mi.visibility_range_end=380.0;mi.visibility_range_end_margin=30.0
				reserved.append(q);count+=1
	return count

func _spatial_guard(q:Vector2)->bool:
	# 32/95k existing active triangle budget; cap near-site crowding, not
	# total map population. Rendered substantial trees and stones use the
	# exact source geometry as collision before actual tire reaches them.
	var neighbors:=0
	for old in plans:
		if q.distance_squared_to(old.p)<128.0*128.0:neighbors+=1
		if neighbors>=21:return false
	return true

func _author_alpine()->void:
	# A single independent 52m randomized grid across 5.12km. Source forest
	# canopy and lithological class decide families; altitude and true slope
	# seat each geometry. Smaller blocks on high scree, no giant artificial
	# rock walls added to already-surveyed actual carbonate escarpments.
	const STEP:=52.0
	for ix in range(-49,50):
		for iz in range(-49,50):
			var rng:=RandomNumberGenerator.new();rng.seed=516782+ix*73856093+iz*19349663
			var q:=Vector2(ix,iz)*STEP+Vector2(rng.randf_range(-.43,.43),rng.randf_range(-.43,.43))*STEP
			var cov:=DolomiteSurveyArt.sample(q);var h:=radial.height(q.x,q.y)+900.0;var n:=radial.normal_at(q.x,q.y)
			if n.y<.66 or h<990.0 or not _spatial_guard(q):continue
			var group:=DolomiteSurveyArt.forest_group(cov);var lith:=DolomiteSurveyArt.lithology(cov)
			var tree:=group>0 and group!=4 and cov.r>.30 and h<2270.0 and n.y>.81
			var dwarf:=group==4 and cov.g>.35 and h<2380.0 and n.y>.81
			var rock:=not tree and not dwarf and h>1480.0 and (cov.g<.42 or n.y<.87)
			if not (tree or dwarf or rock):continue
			if rng.randf()>(.82 if tree else (.30 if dwarf else .58)):continue
			var sector:=posmod(roundi(atan2(q.x+12.0,-q.y)/TAU*8.0),8)
			var band:=clampi(floori(q.distance_to(Vector2(-12,0))/370.0),0,BANDS.size()-1)
			var sku:=2 if tree and group in [1,2,3] else (1 if tree or dwarf else (10 if lith==1 or rng.randf()>.4 else 3))
			var size:=rng.randf_range(6.0,12.5) if tree else (rng.randf_range(.8,2.2) if dwarf else rng.randf_range(1.2,4.7))
			var kind:="subalpine conifer" if tree else ("dwarf pine" if dwarf else "talus block")
			var d:=_geo_plan(sku,q,size,rng.randf()*TAU,kind,sector,band,abs(ix+60)*120+iz+60)
			if d.is_empty():continue
			d["source_lithology"]=lith;d["source_forest_group"]=group;d["canopy_likelihood"]=cov.r;d["altitude_m"]=h
			_record_alpine(d)
			if tree or dwarf:
				source_canopy_plans+=1;forest_groups[group]=int(forest_groups.get(group,0))+1
			else:
				source_talus_plans+=1;rock_classes[lith]=int(rock_classes.get(lith,0))+1
				if rng.randf()<.12:_local_talus(d,rng)
			# Small independent grove pockets in mapped high-confidence canopy.
			if not tree or cov.r<.52 or rng.randf()>.56:continue
			for j in 3:
				var pt:=q+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(5.5,15.0)
				var cc:=DolomiteSurveyArt.sample(pt)
				if cc.r<.35 or radial.normal_at(pt.x,pt.y).y<.83 or not _spatial_guard(pt):continue
				var sub:=_geo_plan(sku,pt,rng.randf_range(5.0,10.0),rng.randf()*TAU,kind,sector,band,20000+(ix+60)*500+(iz+60)*4+j)
				if sub.is_empty():continue
				sub["source_lithology"]=DolomiteSurveyArt.lithology(cc);sub["source_forest_group"]=DolomiteSurveyArt.forest_group(cc);sub["canopy_likelihood"]=cc.r;sub["altitude_m"]=radial.height(pt.x,pt.y)+900.0
				_record_alpine(sub);source_canopy_plans+=1;forest_groups[group]=int(forest_groups.get(group,0))+1

	if is_instance_valid(mapped_plateau):_author_mapped_plateau_details()

func _author_mapped_plateau_details()->void:
	# Sparse physical loose limestone on source elevation/cover boundaries.
	# High plateau grid is independent of observed tire paths and camera.
	# Under185m from crown, keep only sub-tire cosmetic gravel; existing
	# protected launch corridor and physical streaming guard stay intact.
	for ix in range(-61,62):
		for iz in range(-61,62):
			var rng:=RandomNumberGenerator.new();rng.seed=927451+ix*73856093+iz*19349663
			var q:=Vector2(ix,iz)*40.0+Vector2(rng.randf_range(-15.,15.),rng.randf_range(-15.,15.))
			var h:=radial.height(q.x,q.y)+900.;var n:=radial.normal_at(q.x,q.y);var cov:=DolomiteSurveyArt.sample(q)
			if h<2230.0 or n.y<.77 or cov.r>.38 or cov.g>.83 or rng.randf()>.32:continue
			if not mapped_plateau.clear_detail(q,.85):continue
			var sector:=posmod(roundi(atan2(q.x+12.,-q.y)/TAU*8.),8);var band:=clampi(floori(q.distance_to(Vector2(-12,0))/370.),0,BANDS.size()-1)
			if q.distance_to(Vector2(-12,0))<190.0:
				if _clear(q,.2,false):_local_talus({"p":q,"radius":.25,"radial_band":band},rng);plateau_gravel_clusters+=1
				continue
			if plateau_rock_plans>=240 or not _spatial_guard(q):continue
			var d:=_geo_plan(10,q,rng.randf_range(.45,1.35),rng.randf()*TAU,"talus block",sector,band,50000+(ix+61)*123+iz+61)
			if d.is_empty():continue
			d.id="DolomiteMappedPlateauRock_%d_%d"%[ix,iz]
			d["source_lithology"]=DolomiteSurveyArt.lithology(cov);d["source_forest_group"]=DolomiteSurveyArt.forest_group(cov);d["canopy_likelihood"]=cov.r;d["altitude_m"]=h
			_record_alpine(d);plateau_rock_plans+=1;source_talus_plans+=1;rock_classes[d.source_lithology]=int(rock_classes.get(d.source_lithology,0))+1
			_local_talus(d,rng);plateau_gravel_clusters+=1

static func scrub_root_mask_request(args:PackedStringArray=OS.get_cmdline_user_args())->bool:
	return "--dolomite-survey-scrub-root-mask" in args and not "--no-dolomite-survey-scrub-root-mask" in args
static func scrub_root_mask_effective(land:MountainWorld,args:PackedStringArray=OS.get_cmdline_user_args(),web:bool=OS.has_feature("web"))->bool:
	return scrub_root_mask_request(args) and not web and WorldPreviewProfile.enabled("--dolomite-survey",args,false,web) and WorldPreviewProfile.enabled("--dolomite-survey-art",args,false,web) and land.regional_profile is DolomiteSurveyTerrain and land.regional_profile.loaded and DolomiteSurveyArt.initialize()
func _source_scrub_root_allowed(q:Vector2)->bool:
	# The existing center thresholds apply to every actual plant root, not
	# only to the 100m cluster center (source atlas texels are about 4.1m).
	var cover:=DolomiteSurveyArt.sample(q)
	return cover.g>=.52 and cover.r<=.65 and radial.height(q.x,q.y)+900.0<=2400.0
func _author_alpine_scrub()->void:
	# Smaller bending plants only, no visual-only woody trees or substantial
	# boulders. Cluster geometry follows measured CIR vegetation patches.
	for ix in range(-25,26):
		for iz in range(-25,26):
			var rng:=RandomNumberGenerator.new();rng.seed=641772+ix*85103+iz*91417
			var center:=Vector2(ix,iz)*100.0+Vector2(rng.randf_range(-35,35),rng.randf_range(-35,35))
			var c:=DolomiteSurveyArt.sample(center);var n:=radial.normal_at(center.x,center.y);var h:=radial.height(center.x,center.y)+900.0
			if c.g<.52 or c.r>.65 or n.y<.83 or h>2400 or rng.randf()>.43:continue
			for j in rng.randi_range(4,9):
				var q:=center+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(.4,8.0)
				if not _clear(q,.20,false) or radial.normal_at(q.x,q.y).y<.83:continue
				var variant:=rng.randi_range(0,1);var factor:=rng.randf_range(.45,.84)
				var box:=scrub_sources[variant].get_aabb();var basis:=Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*factor)
				var ground:=world.surface_fx_height(q.x,q.y);var origin:=Vector3(q.x,ground-.016,q.y)-basis*Vector3(box.get_center().x,box.position.y,box.get_center().z)
				# Retain original cosmetic exclusion seat and all RNG draws even
				# for a visually rejected root. Macro/target/collider plans and
				# the following legacy root sequence remain exactly unchanged.
				occupancy.append(Vector3(q.x,q.y,.13))
				if scrub_root_mask_active:
					scrub_root_mask_evaluated+=1
					if not _source_scrub_root_allowed(q):
						scrub_root_mask_rejected+=1;continue
				var key:=_tile(q,SCRUB_TILE)
				if not scrub_cells.has(key):scrub_cells[key]=[]
				scrub_cells[key].append({"variant":variant,"pose":Transform3D(basis,origin),"ground":q,"height":ground})
				scrub_instance_count+=1

func _batch(mesh:Mesh,poses:Array,mat:Material,label:String,cell:Vector2i,size:float,macro:bool)->MultiMeshInstance3D:
	var node:=super._batch(mesh,poses,mat,label,cell,size,macro)
	# Same physical existing trees, visible from mapped external viewpoint;
	# no added noncollidable reachable forest silhouettes.
	if macro and DolomiteSurveyCliffDetail.allowed():node.visibility_range_end=4600.0
	return node

func sync(position:Vector3,velocity:Vector3=Vector3.ZERO,force:=false)->void:
	super.sync(position,velocity,force)
	if is_instance_valid(mapped_plateau):mapped_plateau.sync(position,force)
	if is_instance_valid(dense_forest):dense_forest.sync_physics(position,velocity,force)

func step(delta:float,tire:Vector3,motion:float)->void:
	super.step(delta,tire,motion)
	if is_instance_valid(dense_forest):dense_forest.step(delta,tire)

func snapshot()->Dictionary:
	var d:=super.snapshot();
	if is_instance_valid(dense_forest):d["dense_forest"]=dense_forest.snapshot()
	if is_instance_valid(mapped_plateau):d["mapped_plateau"]=mapped_plateau.snapshot();d["plateau_rock_plans"]=plateau_rock_plans;d["plateau_gravel_clusters"]=plateau_gravel_clusters
	if scrub_root_mask_requested:d["survey_scrub_root_mask"]={"requested":true,"active":scrub_root_mask_active,"evaluated":scrub_root_mask_evaluated,"rejected":scrub_root_mask_rejected}
	d["survey_canopy_plans"]=source_canopy_plans;d["survey_talus_plans"]=source_talus_plans;d["source_geology_classes"]=rock_classes;d["source_forest_groups"]=forest_groups;d["surveyed_game_sites"]=surveyed_targets;return d
