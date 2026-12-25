class_name DolomiteDenseTreeAsset
extends RefCounted
## Existing official CC0 genuine mature source models, parent node
## dequantization transforms and source bark/needle UVs intact.
## Mid retains exact near trunk geometry, combining source LOD2 canopy.
const FOLDERS:=["res://assets/models/mature_spruce/","res://assets/models/upland_mature/scots-pine/"]
static func _path(species:int,lod:int)->String:
	return FOLDERS[species]+("alpine_spruce_lod%d.glb"%lod if species==0 else "scots-pine_lod%d.glb"%lod)
static func _transform(part:Node3D,root:Node3D)->Transform3D:
	var t:=part.transform;var p:=part.get_parent()
	while p!=root and p is Node3D:t=p.transform*t;p=p.get_parent()
	return t

static func _parts(species:int,lod:int)->Dictionary:
	var scene:PackedScene=load(_path(species,lod))
	if scene==null:return {}
	var obj:=scene.instantiate() as Node3D
	var records:Array[Dictionary]=[]
	var low:=INF;var vmin:=Vector3.INF;var vmax:=-Vector3.INF
	for part:MeshInstance3D in obj.find_children("*","MeshInstance3D",true,false):
		if part.mesh==null:continue
		var t:=_transform(part,obj)
		var trunk:=str(part.name).to_lower().begins_with("trunk")
		if trunk:
			for i in part.mesh.get_surface_count():
				for v:Vector3 in part.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:low=minf(low,(t*v).y)
		for i in part.mesh.get_surface_count():
			var mat:=part.mesh.surface_get_material(i) as StandardMaterial3D
			if mat==null:obj.free();return {}
			records.append({"arrays":part.mesh.surface_get_arrays(i),"transform":t,"trunk":trunk,"material":mat,"species":species,"lod":lod})
	# Actual source trunk's lowest wood cross-section anchors visual and
	# all collision scales, exactly once from full native source LOD1.
	for row in records:
		if not row.trunk:continue
		for v:Vector3 in row.arrays[Mesh.ARRAY_VERTEX]:
			var p:Vector3=row.transform*v
			if p.y<low+.35:vmin=vmin.min(p);vmax=vmax.max(p)
	obj.free()
	if not vmin.is_finite() or not vmax.is_finite():return {}
	return {"parts":records,"anchor":Vector3((vmin.x+vmax.x)*.5,low,(vmin.z+vmax.z)*.5)}

static func _surface(mesh:ArrayMesh,row:Dictionary,anchor:Vector3)->void:
	var t:Transform3D=row.transform;var nb:=t.basis.inverse().transposed()
	var a:Array=row.arrays.duplicate(true)
	var vs:PackedVector3Array=a[Mesh.ARRAY_VERTEX].duplicate();var ns:PackedVector3Array=a[Mesh.ARRAY_NORMAL].duplicate()
	var tang:PackedFloat32Array=a[Mesh.ARRAY_TANGENT].duplicate() if a[Mesh.ARRAY_TANGENT]!=null else PackedFloat32Array()
	for i in vs.size():
		vs[i]=t*vs[i]-anchor
		if i<ns.size():ns[i]=(nb*ns[i]).normalized()
		if i*4+3<tang.size():
			var q:Vector3=(t.basis*Vector3(tang[i*4],tang[i*4+1],tang[i*4+2])).normalized()
			tang[i*4]=q.x;tang[i*4+1]=q.y;tang[i*4+2]=q.z
	a[Mesh.ARRAY_VERTEX]=vs;a[Mesh.ARRAY_NORMAL]=ns
	if not tang.is_empty():a[Mesh.ARRAY_TANGENT]=tang
	var mat:=row.material.duplicate() as StandardMaterial3D
	if row.trunk:mat.resource_name="SchlernExactTrunk"
	elif mat.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		mat.alpha_scissor_threshold=.43
		# Reuse existing audited alpha-coverage mip source spruce atlas,
		# not raw glTF material's default non-preserving mip importer.
		if row.species==0:
			mat.albedo_texture=load(FOLDERS[0]+"spruce_lod%d_needles_color.png"%row.lod)
			mat.normal_texture=load(FOLDERS[0]+"spruce_lod%d_needles_normal.png"%row.lod);mat.normal_enabled=true
		mat.backlight_enabled=true;mat.backlight=Color(.045,.065,.028)
		mat.albedo_color=Color(.86,.95,.81)
		mat.metallic_specular=0.;mat.roughness=.94
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.vertex_color_use_as_albedo=true
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a);mesh.surface_set_material(mesh.get_surface_count()-1,mat)

