class_name PhotogrammetryDetail
extends RefCounted
## Opt-in desktop source scans. These are representative art assets, not
## the actual rocks or deadwood photographed at the named game coordinates.
## Near/far use the same measured source silhouette bounds and genuine PBR.
const FLAG:="--photogrammetry-detail"
const DIRECTORY:="res://assets/models/photogrammetry_detail/"
const MAX_SCATTER_PER_TILE:=54
const MAX_SCATTER_TRIANGLES_PER_TILE:=18000
static var _cache:Dictionary={}
static var _hulls:Dictionary={}
static var _reused_pairs:Dictionary={}

static func allowed(args:Variant=null)->bool:
	if args!=null:return not OS.has_feature("web") and FLAG in args and "--no-photogrammetry-detail" not in args
	return not OS.has_feature("web") and ExperimentalFeatures.runtime_requested(&"photogrammetry_detail")

static func variants(asset:String)->Array[Dictionary]:
	if _cache.has(asset):return _cache[asset]
	var result:Array[Dictionary]=[]
	var path:=DIRECTORY+asset+".glb"
	if not ResourceLoader.exists(path):return result
	var packed:=load(path) as PackedScene
	if packed==null:return result
	var root:=packed.instantiate()
	var pairs:Dictionary={}
	for node:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if node.mesh==null:continue
		var name:=str(node.name)
		if not name.ends_with("_near") and not name.ends_with("_far"):continue
		var tier:="near" if name.ends_with("_near") else "far"
		var key:=name.trim_suffix("_"+tier)
		if not pairs.has(key):pairs[key]={}
		pairs[key][tier]=node.mesh
	var keys:=pairs.keys();keys.sort()
	for key in keys:
		var pair:Dictionary=pairs[key]
		if not pair.has("near") or not pair.has("far"):continue
		pair["far"]=_match_far_bounds(pair.far,pair.near.get_aabb())
		pair["far_triangles"]=pair.far.get_faces().size()/3
		pair["asset"]=asset;pair["variant"]=key;result.append(pair)
	root.free()
	_cache[asset]=result
	return result

## Reduced source LODs may shrink slightly, or Godot may drop a degenerate
## border triangle on an imported twig. Match the actual near silhouette
## bounds, including pivot, without adding any fabricated geometry.
static func _match_far_bounds(source:Mesh,target:AABB)->Mesh:
	var old:=source.get_aabb()
	if old.position.distance_to(target.position)<.00025 and old.size.distance_to(target.size)<.00025:return source
	if minf(old.size.x,minf(old.size.y,old.size.z))<=.00001:return source
	var factor:=target.size/old.size
	var result:=ArrayMesh.new()
	for i in source.get_surface_count():
		var a:=source.surface_get_arrays(i)
		var vertices:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
		var tangents:PackedFloat32Array=a[Mesh.ARRAY_TANGENT] if a[Mesh.ARRAY_TANGENT]!=null else PackedFloat32Array()
		for j in vertices.size():
			vertices[j]=target.position+(vertices[j]-old.position)*factor
			if j<normals.size():normals[j]=(normals[j]/factor).normalized()
			if j*4+3<tangents.size():
				var v:Vector3=(Vector3(tangents[j*4],tangents[j*4+1],tangents[j*4+2])*factor).normalized()
				tangents[j*4]=v.x;tangents[j*4+1]=v.y;tangents[j*4+2]=v.z
		a[Mesh.ARRAY_VERTEX]=vertices;a[Mesh.ARRAY_NORMAL]=normals
		if not tangents.is_empty():a[Mesh.ARRAY_TANGENT]=tangents
		result.add_surface_from_arrays(source.surface_get_primitive_type(i),a)
		result.surface_set_material(i,source.surface_get_material(i))
	return result

## Existing optimized source variants kept their measured scan UV geometry
## but not duplicate textures. Reuse their original licensed PBR resources;
## duplicate only the mesh resource so no existing stage material is mutated.
static func _existing_mesh(id:String)->Mesh:
	var path:="res://assets/models/"+id+".glb"
	if not ResourceLoader.exists(path):return null
	var packed:=load(path) as PackedScene
	if packed==null:return null
	var root:=packed.instantiate();var mesh:Mesh
	for n:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if n.mesh!=null:mesh=n.mesh.duplicate() as Mesh;break
	root.free()
	return mesh

