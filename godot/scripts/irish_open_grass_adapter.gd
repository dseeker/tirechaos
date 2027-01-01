class_name IrishOpenGrassAdapter
extends Node3D
## Optional MIT OpenGrass v0.3.1 adapter for actual Irish collision terrain.
## Exact height grid diagonal, conservative dry density mask, fixed quality
## across native/Compatibility, and read-only direct solver tread stamps.
## No automatic source bodies, terrain modifications or physics/score setters.
const BACKEND:=preload("res://addons/open_grass/open_grass_3d.gd")
const DENSITY:=300.0
const DENSITY_SCALE:=.80
const RADIUS:=28.0
const FULL_DENSITY:=6.0
const TILE:=4.0
const TRAIL_SIZE:=16.0
const ROOT_EMBED:=.008
const CONTACT_CALIBRATION:=&"irish_opengrass_contact_calibration"
const ART_CALIBRATION:=&"irish_opengrass_art_calibration"
const PHOTOLEAF:=&"irish_opengrass_photoleaf_review"
const RICH_NEAR:=&"irish_opengrass_rich_near_canopy_review"
const SHORT_SPECIES:=&"irish_opengrass_short_pasture_species_review"
const BASE_SOURCE_TURF:=&"irish_opengrass_original_base_turf_review"
const BASE_SOURCE_SCENE:="res://assets/irish_surface/understorey_leaf_pairs/actual_understorey_leaf_pairs.glb"
const SHORT_SCENE:="res://assets/irish_surface/short_pasture_species/actual_short_pasture_species.glb"
const SHORT_COLOR:="res://assets/irish_surface/grass_medium_02_color.png"
const SHORT_NORMAL:="res://assets/irish_surface/grass_medium_02_normal.jpg"
const SHORT_ORM:="res://assets/irish_surface/grass_medium_02_orm.jpg"
const ACTUAL_LEAF:=&"irish_opengrass_actual_leaf_geometry_review"
const LEAF_SCENE:="res://assets/irish_surface/actual_leaf_variants/actual_source_leaf_variants.glb"
const LEAF_NORMAL:="res://assets/irish_surface/grass_medium_01_normal.jpg"
const LEAF_ORM:="res://assets/irish_surface/grass_medium_01_orm.jpg"
const LEAF_ATLAS:="res://assets/irish_surface/grass_medium_01_color.png"
var grass:Node3D
var world:Node3D
var meadow:Node3D
var source_ok:=false
var grid_size:=Vector2i.ZERO
var grid_spacing:=2.0
var grid_min:=Vector2.ZERO
var grid_max:=Vector2.ZERO
var density_image:Image
var mask_nonzero:=0
var mask_excluded_wet:=0
var mask_exposed_zero:=0
var grid_height_min:=0.0
var grid_height_max:=0.0
var height_validation_error:=0.0
var clock:=0.0
var real_support_frames:=0
var real_stamp_groups:=0
var real_stamp_discs:=0
var unsupported_frames:=0
var current_support:=false
var current_point:=Vector3.INF
var current_impulse:=0.0
var current_width:=0.0
var current_load_ratio:=0.0
var current_stamp_strength:=0.0
var current_nominal_pressure_pa:=0.0
var calibrated_contact:=false
var calibrated_art:=false
var photoleaf_review:=false
var rich_near_canopy:=false
var actual_source_leaf_review:=false
var short_pasture_species_review:=false
var base_source_turf_review:=false
var last_stamp:=Vector2.INF
var last_stamp_clock:=-10.0

