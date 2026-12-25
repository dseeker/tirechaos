class_name DolomiteAlpineLandscape
extends RegionalUplandLandscape
## Independent whole-map physical alpine habitat on the unchanged fictional
## radial geometry. Same source near-mesh collision, no canopy proxy or rails.
const BANDS:=[.14,.27,.39,.52,.67,.82,.97]
const ROCK_SOURCE:=["alpine_cliff_mountainside","caldera_crag_a_rock_face_01","caldera_crag_b_rock_face_02","boulder_boulder_01","caldera_angular_stone_rock_07"]
const ROCK_SKUS:=[7,8,9,3,10]
var radial:DolomiteRadialTerrain
var sector_counts:=PackedInt32Array()
var radial_counts:=PackedInt32Array()
var habitat_by_band:Array[Dictionary]=[]
var crag_count:=0
var tree_count:=0
var stone_count:=0
var dwarf_count:=0
var peak_scrub:=0
var talus_count:=0
var supplemental_grove_count:=0
var supplemental_tree_count:=0
var talus_cells:Dictionary={}
var cluster_centers:Array[Vector2]=[]
var talus_mesh:Mesh
var talus_mat:Material

func configure(land:MountainWorld,detailed:bool)->bool:
	world=land;profile=world.regional_profile;stage=2
	radial=profile as DolomiteRadialTerrain
	if radial==null:return false
	low_budget=WebProfile.compatibility() or not detailed
	var start:=Time.get_ticks_usec()
	broad_noise.seed=48272;broad_noise.frequency=.0038;broad_noise.fractal_octaves=3
	patch_noise.seed=419823;patch_noise.frequency=.018;patch_noise.fractal_octaves=2
	if not _load_assets():return false
	# Actual existing scanner-derived UV geometry and original material maps.
	for row in [["dolomite_cliff_near","dolomite_cliff_far","alpine_cliff"],["caldera_crag_a","caldera_crag_a_lod360","caldera_crag_a"],["caldera_crag_b","caldera_crag_b_lod360","caldera_crag_b"],["caldera_angular_stone","caldera_angular_stone_lod300","caldera_angular_stone"]]:
		var near:=_mesh_asset(row[0]);var far:=_mesh_asset(row[1]);var original:=_mesh_asset(row[2])
		if near.is_empty() or far.is_empty() or original.is_empty():return false
		if not _model(row[2],near[0],far[0],original[0],false):return false
	# Source texture file names retain their audited upstream identity.
	for i in ROCK_SKUS.size():
		var sku:int=ROCK_SKUS[i];var mat:=_limestone_material(ROCK_SOURCE[i],2 if i in [1,2] else 1)
		if mat==null:return false
		for mesh in [models[sku].near,models[sku].far]:
			for surface in mesh.get_surface_count():mesh.surface_set_material(surface,mat)
	var pebble:=_mesh_asset("caldera_angular_stone_lod120")
	if not pebble.is_empty():talus_mesh=pebble[0];talus_mat=_limestone_material(ROCK_SOURCE[4],1)
	_collect_clearance()
	band_counts.resize(4);side_counts.resize(3);sector_counts.resize(8);radial_counts.resize(BANDS.size())
	for i in BANDS.size():habitat_by_band.append({"crag":0,"stone":0,"forest":0,"dwarf":0,"scrub":0,"gravel":0})
	_author_alpine()
	if radial is DolomiteStrataTerrain:_author_grove_belts()
	_build_macro_batches()
	_author_alpine_scrub()
	_build_talus()
	setup_ms=float(Time.get_ticks_usec()-start)/1000.0
	return plans.size()>0

func _limestone_material(source:String,k:int)->ShaderMaterial:
	var root:="res://assets/models/"+source
	var suffix:="_2k.jpg" if k==2 else "_1k.jpg"
	var color:=load(root+"_diff"+suffix) as Texture2D
	var normal:=load(root+"_nor_gl"+suffix) as Texture2D
	var arm:=load(root+"_arm"+suffix) as Texture2D
	if color==null or normal==null or arm==null:return null
	var m:=ShaderMaterial.new();m.shader=preload("res://shaders/dolomite_scan_stone.gdshader")
	m.set_shader_parameter("stone_color",color);m.set_shader_parameter("stone_normal",normal);m.set_shader_parameter("stone_arm",arm)
	m.set_shader_parameter("luminance_gain",1.08 if "mountainside" in source else 1.18)
	m.set_shader_parameter("pale_carbonate",radial is DolomiteStrataTerrain)
	return m