static func _existing_pair(asset:String,near_id:String,far_id:String,material_source_id:String)->Dictionary:
	if _reused_pairs.has(asset):return _reused_pairs[asset]
	var near:=_existing_mesh(near_id);var far:=_existing_mesh(far_id)
	var source:=near if material_source_id==near_id else _existing_mesh(material_source_id)
	if near==null or far==null or source==null:return {}
	if near.get_surface_count()!=1 or far.get_surface_count()!=1 or source.get_surface_count()!=1:return {}
	var source_material:=source.surface_get_material(0) as StandardMaterial3D
	if source_material==null or source_material.albedo_texture==null or source_material.normal_texture==null or source_material.roughness_texture==null:return {}
	near.surface_set_material(0,source_material);far.surface_set_material(0,source_material)
	far=_match_far_bounds(far,near.get_aabb())
	var result:Dictionary={"asset":asset,"variant":"variant_00","near":near,"far":far,"far_triangles":far.get_faces().size()/3}
	_reused_pairs[asset]=result
	return result

static func provider_palette(stage:int,altitude:float)->Array[Dictionary]:
	# Moss belongs in vegetated lowlands, not bare exposed Himalayan terrain.
	if stage<=1 or (stage==4 and altitude<1750.0):
		var lowland:=variants("rock_moss_set_02")
		if not lowland.is_empty():return lowland
	var scans:Array[Dictionary]=variants("rock_09").duplicate()
	# These two already licensed Poly Haven sources exist in the game.
	# Rock09 (small weathered slab), Boulder01 (large irregular, rounded
	# silhouette), Rock07 (angular fractured profile) remain distinct when
	# normalized to the exact previous target radius. No repeated assets.
	for pair in [
		_existing_pair("boulder_01","boulder_upland_near","boulder_upland_far","boulder"),
		_existing_pair("rock_07","caldera_angular_stone","caldera_angular_stone_lod120","caldera_angular_stone")
	]:
		if not pair.is_empty():scans.append(pair)
	return scans

static func _height(terrain:Node,x:float,z:float)->float:
	return float(terrain.call("surface_fx_height",x,z)) if terrain.has_method("surface_fx_height") else float(terrain.call("height",x,z))

static func _unit_hull(mesh:Mesh)->PackedVector3Array:
	var key:=mesh.get_instance_id()
	if not _hulls.has(key):
		var shape:=mesh.create_convex_shape(true,false)
		_hulls[key]=shape.points if shape!=null else PackedVector3Array()
	return _hulls[key]

## A geographic loose rock retains its existing target ID, score, mass and
## stream/park state. Its genuine scan convex hull fits entirely inside the
## old radius; no new larger, harder obstacle or invented impulse.
static func attach_target_rock(body:RigidBody3D,spec:Dictionary,terrain:Node,visual:bool,stage:int)->bool:
	if spec.get("category")!="rock":return false
	var p:Vector2=spec.position
	var altitude:=float(terrain.call("absolute_elevation",p.x,p.y)) if terrain.has_method("absolute_elevation") else 10000.0
	var palette:=provider_palette(stage,altitude)
	if palette.is_empty():return false
	var identifier:=str(spec.id)
	var selected:Dictionary=palette[posmod(identifier.hash(),palette.size())]
	var mesh:Mesh=selected.near
	var bounds:=mesh.get_aabb();var center:=bounds.get_center()
	var hull:=_unit_hull(mesh)
	if hull.size()<4:return false
	var maximum:=0.0
	for v in hull:maximum=maxf(maximum,(v-center).length())
	if maximum<=.0001:return false
	var factor:=float(spec.radius)/maximum
	var points:=PackedVector3Array()
	var yaw:=deg_to_rad(float(posmod(identifier.hash(),360)))
	var orientation:=Basis(Vector3.UP,yaw)
	# Exact non-penetrating seat against sampled actual terrain, not a
	# sphere-derived floating spawn height for a shallow stone.
	var seat:=-INF
	for v in hull:
		var q:Vector3=(v-center)*factor
		points.append(q)
		var rotated:=orientation*q
		seat=maxf(seat,_height(terrain,p.x+rotated.x,p.y+rotated.z)-rotated.y)
	if not is_finite(seat):return false
	var collider:=CollisionShape3D.new();collider.name="ScanConvexHull"
	var shape:=ConvexPolygonShape3D.new();shape.points=points;collider.shape=shape
	body.add_child(collider)
	if visual:
		var mi:=MeshInstance3D.new();mi.name="PhotographicRock"
		mi.mesh=mesh
		mi.scale=Vector3.ONE*factor;mi.position=-center*factor
		body.add_child(mi)
	body.transform=Transform3D(orientation,Vector3(p.x,seat+.022,p.y))
	body.set_meta("scan_asset",selected.asset);body.set_meta("scan_variant",selected.variant)
	body.set_meta("scan_source_radius_m",maximum);body.set_meta("scan_previous_radius_m",spec.radius)
	return true