func configure(land:Node3D,owner:Node3D)->bool:
	world=land;meadow=owner
	calibrated_contact=ExperimentalFeatures.runtime_requested(CONTACT_CALIBRATION) and ExperimentalFeatures.unavailable_reason(CONTACT_CALIBRATION).is_empty()
	calibrated_art=ExperimentalFeatures.runtime_requested(ART_CALIBRATION) and ExperimentalFeatures.unavailable_reason(ART_CALIBRATION).is_empty()
	photoleaf_review=ExperimentalFeatures.runtime_requested(PHOTOLEAF) and ExperimentalFeatures.unavailable_reason(PHOTOLEAF).is_empty()
	rich_near_canopy=ExperimentalFeatures.runtime_requested(RICH_NEAR) and ExperimentalFeatures.unavailable_reason(RICH_NEAR).is_empty()
	actual_source_leaf_review=ExperimentalFeatures.runtime_requested(ACTUAL_LEAF) and ExperimentalFeatures.unavailable_reason(ACTUAL_LEAF).is_empty()
	short_pasture_species_review=ExperimentalFeatures.runtime_requested(SHORT_SPECIES) and ExperimentalFeatures.unavailable_reason(SHORT_SPECIES).is_empty()
	base_source_turf_review=ExperimentalFeatures.runtime_requested(BASE_SOURCE_TURF) and ExperimentalFeatures.unavailable_reason(BASE_SOURCE_TURF).is_empty()
	if land==null or int(land.get("biome"))!=0:return false
	var profile:RefCounted=land.get("regional_profile") as RefCounted
	if profile==null or profile.get_script().resource_path!="res://scripts/irish_regional_terrain.gd":return false
	grid_spacing=float(profile.get("fine_spacing_m"))
	if not is_finite(grid_spacing) or grid_spacing<=.0 or grid_spacing>4.0:return false
	var minimum:Vector2=profile.get("minimum");var maximum:Vector2=profile.get("maximum")
	grid_min=(minimum/grid_spacing).floor()*grid_spacing
	grid_max=(maximum/grid_spacing).ceil()*grid_spacing
	grid_size=Vector2i(((grid_max-grid_min)/grid_spacing).round())+Vector2i.ONE
	if grid_size.x<2 or grid_size.y<2 or grid_size.x*grid_size.y>1600000:return false
	var heights:=PackedFloat32Array();heights.resize(grid_size.x*grid_size.y)
	var mask_bytes:=PackedByteArray();mask_bytes.resize(heights.size())
	var vigor:=FastNoiseLite.new();vigor.seed=824691;vigor.frequency=.015;vigor.fractal_octaves=3
	var low:=INF;var high:=-INF
	for z in grid_size.y:
		for x in grid_size.x:
			var p:=grid_min+Vector2(x,z)*grid_spacing
			var i:=z*grid_size.x+x
			# Actual physical collision vertices sample the same authoritative
			# profile height at exact grid posts; shader uses its exact triangle.
			var h:float=land.height(p.x,p.y)
			if not is_finite(h):return false
			heights[i]=h;low=minf(low,h);high=maxf(high,h)
			var m:=_mask_value(p,minimum,maximum,vigor)
			mask_bytes[i]=clampi(roundi(m*255.0),0,255)
			if mask_bytes[i]>0:mask_nonzero+=1
	grid_height_min=low;grid_height_max=high
	var hscale:=maxf(.001,high-low)
	for i in heights.size():heights[i]=(heights[i]-low)/hscale
	var height_image:=Image.create_from_data(grid_size.x,grid_size.y,false,Image.FORMAT_RF,heights.to_byte_array())
	var mask_image:=Image.create_from_data(grid_size.x,grid_size.y,false,Image.FORMAT_R8,mask_bytes)
	grass=BACKEND.new();grass.name="PinnedOpenGrassIrish";add_child(grass)
	grass.position.y=low-ROOT_EMBED
	grass.apply_preset("lawn")
	# Explicit fixed profile, no UA/platform/rendering quality switch:
	# actual isolated source 295,212 submitted blades / 1,653,636 triangles.
	grass.quality="custom";grass.radius=RADIUS;grass.density=DENSITY;grass.density_scale=DENSITY_SCALE
	grass.full_density_distance=FULL_DENSITY;grass.tile_size=TILE;grass.lod_bias=0
	grass.blade_height=.12;grass.blade_width=.009;grass.clumping=.08;grass.dryness=.08;grass.seed_heads=.012
	# Source tone anchors sampled from actual existing terrain reference
	# scans (short_grass and Grass001); modest natural hue variation.
	grass.root_color=Color8(82,107,39);grass.tip_color=Color8(117,151,51);grass.dry_color=Color8(135,135,66)
	grass.backlight=.65;grass.flexibility=.32;grass.arch=.30
	if calibrated_art:
		# True-scale soft Irish pasture leaf coverage; geometry submission
		# density/radius/LOD/tile profile is identical on every renderer.
		grass.blade_height=.09;grass.blade_width=.0135;grass.clumping=.045;grass.dryness=.07
		grass.root_color=Color8(77,110,35);grass.tip_color=Color8(108,157,48);grass.dry_color=Color8(131,127,67)
		grass.seed_heads=.003;grass.head_color=Color8(143,140,83);grass.head_color_2=Color8(118,121,68)
		grass.arch=.54;grass.flexibility=.46;grass.calibrated_short_turf=true
	if photoleaf_review:
		var leaf:=load(LEAF_ATLAS) as Texture2D
		if is_instance_valid(leaf) and leaf.get_width()==1024 and leaf.get_height()==1024:
			grass.photoleaf_review=true;grass.photoleaf_atlas=leaf
		else:photoleaf_review=false
	if calibrated_art and photoleaf_review and ExperimentalFeatures.runtime_requested(&"irish_natural_leaf_color_review") and ExperimentalFeatures.unavailable_reason(&"irish_natural_leaf_color_review").is_empty():
		grass.root_color=Color8(66,91,39);grass.tip_color=Color8(94,126,45);grass.dry_color=Color8(120,119,70)
		grass.backlight=.44
	if rich_near_canopy and photoleaf_review:grass.rich_near_canopy=true
	else:rich_near_canopy=false
	if actual_source_leaf_review and rich_near_canopy:
		var meshes:=_actual_leaf_meshes()
		var normal:=load(LEAF_NORMAL) as Texture2D;var orm:=load(LEAF_ORM) as Texture2D
		if meshes.size()==4 and is_instance_valid(normal) and is_instance_valid(orm):
			grass.actual_source_leaf_review=true;grass.actual_source_leaf_meshes=meshes;grass.actual_leaf_normal=normal;grass.actual_leaf_orm=orm
		else:actual_source_leaf_review=false
	else:actual_source_leaf_review=false
	if short_pasture_species_review and actual_source_leaf_review:
		var short_sources:=_short_source_meshes()
		var color2:=load(SHORT_COLOR) as Texture2D;var normal2:=load(SHORT_NORMAL) as Texture2D;var orm2:=load(SHORT_ORM) as Texture2D
		if short_sources.size()==13 and is_instance_valid(color2) and is_instance_valid(normal2) and is_instance_valid(orm2):
			var leaves:Array[Mesh]=[];var tufts:Array[Mesh]=[]
			for i in short_sources.size():
				if i<8:leaves.append(short_sources[i])
				else:tufts.append(short_sources[i])
			grass.actual_source_leaf_meshes=leaves;grass.photo_understorey_meshes=tufts;grass.short_pasture_species_review=true;grass.short_species_color=color2;grass.short_species_normal=normal2;grass.short_species_orm=orm2
		else:short_pasture_species_review=false
	else:short_pasture_species_review=false
	if base_source_turf_review and actual_source_leaf_review:
		var leaf_sources:Array[Mesh]=[]
		if short_pasture_species_review:leaf_sources.assign(grass.actual_source_leaf_meshes)
		else:
			# Source geometry is independent of the dark crosscard short
			# pasture understorey feature: load its intact first eight meshes
			# as validation source only; do not activate any extra layer.
			var actual_sources:=_short_source_meshes()
			if actual_sources.size()==13:leaf_sources.assign(actual_sources.slice(0,8))
		var pairs:=_base_source_turf_meshes(leaf_sources)
		if pairs.size()==5:
			grass.base_source_turf_review=true;grass.base_source_turf_meshes=pairs
		else:base_source_turf_review=false
	else:base_source_turf_review=false
	grass.horizon_culling=false;grass.blade_horizon_culling=false
	grass.exact_triangle_surface=true;grass.strict_mask_bounds=true
	grass.external_contact_only=true
	grass.heightmap=ImageTexture.create_from_image(height_image)
	grass.terrain_rect=Rect2(grid_min,grid_max-grid_min);grass.height_scale=hscale
	density_image=mask_image
	grass.mask=ImageTexture.create_from_image(mask_image);grass.mask_rect=grass.terrain_rect
	grass.trail_size=TRAIL_SIZE;grass.trail_recovery=3.8
	# Actual in-engine CPU adapter sampling vs authoritative physical mesh.
	for z in 13:
		for x in 17:
			var p:=grid_min+(grid_max-grid_min)*Vector2((float(x)+.37)/17.0,(float(z)+.61)/13.0)
			var actual:float=land.surface_fx_height(p.x,p.y)-ROOT_EMBED
			height_validation_error=maxf(height_validation_error,absf(float(grass.height_at(p.x,p.y))-actual))
	if height_validation_error>.002:
		remove_child(grass);grass.queue_free();grass=null;return false
	source_ok=true;return true

