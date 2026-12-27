class_name TajogaiteScenicHalo
extends RefCounted
## Distinct Jan 2022 survey, visual-only coarse halo. Never a collision,
## scored object, heat surface, launch seat or extrapolation of July 2024.
const FLAG:="--tajogaite-2022-scenic-halo"
const EDGE_FLAG:="--tajogaite-2022-edge-fade-review"
const EDGE_WIDTH_M:=180.0
const EDGE_MIN_OPACITY:=.18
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
static func edge_fade_requested()->bool:
	return requested() and EDGE_FLAG in OS.get_cmdline_user_args() and not "--no-tajogaite-2022-edge-fade-review" in OS.get_cmdline_user_args()

static func _edge_key(a:Vector2,b:Vector2)->Vector4:
	if a.x>b.x or (a.x==b.x and a.y>b.y):return Vector4(b.x,b.y,a.x,a.y)
	return Vector4(a.x,a.y,b.x,b.y)

## The exact retained triangle topology defines coverage. Count only real
## mesh boundary edges, including conservative void exclusions and the
## separate 2024 core hole. No invented heights, fog, terrain extension, or
## collision. Opacity remains nonzero at the actual boundary.
static func _boundary_coverage(values:PackedFloat32Array)->Dictionary:
	var edges:Dictionary={};var unique:Dictionary={}
	for i in range(0,values.size(),9):
		var triangle:Array[Vector2]=[]
		for j in 3:
			var k:=i+j*3
			var q:=Vector2(values[k],values[k+2])
			triangle.append(q);unique[q]=true
		for j in 3:
			var edge:=_edge_key(triangle[j],triangle[(j+1)%3])
			edges[edge]=int(edges.get(edge,0))+1
	var boundary:Array[Vector4]=[]
	var nonmanifold:=0
	for key:Vector4 in edges:
		if int(edges[key])==1:boundary.append(key)
		elif int(edges[key])>2:nonmanifold+=1
	var alpha:Dictionary={};var faded:=0;var min_opacity:=1.0;var max_opacity:=0.0
	for q:Vector2 in unique:
		var distance:=INF
		for edge in boundary:
			var a:=Vector2(edge.x,edge.y);var b:=Vector2(edge.z,edge.w)
			distance=minf(distance,q.distance_to(Geometry2D.get_closest_point_to_segment(q,a,b)))
		var opacity:=lerpf(EDGE_MIN_OPACITY,1.0,smoothstep(0.0,EDGE_WIDTH_M,distance))
		alpha[q]=opacity;faded+=int(opacity<.99999)
		min_opacity=minf(min_opacity,opacity);max_opacity=maxf(max_opacity,opacity)
	return {"alpha":alpha,"boundary_edges":boundary.size(),"unique_vertices":unique.size(),"nonmanifold_edges":nonmanifold,"faded_vertices":faded,"min_opacity":min_opacity,"max_opacity":max_opacity}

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
	var edge_requested:=edge_fade_requested()
	var coverage:Dictionary=_boundary_coverage(values) if edge_requested else {}
	# Failing topology validation falls back to the existing measured mesh,
	# not an invented opaque border or coverage extension.
	if edge_requested and (int(coverage.get("boundary_edges",0))!=168 or int(coverage.get("unique_vertices",0))!=543 or int(coverage.get("nonmanifold_edges",-1))!=0):
		out["edge_fade_error"]="invalid exact halo boundary topology"
		edge_requested=false;coverage={}
	var alpha:Dictionary=coverage.get("alpha",{})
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
			st.set_uv(uv)
			if edge_requested:st.set_color(Color(1.0,1.0,1.0,float(alpha[Vector2(q.x,q.z)])))
			st.add_vertex(q)
	st.index();st.generate_normals()
	var mesh:=MeshInstance3D.new();mesh.name="Tajogaite2022MeasuredScenicHalo";mesh.mesh=st.commit()
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat:=StandardMaterial3D.new();mat.roughness=1.;mat.metallic=0.;mat.metallic_specular=.18
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if edge_requested:
		mat.vertex_color_use_as_albedo=true
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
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
	if edge_requested:
		coverage.erase("alpha")
		out["coverage_edge_fade_review"]=coverage
		out["coverage_edge_fade_width_m"]=EDGE_WIDTH_M
		out["coverage_edge_fade_only"]=true
		out["global_atmosphere_unchanged"]=true
	return out
