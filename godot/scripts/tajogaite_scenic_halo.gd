class_name TajogaiteScenicHalo
extends RefCounted
## Distinct Jan 2022 survey, visual-only coarse halo. Never a collision,
## scored object, heat surface, launch seat or extrapolation of July 2024.
const FLAG:="--tajogaite-2022-scenic-halo"
const ROOT:="res://assets/elevation/tajogaite_survey/"
const SOURCE_ID:="OTDS.032022.4083.1"
const RAW_SHA:="064ba6b4ba214dcdbeab1393c471f0602cc1efedf6931e7c0956acc13d6539c6"
const PACK_SHA:="36e26bc897a59444b7441e55575782e348e3c947e47b40e89fe5cf2372100f1f"
const PHOTO_SHA:="74e408d9d856988cfd85fe57fa249c83541cfb170d218ac7f7426874945f2b63"
const ORTHO_MIN_E:=213082.10931761627
const ORTHO_MIN_N:=3166957.551551236
const ORTHO_MAX_E:=220437.90931761627
const ORTHO_MAX_N:=3170828.351551236
# Measured July 2024 source RECTANGLE; the coarser 2022 mesh does not fill
# voids within it, overlap it, blend dates or modify either elevation field.
const CORE:=Rect2(Vector2(-329.5,-462.5),Vector2(1179.0,935.0))
static func requested()->bool:
	return not OS.has_feature("web") and FLAG in OS.get_cmdline_user_args() and not "--no-tajogaite-2022-scenic-halo" in OS.get_cmdline_user_args()
static func install(parent:Node3D)->Dictionary:
	var out:Dictionary={"status":"not requested","survey_date":"2022-01-24 to 2022-01-28","source":SOURCE_ID,"view_only":true,"triangles":0}
	if not requested():return out
	var metadata=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"halo2022-manifest.json"))
	if not metadata is Dictionary or str(metadata.get("dataset",""))!=SOURCE_ID or str(metadata.get("mesh_raw_sha256",""))!=RAW_SHA or str(metadata.get("mesh_deflate_sha256",""))!=PACK_SHA:
		out.status="invalid source halo manifest";return out
	if FileAccess.get_sha256(ROOT+"halo2022-mesh.bin")!=PACK_SHA or FileAccess.get_sha256(ROOT+"halo2022-pnoa.bin")!=PHOTO_SHA:
		out.status="missing or mismatched 2022 mesh / 2024 photo";return out
	var triangle_count:=int(metadata.get("mesh_triangles",0))
	if triangle_count<1 or triangle_count>10000:
		out.status="invalid source halo triangle count";return out
	var expected:=triangle_count*3*3*4
	var raw:=FileAccess.get_file_as_bytes(ROOT+"halo2022-mesh.bin").decompress(expected,FileAccess.COMPRESSION_DEFLATE)
	var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(raw)
	if raw.size()!=expected or hash.finish().hex_encode()!=RAW_SHA:
		out.status="invalid decoded source halo";return out
	var values:=raw.to_float32_array()
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0,values.size(),9):
		var triangle_rect:=Rect2(Vector2(values[i],values[i+2]),Vector2.ZERO)
		var points:Array[Vector3]=[]
		for j in 3:
			var offset:=i+j*3
			var q:=Vector3(values[offset],values[offset+1],values[offset+2])
			if not q.is_finite() or q.y < -700. or q.y>500.:
				out.status="invalid measured halo vertex";return out
			triangle_rect=triangle_rect.expand(Vector2(q.x,q.z));points.append(q)
		if triangle_rect.intersects(CORE,true):
			out.status="2022 halo would overlap July 2024 source";return out
		for q in points:
			var east:=TajogaiteSurveyField.UTM_ORIGIN_E-q.x
			var north:=TajogaiteSurveyField.UTM_ORIGIN_N+q.z
			var uv:=Vector2((east-ORTHO_MIN_E)/(ORTHO_MAX_E-ORTHO_MIN_E),(ORTHO_MAX_N-north)/(ORTHO_MAX_N-ORTHO_MIN_N))
			if not Rect2(Vector2.ZERO,Vector2.ONE).has_point(uv):
				out.status="halo outside genuine orthophoto";return out
			st.set_uv(uv);st.add_vertex(q)
	st.index();st.generate_normals()
	var mesh:=MeshInstance3D.new();mesh.name="Tajogaite2022MeasuredScenicHalo";mesh.mesh=st.commit()
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat:=StandardMaterial3D.new();mat.roughness=1.;mat.metallic=0.;mat.metallic_specular=.18
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if DisplayServer.get_name()!="headless":
		var im:=Image.new()
		if im.load_jpg_from_buffer(FileAccess.get_file_as_bytes(ROOT+"halo2022-pnoa.bin"))!=OK or im.get_size()!=Vector2i(2048,1078):
			mesh.free();out.status="halo orthophoto decode failed";return out
		im.generate_mipmaps();mat.albedo_texture=ImageTexture.create_from_image(im)
	mesh.material_override=mat
	parent.add_child(mesh)
	out.status="verified distinct Jan 2022 scenic source and annual PNOA 2024 photo"
	out.triangles=triangle_count;out["mesh_sha256"]=RAW_SHA;out["photo_sha256"]=PHOTO_SHA
	out["coarse_spacing_m"]=204.8;out["near_spacing_m"]=102.4
	out["sampled_valid_vertices"]=int(metadata.get("valid_sample_vertices",0))
	out["sampled_void_vertices"]=int(metadata.get("void_sample_vertices",0))
	out["core_excluded"]=true;out["collision_nodes"]=mesh.find_children("*","CollisionObject3D",true,false).size()
	return out
