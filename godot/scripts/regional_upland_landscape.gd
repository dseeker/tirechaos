class_name RegionalUplandLandscape
extends Node3D
## Map-wide coherent ecological pockets on the existing true-scale Irish
## and Highland profiles. Original targets, grounds and launch controls
## stay untouched. Actual scanned woodland trunks and substantial rocks
## have exact near-mesh collision, streamed ahead of the real tire.
const TILE:=128.0
const SCRUB_TILE:=64.0
const MAX_ACTIVE:=32
const MAX_PHYSICAL_TRIANGLES:=95000
const GUARD:=65.0
const START:=Vector2(-12.0,0.0)
const IRISH_FLANK_KIND:="near flank woodland"
const IRISH_FLANK_CENTERS:=[Vector2(59,-75),Vector2(72,73),Vector2(112,-87),Vector2(137,82),Vector2(166,-99),Vector2(178,113)]
const IRISH_FLANK_CAP:=18
const IRISH_FLANK_MIN_CROWN_Z:=52.0
const IRISH_FLANK_MIN_CROWN_RADIUS:=58.0
var world:MountainWorld
var profile:RegionalTerrainScale
var landcover:Object
var stage:=0
var low_budget:=false
var models:Array[Dictionary]=[]
var occupancy:Array[Vector3]=[]
var planned_exclusions:Array[Vector3]=[]
var plans:Array[Dictionary]=[]
var cells:Dictionary={}
var batches:Dictionary={}
var active:Dictionary={}
var scrub_sources:Array[Mesh]=[]
var scrub_far:Array[Mesh]=[]
var scrub_mats:Array[ShaderMaterial]=[]
var source_materials:Dictionary={}
var scrub_cells:Dictionary={}
var live_scrub:Dictionary={}
var broad_noise:=FastNoiseLite.new()
var patch_noise:=FastNoiseLite.new()
var band_counts:=PackedInt32Array()
var side_counts:=PackedInt32Array()
var type_counts:Dictionary={}
var last_focus:=Vector2.INF
var last_radius:=0.0
var scrub_focus:=Vector2.INF
var clock:=0.0
var visual_focus:=Vector2.INF
var visual_clock:=0.0
var far_triangles:=0
var physical_triangles:=0
var peak_active:=0
var peak_triangles:=0
var peak_guard_misses:=0
var peak_visual_triangles:=0
var peak_scrub_cells:=0
var peak_scrub_instances:=0
var setup_ms:=0.0
var activation_ms:=0.0
var activations:=0
var scrub_instance_count:=0
var ground_ecology:RegionalGroundEcology
var living_meadow:IrishLivingMeadow
var irish_flank_count:=0
var base_macro_count:=0
var base_layout_digest:=""

func configure(land:MountainWorld,detailed:bool)->bool:
	world=land;profile=world.regional_profile;stage=world.biome
	if profile==null or stage not in [0,1]:return false
	low_budget=WebProfile.compatibility() or not detailed
	var start:=Time.get_ticks_usec()
	# Optional exact shared geometry-derived landcover. The older base has
	# no property, so use deterministic topographic habitat fallback.
	for prop in world.get_property_list():
		if prop.name=="regional_landcover_art":landcover=world.get("regional_landcover_art");break
	broad_noise.seed=134151+stage*4171;broad_noise.frequency=.007 if stage==0 else .0045;broad_noise.fractal_octaves=3
	patch_noise.seed=81231+stage*1181;patch_noise.frequency=.022;patch_noise.fractal_octaves=2
	if not _load_assets():return false
	_collect_clearance()
	band_counts.resize(4);side_counts.resize(3)
	_author_macro()
	base_macro_count=plans.size();base_layout_digest=layout_digest()
	_author_scrub()
	if not "--no-mature-upland-woodland" in OS.get_cmdline_user_args():_author_mature()
	if WorldPreviewProfile.enabled("--regional-woodland-groves"):_author_grove_extension()
	if PhotogrammetryDetail.allowed():_author_scan_deadwood()
	if _irish_flank_allowed():_author_irish_flank_woodland()
	_build_macro_batches()
	if WorldPreviewProfile.enabled("--regional-ground-ecology") or (profile is IrishMappedTerrain and DisplayServer.get_name()!="headless" and not "--mapped-art-legacy" in OS.get_cmdline_user_args()):
		ground_ecology=RegionalGroundEcology.new()
		ground_ecology.name="RegionalGroundEcology"
		add_child(ground_ecology)
		if not ground_ecology.configure(self):
			remove_child(ground_ecology);ground_ecology.queue_free();ground_ecology=null
	if IrishLivingMeadow.allowed(world):
		var candidate:=IrishLivingMeadow.new();candidate.name="IrishLivingMeadow";add_child(candidate)
		if candidate.configure(self,world,low_budget):living_meadow=candidate
		else:remove_child(candidate);candidate.queue_free()
	setup_ms=float(Time.get_ticks_usec()-start)/1000.0
	return not plans.is_empty()

func _asset(path:String)->Array[Mesh]:
	var result:Array[Mesh]=[]
	if not ResourceLoader.exists(path):return result
	var n:Node=load(path).instantiate()
	var found:=n.find_children("*","MeshInstance3D",true,false)
	found.sort_custom(func(a,b):return str(a.name)<str(b.name))
	for mi in found:
		if mi.mesh!=null:result.append(mi.mesh.duplicate() as Mesh)
	n.free();return result

func _mesh_asset(id:String)->Array[Mesh]:return _asset("res://assets/models/"+id+".glb")

func _name(mat:Material)->String:return "" if mat==null else mat.resource_name.trim_suffix(".001")

