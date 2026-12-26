class_name RegionalMatureTreeArt
extends RefCounted
## Official mature LOD nodes carry quantized-source offsets and uniform
## scale. Bake the complete actual node transforms into shared local mesh
## coordinates before MultiMesh, respecting real trunk roots.
static func mesh_for(species:String,lod:int)->ArrayMesh:
	var prefix:="res://assets/models/upland_mature/"+species+"/"
	var packed:PackedScene=load(prefix+species+"_lod"+str(lod)+".glb")
	if packed==null:return null
	var root:=packed.instantiate() as Node3D
	var result:=ArrayMesh.new()
	for mi:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if mi.mesh==null:continue
		var pose:=mi.transform
		var parent:=mi.get_parent() as Node3D
		while parent!=null and parent!=root:
			pose=parent.transform*pose;parent=parent.get_parent() as Node3D
		var trunk:=str(mi.name).begins_with("trunk")
		var foliage:=str(mi.name).begins_with("leaves") or str(mi.name).begins_with("needles")
		for i in mi.mesh.get_surface_count():
			var data:=mi.mesh.surface_get_arrays(i)
			var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
			var normals:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
			var tangent:PackedFloat32Array=data[Mesh.ARRAY_TANGENT] if data[Mesh.ARRAY_TANGENT]!=null else PackedFloat32Array()
			var normal_basis:=pose.basis.inverse().transposed()
			for k in points.size():
				points[k]=pose*points[k]
				if k<normals.size():normals[k]=(normal_basis*normals[k]).normalized()
				if k*4+3<tangent.size():
					var xyz:Vector3=(pose.basis*Vector3(tangent[k*4],tangent[k*4+1],tangent[k*4+2])).normalized()
					tangent[k*4]=xyz.x;tangent[k*4+1]=xyz.y;tangent[k*4+2]=xyz.z
			data[Mesh.ARRAY_VERTEX]=points;data[Mesh.ARRAY_NORMAL]=normals
			if not tangent.is_empty():data[Mesh.ARRAY_TANGENT]=tangent
			var mat:=mi.mesh.surface_get_material(i).duplicate() as StandardMaterial3D
			if trunk:mat.resource_name="MatureTrunk_"+species
			if foliage:
				# Unlike source-scanned whole leaf islands, these are actual
				# authored alpha cards; retain true source alpha.
				mat.resource_name="MatureFoliage_"+species
				mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				mat.alpha_scissor_threshold=.42
				mat.cull_mode=BaseMaterial3D.CULL_DISABLED
				mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				# Godot extracts these exact padded source atlas bytes with
				# mip/alpha coverage settings, no duplicate external atlas.
				mat.normal_enabled=true
				mat.backlight_enabled=true;mat.backlight=Color(.28,.37,.15)
			result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
			result.surface_set_material(result.get_surface_count()-1,mat)
	root.free()
	return result

## Actual source-Lod2 CPU raster, four azimuths. Only remote visual
## representation; exact shared near geometry remains the physical solid.
static func distant_mesh(species:String)->ArrayMesh:
	var prefix:="res://assets/models/upland_mature/"+species+"/"
	var meta:Variant=JSON.parse_string(FileAccess.get_file_as_string(prefix+"IMPOSTOR.json"))
	if not meta is Dictionary:return null
	var size:Array=meta.viewport_side_orthographic_m
	var width:float=size[0];var low:float=size[1];var high:float=size[2]
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var positions:=[Vector3(-width*.5,low,0),Vector3(-width*.5,high,0),Vector3(width*.5,high,0),Vector3(width*.5,low,0)]
	var uv:=[Vector2(0,1),Vector2(0,0),Vector2(1,0),Vector2(1,1)]
	for i in [0,1,2,0,2,3]:
		st.set_uv(uv[i])
		st.set_normal(Vector3.FORWARD);st.add_vertex(positions[i])
	var mesh:=st.commit();var mat:=ShaderMaterial.new()
	mat.shader=preload("res://shaders/regional_tree_impostor.gdshader");mat.set_shader_parameter("source_atlas",load(prefix+"actual_impostor.png"));mesh.surface_set_material(0,mat)
	mesh.custom_aabb=AABB(Vector3(-width*.5,low,-width*.5),Vector3(width,high-low,width))
	return mesh
