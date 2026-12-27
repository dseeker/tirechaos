class_name SwissMatureSpruce
extends RefCounted
## Flatten actual CC0 glTF dequantization transforms, preserving source UVs,
## normals and card topology. Root at actual wood geometry base.
const FOLDER:="res://assets/models/mature_spruce/"
static func load_lod(level:int)->Dictionary:
	var scene:PackedScene=load(FOLDER+"alpine_spruce_lod%d.glb"%level)
	if scene==null:return {}
	var obj:Node3D=scene.instantiate()
	var parts:=obj.find_children("*","MeshInstance3D",true,false)
	var root_min:=Vector3.INF;var root_max:=-Vector3.INF;var low:=INF
	var found:=false
	for part:MeshInstance3D in parts:
		var t:=_transform(part,obj)
		if "needle" in part.name.to_lower():continue
		for i in part.mesh.get_surface_count():
			var a:=part.mesh.surface_get_arrays(i)
			for v:Vector3 in a[Mesh.ARRAY_VERTEX]:low=minf(low,(t*v).y)
	for part:MeshInstance3D in parts:
		var t:=_transform(part,obj)
		if "needle" in part.name.to_lower():continue
		for i in part.mesh.get_surface_count():
			var a:=part.mesh.surface_get_arrays(i)
			for v:Vector3 in a[Mesh.ARRAY_VERTEX]:
				var p:=t*v
				if p.y<low+.35:root_min=root_min.min(p);root_max=root_max.max(p);found=true
	if not found:obj.free();return {}
	var anchor:=Vector3((root_min.x+root_max.x)*.5,low,(root_min.z+root_max.z)*.5)
	var mesh:=ArrayMesh.new();var leaf_faces:=0;var total_faces:=0
	for part:MeshInstance3D in parts:
		var t:=_transform(part,obj);var nb:=t.basis.inverse().transposed()
		for i in part.mesh.get_surface_count():
			var a:=part.mesh.surface_get_arrays(i)
			var vs:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var ns:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
			for j in vs.size():vs[j]=t*vs[j]-anchor;ns[j]=(nb*ns[j]).normalized()
			a[Mesh.ARRAY_VERTEX]=vs;a[Mesh.ARRAY_NORMAL]=ns
			if a[Mesh.ARRAY_TANGENT]!=null:
				var tang:PackedFloat32Array=a[Mesh.ARRAY_TANGENT]
				for j in range(0,tang.size(),4):
					var v:Vector3=(t.basis*Vector3(tang[j],tang[j+1],tang[j+2])).normalized()
					tang[j]=v.x;tang[j+1]=v.y;tang[j+2]=v.z
				a[Mesh.ARRAY_TANGENT]=tang
			var mat:StandardMaterial3D=part.mesh.surface_get_material(i).duplicate()
			var faces:int=(a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX]!=null else vs.size())/3
			total_faces+=faces
			if "needle" in mat.resource_name.to_lower() or mat.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
				leaf_faces+=faces;mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR;mat.alpha_scissor_threshold=.52
				mat.cull_mode=BaseMaterial3D.CULL_DISABLED
				mat.albedo_texture=load(FOLDER+"spruce_lod%d_needles_color.png"%level)
				mat.normal_texture=load(FOLDER+"spruce_lod%d_needles_normal.png"%level);mat.normal_enabled=true
				mat.backlight_enabled=true;mat.backlight=Color(.06,.12,.04)
				mat.albedo_color=Color(.86,1.05,.72)
				mat.metallic_specular=0.0;mat.roughness=.95
			mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a);mesh.surface_set_material(mesh.get_surface_count()-1,mat)
	obj.free()
	return {"mesh":mesh,"source_anchor":anchor,"faces":total_faces,"leaf_faces":leaf_faces}
static func _transform(part:Node3D,root:Node3D)->Transform3D:
	var t:=part.transform;var n:=part.get_parent()
	while n!=root and n is Node3D:t=n.transform*t;n=n.get_parent()
	return t
static func distant_mesh()->ArrayMesh:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in [0,1,2,0,2,3]:
		var positions:=[Vector3(-.292,0,0),Vector3(-.292,1.045,0),Vector3(.292,1.045,0),Vector3(.292,0,0)]
		var uv:=[Vector2(0,1),Vector2(0,0),Vector2(1,0),Vector2(1,1)]
		st.set_uv(uv[i]);st.set_normal(Vector3.FORWARD);st.add_vertex(positions[i])
	var mesh:=st.commit();var mat:=ShaderMaterial.new()
	mat.shader=preload("res://shaders/swiss_spruce_impostor.gdshader");mat.set_shader_parameter("spruce_atlas",load(FOLDER+"spruce_actual_impostor.png"));mesh.surface_set_material(0,mat)
	return mesh

# Source-only multi-elevation alpha impostor from actual LOD2 triangle atlas.
# Horizontal/oblique/vertical source views; still two triangles per distant tree.
static func regional_elevation_mesh()->ArrayMesh:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in [0,1,2,0,2,3]:
		var positions:=[Vector3(-.625,-.625,0),Vector3(-.625,.625,0),Vector3(.625,.625,0),Vector3(.625,-.625,0)]
		var uv:=[Vector2(0,1),Vector2(0,0),Vector2(1,0),Vector2(1,1)]
		st.set_uv(uv[i]);st.set_normal(Vector3.FORWARD);st.add_vertex(positions[i])
	var mesh:=st.commit();var mat:=ShaderMaterial.new()
	mat.shader=preload("res://shaders/swiss_regional_spruce_elevation_impostor.gdshader")
	mat.set_shader_parameter("source_atlas",load(FOLDER+"spruce_regional_elevation_atlas.png"))
	mesh.surface_set_material(0,mat)
	# Geometry shifts center to half physical height in the vertex shader.
	# Conservative local bounds prevent near-frustum crown clipping.
	mesh.custom_aabb=AABB(Vector3(-.8,-.4,-.8),Vector3(1.6,1.8,1.6))
	return mesh