func _source_material(original:Material)->Material:
	if original==null:return null
	var id:=_name(original)
	if source_materials.has(id):return source_materials[id]
	var material:Material=original
	if not "--legacy-upland-foliage-material" in OS.get_cmdline_user_args() and original is StandardMaterial3D:
		# Preserve the existing game's established correction for complete
		# CC0 source leaf/needle islands. The raw glTF material uses BLEND,
		# even though the geometry already defines opaque silhouettes; raw
		# alpha and black atlas padding caused stippled/vanishing canopies.
		var opaque_geometry:=id=="island_tree_02_leaves" or id=="fir_sapling_medium_twigs"
		if opaque_geometry:
			var leaf:=original.duplicate() as StandardMaterial3D
			leaf.resource_name=id
			leaf.cull_mode=BaseMaterial3D.CULL_DISABLED
			leaf.transparency=BaseMaterial3D.TRANSPARENCY_DISABLED
			leaf.backlight_enabled=true
			leaf.backlight=Color(.42,.53,.25) if WebProfile.compatibility() else Color(.23,.32,.16)
			leaf.albedo_color=Color(1.12,1.15,.96) if WebProfile.compatibility() else Color(1.01,1.02,.98)
			leaf.roughness=.88
			if id=="island_tree_02_leaves":
				# Actual existing CC0 source atlas correction; not a new
				# image or texture palette. Valid photographed texels stay
				# identical, padding values prevent distant black mips.
				leaf.albedo_texture=load("res://assets/models/windswept_leaf_padded_color.png")
				leaf.normal_enabled=true
				leaf.normal_texture=load("res://assets/models/windswept_leaf_padded_normal.png")
				leaf.roughness_texture=load("res://assets/models/windswept_leaf_padded_orm.png")
				leaf.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
				leaf.ao_enabled=true;leaf.ao_texture=leaf.roughness_texture;leaf.ao_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
			# Fir source already binds its individually verified padded
			# needle atlas. Pine sapling MASK cards retain their original
			# alpha scissor because those silhouettes are texture-defined.
			material=leaf
	source_materials[id]=material
	return material

func _bind(derived:Mesh,src:Mesh)->bool:
	var materials:Dictionary={}
	for i in src.get_surface_count():
		var m:=src.surface_get_material(i)
		materials[_name(m)]=_source_material(m)
	for i in derived.get_surface_count():
		var id:=_name(derived.surface_get_material(i))
		var m:Material=materials.get(id)
		if m==null:
			if materials.size()==1:m=materials.values()[0]
			else:return false
		derived.surface_set_material(i,m)
	return true

func _faces(mesh:Mesh,tree:bool)->PackedVector3Array:
	if not tree:return mesh.get_faces()
	var result:=PackedVector3Array()
	for i in mesh.get_surface_count():
		var name:=_name(mesh.surface_get_material(i))
		# Exact solid main wood; the thin source twig and leaf cards have
		# no fabricated canopy-shaped collider.
		var wood:=name=="island_tree_02" or "pine_sapling_small_bark" in name or "fir_sapling_medium_branches" in name or name.begins_with("MatureTrunk_")
		if not wood:continue
		var data:=mesh.surface_get_arrays(i)
		var vertices:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
		var indices:PackedInt32Array=data[Mesh.ARRAY_INDEX]
		if indices.is_empty():result.append_array(vertices)
		else:
			for j in indices:result.append(vertices[j])
	return result

func _canopy_surface(id:String)->bool:
	return id in ["island_tree_02_leaves","island_tree_02_branches","pine_sapling_small_twig","fir_sapling_medium_twigs"]

func _richer(wood:Mesh, foliage:Mesh)->Mesh:
	var result:=ArrayMesh.new()
	for source in [wood,foliage]:
		for i in source.get_surface_count():
			var material:Material=source.surface_get_material(i)
			if _canopy_surface(_name(material))!=(source==foliage):continue
			result.add_surface_from_arrays(source.surface_get_primitive_type(i),source.surface_get_arrays(i))
			result.surface_set_material(result.get_surface_count()-1,material)
	return result

func _model(role:String,near:Mesh,far:Mesh,original:Mesh,tree:bool)->bool:
	if near==null or far==null or original==null:return false
	if not _bind(near,original) or not _bind(far,original):return false
	var collider:=_faces(near,tree)
	if collider.is_empty():return false
	var bounds:=near.get_aabb()
	var base:=Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
	if tree:
		# Real source root's lowest wood vertices, not canopy center.
		var low:=INF;var top:=-INF
		for v in collider:low=minf(low,v.y);top=maxf(top,v.y)
		var center:=Vector3.ZERO;var n:=0
		for v in collider:
			if v.y<=low+(top-low)*.10:center+=v;n+=1
		if n>0:base=Vector3(center.x/n,low,center.z/n)
	var ultra:=far
	if tree and not "--legacy-upland-canopy-geometry" in OS.get_cmdline_user_args():
		var canopy_near:=_mesh_asset(role+"_upland_canopy_near")
		var canopy_mid:=_mesh_asset(role+"_upland_canopy_mid")
		if canopy_near.is_empty() or canopy_mid.is_empty():return false
		if not _bind(canopy_near[0],original) or not _bind(canopy_mid[0],original):return false
		near=_richer(near,canopy_near[0]);far=_richer(far,canopy_mid[0])
		# The exact original solid stays the collision basis, not the richer silhouette.
		if _faces(near,true)!=collider:return false
	models.append({"role":role,"near":near,"far":far,"ultra_far":ultra,"ultra_triangles":ultra.get_faces().size()/3,"faces":collider,"tree":tree,"bounds":bounds,"base":base,"near_triangles":near.get_faces().size()/3,"far_triangles":far.get_faces().size()/3})
	return true