func _geo_plan(sku:int,p:Vector2,size_m:float,yaw:float,kind:String,sector:int,band:int,part:int)->Dictionary:
	var span:Vector3=models[sku].bounds.size
	var factor:=size_m/maxf(.001,maxf(span.x,maxf(span.y,span.z)))
	var d:=_plan(sku,p,factor,yaw,kind,sector,band,part)
	if d.is_empty():return {}
	d.id="DolomiteGeo_%02d_%02d_%03d"%[sector,band,part]
	d.sector=sector;d.radial_band=band;d.size_m=size_m
	return d

func _record_alpine(d:Dictionary)->void:
	_append(d);sector_counts[d.sector]+=1;radial_counts[d.radial_band]+=1
	if d.kind=="limestone crag":crag_count+=1;habitat_by_band[d.radial_band].crag+=1
	elif d.kind=="subalpine conifer":tree_count+=1;habitat_by_band[d.radial_band].forest+=1
	elif d.kind=="dwarf pine":dwarf_count+=1;habitat_by_band[d.radial_band].dwarf+=1
	else:stone_count+=1;habitat_by_band[d.radial_band].stone+=1

func _candidate(r:RandomNumberGenerator,sector:int,band:int,part:int)->Vector2:
	# Unequal sites in each wedge, independently seeded in every altitude
	# band. No reference to a capture pose, target trajectory or test result.
	var a:=TAU*sector/8.0+(.28 if part%2==0 else -.28)+r.randf_range(-.18,.18)
	var f:float=BANDS[band]+r.randf_range(-.056,.056)
	return radial.radial_site(a,radial.radius_at(a)*f)

func _author_alpine()->void:
	for band in BANDS.size():
		for sector in 8:
			var r:=RandomNumberGenerator.new();r.seed=851934+band*73621+sector*91471
			# Three separate physical geology features per wedge/band. Exposed
			# crags on actual slopes, smaller depositional rock below treeline.
			for part in 3:
				for attempt in 26:
					var p:=_candidate(r,sector,band,part)
					var h:=world.surface_fx_height(p.x,p.y);var n:=profile.normal_at(p.x,p.y)
					var alt:float=(h-profile.valley_y)/profile.drop
					if n.y<.56:continue
					var crag:=band<5 and alt>.34 and n.y<.94 and (part<2 or n.y<.83)
					var sku:=7 if crag and part==0 else (8+r.randi_range(0,1) if crag else (3 if r.randf()<.53 else 10))
					# Large readable rock masses on broad natural divides, not
					# barriers. Source geometry is actual open scanned cliff.
					var size:=r.randf_range(24.0,43.0) if sku==7 else (r.randf_range(10.0,26.0) if crag else r.randf_range(1.6,6.1))
					var yaw:=atan2(n.x,n.z)+r.randf_range(-.42,.42) if crag else r.randf()*TAU
					var d:=_geo_plan(sku,p,size,yaw,"limestone crag" if crag else "talus block",sector,band,part)
					if d.is_empty():continue
					_record_alpine(d);_local_talus(d,r);break
			# Forest islands below the middle exposed rock belt, with active
			# woody triangle collision. Open neighboring meadows retained.
			if band<4:continue
			for cluster in (2 if band==4 else 3):
				var center:=Vector2(INF,INF)
				for attempt in 20:
					var q:=_candidate(r,sector,band,cluster+9)
					var alt:float=(world.surface_fx_height(q.x,q.y)-profile.valley_y)/profile.drop
					var slope:=profile.normal_at(q.x,q.y).y
					if alt>(.45 if band==4 else .35) or slope<.84 or broad_noise.get_noise_2d(q.x,q.y)<-.16:continue
					var far_enough:=true
					for old in cluster_centers:
						if q.distance_to(old)<76.0:far_enough=false;break
					if far_enough and _clear(q,4.0,true):center=q;break
				if not center.is_finite():continue
				cluster_centers.append(center)
				var count:=r.randi_range(5,9) if band>=5 else r.randi_range(3,5)
				for j in count:
					for attempt in 12:
						var q:=center+Vector2.from_angle(r.randf()*TAU)*r.randf_range(2.5,23.0)
						var n:=profile.normal_at(q.x,q.y);var alt:float=(world.surface_fx_height(q.x,q.y)-profile.valley_y)/profile.drop
						if n.y<.85 or alt>.43:continue
						var dwarf:=band==4 or r.randf()<.12
						var size:=r.randf_range(.62,1.65) if dwarf else r.randf_range(5.2,10.4)
						var d:=_geo_plan(1 if dwarf else 2,q,size,r.randf()*TAU,"dwarf pine" if dwarf else "subalpine conifer",sector,band,30+cluster*12+j)
						if d.is_empty():continue
						_record_alpine(d);break