func _actual_leaf_meshes()->Array[Mesh]:
	var result:Array[Mesh]=[];var scene:=load(LEAF_SCENE) as PackedScene
	if scene==null:return result
	var root:=scene.instantiate();var expected_faces:=[14,10,10,22]
	for i in expected_faces.size():
		var child:=root.find_child("ActualSourceLeaf_"+str(i),true,false) as MeshInstance3D
		if child==null or child.mesh==null or child.mesh.get_surface_count()!=1 or child.mesh.get_faces().size()/3!=expected_faces[i]:root.free();return []
		var arrays:=child.mesh.surface_get_arrays(0);var positions:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV];var uv2:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2];var tangents:PackedFloat32Array=arrays[Mesh.ARRAY_TANGENT]
		if positions.is_empty() or positions.size()!=uv.size() or positions.size()!=uv2.size() or tangents.size()!=positions.size()*4 or absf(child.mesh.get_aabb().size.y-1.0)>.00001:root.free();return []
		for vertex in positions.size():
			if absf(positions[vertex].y-uv2[vertex].y)>.00001:root.free();return []
		result.append(child.mesh)
	root.free();return result

func _short_source_meshes()->Array[Mesh]:
	var result:Array[Mesh]=[];var scene:=load(SHORT_SCENE) as PackedScene
	if scene==null:return result
	var root:=scene.instantiate();var expected_faces:=[10,12,10,22,44,40,37,53,18,18,18,18,18]
	for i in expected_faces.size():
		var name:="ActualNarrowLeaf_"+str(i) if i<8 else "PhotoTuft_"+str(i-8)
		var child:=root.find_child(name,true,false) as MeshInstance3D
		if child==null or child.mesh==null or child.mesh.get_surface_count()!=1 or child.mesh.get_faces().size()/3!=expected_faces[i]:root.free();return []
		var arrays:=child.mesh.surface_get_arrays(0);var positions:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV];var uv2:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2];var tangents:PackedFloat32Array=arrays[Mesh.ARRAY_TANGENT]
		if positions.is_empty() or positions.size()!=uv.size() or positions.size()!=uv2.size() or tangents.size()!=positions.size()*4 or absf(child.mesh.get_aabb().size.y-1.0)>.00001:root.free();return []
		for vertex in positions.size():
			if absf(positions[vertex].y-uv2[vertex].y)>.00001:root.free();return []
		result.append(child.mesh)
	root.free();return result