func _load_assets()->bool:
	for id in ["windswept_tree","pine","alpine_fir","boulder"]:
		var near:=_mesh_asset(id+"_upland_near")
		var far:=_mesh_asset(id+"_upland_far")
		var original:=_mesh_asset(id)
		if near.is_empty() or far.is_empty() or original.is_empty():return false
		if not _model(id,near[0],far[0],original[0],id!="boulder"):return false
	var stones:=_mesh_asset("farm_wall_stones")
	var near_stones:=_mesh_asset("upland_moss_stones_near")
	var far_stones:=_mesh_asset("upland_moss_stones_far")
	if near_stones.size()!=3 or far_stones.size()!=3 or stones.is_empty():return false
	for i in 3:
		if not _model("moss_stone_"+str(i),near_stones[i],far_stones[i],stones[0],false):return false
	scrub_sources=_mesh_asset("upland_scrub_near")
	scrub_far=_mesh_asset("upland_scrub_far")
	if scrub_sources.size()!=2 or scrub_far.size()!=2:return false
	for i in 2:
		var mat:=ShaderMaterial.new()
		mat.shader=preload("res://shaders/irish_vegetation_web.gdshader") if low_budget else preload("res://shaders/irish_vegetation.gdshader")
		mat.set_shader_parameter("plant_color",load("res://assets/irish_surface/shrub_03_color.png"))
		mat.set_shader_parameter("plant_normal",load("res://assets/irish_surface/shrub_03_normal.jpg"))
		mat.set_shader_parameter("plant_orm",load("res://assets/irish_surface/shrub_03_orm.jpg"))
		mat.set_shader_parameter("height_m",scrub_sources[i].get_aabb().size.y)
		mat.set_shader_parameter("wind_response",.55)
		mat.set_shader_parameter("lod_near",48.0 if low_budget else 75.0)
		mat.set_shader_parameter("lod_far",78.0 if low_budget else 120.0)
		scrub_mats.append(mat)
	return true

func _load_mature(species:String)->bool:
	var near:=RegionalMatureTreeArt.mesh_for(species,1)
	var far:=RegionalMatureTreeArt.mesh_for(species,2)
	if near==null or far==null or near.get_surface_count()<3:return false
	var collider:=_faces(near,true)
	if collider.is_empty():return false
	var bounds:=near.get_aabb()
	# Measured whole crown and actual external trunk mesh share local coordinates.
	if bounds.size.y<12.0 or bounds.size.y>24.0:return false
	var low:=INF;var top:=-INF
	for v in collider:low=minf(low,v.y);top=maxf(top,v.y)
	var center:=Vector3.ZERO;var n:=0
	for v in collider:
		if v.y<=low+(top-low)*.08:center+=v;n+=1
	if n==0:return false
	var base:=Vector3(center.x/n,low,center.z/n)
	models.append({"role":species,"near":near,"far":far,"ultra_far":far,"tree":true,"bounds":bounds,"base":base,"faces":collider,"near_triangles":near.get_faces().size()/3,"far_triangles":far.get_faces().size()/3,"ultra_triangles":far.get_faces().size()/3})
	return true

func _author_mature()->void:
	# Keep every original macro and soft placement intact. New adult
	# groves are discrete sheltered lower-slope habitat, not trajectory fills.
	var species:="silver-birch" if stage==0 else "scots-pine"
	if not _load_mature(species):return
	var sku:=models.size()-1
	var spacing:=110.0 if stage==0 else 145.0
	var first:=Vector2i(floori(profile.minimum.x/spacing),floori(profile.minimum.y/spacing))
	var end:=Vector2i(ceili(profile.maximum.x/spacing),ceili(profile.maximum.y/spacing))
	var added:=0
	for x in range(first.x,end.x):
		for z in range(first.y,end.y):
			var r:=RandomNumberGenerator.new()
			r.seed=983733+stage*4513+x*73856093+z*19349663
			var p:=(Vector2(x,z)+Vector2(.5,.5)+Vector2(r.randf_range(-.32,.32),r.randf_range(-.32,.32)))*spacing
			var h:=world.surface_fx_height(p.x,p.y);var n:=profile.normal_at(p.x,p.y)
			var habitat:=_habitat(p,h,n);var cover:Color=habitat.cover
			var wet:float=(cover.g+.45*cover.b if stage==0 else cover.r+.40*cover.b)
			if habitat.altitude>(.50 if stage==0 else .38) or n.y<.89 or habitat.broad<-.05 or wet<.18 or cover.a>.54 or habitat.channel<30.0:continue
			for i in r.randi_range(2,5):
				for attempt in 6:
					var q:=p+Vector2.from_angle(r.randf()*TAU)*r.randf_range(4.0,28.0)
					var qn:=profile.normal_at(q.x,q.y);var qh:=world.surface_fx_height(q.x,q.y)
					var t:=_habitat(q,qh,qn)
					if t.altitude>(.52 if stage==0 else .40) or qn.y<.88 or t.cover.a>.54 or t.channel<26.0:continue
					var d:=_plan(sku,q,r.randf_range(.62,.95),r.randf()*TAU,"mature woodland",x,z,20+i)
					if not d.is_empty():_append(d);added+=1;break
					if added>=(45 if stage==0 else 68):return

func _author_grove_extension()->void:
	if models.size()<8:return
	var original_sku:=models.size()-1
	var original:Dictionary=models[original_sku]
	if original.role not in ["silver-birch","scots-pine"]:return
	var ultra:=RegionalMatureTreeArt.distant_mesh(original.role)
	if ultra==null:return
	# Existing mature trees share the same true-silhouette far tier, but
	# all their exact geometry, placement IDs and colliders stay intact.
	original.ultra_far=ultra;original.ultra_triangles=2
	var model:=original.duplicate()
	model.role=original.role+"-grove"
	var sku:=models.size();models.append(model)
	var anchors:Array[Dictionary]=[]
	for d in plans:
		if d.kind=="mature woodland":anchors.append(d)
	var added:=0
	var cap:=100 if stage==0 else 156
	for anchor in anchors:
		var r:=RandomNumberGenerator.new();r.seed=671297+hash(anchor.id)
		var home:Vector2=anchor.p
		for i in r.randi_range(2,5):
			for attempt in 8:
				var q:=home+Vector2.from_angle(r.randf()*TAU)*r.randf_range(11.,42.)
				var h:=world.surface_fx_height(q.x,q.y);var normal:=profile.normal_at(q.x,q.y)
				var env:=_habitat(q,h,normal);var cover:Color=env.cover
				var wet:float=(cover.g+.45*cover.b if stage==0 else cover.r+.40*cover.b)
				if env.altitude>(.52 if stage==0 else .40) or normal.y<.88 or cover.a>.54 or wet<.18 or env.channel<26.0:continue
				# Reserve local real physical collider capacity independently
				# of any tire trajectory. Keep mature forest as discrete groups.
				var local:=0
				for d in plans:
					if q.distance_squared_to(d.p)<pow(76.0+d.radius,2):local+=1
				if local>=22:continue
				var d:=_plan(sku,q,r.randf_range(.60,.96),r.randf()*TAU,"grove woodland",0,0,0)
				if d.is_empty():continue
				d.id="Grove_"+str(anchor.id)+"_"+str(i)
				_append(d);added+=1;break
			if added>=cap:return

