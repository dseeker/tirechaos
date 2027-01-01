class_name IrishAuthenticFarmProps
extends RefCounted
## Exact real metric Tevy v1 CC0 visuals. Apple art is cosmetic only;
## new metal bucket source is a separately qualified physical recipe.
const BASE:="res://assets/models/irish_authentic_farm_props/"
const APPLE_SHA:="aba46e316a41a03c82918aae83eea2b537be95d137c81623e0cd22f862530a97"
const BUCKET_SHA:="e2309672a42604e1b45bd4c9827ec58738dad4bbd706821d60032531f246343a"
const APPLE_SIZE:=Vector3(.0762851685285568,.0777661129832268,.0757060796022415)
const ART:=&"irish_authentic_farm_props_art_review"
const BUCKET:=&"irish_galvanized_bucket_review"
const SAFE:=&"irish_safe_farm_prop_recipes_review"
static func art_enabled()->bool:
	return ExperimentalFeatures.runtime_requested(ART) and ExperimentalFeatures.unavailable_reason(ART).is_empty()
static func bucket_enabled()->bool:
	return ExperimentalFeatures.runtime_requested(BUCKET) and ExperimentalFeatures.unavailable_reason(BUCKET).is_empty()
static func safe_enabled()->bool:
	return ExperimentalFeatures.runtime_requested(SAFE) and ExperimentalFeatures.unavailable_reason(SAFE).is_empty()
static func apple_visual(body:RigidBody3D)->bool:
	if not art_enabled():return false
	var scene:=load(BASE+"red-apple/red-apple_lod1.glb") as PackedScene
	if scene==null:return false
	var asset:=scene.instantiate() as Node3D
	if asset==null:return false
	var mesh_count:=0;var lo:=Vector3.INF;var hi:=-Vector3.INF
	for item in asset.find_children("*","MeshInstance3D",true,false):
		var mesh:=item as MeshInstance3D
		var t:=mesh.transform
		var parent:=mesh.get_parent_node_3d()
		while parent!=null and parent!=asset:
			t=parent.transform*t;parent=parent.get_parent_node_3d()
		for i in mesh.mesh.get_surface_count():
			var points:PackedVector3Array=mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			for v in points:
				var p:=t*v;lo=lo.min(p);hi=hi.max(p)
		mesh_count+=1
	# Actual source model matches the old .078m sphere within 2.3mm per
	# axis. No mesh scale, physical size, inertia, material or scoring edit.
	if mesh_count==0 or (hi-lo-APPLE_SIZE).length()>.001 or maxf(hi.x-lo.x,maxf(hi.y-lo.y,hi.z-lo.z))>.080:
		asset.free();return false
	asset.name="AuthenticRedAppleSource"
	asset.position=-(lo+hi)*.5
	body.add_child(asset)
	return true
static func pail_material(source:StandardMaterial3D)->StandardMaterial3D:
	if not art_enabled() or source==null:return source
	# Existing small plastic pail stays its original real material/geometry
	# and physical recipe; the larger licensed steel model is NOT resized
	# to this unrelated collider. Muted weathered plastic appearance only.
	var material:=source.duplicate() as StandardMaterial3D
	material.albedo_color=Color("#59654f")
	material.roughness=.74
	return material