func _base_source_turf_meshes(leaves:Array[Mesh])->Array[Mesh]:
	var result:Array[Mesh]=[];var scene:=load(BASE_SOURCE_SCENE) as PackedScene
	if scene==null or leaves.size()!=8:return result
	var root:=scene.instantiate();var pairs:=[[3,0],[3,1],[3,2],[1,3],[2,3]];var expected_faces:=[32,34,32,34,32]
	for i in pairs.size():
		var child:=root.find_child("ActualUnderstoreyPair_"+str(i),true,false) as MeshInstance3D
		if child==null or child.mesh==null or child.mesh.get_surface_count()!=1 or child.mesh.get_faces().size()/3!=expected_faces[i]:root.free();return []
		var arrays:=child.mesh.surface_get_arrays(0);var positions:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV];var uv2:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2];var tangents:PackedFloat32Array=arrays[Mesh.ARRAY_TANGENT]
		if positions.is_empty() or positions.size()!=uv.size() or positions.size()!=uv2.size() or tangents.size()!=positions.size()*4 or absf(child.mesh.get_aabb().size.y-1.0)>.00001:root.free();return []
		var actual_uv:=PackedStringArray();var actual_source_uv:=PackedStringArray()
		for vertex in positions.size():
			if absf(positions[vertex].y-uv2[vertex].y)>.00001:root.free();return []
			actual_uv.append(str(uv[vertex]))
		for source_id:int in pairs[i]:
			var source_arrays:=leaves[source_id].surface_get_arrays(0);var source_uv:PackedVector2Array=source_arrays[Mesh.ARRAY_TEX_UV]
			for p in source_uv:actual_source_uv.append(str(p))
		actual_uv.sort();actual_source_uv.sort()
		if actual_uv!=actual_source_uv:root.free();return []
		result.append(child.mesh)
	root.free();return result