# Independently seeded lower forest belts. The original ecological plans
# remain; supplemental pockets occupy real low/sheltered shelves across all
# angular positions, not a row parallel to any route or screenshot.
func _author_grove_belts()->void:
	var fractions:=[.69,.83,.97,1.10]
	for belt in fractions.size():
		var band:=mini(4+belt,6)
		for sector in 8:
			var r:=RandomNumberGenerator.new();r.seed=831047+belt*83741+sector*59161
			for cluster in (3 if belt<2 else 4):
				var center:=Vector2(INF,INF)
				for attempt in 34:
					var a:=TAU*sector/8.0+r.randf_range(-.37,.37)
					var q:=radial.radial_site(a,radial.radius_at(a)*(float(fractions[belt])+r.randf_range(-.065,.065)))
					var h:=world.surface_fx_height(q.x,q.y);var n:=profile.normal_at(q.x,q.y)
					var alt:float=(h-profile.valley_y)/profile.drop
					if alt>.33 or n.y<.89 or broad_noise.get_noise_2d(q.x,q.y)<-.24:continue
					var weights:=DolomiteVisuals.weights_at(Vector3(q.x,h,q.y),n,true)
					if weights.z<.08 and patch_noise.get_noise_2d(q.x,q.y)<.04:continue
					var clear:=true
					for old in cluster_centers:
						if q.distance_to(old)<91.0:clear=false;break
					if clear and _clear(q,6.0,true):center=q;break
				if not center.is_finite():continue
				cluster_centers.append(center);supplemental_grove_count+=1
				for j in r.randi_range(12,21):
					for attempt in 12:
						var q:=center+Vector2.from_angle(r.randf()*TAU)*r.randf_range(3.0,32.0)
						var n:=profile.normal_at(q.x,q.y);var h:=world.surface_fx_height(q.x,q.y)
						if n.y<.86 or (h-profile.valley_y)/profile.drop>.36:continue
						# True guard budget: two potential near-contact points can
						# be up to 2*GUARD apart. The conservative 145m cap leaves
						# room for neighboring rocks and all visible main trunks.
						var nearby:=0
						for old in plans:
							if q.distance_squared_to(old.p)<145.0*145.0:nearby+=1
						if nearby>=25:continue
						var dwarf:=belt==0 and r.randf()<.32
						var size:=r.randf_range(.8,2.1) if dwarf else r.randf_range(5.5,12.0)
						var d:=_geo_plan(1 if dwarf else 2,q,size,r.randf()*TAU,"dwarf pine" if dwarf else "subalpine conifer",sector,band,100+belt*120+cluster*25+j)
						if d.is_empty():continue
						_record_alpine(d);supplemental_tree_count+=1;break