static func _far(species:int,anchor:Vector3)->Mesh:
	var folder:String=FOLDERS[species]
	var meta:Variant=JSON.parse_string(FileAccess.get_file_as_string(folder+"IMPOSTOR.json"))
	if not meta is Dictionary:return null
	var size:Array=meta.viewport_side_orthographic_m
	var width:float=size[0];var low:float=size[1]-anchor.y;var high:float=size[2]-anchor.y
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var positions:=[Vector3(-width*.5,low,0),Vector3(-width*.5,high,0),Vector3(width*.5,high,0),Vector3(width*.5,low,0)]
	var uv:=[Vector2(0,1),Vector2(0,0),Vector2(1,0),Vector2(1,1)]
	for i in [0,1,2,0,2,3]:
		st.set_uv(uv[i]);st.set_normal(Vector3.FORWARD);st.add_vertex(positions[i])
	var mesh:=st.commit();var mat:=ShaderMaterial.new()
	mat.shader=preload("res://shaders/dolomite_dense_tree_impostor.gdshader");mat.set_shader_parameter("source_atlas",load(folder+("spruce_actual_impostor.png" if species==0 else "actual_impostor.png")))
	mesh.surface_set_material(0,mat)
	mesh.custom_aabb=AABB(Vector3(-width*.5,low,-width*.5),Vector3(width,high-low,width))
	return mesh

# The material-only alternative can be switched on one actual retained
# mesh allocation for same-pose A/B. It never edits positions, indices,
# source face arrays, instance layouts, or exported source texture files.
static func _lighting_pairs(mesh:ArrayMesh)->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	for i in mesh.get_surface_count():
		var old:=mesh.surface_get_material(i) as StandardMaterial3D
		if old==null or old.resource_name=="SchlernExactTrunk" or old.transparency!=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:continue
		var candidate:=ShaderMaterial.new()
		candidate.resource_name="SchlernNeedleTwoSided"
		candidate.shader=preload("res://shaders/dolomite_dense_needles_lit.gdshader")
		candidate.set_shader_parameter("needle_color",old.albedo_texture)
		candidate.set_shader_parameter("tree_height",mesh.get_aabb().size.y)
		candidate.set_shader_parameter("has_normal",old.normal_enabled and old.normal_texture!=null)
		if old.normal_texture!=null:candidate.set_shader_parameter("needle_normal",old.normal_texture)
		out.append({"mesh":mesh,"surface":i,"original":old,"refined":candidate})
	return out

static func set_refined_light(model:Dictionary,enabled:bool)->void:
	for row in model.get("lighting_pairs",[]):
		var mesh:Mesh=row.mesh
		mesh.surface_set_material(row.surface,row.refined if enabled else row.original)

static func make(species:int)->Dictionary:
	var near_source:=_parts(species,1);var mid_source:=_parts(species,2)
	if near_source.is_empty() or mid_source.is_empty():return {}
	var anchor:Vector3=near_source.anchor
	var near:=ArrayMesh.new();var mid:=ArrayMesh.new();var trunk:=ArrayMesh.new()
	for row in near_source.parts:
		_surface(near,row,anchor)
		if row.trunk:
			_surface(mid,row,anchor);_surface(trunk,row,anchor)
	for row in mid_source.parts:
		if not row.trunk:_surface(mid,row,anchor)
	var far:=_far(species,anchor)
	var faces:=trunk.get_faces()
	if far==null or faces.is_empty():return {}
	var pairs:=_lighting_pairs(near)
	pairs.append_array(_lighting_pairs(mid))
	var far_old:=far.surface_get_material(0) as ShaderMaterial
	var far_lit:=ShaderMaterial.new()
	far_lit.resource_name="SchlernCrownTwoSided"
	far_lit.shader=preload("res://shaders/dolomite_dense_tree_impostor_lit.gdshader")
	far_lit.set_shader_parameter("source_atlas",far_old.get_shader_parameter("source_atlas"))
	pairs.append({"mesh":far,"surface":0,"original":far_old,"refined":far_lit})
	return {"lighting_pairs":pairs,"near":near,"mid":mid,"far":far,"trunk":trunk,"faces":faces,"height":near.get_aabb().size.y,"near_tris":near.get_faces().size()/3,"mid_tris":mid.get_faces().size()/3,"trunk_tris":faces.size()/3}