func _mask_value(p:Vector2,minimum:Vector2,maximum:Vector2,vigor:FastNoiseLite)->float:
	var half:=grid_spacing*.5+.03
	if p.x<minimum.x+half or p.y<minimum.y+half or p.x>maximum.x-half or p.y>maximum.y-half:return 0.0
	var water_distance:float=world.lake_distance(p.x,p.y)
	if water_distance<2.8:
		# Strict nearest mask owns a full grid cell. Conservatively clear
		# the actual wet bank envelope, preserving soil and the source
		# riparian mosaic/reeds as their own separate visual feature.
		if water_distance<1.38 or world.in_lake(p.x,p.y):mask_excluded_wet+=1;return 0.0
		for i in range(-2,3):
			for j in range(-2,3):
				var q:=p+Vector2(float(i),float(j))*half*.5
				if world.in_lake(q.x,q.y):mask_excluded_wet+=1;return 0.0
	var kind:String=world.surface_kind(p.x,p.y)
	var n:=.5+.5*vigor.get_noise_2d(p.x,p.y)
	var m:=.80+.20*n
	if kind=="DIRT":
		var exposure:float=world.earth_exposure(p.x,p.y)
		if exposure>.71:mask_exposed_zero+=1;return 0.0
		m=lerpf(.62,.10,smoothstep(.57,.71,exposure))
	elif kind!="GRASS":return 0.0
	# Physically substantial scenery thins nearby grass; the underlying
	# real source rocks/trees and collision plans remain untouched.
	if is_instance_valid(meadow):
		var key:=Vector2i(floori(p.x/8.0),floori(p.y/8.0))
		for record:Vector3 in meadow.clearance.get(key,[]):
			if record.z<.85:continue
			if p.distance_to(Vector2(record.x,record.y))<record.z:m=minf(m,.24)
	return clampf(m,0.0,1.0)