## Sparse representative deadwood at eligible woodland edges, independent
## of player paths. All installed substantial wood has the exact streamed
## near-mesh collision, same existing launch clearance and capacity guards.
func _author_scan_deadwood()->void:
	var anchors:Array[Dictionary]=[]
	for d in plans:
		if models[d.sku].tree:anchors.append(d)
	if anchors.is_empty():return
	var choices:Array[int]=[]
	for asset in ["tree_stump_01","dry_branches_medium_01","dead_tree_trunk"]:
		for pair in PhotogrammetryDetail.variants(asset):
			var sku:=models.size()
			if _model("scan_"+asset+"_"+pair.variant,pair.near,pair.far,pair.near,false):
				models[sku]["wood"]=true
				choices.append(sku)
	if choices.is_empty():return
	var added:=0
	var cap:=18 if stage==0 else 26
	for anchor in anchors:
		var rng:=RandomNumberGenerator.new();rng.seed=73539+hash(anchor.id)
		if rng.randf()>.42:continue
		for attempt in 8:
			var p:Vector2=anchor.p+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(5.5,15.0)
			var n:=profile.normal_at(p.x,p.y);var h:=world.surface_fx_height(p.x,p.y)
			var habitat:=_habitat(p,h,n);var cover:Color=habitat.cover
			if n.y<.85 or habitat.altitude>(.72 if stage==0 else .50) or cover.a>.50 or habitat.channel<18.0:continue
			if profile is IrishMappedTerrain and not (profile as IrishMappedTerrain).class_at(p) in [5,6,7,8,9,10,11]:continue
			var local:=0
			var local_triangles:=0
			for old in plans:
				if p.distance_squared_to(old.p)<128.0*128.0:
					local+=1;local_triangles+=int(old.triangles)
			var sku:=choices[rng.randi_range(0,choices.size()-1)]
			if local>=18 or local_triangles+int(models[sku].near_triangles)>75000:continue
			var factor:=rng.randf_range(.72,1.08)
			var d:=_plan(sku,p,factor,rng.randf()*TAU,"embedded scanned deadwood",0,0,0)
			if d.is_empty():continue
			d.id="ScanWood_"+str(anchor.id)
			_append(d);added+=1;break
		if added>=cap:return

func _collect_clearance()->void:
	for t in world.targets.get_children():
		var p:Vector3=t.position
		occupancy.append(Vector3(p.x,p.z,2.1 if t.kind<3 else 1.65))
	for b in world.find_children("*","StaticBody3D",true,false):
		if not (b.is_in_group("terrain_obstacle") or b.is_in_group("scenery_obstacle") or b.is_in_group("field_wall") or b.is_in_group("farm_structure")):continue
		for c in b.find_children("*","CollisionShape3D",true,false):
			_exclude_shape(c)
	for b in world.scenery.loose:
		var p:Vector3=b.global_position;occupancy.append(Vector3(p.x,p.z,1.3))
	# Existing actual Irish authoring records (including precise original
	# buried and lifted rock shapes) are explicitly reserved.
	if is_instance_valid(world.irish_rock_field):
		for d in world.irish_rock_field.records:
			var tr:Transform3D=d.transform;var span:Vector3=d.mesh.get_aabb().size*tr.basis.get_scale().abs()
			var p:Vector3=d.body.global_position
			occupancy.append(Vector3(p.x,p.z,Vector2(span.x,span.z).length()*.5))

func _exclude_shape(c:CollisionShape3D)->void:
	if c.shape==null or c.disabled:return
	var aabb:=c.shape.get_debug_mesh().get_aabb()
	var p:=c.global_transform*aabb.get_center()
	var extent:=aabb.size*.5*c.global_transform.basis.get_scale().abs()
	var r:=Vector2(extent.x,extent.z).length()
	# Sparse conservative circle subsets for extended walls/structures.
	if r<=7.0:occupancy.append(Vector3(p.x,p.z,r));return
	var n:=ceili(r/5.0)
	for x in range(-n,n+1):
		for z in range(-n,n+1):
			var q:=Vector2(x,z)*5.0
			if q.length()<=r+2.5:occupancy.append(Vector3(p.x+q.x,p.z+q.y,4.0))

func _clear(p:Vector2,radius:float,macro:bool,macro_distance:float=185.0)->bool:
	if not Rect2(profile.minimum+Vector2.ONE*(radius+3.0),profile.dimensions()-Vector2.ONE*(radius+3.0)*2.0).has_point(p):return false
	if macro and p.distance_to(START)<macro_distance:return false
	if not macro and p.distance_to(START)<8.0:return false
	if world.in_lake(p.x,p.y):return false
	for old in occupancy:
		if p.distance_squared_to(Vector2(old.x,old.y))<pow(radius+old.z+(1.4 if macro else .12),2):return false
	return true