# Ice requires a separate explicit opt-in; geometry is a genuine angular
# ROCK scan used as an ice/debris silhouette proxy, not a glacier photoscan.
# The shared CC0 Ice002 source PBR is procedural cracked ice, not a photograph.
# Original rock mesh/material resources are never modified.
static var _ice_proxy_materials:Dictionary={}
static func attach_everest_ice_proxy(body:RigidBody3D,spec:Dictionary,terrain:Node,visual:bool)->bool:
	if spec.get("category")!="ice" or OS.has_feature("web") or not ExperimentalFeatures.runtime_requested(&"everest_ice_proxy_review"):return false
	var palette:Array[Dictionary]=variants("rock_09").duplicate()
	var angular:=_existing_pair("rock_07","caldera_angular_stone","caldera_angular_stone_lod120","caldera_angular_stone")
	if not angular.is_empty():palette.append(angular)
	if palette.is_empty():return false
	var identifier:=str(spec.id)
	var selected:Dictionary=palette[posmod(identifier.hash(),palette.size())]
	var mesh:Mesh=selected.near
	if mesh==null:return false
	var center:=mesh.get_aabb().get_center()
	var hull:=_unit_hull(mesh)
	if hull.size()<4:return false
	# Normalize against every rendered vertex AND the physical hull so
	# neither can extend beyond the original radius. Use the same factor.
	var maximum:=0.0
	for v in mesh.get_faces():maximum=maxf(maximum,(v-center).length())
	for v in hull:maximum=maxf(maximum,(v-center).length())
	if maximum<=.0001:return false
	var factor:=float(spec.radius)/maximum
	var p:Vector2=spec.position
	var orientation:=Basis(Vector3.UP,deg_to_rad(float(posmod(identifier.hash(),360))))
	var points:=PackedVector3Array()
	var seat:=-INF
	for v in hull:
		var q:Vector3=(v-center)*factor
		points.append(q)
		var rotated:=orientation*q
		seat=maxf(seat,_height(terrain,p.x+rotated.x,p.y+rotated.z)-rotated.y)
	if not is_finite(seat):return false
	# Ensure all three existing licensed maps are actually available before
	# changing the physical shape. Headless/visual use exactly the same path.
	var material_key:=clampi(roundi(log(maxf(.001,factor))/log(2.0))+4,0,8)
	var ice:StandardMaterial3D=_ice_proxy_materials.get(material_key)
	if ice==null:
		var diffuse:=load("res://assets/terrain/glacial_ice_albedo.jpg") as Texture2D
		var normal:=load("res://assets/terrain/glacial_ice_normal.jpg") as Texture2D
		var rough:=load("res://assets/terrain/glacial_ice_roughness.jpg") as Texture2D
		if diffuse==null or normal==null or rough==null:return false
		ice=StandardMaterial3D.new()
		ice.albedo_texture=diffuse
		ice.normal_enabled=true;ice.normal_texture=normal;ice.normal_scale=.85
		ice.roughness_texture=rough;ice.roughness=.85
		ice.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		ice.uv1_triplanar=true;ice.uv1_scale=Vector3.ONE*pow(2.0,float(material_key-4))
		# This is opaque, rough cracked snow/ice debris, not transparent
		# lake water; avoid a fake refractive/translucent material.
		_ice_proxy_materials[material_key]=ice
	var collider:=CollisionShape3D.new();collider.name="IceProxyConvexHull"
	var shape:=ConvexPolygonShape3D.new();shape.points=points;collider.shape=shape
	body.add_child(collider)
	if visual:
		var mi:=MeshInstance3D.new();mi.name="IceProxy"
		mi.mesh=mesh;mi.material_override=ice
		mi.scale=Vector3.ONE*factor;mi.position=-center*factor
		body.add_child(mi)
	body.transform=Transform3D(orientation,Vector3(p.x,seat+.022,p.y))
	body.set_meta("ice_proxy_asset",selected.asset)
	body.set_meta("ice_proxy_variant",selected.variant)
	body.set_meta("ice_proxy_source_radius_m",maximum)
	body.set_meta("ice_proxy_previous_radius_m",spec.radius)
	return true