func step(dt:float,tire_position:Vector3,motion:float)->void:
	if not source_ok or not is_instance_valid(grass):return
	clock+=dt
	grass.set_tread_focus(tire_position)
	current_support=false;current_point=Vector3.INF;current_impulse=0.0;current_width=0.0
	current_load_ratio=0.0;current_stamp_strength=0.0;current_nominal_pressure_pa=0.0
	var game:Node=world.get_parent()
	if motion<=.005 or not is_instance_valid(game) or not game.has_method("effective_spec"):
		unsupported_frames+=1;return
	var actor:=game.get("tire") as RigidBody3D
	if not is_instance_valid(actor):unsupported_frames+=1;return
	var spec:Dictionary=game.effective_spec()
	var radius:=maxf(.04,float(spec.get("radius",.25)))
	var half_width:=maxf(.008,float(spec.get("width",.05))*.5)
	var axis:Vector3=actor.global_basis.z.normalized()
	var axle:=Vector2(axis.x,axis.z).normalized()
	if axle.length_squared()<.001:axle=Vector2(0,1)
	var best:Dictionary={}
	var contacts:Variant=actor.get("surface_manifolds")
	if contacts is Array:
		for row:Dictionary in contacts:
			if not is_instance_valid(row.collider) or row.collider!=world.surface:continue
			var point:Vector3=row.point
			if not point.is_finite() or float(row.impulse)<=.00001 or world.outside_map(point):continue
			var local:=actor.global_basis.inverse()*(point-actor.global_position)
			var normal:Vector3=world.normal_at(point.x,point.z)
			if Vector2(local.x,local.y).length()<radius*.66 or absf(local.z)>half_width*1.22 or absf(axis.dot(normal))>.72:continue
			if absf(point.y-world.surface_fx_height(point.x,point.z))>maxf(.085,minf(.18,radius*.14)):continue
			if best.is_empty() or float(row.impulse)>float(best.impulse):best=row
	if best.is_empty():unsupported_frames+=1;return
	current_support=true;current_point=best.point;current_impulse=float(best.impulse);current_width=half_width*2.0
	real_support_frames+=1
	var p:=Vector2(current_point.x,current_point.z)
	var reference:=maxf(.0005,actor.mass*9.81*maxf(.001,float(best.dt)))
	var load_ratio:=maxf(0.0,current_impulse/reference)
	var nominal_length:=sqrt(maxf(.0004,2.0*radius*.016))
	var nominal_area:=maxf(.001,4.0*half_width*nominal_length)
	var nominal_pressure:=actor.mass*9.81/nominal_area
	var strength:=contact_strength(load_ratio,nominal_pressure) if calibrated_contact else clampf(load_ratio,.35,1.0)
	current_load_ratio=load_ratio;current_nominal_pressure_pa=nominal_pressure;current_stamp_strength=strength
	if last_stamp.is_finite() and p.distance_to(last_stamp)<.021 and clock-last_stamp_clock<.08:return
	var contact_length:=sqrt(maxf(.0004,2.0*radius*lerpf(.016,.038,strength)))
	var forward:=Vector2(-axle.y,axle.x)
	var minor:=minf(half_width,contact_length)
	var major:=maxf(half_width,contact_length)
	var major_axis:=axle if half_width>contact_length else forward
	var disc_radius:=maxf(.0156,minor)
	var stretch:=maxf(0.0,major-minor)
	var count:=clampi(ceili(stretch/maxf(.012,disc_radius*.8))*2+1,1,9)
	var movement:=Vector2(actor.linear_velocity.x,actor.linear_velocity.z).normalized()
	if movement.length_squared()<.001:movement=forward
	for i in count:
		var offset:=0.0 if count==1 else lerpf(-stretch,stretch,float(i)/float(count-1))
		var at:=current_point+Vector3(major_axis.x*offset,0,major_axis.y*offset)
		# Exact real solver-ground point plus actual measured tire footprint.
		# Source external-only mode never processes an automatic air/pose trail.
		grass.flatten_tread_at(at,disc_radius,movement,strength);real_stamp_discs+=1
	real_stamp_groups+=1;last_stamp=p;last_stamp_clock=clock

