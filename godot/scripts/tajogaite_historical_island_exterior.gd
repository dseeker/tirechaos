class_name TajogaiteHistoricalIslandExterior
extends RefCounted
## GRAFCAN pre-eruption historical MDT25 distant exterior ONLY.
## Whole Jan 2022 eruption-deposit rectangle + 200m buffer is excluded;
## July 2024 core remains separate. Vertical datum is not established by
## provider metadata: no guessed correction, no gameplay or seam filling.
const FLAG:="--tajogaite-historical-island-exterior-review"
const ROOT:="res://assets/elevation/tajogaite_survey/"
const SOURCE_SHA:="4eddb637cfa634d07e93faebe378f91af58e62d48308fac2236820aeaf6ef194"
const RAW_SHA:="507bd060c4c7d66a238a95619ba165cb444a92a664979927379ece595a8da945"
const PACK_SHA:="c14f176d57ae41c0a4961595f81c14eaa9c8ade62e1c251a3913d8d2a0c78dfb"
const PHOTO_SHA:="2f04c1d9bee9b42dc03592c815b5a8e757616f4c1d5257c933a5dab449fcd738"
const EXCLUDED:=Rect2(Vector2(-890.,-1865.),Vector2(7758.,4273.))
const PHOTO_MIN_E:=210000.
const PHOTO_MIN_N:=3159500.
const PHOTO_MAX_E:=228500.
const PHOTO_MAX_N:=3178000.
static func requested()->bool:
	return TajogaiteScenicHalo.requested() and FLAG in OS.get_cmdline_user_args() and not "--no-tajogaite-historical-island-exterior-review" in OS.get_cmdline_user_args()
static func install(parent:Node3D)->Dictionary:
	var out:Dictionary={"status":"not requested","source":"GRAFCAN/SITCAN historical MDT25","view_only":true,"triangles":0}
	if not requested():return out
	var metadata=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"island_pre2021_manifest.json"))
	if not metadata is Dictionary or str(metadata.get("source_tiff_sha256",""))!=SOURCE_SHA or str(metadata.get("mesh_raw_sha256",""))!=RAW_SHA or str(metadata.get("mesh_deflate_sha256",""))!=PACK_SHA:
		out.status="invalid historical island source manifest";return out
	if FileAccess.get_sha256(ROOT+"island_pre2021_mesh.bin")!=PACK_SHA:
		out.status="missing or mismatched historical island mesh";return out
	var triangle_count:=int(metadata.get("mesh_triangles",0))
	if triangle_count!=52615:
		out.status="invalid historical island mesh dimensions";return out
	var expected:=triangle_count*3*3*4
	var raw:=FileAccess.get_file_as_bytes(ROOT+"island_pre2021_mesh.bin").decompress(expected,FileAccess.COMPRESSION_DEFLATE)
	var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(raw)
	if raw.size()!=expected or hash.finish().hex_encode()!=RAW_SHA:
		out.status="invalid decoded historical island mesh";return out
	var photo_bytes:=PackedByteArray()
	var index:=0
	for part:Dictionary in metadata.photo.chunks:
		var file:=str(part.file);var path:=ROOT+file
		if file!="island_pre2021_pnoa_%02d.bin"%index or FileAccess.get_sha256(path)!=str(part.sha256):
			out.status="invalid historical island photograph chunk";return out
		var b:=FileAccess.get_file_as_bytes(path)
		if b.size()!=int(part.length):
			out.status="invalid historical island photograph chunk length";return out
		photo_bytes.append_array(b);index+=1
	var ph:=HashingContext.new();ph.start(HashingContext.HASH_SHA256);ph.update(photo_bytes)
	if photo_bytes.size()!=1694506 or ph.finish().hex_encode()!=PHOTO_SHA:
		out.status="complete historical island photograph hash mismatch";return out
	var values:=raw.to_float32_array()
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0,values.size(),9):
		var triangle_rect:=Rect2(Vector2(values[i],values[i+2]),Vector2.ZERO)
		var points:Array[Vector3]=[]
		for j in 3:
			var offset:=i+j*3
			var q:=Vector3(values[offset],values[offset+1],values[offset+2])
			if not q.is_finite() or q.y < -725. or q.y>1800.:
				out.status="invalid historical island vertex";return out
			triangle_rect=triangle_rect.expand(Vector2(q.x,q.z));points.append(q)
		if triangle_rect.intersects(EXCLUDED,true):
			out.status="historical island would overlap excluded eruption rectangle";return out
		for q in points:
			var east:=TajogaiteSurveyField.UTM_ORIGIN_E-q.x
			var north:=TajogaiteSurveyField.UTM_ORIGIN_N+q.z
			var uv:=Vector2((east-PHOTO_MIN_E)/(PHOTO_MAX_E-PHOTO_MIN_E),(PHOTO_MAX_N-north)/(PHOTO_MAX_N-PHOTO_MIN_N))
			if not Rect2(Vector2.ZERO,Vector2.ONE).has_point(uv):
				out.status="historical island outside genuine annual orthophoto";return out
			st.set_uv(uv);st.add_vertex(q)
	st.index();st.generate_normals()
	var mesh:=MeshInstance3D.new();mesh.name="TajogaiteHistoricalIslandExterior";mesh.mesh=st.commit()
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat:=StandardMaterial3D.new();mat.roughness=1.;mat.metallic=0.;mat.metallic_specular=.18
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if DisplayServer.get_name()!="headless":
		var im:=Image.new()
		if im.load_jpg_from_buffer(photo_bytes)!=OK or im.get_size()!=Vector2i(3072,3072):
			mesh.free();out.status="historical island orthophoto decode failed";return out
		im.generate_mipmaps();mat.albedo_texture=ImageTexture.create_from_image(im)
	mesh.material_override=mat
	parent.add_child(mesh)
	out.status="verified distinct pre-eruption historical MDT25 exterior and annual PNOA 2024 photo"
	out.triangles=triangle_count;out["mesh_sha256"]=RAW_SHA;out["photo_sha256"]=PHOTO_SHA
	out["source_spacing_m"]=25.;out["scenic_spacing_m"]=100.
	out["vertical_datum_uncertain"]=true;out["no_guessed_vertical_shift"]=true
	out["source_date_before_eruption"]=true;out["eruption_rectangle_excluded"]=true
	out["collision_nodes"]=mesh.find_children("*","CollisionObject3D",true,false).size()
	return out