func _habitat(p:Vector2,h:float,n:Vector3)->Dictionary:
	var altitude:=clampf((h-profile.valley_y)/profile.drop,0.0,1.35)
	var broad:=broad_noise.get_noise_2d(p.x,p.y)
	var patch:=patch_noise.get_noise_2d(p.x,p.y)
	var cover:Color
	if is_instance_valid(landcover):
		cover=landcover.weights(p,h,n)
	else:
		var rock:=clampf((.95-n.y)*3.2+maxf(0.,broad)*.24,0.,.9)
		var leafy:=clampf(.42+broad*.48-altitude*.17,0.,1.)
		cover=Color(1.0-leafy,leafy,.2+.2*patch,rock) if stage==0 else Color(leafy,clampf(altitude*.6+.22,0.,1.),.25,rock)
	var channel:=INF
	for b in 3:channel=minf(channel,absf(p.y-profile.catchment(p.x,b)))
	return {"altitude":altitude,"patch":patch,"broad":broad,"cover":cover,"channel":channel}

func _irish_flank_allowed()->bool:
	return stage==0 and profile is IrishRegionalTerrain and not profile is IrishMappedTerrain and ExperimentalFeatures.runtime_requested(&"irish_near_flank_woodland") and ExperimentalFeatures.unavailable_reason(&"irish_near_flank_woodland").is_empty()

func _author_irish_flank_woodland()->void:
	# User sees a few authentic, irregular pockets on the valley sides.
	# Explicit broad geometric exclusion: all crown footprints stay away
	# from the opening disc and the pre-authored central fan/playfield.
	# No coordinates are calculated from observed solver paths or scores.
	# Existing macro authoring is already complete and not changed.
	var windswept:=-1
	var birch:=-1
	for i in models.size():
		if models[i].role=="windswept_tree":windswept=i
		if models[i].role=="silver-birch":birch=i
	if windswept<0:return
	for group in IRISH_FLANK_CENTERS.size():
		var home:Vector2=IRISH_FLANK_CENTERS[group]
		var rng:=RandomNumberGenerator.new();rng.seed=196371+group*68927
		var amount:=2 if group%3==1 else 4
		for i in amount:
			if irish_flank_count>=IRISH_FLANK_CAP:return
			for attempt in 14:
				var p:=home+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(3.0,14.0)
				var sku:=birch if birch>=0 and (i==0 or rng.randf()<.28) else windswept
				var factor:=rng.randf_range(.48,.72) if sku==birch else rng.randf_range(1.02,1.56)
				var yaw:=rng.randf()*TAU
				var model:Dictionary=models[sku];var box:AABB=model.bounds
				var crown:=maxf(.42,maxf(box.size.x,box.size.z)*factor*.49)
				if absf(p.y)-crown<IRISH_FLANK_MIN_CROWN_Z or p.distance_to(START)-crown<IRISH_FLANK_MIN_CROWN_RADIUS or p.x-crown<42.0:continue
				if world.in_lake(p.x,p.y) or world.normal_at(p.x,p.y).y<.88:continue
				var h:=world.surface_fx_height(p.x,p.y);var normal:=world.normal_at(p.x,p.y)
				var habitat:=_habitat(p,h,normal)
				if habitat.cover.a>.68:continue
				# Separate groups, no solid transverse line/overcrowding.
				var local:=0
				for d in plans:
					if d.kind==IRISH_FLANK_KIND and p.distance_squared_to(d.p)<pow(42.0+d.radius,2):local+=1
				if local>=5:continue
				var d:=_plan(sku,p,factor,yaw,IRISH_FLANK_KIND,0,0,0,IRISH_FLANK_MIN_CROWN_RADIUS)
				if d.is_empty():continue
				d.id="IrishFlankWoodland_%02d_%02d"%[group,i]
				d["flank_group"]=group
				_append(d);irish_flank_count+=1;break

func _author_macro()->void:
	var spacing:=112.0 if stage==0 else 156.0
	var first:=Vector2i(floori(profile.minimum.x/spacing),floori(profile.minimum.y/spacing))
	var end:=Vector2i(ceili(profile.maximum.x/spacing),ceili(profile.maximum.y/spacing))
	for x in range(first.x,end.x):
		for z in range(first.y,end.y):
			var r:=RandomNumberGenerator.new()
			r.seed=71463+stage*19477+x*73856093+z*19349663
			var center:=(Vector2(x,z)+Vector2(.5,.5))*spacing
			var p:=center+Vector2(r.randf_range(-.40,.40),r.randf_range(-.40,.40))*spacing
			var h:=world.surface_fx_height(p.x,p.y)
			var n:=profile.normal_at(p.x,p.y)
			var habitat:=_habitat(p,h,n)
			var cover:Color=habitat.cover
			var wet:float=(cover.g+.45*cover.b if stage==0 else cover.r+.40*cover.b)
			var can_tree:=false
			if stage==0:
				can_tree=habitat.altitude<.77 and n.y>.88 and habitat.broad>-.29 and wet>.17 and cover.a<.59 and habitat.channel>16.0
			else:
				can_tree=habitat.altitude<.51 and n.y>.88 and habitat.broad>-.10 and wet>.18 and cover.a<.55 and habitat.channel>25.0
			if can_tree:
				# Actual pockets separated by broad pasture/moor. Uneven
				# cluster size and silhouettes; never straight tree walls.
				var count:=r.randi_range(2,4) if habitat.patch>.02 else 1
				for i in count:
					for attempt in 5:
						var q:=p+Vector2.from_angle(r.randf()*TAU)*r.randf_range(3.0,21.0)
						var t:=_habitat(q,world.surface_fx_height(q.x,q.y),profile.normal_at(q.x,q.y))
						var sku:=0 if stage==0 else (2 if r.randf()<.68 else 0)
						if t.altitude>(.72 if stage==0 else .48):continue
						if profile.normal_at(q.x,q.y).y<.88:continue
						if stage==1 and t.cover.a>.54:continue
						var size:=r.randf_range(1.05,1.78) if sku==0 else r.randf_range(.53,.96)
						var d:=_plan(sku,q,size,r.randf()*TAU,"woodland",x,z,i)
						if not d.is_empty():_append(d);break
			elif stage==1 and habitat.altitude>.26 and habitat.altitude<.67 and n.y>.84 and habitat.patch>.25 and wet>.23 and cover.a<.65:
				# Actual sapling pine geometry in the low montane scrub
				# transition, never a tall conifer carpet on exposed crests.
				var d:=_plan(1,p,r.randf_range(.85,1.55),r.randf()*TAU,"dwarf pine",x,z,0)
				if not d.is_empty():_append(d)
			# Geology is a distinct, independent habitat. Weathered moss
			# stones in low fields; exposed larger rock on dry/steeper slopes.
			var rock_chance:=.58 if stage==0 else .72
			if cover.a>.32 or habitat.patch>.05:rock_chance+=.15
			if r.randf()<rock_chance:
				for attempt in 7:
					var q:=center+Vector2(r.randf_range(-.45,.45),r.randf_range(-.45,.45))*spacing
					var normal:=profile.normal_at(q.x,q.y)
					if normal.y<.69:continue
					var env:=_habitat(q,world.surface_fx_height(q.x,q.y),normal)
					var stone:=3 if stage==1 and (env.altitude>.35 or env.cover.a>.28) else 4+r.randi_range(0,2)
					var size:=r.randf_range(.72,1.62) if stone>=4 else r.randf_range(.85,1.90)
					var d:=_plan(stone,q,size,r.randf()*TAU,"weathered rock",x,z,8)
					if not d.is_empty():_append(d);break

