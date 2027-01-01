class_name IrishDingleCPhotoCanopy
extends RefCounted
## Source-only hybrid metric multi-leaf card geometry. Original root plan,
## source eligibility/occupied footprints and triangle budgets are authoritative.
const ID:=&"irish_actual_dingle_c_photo_canopy_review"
const DIR:="res://assets/elevation/irish_dingle_c_photo_canopy/"
const COLOR_PATH:=DIR+"foliage008-hybrid-metric-cards-rgba.png"
const NORMAL_PATH:=DIR+"foliage008-hybrid-metric-cards-normal.png"
const COLOR_BASE_SHA:="d9ad9c4d1159e231235b8791a36d858dad94b7caee48974b76a418fdfc32e5b8"
const NORMAL_BASE_SHA:="95cfc23c3ac64ee8b20e9adb1baed462ed8f63b2068de54e3e89f34fabde9484"
const CARD_W:=.12
const CARD_H:=.09
const SOURCE_PHOTO_SAMPLES:=32
const NEAR_CARDS:=32
const MID_CARDS:=128
const NEAR_ORIGINAL:=16
static func _digest(bytes:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(bytes);return h.finish().hex_encode()
static func allowed()->bool:
	return ExperimentalFeatures.runtime_requested(ID) and ExperimentalFeatures.unavailable_reason(ID).is_empty()
static func _texture_image(texture:Texture2D,format:Image.Format)->Image:
	if texture==null:return null
	var im:=texture.get_image()
	if im==null or im.is_empty():return null
	if im.is_compressed() and im.decompress()!=OK:return null
	im.convert(format);return im
static func source_textures()->Dictionary:
	var manifest:Variant=JSON.parse_string(FileAccess.get_file_as_string(DIR+"SOURCE-MANIFEST.json"))
	if not manifest is Dictionary or str(manifest.get("derived_color_sha",""))!="810371e76ade689d4074ea7d24aa20f1066d15246e3243b8ddd70289d1a5a75a" or str(manifest.get("derived_normal_sha",""))!="f44e5bb50cda735b651a5bc4f08c240d07858ef51cca31bb0a1acaa09561ff85":return {}
	var color:=load(COLOR_PATH) as Texture2D;var normal:=load(NORMAL_PATH) as Texture2D
	var c:=_texture_image(color,Image.FORMAT_RGBA8);var n:=_texture_image(normal,Image.FORMAT_RGB8)
	if c==null or n==null or c.get_size()!=Vector2i(1024,1024) or n.get_size()!=Vector2i(1024,1024) or c.get_mipmap_count()!=10 or n.get_mipmap_count()!=10:return {}
	# Verify actual imported texture base, not a raw PNG existence assumption.
	# Native PCK stores imported texture; decoded lossless pixels were proved
	# against the original source RGBA alpha/opaque RGB and rotated normals.
	var c_sha:=_digest(c.get_data().slice(0,1024*1024*4));var n_sha:=_digest(n.get_data().slice(0,1024*1024*3))
	if c_sha!=COLOR_BASE_SHA or n_sha!=NORMAL_BASE_SHA:return {}
	return {"color":color,"normal":normal,"actual_color_base_sha":c_sha,"actual_normal_base_sha":n_sha,"actual_color_mips":c.get_mipmap_count(),"actual_normal_mips":n.get_mipmap_count(),"actual_source_card_counts":[37001,39435,38326,39069]}
static func material(original:ShaderMaterial,tier:int,tex:Dictionary)->ShaderMaterial:
	if original==null or tex.is_empty():return null
	var m:=ShaderMaterial.new();m.shader=preload("res://shaders/irish_dingle_c_photo_canopy.gdshader")
	for key in ["leaf_color","leaf_normal","has_normal","source_tint","source_roughness","height_m","wind_clock","bend_response","lod_near","lod_far","begin_near","begin_far","tire_center","tread_axis","tread_half_width","tread_half_length","supported","tread_history","tread_directions","tread_bounds"]:
		var value:Variant=original.get_shader_parameter(key)
		if value!=null:m.set_shader_parameter(key,value)
	m.set_shader_parameter("canopy_color",tex.color);m.set_shader_parameter("canopy_normal",tex.normal);m.set_shader_parameter("canopy_mid_tread_residual",tier==1)
	return m
static func build(original:Dictionary,tier:int,variant:int)->Dictionary:
	if original.is_empty() or tier<0 or tier>1 or variant<0 or variant>1:return {}
	var source_mesh:=original.mesh as ArrayMesh
	if source_mesh==null or source_mesh.get_surface_count()!=1:return {}
	var a:Array=original.get("_hybrid_original_raw_arrays",[])
	if a.size()!=Mesh.ARRAY_MAX:return {}
	# Use original pre-ArrayMesh exact source arrays. Reading packed engine
	# normals/tangents then re-packing caused a second quantization.
	var sv:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var sn:PackedVector3Array=a[Mesh.ARRAY_NORMAL];var su:PackedVector2Array=a[Mesh.ARRAY_TEX_UV];var st:PackedFloat32Array=a[Mesh.ARRAY_TANGENT];var si:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	var v:=PackedVector3Array();var n:=PackedVector3Array();var uv:=PackedVector2Array();var tan:=PackedFloat32Array();var idx:=PackedInt32Array();var col:=PackedColorArray()
	var rng:=RandomNumberGenerator.new();rng.seed=927130+tier*82031+variant*19173
	var source_indices:Array[int]=[]
	if tier==0:
		# Two genuine original blade meshes per each of the actual original
		# eight grid rows. Preserve all selected positions/index/UV/normals.
		for row in 8:
			var first:=rng.randi_range(0,4);var second:=rng.randi_range(5,9)
			source_indices.append(row*10+first);source_indices.append(row*10+second)
	for i in source_indices:
		if i<0 or i*10+9>=sv.size() or i*24+23>=si.size():return {}
		var start:=v.size()
		for q in 10:
			var k:=i*10+q
			v.append(sv[k]);n.append(sn[k]);uv.append(su[k]);col.append(Color(0,0,0,1))
			for j in 4:tan.append(st[k*4+j])
		for j in 24:idx.append(start+si[i*24+j]-i*10)
	var cards:=NEAR_CARDS if tier==0 else MID_CARDS
	var rows:=4 if tier==0 else 8
	var cols:=8 if tier==0 else 16
	var horizontal:=4 if tier==0 else 1
	var vertical:=2 if tier==0 else 1
	var old_footprint:Vector2=original.footprint
	var source_card_rows:Array[Dictionary]=[]
	var max_h:=0.
	for i in cards:
		var rz:=int(i/cols);var rx:=i%cols
		var shape_yaw:=rng.randf()*TAU
		var right:=Vector3(cos(shape_yaw),0,sin(shape_yaw))
		var forward:=Vector3(-sin(shape_yaw),0,cos(shape_yaw))
		var bend:=rng.randf_range(.006,.018)
		var height_scale:=rng.randf_range(.91,1.0)
		var card_height:=CARD_H*height_scale
		var limit:=old_footprint-Vector2(absf(right.x)*CARD_W*.5+absf(forward.x)*bend,absf(right.z)*CARD_W*.5+absf(forward.z)*bend)-Vector2.ONE*.002
		if limit.x<=0 or limit.y<=0:return {}
		var qx:=((float(rx)+rng.randf_range(.05,.95))/float(cols)*2.-1.)*limit.x
		var qz:=((float(rz)+rng.randf_range(.05,.95))/float(rows)*2.-1.)*limit.y
		var base:=Vector3(qx,0.,qz)
		var tile_variant:=rng.randi_range(0,3)
		var start:=v.size();var index_start:=idx.size()
		for iy in range(vertical+1):
			var t:=float(iy)/float(vertical)
			var along:Vector3=(Vector3.UP*card_height+forward*(2.*bend*t)).normalized()
			var normal:Vector3=along.cross(right).normalized()
			for ix in range(horizontal+1):
				var u:=float(ix)/float(horizontal)
				var p:=base+right*((u-.5)*CARD_W)+Vector3.UP*(card_height*t)+forward*(bend*t*t)
				v.append(p);n.append(normal);uv.append(Vector2(u,1.-t));col.append(Color(1.,float(tile_variant)/3.,0.,1.))
				tan.append_array(PackedFloat32Array([right.x,right.y,right.z,1.]))
		for iy in vertical:
			for ix in horizontal:
				var k:=start+iy*(horizontal+1)+ix;var lower:=k+horizontal+1
				idx.append_array(PackedInt32Array([k,lower,k+1,k+1,lower,lower+1]))
		max_h=maxf(max_h,card_height)
		source_card_rows.append({"variant":tile_variant,"base":base,"width":CARD_W,"height":card_height,"bend":bend,"yaw":shape_yaw,"vertex_start":start,"vertex_count":(horizontal+1)*(vertical+1),"index_start":index_start,"index_count":horizontal*vertical*6})
	var measured_footprint:=Vector2.ZERO
	for p:Vector3 in v:
		measured_footprint.x=maxf(measured_footprint.x,absf(p.x));measured_footprint.y=maxf(measured_footprint.y,absf(p.z));max_h=maxf(max_h,p.y)
		if not p.is_finite():return {}
	if measured_footprint.x>old_footprint.x+.00001 or measured_footprint.y>old_footprint.y+.00001 or idx.size()!=int(original.triangles)*3:return {}
	var arr:=[];arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=v;arr[Mesh.ARRAY_NORMAL]=n;arr[Mesh.ARRAY_TANGENT]=tan;arr[Mesh.ARRAY_TEX_UV]=uv;arr[Mesh.ARRAY_INDEX]=idx;arr[Mesh.ARRAY_COLOR]=col
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	if mesh.get_faces().size()!=int(original.triangles)*3:return {}
	var result:Dictionary=original.duplicate()
	result.erase("_hybrid_original_raw_arrays")
	result["mesh"]=mesh;result["blades"]=source_indices.size();result["max_blade_m"]=max_h
	# Source geographic plan uses original exact footprint and same triangles,
	# not the new rendered AABB. New actual geometry is fully inside it.
	result["hybrid_cards"]=cards;result["represented_photo_samples"]=cards*SOURCE_PHOTO_SAMPLES
	result["hybrid_original_blade_indices"]=source_indices;result["hybrid_card_rows"]=source_card_rows;result["hybrid_actual_footprint"]=measured_footprint
	return result