func snapshot()->Dictionary:
	var blades:=0;var triangles:=0;var tiles:=0;var pressure:=0.0
	var actual_base_source_roots:=0;var actual_base_source_triangles:=0;var actual_base_source_tiles:=0
	var base_blades:=0;var base_triangles:=0;var extra_blades:=0;var extra_triangles:=0;var extra_tiles:=0;var under_blades:=0;var under_triangles:=0;var under_tiles:=0
	if is_instance_valid(grass):
		for tile in grass._tiles:
			if tile.visible and tile.multimesh!=null:
				tiles+=1;base_blades+=tile.multimesh.instance_count;base_triangles+=tile.multimesh.instance_count*floori(float(tile.multimesh.mesh.get_faces().size())/3.0)
				if base_source_turf_review and grass.base_source_turf_meshes.has(tile.multimesh.mesh):
					actual_base_source_tiles+=1;actual_base_source_roots+=tile.multimesh.instance_count;actual_base_source_triangles+=tile.multimesh.instance_count*floori(float(tile.multimesh.mesh.get_faces().size())/3.0)
		for tile in grass._extra_tiles:
			if tile.visible and tile.multimesh!=null:
				extra_tiles+=1;extra_blades+=tile.multimesh.instance_count;extra_triangles+=tile.multimesh.instance_count*floori(float(tile.multimesh.mesh.get_faces().size())/3.0)
		for tile in grass._under_tiles:
			if tile.visible and tile.multimesh!=null:
				under_tiles+=1;under_blades+=tile.multimesh.instance_count;under_triangles+=tile.multimesh.instance_count*floori(float(tile.multimesh.mesh.get_faces().size())/3.0)
		blades=base_blades+extra_blades+under_blades;triangles=base_triangles+extra_triangles+under_triangles
		if current_point.is_finite():pressure=grass.flattened_at(current_point)
	return {"source_ok":source_ok,"grid_size":[grid_size.x,grid_size.y],"actual_collision_spacing_m":grid_spacing,"actual_height_sample_error_m":height_validation_error,"mask_nonzero":mask_nonzero,"mask_excluded_wet":mask_excluded_wet,"mask_exposed_zero":mask_exposed_zero,"submitted_blades":blades,"submitted_triangles":triangles,"source_tiles":tiles,"base_submitted_blades":base_blades,"base_submitted_triangles":base_triangles,"base_original_source_review":base_source_turf_review,"actual_base_original_source":BASE_SOURCE_SCENE if base_source_turf_review else "","actual_base_original_source_roots":actual_base_source_roots,"actual_base_original_source_triangles":actual_base_source_triangles,"actual_base_original_source_tiles":actual_base_source_tiles,"extra_submitted_blades":extra_blades,"extra_submitted_triangles":extra_triangles,"extra_source_tiles":extra_tiles,"extra_source_density_near":400.0 if rich_near_canopy else 0.0,"extra_source_fade_end_m":8.5 if rich_near_canopy else 0.0,"fixed_density_near":DENSITY*DENSITY_SCALE,"fixed_radius_m":RADIUS,"trail_resolution_m":TRAIL_SIZE/512.0,"actual_solver_support_frames":real_support_frames,"unsupported_frames":unsupported_frames,"actual_stamp_groups":real_stamp_groups,"actual_stamp_discs":real_stamp_discs,"calibrated_art":calibrated_art,"photoleaf_review":photoleaf_review,"rich_near_canopy":rich_near_canopy,"actual_source_leaf_review":actual_source_leaf_review,"short_pasture_species_review":short_pasture_species_review,"photo_understorey_source":SHORT_SCENE if short_pasture_species_review else "","photo_understorey_density_near":256.0 if short_pasture_species_review else 0.0,"photo_understorey_fade_end_m":5.0 if short_pasture_species_review else 0.0,"photo_understorey_submitted_roots":under_blades,"photo_understorey_submitted_triangles":under_triangles,"photo_understorey_source_tiles":under_tiles,"actual_leaf_source_meshes":grass.actual_source_leaf_meshes.size() if actual_source_leaf_review and is_instance_valid(grass) else 0,"actual_leaf_scene":SHORT_SCENE if short_pasture_species_review else (LEAF_SCENE if actual_source_leaf_review else ""),"photoleaf_source":LEAF_ATLAS if photoleaf_review else "","actual_source_blade_height_m":float(grass.blade_height) if is_instance_valid(grass) else 0.0,"actual_source_blade_width_m":float(grass.blade_width) if is_instance_valid(grass) else 0.0,"actual_source_seed_heads":float(grass.seed_heads) if is_instance_valid(grass) else 0.0,"calibrated_contact":calibrated_contact,"current_load_ratio":current_load_ratio,"current_stamp_strength":current_stamp_strength,"current_nominal_pressure_pa":current_nominal_pressure_pa,"current_solver_support":current_support,"contact_point":[current_point.x,current_point.y,current_point.z] if current_point.is_finite() else [],"contact_width_m":current_width,"contact_impulse_ns":current_impulse,"current_source_trail_pressure":pressure,"physics_or_score_writes":0}

func covers(p:Vector2)->bool:
	if not source_ok or density_image==null:return false
	var site:=((p-grid_min)/grid_spacing).round()
	if site.x<0 or site.y<0 or site.x>=grid_size.x or site.y>=grid_size.y:return false
	return density_image.get_pixel(int(site.x),int(site.y)).r>=.68

func prime()->void:
	if source_ok and is_instance_valid(grass):grass._process(0.0)

## Visual response only, not a substrate force law. Real supported normal
## impulse, actor mass, radius and contact footprint drive the stamp. One
## resting-weight contact produces a trace, rather than flattening every
## blade at maximum pressure; high load reaches the full visual response.
static func contact_strength(load_ratio:float,nominal_pressure_pa:float)->float:
	var support:=lerpf(.18,.95,smoothstep(.35,8.0,maxf(0.0,load_ratio)))
	var size_bias:=.18*smoothstep(1000.0,12000.0,maxf(0.0,nominal_pressure_pa))
	return clampf(support+size_bias,.18,.98)