func _plan(sku:int,p:Vector2,factor:float,yaw:float,kind:String,x:int,z:int,i:int,macro_distance:float=185.0)->Dictionary:
	var m:Dictionary=models[sku];var box:AABB=m.bounds
	var base:Vector3=m.base
	# Root or rock footprint from actual rotated mesh bounds; reserve a
	# wider canopy gap for woodland composition, not a canopy collider.
	var radius:=maxf(.42,maxf(box.size.x,box.size.z)*factor*.49)
	if not _clear(p,radius,true,macro_distance):return {}
	var basis:=Basis(Vector3.UP,yaw)
	var thresholds:Array[float]=[]
	var vertices:PackedVector3Array=m.faces
	var stride:=maxi(1,vertices.size()/90)
	var lowest:=base.y
	for k in range(0,vertices.size(),stride):
		var raw:=vertices[k]
		if m.tree and raw.y>lowest+box.size.y*.14:continue
		var q:Vector3=basis*((raw-base)*factor)
		thresholds.append(world.surface_fx_height(p.x+q.x,p.y+q.z)-q.y)
	if thresholds.size()<3:return {}
	thresholds.sort()
	var seat:float=thresholds[clampi(floori((thresholds.size()-1)*(.35 if m.tree else .55)),0,thresholds.size()-1)]
	var center_h:=world.surface_fx_height(p.x,p.y)
	if m.tree:seat=minf(seat,center_h+.04)-.025
	else:seat=minf(seat,center_h+box.size.y*factor*.25)
	var exposed:=0;var embedded:=0
	for h in thresholds:
		if seat>h+.015:exposed+=1
		elif seat<h-.015:embedded+=1
	if not m.tree and (float(exposed)/thresholds.size()<.25 or float(embedded)/thresholds.size()<.18):return {}
	var body_origin:=Vector3(p.x,seat,p.y)
	var move:=-base*factor
	var render:=Transform3D(basis.scaled(Vector3.ONE*factor),body_origin+basis*move)
	var physical_radius:=minf(radius,1.15*factor) if m.tree else radius
	return {"id":"Upland_%d_%d_%d_%d"%[stage,x,z,i],"kind":kind,"sku":sku,"p":p,"radius":radius,"physical_radius":physical_radius,"factor":factor,"origin":body_origin,"move":move,"yaw":yaw,"render":render,"triangles":vertices.size()/3,"exposed_ratio":float(exposed)/thresholds.size(),"embedded_ratio":float(embedded)/thresholds.size()}

func _tile(p:Vector2,size:=TILE)->Vector2i:return Vector2i(floori(p.x/size),floori(p.y/size))

func _append(d:Dictionary)->void:
	var index:=plans.size();plans.append(d)
	var p:Vector2=d.p;occupancy.append(Vector3(p.x,p.y,d.radius))
	planned_exclusions.append(Vector3(p.x,p.y,d.physical_radius))
	var cell:=_tile(p)
	if not cells.has(cell):cells[cell]=[]
	cells[cell].append(index)
	var band:=clampi(floori((p.x-profile.minimum.x)/profile.dimensions().x*4.0),0,3)
	var side:=clampi(floori((p.y-profile.minimum.y)/profile.dimensions().y*3.0),0,2)
	band_counts[band]+=1;side_counts[side]+=1
	type_counts[d.kind]=int(type_counts.get(d.kind,0))+1

func _batch(mesh:Mesh,poses:Array,mat:Material,label:String,cell:Vector2i,size:float,macro:bool)->MultiMeshInstance3D:
	var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=mesh
	mm.instance_count=poses.size()
	var origin:=Vector3(cell.x*size,0,cell.y*size)
	for i in poses.size():
		var pose:Transform3D=poses[i];pose.origin-=origin
		mm.set_instance_transform(i,pose)
	var node:=MultiMeshInstance3D.new();node.name=label;node.multimesh=mm;node.material_override=mat
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if macro and not low_budget else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end=(650.0 if low_budget else 1100.0) if macro else (84.0 if low_budget else 130.0)
	node.visibility_range_end_margin=30.0 if macro else 12.0
	add_child(node);node.position=origin
	return node

func _group_key(cell:Vector2i,sku:int)->String:return "%d:%d:%d"%[cell.x,cell.y,sku]

func _build_macro_batches()->void:
	for cell in cells:
		var groups:Dictionary={}
		for i:int in cells[cell]:
			var d:Dictionary=plans[i]
			var key:=_group_key(cell,d.sku)
			d.group=key
			if not groups.has(key):groups[key]={"sku":d.sku,"poses":[]}
			d.group_index=groups[key].poses.size();groups[key].poses.append(d.render)
		for key in groups:
			var group:Dictionary=groups[key];var sku:int=group.sku
			var node:=_batch(models[sku].ultra_far,group.poses,null,"UplandMacro_"+key.replace(":","_"),cell,TILE,true)
			batches[key]={"node":node,"sku":sku,"resident":0,"tier":0,"center":(Vector2(cell)+Vector2.ONE*.5)*TILE,"poses":group.poses,"count":group.poses.size()}
			far_triangles+=int(models[sku].ultra_triangles)*group.poses.size()
	peak_visual_triangles=far_triangles