## Map-wide tiny ground clasts (under 2.5cm exposed) are surface dressing,
## not route obstacles. Substantial loose rocks have real colliders above.
## The per-cell stream adds sparse habitat clusters, never blanket identical
## boulders or collisionless full-height obstacles.
static func microclast_records(terrain:Node,stage:int,key:Vector2i,origin:Vector3,tile:float)->Array[Dictionary]:
	var palette:=provider_palette(stage,10000.)
	var records:Array[Dictionary]=[]
	if palette.is_empty():return records
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(Vector3i(key.x,key.y,stage+78291))
	var triangles:=0
	for cluster in 9:
		var home:=Vector2(rng.randf_range(3.,tile-3.),rng.randf_range(3.,tile-3.))
		for _member in 6:
			var local:=home+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(.15,2.4)
			if local.x<.05 or local.y<.05 or local.x>tile-.05 or local.y>tile-.05:continue
			var x:=origin.x+local.x;var z:=origin.z+local.y
			var kind:=str(terrain.call("surface_kind",x,z)) if terrain.has_method("surface_kind") else "ROCK"
			if kind in ["LAVA","WATER","ICE","POWDER"]:continue
			if kind=="GRASS" and rng.randf()>.32:continue
			var normal:Vector3=terrain.call("normal_at",x,z)
			if normal.y<.67:continue
			var selected:=palette[rng.randi_range(0,palette.size()-1)]
			var mesh:Mesh=selected.far
			var cost:int=selected.far_triangles
			if triangles+cost>MAX_SCATTER_TRIANGLES_PER_TILE:continue
			triangles+=cost
			var bounds:=mesh.get_aabb()
			var target_h:=rng.randf_range(.018,.040)
			var factor:=target_h/maxf(.001,bounds.size.y)
			var axis:=Vector3.RIGHT.slide(normal).normalized()
			if axis.length_squared()<.001:axis=Vector3.FORWARD.slide(normal).normalized()
			var orientation:=Basis(axis,normal,axis.cross(normal)).rotated(normal,rng.randf()*TAU)
			var base:=Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
			var bottom:=Vector3(local.x,_height(terrain,x,z)-origin.y,local.y)-normal*target_h*.46
			var basis:=orientation.scaled(Vector3.ONE*factor)
			records.append({"mesh":mesh,"key":selected.asset+":"+selected.variant,"pose":Transform3D(basis,bottom-basis*base),"target_height":target_h,"exposed_height":target_h*.54,"world_point":Vector2(x,z)})
	return records

static func add_microclast_batches(terrain:Node,stage:int,key:Vector2i,origin:Vector3,tile:float,parent:Node3D)->int:
	var records:=microclast_records(terrain,stage,key,origin,tile)
	var groups:Dictionary={}
	for record in records:
		if not groups.has(record.key):groups[record.key]={"mesh":record.mesh,"poses":[]}
		groups[record.key].poses.append(record.pose)
	for id in groups:
		var group:Dictionary=groups[id]
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=group.mesh
		mm.instance_count=group.poses.size()
		for i in mm.instance_count:mm.set_instance_transform(i,group.poses[i])
		var node:=MultiMeshInstance3D.new();node.name="PhotoClasts_"+id.replace(":","_")
		node.multimesh=mm;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)
	return records.size()