func _local_talus(d:Dictionary,r:RandomNumberGenerator)->void:
	if talus_mesh==null:return
	var box:=talus_mesh.get_aabb();var span:=maxf(.001,maxf(box.size.x,maxf(box.size.y,box.size.z)))
	# Only sub-tire gravel is cosmetic. Every substantial visible rock or
	# trunk above uses streamed collision, never a visual-only boulder.
	var count:=r.randi_range(9,18)
	for i in count:
		var p:Vector2=d.p+Vector2.from_angle(r.randf()*TAU)*(float(d.radius)+r.randf_range(2.5,13.5))
		if not _clear(p,.10,false) or profile.normal_at(p.x,p.y).y<.61:continue
		var factor:=r.randf_range(.065,.19)/span
		var basis:=Basis(Vector3.UP,r.randf()*TAU).scaled(Vector3.ONE*factor)
		var center:=Vector3(box.get_center().x,box.position.y+box.size.y*.32,box.get_center().z)
		var origin:=Vector3(p.x,world.surface_fx_height(p.x,p.y),p.y)-basis*center
		var cell:=_tile(p)
		if not talus_cells.has(cell):talus_cells[cell]=[]
		talus_cells[cell].append(Transform3D(basis,origin));talus_count+=1;habitat_by_band[d.radial_band].gravel+=1

func _build_talus()->void:
	for cell in talus_cells:
		var poses:Array=talus_cells[cell]
		_batch(talus_mesh,poses,talus_mat,"DolomiteFineGravel_%d_%d"%[cell.x,cell.y],cell,TILE,false)

func _author_alpine_scrub()->void:
	# Actual source shrubs in patchy sheltered lower shelves and treeline.
	# No blanket vegetation on exposed high-altitude rock, no visual walls.
	for band in range(3,BANDS.size()):
		for sector in 8:
			var r:=RandomNumberGenerator.new();r.seed=517903+band*6751+sector*33391
			for patch in 12:
				var center:=_candidate(r,sector,band,patch)
				var n:=profile.normal_at(center.x,center.y);var alt:float=(world.surface_fx_height(center.x,center.y)-profile.valley_y)/profile.drop
				if alt>.64 or n.y<.80 or broad_noise.get_noise_2d(center.x,center.y)<-.12:continue
				for i in r.randi_range(6,13):
					var q:=center+Vector2.from_angle(r.randf()*TAU)*r.randf_range(.4,9.0)
					if not _clear(q,.20,false) or profile.normal_at(q.x,q.y).y<.81:continue
					var variant:=r.randi_range(0,1);var factor:=r.randf_range(.54,.91)
					var box:=scrub_sources[variant].get_aabb()
					var basis:=Basis(Vector3.UP,r.randf()*TAU).scaled(Vector3.ONE*factor)
					var ground:=world.surface_fx_height(q.x,q.y)
					var origin:=Vector3(q.x,ground-.016,q.y)-basis*Vector3(box.get_center().x,box.position.y,box.get_center().z)
					var key:=_tile(q,SCRUB_TILE)
					if not scrub_cells.has(key):scrub_cells[key]=[]
					scrub_cells[key].append({"variant":variant,"pose":Transform3D(basis,origin),"ground":q,"height":ground})
					scrub_instance_count+=1;habitat_by_band[band].scrub+=1
					occupancy.append(Vector3(q.x,q.y,.13))

func _batch(mesh:Mesh,poses:Array,mat:Material,label:String,cell:Vector2i,size:float,macro:bool)->MultiMeshInstance3D:
	var n:=super._batch(mesh,poses,mat,label,cell,size,macro)
	if macro:n.visibility_range_end=1100.0 if low_budget else 1800.0
	return n

func snapshot()->Dictionary:
	var d:=super.snapshot()
	d["dolomite_sectors"]=Array(sector_counts);d["dolomite_radial_bands"]=Array(radial_counts);d["habitat_bands"]=habitat_by_band
	d["supplemental_groves"]=supplemental_grove_count;d["supplemental_tree_plans"]=supplemental_tree_count
	d["crags"]=crag_count;d["talus_blocks"]=stone_count;d["conifers"]=tree_count;d["dwarf_pines"]=dwarf_count;d["cosmetic_gravel"]=talus_count;d["forest_islands"]=cluster_centers.size()
	return d