func _author_scrub()->void:
	var spacing:=64.0 if stage==0 else 96.0
	var first:=Vector2i(floori(profile.minimum.x/spacing),floori(profile.minimum.y/spacing))
	var end:=Vector2i(ceili(profile.maximum.x/spacing),ceili(profile.maximum.y/spacing))
	for x in range(first.x,end.x):
		for z in range(first.y,end.y):
			var r:=RandomNumberGenerator.new()
			r.seed=418129+stage*8617+x*77933+z*99541
			var p:=(Vector2(x,z)+Vector2(.5,.5))*spacing+Vector2(r.randf_range(-.35,.35),r.randf_range(-.35,.35))*spacing
			var h:=world.surface_fx_height(p.x,p.y)
			var n:=profile.normal_at(p.x,p.y)
			var env:=_habitat(p,h,n)
			var cover:Color=env.cover
			if n.y<.73 or cover.a>.52 or env.patch<-.10:continue
			# Dry exposed grass/heath stays open. Irregular low scrub
			# islands follow moisture and slope edges, not repeated rows.
			if stage==1 and env.altitude>.78 and env.broad<.22:continue
			if env.broad<-.21:continue
			var count:=r.randi_range(4,8)
			var contour:=Vector2(n.z,-n.x).normalized()
			if contour.length()<.5:contour=Vector2.from_angle(r.randf()*TAU)
			for i in count:
				var q:=p+contour*r.randf_range(-5.0,5.0)+contour.orthogonal()*r.randf_range(-2.2,2.2)
				if not _clear(q,.20,false):continue
				if profile.normal_at(q.x,q.y).y<.74:continue
				var variant:=r.randi_range(0,1)
				var factor:=r.randf_range(.72,1.30)
				var box:=scrub_sources[variant].get_aabb()
				var basis:=Basis(Vector3.UP,r.randf()*TAU).scaled(Vector3.ONE*factor)
				var origin:=Vector3(q.x,world.surface_fx_height(q.x,q.y)-.016,q.y)-basis*Vector3(box.get_center().x,box.position.y,box.get_center().z)
				var key:=_tile(q,SCRUB_TILE)
				if not scrub_cells.has(key):scrub_cells[key]=[]
				scrub_cells[key].append({"variant":variant,"pose":Transform3D(basis,origin),"ground":q,"height":world.surface_fx_height(q.x,q.y)})
				scrub_instance_count+=1
				occupancy.append(Vector3(q.x,q.y,.13))

func _activate(i:int)->void:
	var d:Dictionary=plans[i];var model:Dictionary=models[d.sku]
	var body:=StaticBody3D.new();body.name=d.id;body.add_to_group("terrain_obstacle")
	body.set_meta("upland_ecology_kind",d.kind)
	body.collision_layer=1;body.collision_mask=4|8
	var pm:=PhysicsMaterial.new();pm.friction=.81 if model.tree or bool(model.get("wood",false)) else .76;pm.bounce=.14;body.physics_material_override=pm
	add_child(body);body.position=d.origin;body.rotation.y=d.yaw
	var verts:PackedVector3Array=model.faces.duplicate()
	for j in verts.size():verts[j]*=float(d.factor)
	var shape:=ConcavePolygonShape3D.new();shape.set_faces(verts);shape.backface_collision=true
	var col:=CollisionShape3D.new();col.shape=shape;col.position=d.move;body.add_child(col)
	active[i]=body;physical_triangles+=d.triangles
	var group:Dictionary=batches[d.group];group.resident+=1
	group.node.multimesh.mesh=model.near;group.tier=2
	activations+=1

func _deactivate(i:int)->void:
	var d:Dictionary=plans[i]
	var body:StaticBody3D=active[i]
	remove_child(body);body.queue_free();active.erase(i);physical_triangles-=d.triangles
	var group:Dictionary=batches[d.group];group.resident-=1
	if group.resident==0:group.node.multimesh.mesh=models[d.sku].ultra_far;group.tier=0

func sync(position:Vector3,velocity:Vector3=Vector3.ZERO,force:=false)->void:
	if is_instance_valid(ground_ecology):ground_ecology.prime_tire(position)
	if plans.is_empty():return
	var p:=Vector2(position.x,position.z)
	var radius:=(145.0 if stage==0 else 190.0)+clampf(velocity.length()*.75,0.0,100.0)
	if not force and last_focus.is_finite() and p.distance_to(last_focus)<10.0 and absf(radius-last_radius)<14.0:return
	var start:=Time.get_ticks_usec()
	last_focus=p;last_radius=radius
	var wanted:Array[int]=[]
	# Preserve the existing summit physical residency policy byte-for-byte
	# when the new optional groups are absent. New flank trees are closer,
	# so they must prefetch actual source trunks before reaching the guard.
	if irish_flank_count==0:
		if p.distance_to(START)>100.0:
			for i in plans.size():
				var d:Dictionary=plans[i]
				if p.distance_to(d.p)<=radius+d.radius:wanted.append(i)
	else:
		var flank_radius:=GUARD+26.0+clampf(velocity.length()*.75,0.0,100.0)
		var original_active:=p.distance_to(START)>100.0
		for i in plans.size():
			var d:Dictionary=plans[i]
			if d.kind==IRISH_FLANK_KIND:
				if p.distance_to(d.p)<=flank_radius+d.radius:wanted.append(i)
			elif original_active and p.distance_to(d.p)<=radius+d.radius:wanted.append(i)
	wanted.sort_custom(func(a,b):return p.distance_squared_to(plans[a].p)<p.distance_squared_to(plans[b].p))
	var keep:Dictionary={};var budget:=0
	for i in wanted:
		var d:Dictionary=plans[i]
		if keep.size()>=MAX_ACTIVE or budget+int(d.triangles)>MAX_PHYSICAL_TRIANGLES:continue
		keep[i]=true;budget+=d.triangles
	for i in active.keys():
		if not keep.has(i):_deactivate(i)
	for i in keep:
		if not active.has(i):_activate(i)
	var misses:=0
	for i in wanted:
		if p.distance_to(plans[i].p)<GUARD+plans[i].radius and not active.has(i):misses+=1
	peak_guard_misses=maxi(peak_guard_misses,misses)
	peak_active=maxi(peak_active,active.size());peak_triangles=maxi(peak_triangles,physical_triangles)
	_sync_visual_tiers(p,true)
	_sync_scrub(p)
	activation_ms=maxf(activation_ms,float(Time.get_ticks_usec()-start)/1000.0)

