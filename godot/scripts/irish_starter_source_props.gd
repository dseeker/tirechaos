extends RefCounted
## Exact CC0 Tevy v1 models at source metric size; no replacement of the opening
## corridor or trajectory-fitted placements. All are finite intact loose props.
const FLAG:=&"irish_starter_source_props"
const BASE:="res://assets/models/irish_starter_source_props/"
const RECIPES:={
	"football":{"label":"FOOTBALL","mass":.43,"size":Vector3(.219032,.219032,.219032),"material_role":"rubber","foley_kind":0,"friction":.45,"bounce":.38,"model":"football","rotation":0.,"sha":"197004e8c00474b71d26884ceaa13270c40f46dc3cd82044b5b274fe5e3219cd"},
	"enamel_cup":{"label":"EMPTY ENAMEL MUG","mass":.118,"size":Vector3(.1166,.069796,.085681),"material_role":"metal","foley_kind":1,"friction":.45,"bounce":.08,"model":"enamel-tin-cup","rotation":0.,"sha":"08ad451126aaf39bc0bba59491cb05042b1220b62e6ab38086a9db0f4f7d9a6b"},
	"paper_cup":{"label":"EMPTY PAPER CUP","mass":.028,"size":Vector3(.0948,.131599,.0948),"material_role":"paper","foley_kind":0,"friction":.46,"bounce":.025,"model":"takeaway-coffee-cup","rotation":0.,"sha":"642b6211892964d3a1091386811fc34055e49ca0fab8a3d2808bb3724838605b"},
	"watering_can":{"label":"EMPTY WATERING CAN","mass":.31,"size":Vector3(.654508,.200006,.392421),"material_role":"plastic","foley_kind":0,"friction":.55,"bounce":.07,"model":"green-plastic-watering-can","rotation":PI*.5,"sha":"b48f87b1b321d6b18cd237b8680a4078da82bf6e03644dc100ae412061446a6e"},
	# Actual unscaled source steel bucket resting on side. Exact transformed
	# source vertices, not conservative rotated handle AABB corners. Authored .95kg from
	# comparable real 12L 300x320x320mm galvanized steel product data.
	# No live placement until independent direct solver qualification.
	"galvanized_bucket":{"label":"GALVANIZED FARM BUCKET","mass":.95,"size":Vector3(.343196600675583,.332560628652573,.298402369022369),"material_role":"metal","foley_kind":1,"friction":.42,"bounce":.07,"model":"metal-bucket","rotation":PI*.5,"sha":"e2309672a42604e1b45bd4c9827ec58738dad4bbd706821d60032531f246343a"}
}
# Only the two exact recipes that passed both starter tire direct solver
# contacts are used in live candidate world. Other source assets stay held.
# Authored peripheral sites by static index only. The first 30m central and
# inner sectors preserve existing qualified opening objects without change.
const ORIGINAL:={31:"enamel_cup",32:"watering_can",35:"enamel_cup",41:"watering_can"}
const FAN:={77:"watering_can",79:"enamel_cup",87:"watering_can"}
static func enabled()->bool:
	return ExperimentalFeatures.runtime_requested(FLAG) and ExperimentalFeatures.unavailable_reason(FLAG).is_empty() and ExperimentalFeatures.runtime_requested(&"irish_yielding_props_review") and ExperimentalFeatures.unavailable_reason(&"irish_yielding_props_review").is_empty()
static func replacement(original:String,site:Vector2,index:int,fan:bool)->String:
	if not enabled():return original
	if fan and (absf(site.y)<16. or site.x<9.):return original
	if not fan and (site.x<60. or absf(site.y)<3.):return original
	return str((FAN if fan else ORIGINAL).get(index,original))
static func make_visual_and_shape(id:String,body:RigidBody3D)->Dictionary:
	if not RECIPES.has(id) or (id=="galvanized_bucket" and not IrishAuthenticFarmProps.bucket_enabled()):return {}
	var spec:Dictionary=RECIPES[id];var model:String=spec.model
	var source_root:String=IrishAuthenticFarmProps.BASE if id=="galvanized_bucket" else BASE
	var scene:=load(source_root+model+"/"+model+"_lod1.glb") as PackedScene
	if scene==null:return {}
	var asset:=scene.instantiate() as Node3D
	if asset==null:return {}
	var turn:=Basis(Vector3.RIGHT,float(spec.rotation))
	var points:=PackedVector3Array()
	var lo:=Vector3.INF;var hi:=-Vector3.INF
	for item in asset.find_children("*","MeshInstance3D",true,false):
		var mesh:=item as MeshInstance3D
		var transform:=mesh.transform
		var parent:=mesh.get_parent_node_3d()
		while parent!=null and parent!=asset:
			transform=parent.transform*transform;parent=parent.get_parent_node_3d()
		for i in mesh.mesh.get_surface_count():
			var verts:PackedVector3Array=mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			for v in verts:
				var p:=turn*(transform*v);lo=lo.min(p);hi=hi.max(p);points.append(p)
	if points.is_empty() or (hi-lo-spec.size).length()>.003:
		asset.free();return {}
	var center:=(lo+hi)*.5
	var shape:Shape3D
	if id=="football":
		var sphere:=SphereShape3D.new();sphere.radius=(hi.x-lo.x)*.5;shape=sphere
	else:
		# True convex envelope, not a fictitious box around a narrow spout.
		for i in points.size():points[i]-=center
		var hull:=ConvexPolygonShape3D.new();hull.points=points;shape=hull
	asset.transform=Transform3D(turn,-center)
	body.add_child(asset)
	return {"shape":shape,"size":hi-lo,"source_visual_hash":spec.sha}