func _sync_visual_tiers(p:Vector2,force:=false)->void:
	if not force and visual_focus.is_finite() and p.distance_to(visual_focus)<22.0:return
	visual_focus=p
	var source_triangles:=far_triangles
	for group in batches.values():
		var model:Dictionary=models[group.sku]
		var tier:=2 if group.resident>0 else (1 if model.tree and p.distance_to(group.center)<(220.0 if low_budget else 380.0) else 0)
		if tier!=group.tier:
			group.node.multimesh.mesh=model.near if tier==2 else (model.far if tier==1 else model.ultra_far)
			group.tier=tier
		var tris:int=model.near_triangles if tier==2 else (model.far_triangles if tier==1 else model.ultra_triangles)
		source_triangles+=(tris-int(model.ultra_triangles))*int(group.count)
	peak_visual_triangles=maxi(peak_visual_triangles,source_triangles)

func _sync_scrub(at:Vector2)->void:
	var radius:=76.0 if low_budget else 120.0
	if scrub_focus.is_finite() and at.distance_to(scrub_focus)<10.0:return
	scrub_focus=at
	for cell in live_scrub.keys():
		var center:=(Vector2(cell)+Vector2.ONE*.5)*SCRUB_TILE
		if center.distance_to(at)>radius+SCRUB_TILE*.8:
			for n in live_scrub[cell]:remove_child(n);n.queue_free()
			live_scrub.erase(cell)
	for cell in scrub_cells:
		var center:=(Vector2(cell)+Vector2.ONE*.5)*SCRUB_TILE
		var dist:=center.distance_to(at)
		if dist>radius+SCRUB_TILE*.7:continue
		var near:=dist<(45.0 if low_budget else 70.0)
		if live_scrub.has(cell):
			for n in live_scrub[cell]:
				var variant:int=n.get_meta("variant")
				if near and n.multimesh.mesh!=scrub_sources[variant]:n.multimesh.mesh=scrub_sources[variant]
				elif not near and n.multimesh.mesh!=scrub_far[variant]:n.multimesh.mesh=scrub_far[variant]
			continue
		var by_variant:=[[],[]]
		for d in scrub_cells[cell]:by_variant[d.variant].append(d.pose)
		var nodes:Array=[]
		for variant in 2:
			if by_variant[variant].is_empty():continue
			var mesh:=scrub_sources[variant] if near else scrub_far[variant]
			var node:=_batch(mesh,by_variant[variant],scrub_mats[variant],"UplandScrub_%d_%d_%d"%[cell.x,cell.y,variant],cell,SCRUB_TILE,false)
			node.set_meta("variant",variant);nodes.append(node)
		live_scrub[cell]=nodes
	var count:=0
	for cell in live_scrub:
		for node in live_scrub[cell]:count+=node.multimesh.instance_count
	peak_scrub_cells=maxi(peak_scrub_cells,live_scrub.size());peak_scrub_instances=maxi(peak_scrub_instances,count)

func step(delta:float,tire:Vector3,motion:float)->void:
	if is_instance_valid(ground_ecology):ground_ecology.step(delta,tire,motion)
	if is_instance_valid(living_meadow):living_meadow.step(delta,tire,motion)
	clock+=delta;visual_clock+=delta
	if visual_clock>.25:
		visual_clock=0.
		var camera:=get_viewport().get_camera_3d()
		if is_instance_valid(camera):
			_sync_visual_tiers(Vector2(camera.global_position.x,camera.global_position.z))
	for mat in scrub_mats:
		mat.set_shader_parameter("wind_clock",clock)
		mat.set_shader_parameter("tire_position",tire)
		mat.set_shader_parameter("tire_motion",motion)

func layout_digest()->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256)
	for d in plans:
		var b:Basis=d.render.basis;var o:Vector3=d.render.origin
		h.update(str(d.id).to_utf8_buffer())
		h.update(PackedFloat32Array([b.x.x,b.x.y,b.x.z,b.y.x,b.y.y,b.y.z,b.z.x,b.z.y,b.z.z,o.x,o.y,o.z]).to_byte_array())
	return h.finish().hex_encode()

func snapshot()->Dictionary:
	var result:Dictionary={"stage":stage,"base_macro":base_macro_count,"base_layout_digest":base_layout_digest,"shared_landcover":is_instance_valid(landcover),"macro":plans.size(),"bands":Array(band_counts),"sides":Array(side_counts),"kinds":type_counts,"scrub":scrub_instance_count,"macro_batches":batches.size(),"active":active.size(),"active_triangles":physical_triangles,"peak_active":peak_active,"peak_triangles":peak_triangles,"peak_guard_misses":peak_guard_misses,"peak_visual_triangles":peak_visual_triangles,"far_visual_triangles":far_triangles,"peak_scrub_cells":peak_scrub_cells,"peak_scrub_instances":peak_scrub_instances,"setup_ms":setup_ms,"activation_max_ms":activation_ms,"activations":activations}
	if is_instance_valid(living_meadow):result["living_meadow"]=living_meadow.snapshot()
	if irish_flank_count>0:result["near_flank_woodland"]=irish_flank_count
	return result
