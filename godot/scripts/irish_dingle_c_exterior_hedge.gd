class_name IrishDingleCExteriorHedge
extends Node3D
## Optional geographic exterior-only source, installed only by actual native wide view.
## Source geography/footprint is certified offline; far visual-only, no bodies.
const ID:=&"irish_actual_dingle_c_exterior_hedges_review"
const PLAN:="res://assets/elevation/irish_dingle_c_exterior_hedge_source/"
const MODEL:="res://assets/models/irish_mosaic/hazel-shrub/hazel-shrub_lod2.glb"
const RAW_SHA:="7b5d065751798002cc86850a7af7429b121b393afc4f144b98f1dcc240b01cb5"
const PACK_SHA:="195a264f2c104cdd24b88301748f04c861359be5207fd3a9427795b834a904fa"
const RAW_SIZE:=1678302
const PACK_SIZE:=491149
const COUNT:=27415
const TILE:=96.0
const MAX_TRIANGLES:=438640
const APRON_MIN:=Vector2(-1376,-1552)
const APRON_MAX:=Vector2(1608,1440)
const PHYSICAL_MIN:=Vector2(-160,-480)
const PHYSICAL_MAX:=Vector2(1280,480)
var source_ok:=false
var failure:=""
var leaf_material:StandardMaterial3D
var source_alpha_fraction:=0.0
var receipts:Dictionary={}
var tiles:Dictionary={}
var max_footprint:=0.0
var min_physical_margin:=INF
var min_apron_margin:=INF
var max_source_seat_error:=0.0
static func allowed(profile:RegionalTerrainScale,actual_wide_installed:bool)->bool:
	return actual_wide_installed and profile is IrishDingleCoherentTerrain and (profile as IrishDingleCoherentTerrain).actual_dingle_c_active and ExperimentalFeatures.runtime_requested(ID) and ExperimentalFeatures.unavailable_reason(ID).is_empty()
func _reset()->void:
	for child in get_children():
		remove_child(child);child.free()
	tiles.clear();receipts.clear();leaf_material=null;source_alpha_fraction=0.0;source_ok=false
	max_footprint=0.0;min_physical_margin=INF;min_apron_margin=INF;max_source_seat_error=0.0;failure=""
func _fail(reason:String)->bool:
	_reset();failure=reason;return false
func _hash(data:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(data);return h.finish().hex_encode()
func _plan()->Array:
	var data:Variant=JSON.parse_string(FileAccess.get_file_as_string(PLAN+"SOURCE-PLAN.json"))
	if not data is Dictionary or str(data.actual_candidate_rows_sha)!=RAW_SHA or str(data.plan_packed_sha256)!=PACK_SHA:return []
	var packed:=PackedByteArray()
	for row:Dictionary in data.chunks:
		var b:=FileAccess.get_file_as_bytes(PLAN+str(row.file))
		if b.size()!=int(row.bytes) or _hash(b)!=str(row.sha256):return []
		packed.append_array(b)
	if packed.size()!=PACK_SIZE or _hash(packed)!=PACK_SHA:return []
	var raw:=packed.decompress(RAW_SIZE,FileAccess.COMPRESSION_DEFLATE)
	if raw.size()!=RAW_SIZE or _hash(raw)!=RAW_SHA:return []
	var rows:Variant=JSON.parse_string(raw.get_string_from_utf8())
	return rows if rows is Array and rows.size()==COUNT else []
func _find_leaf(n:Node)->StandardMaterial3D:
	if n is MeshInstance3D and str(n.name)=="leaves_lod2":
		var m:=n as MeshInstance3D
		if m.mesh!=null and m.mesh.get_surface_count()==1:
			return m.mesh.surface_get_material(0) as StandardMaterial3D
	for child in n.get_children():
		var found:=_find_leaf(child)
		if found!=null:return found
	return null
func _load_material()->bool:
	var scene:=load(MODEL) as PackedScene
	if scene==null:return false
	var node:=scene.instantiate();var original:=_find_leaf(node)
	if original==null or original.albedo_texture==null:
		node.free();return false
	leaf_material=original.duplicate() as StandardMaterial3D
	node.free()
	var image:=leaf_material.albedo_texture.get_image()
	if image==null or image.get_width()!=256 or image.get_height()!=256:return false
	if image.is_compressed() and image.decompress()!=OK:return false
	var opaque:=0
	for y in range(256):
		for x in range(256):
			if image.get_pixel(x,y).a>=0.5:opaque+=1
	source_alpha_fraction=float(opaque)/65536.0
	if source_alpha_fraction<0.20 or source_alpha_fraction>0.31:return false
	leaf_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	leaf_material.alpha_scissor_threshold=.5
	leaf_material.cull_mode=BaseMaterial3D.CULL_DISABLED
	leaf_material.vertex_color_use_as_albedo=true
	leaf_material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return true
static func physical_margin(p:Vector2)->float:
	return Vector2(maxf(maxf(PHYSICAL_MIN.x-p.x,p.x-PHYSICAL_MAX.x),0.0),maxf(maxf(PHYSICAL_MIN.y-p.y,p.y-PHYSICAL_MAX.y),0.0)).length()
static func apron_margin(p:Vector2)->float:
	return minf(minf(p.x-APRON_MIN.x,APRON_MAX.x-p.x),minf(p.y-APRON_MIN.y,APRON_MAX.y-p.y))
static func eligible_root(p:Vector2)->bool:
	return physical_margin(p)>=68.0 and apron_margin(p)>=68.0
func _h(p:Vector2,kind:int)->float:
	# Authored local variation, explicitly not surveyed canopy height.
	var v:=.5*sin(p.x*.095+p.y*.071)+.32*sin(p.y*.171-p.x*.115)+.18*sin(p.x*.321+p.y*.277)
	return (1.55+.50*v) if kind==11 else (2.60+.56*v)
func _vertex(profile:IrishDingleCoherentTerrain,p:Vector2,y:float,a:Vector2,b:Vector2,origin:Vector3)->Vector3:
	var d:=p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b))
	max_footprint=maxf(max_footprint,d)
	min_physical_margin=minf(min_physical_margin,physical_margin(p));min_apron_margin=minf(min_apron_margin,apron_margin(p))
	return Vector3(p.x,profile.surveyed_apron_height(p)+y,p.y)-origin
func _quad(st:SurfaceTool,v:Array[Vector3],flip:bool,tone:Color)->void:
	var n:Vector3=(v[2]-v[0]).cross(v[1]-v[0]).normalized()
	var uv:Array[Vector2]=[Vector2(0,1),Vector2(1,1),Vector2(1,0),Vector2(0,0)]
	if flip:
		for i in range(4):uv[i].x=1.0-uv[i].x
	for index in [0,1,2,0,2,3]:
		st.set_normal(n);st.set_uv(uv[index]);st.set_color(tone);st.add_vertex(v[index])
func _emit(profile:IrishDingleCoherentTerrain,st:SurfaceTool,a:Vector2,b:Vector2,kind:int,origin:Vector3)->void:
	var n:Vector2=Vector2(-(b.y-a.y),b.x-a.x).normalized()
	var midpoint:Vector2=(a+b)*.5
	for half in range(2):
		var p:Vector2=a if half==0 else midpoint;var q:Vector2=midpoint if half==0 else b
		for card in range(4):
			var offset:float=[-.42,-.14,.14,.42][card]
			var lean:float=[.14,.12,-.12,-.14][card]
			var height_factor:float=[.74,1.0,.95,.79][card]
			var bottom_factor:float=[.10,.20,.14,.08][card]
			var p0:Vector2=p+n*offset;var q0:Vector2=q+n*offset
			var p1:Vector2=p+n*(offset+lean);var q1:Vector2=q+n*(offset+lean)
			var tone_value:=.87+.13*(.5+.5*sin(p.x*.137+p.y*.173+card*2.3))
			var v:Array[Vector3]=[_vertex(profile,p0,bottom_factor*_h(p,kind),a,b,origin),_vertex(profile,q0,bottom_factor*_h(q,kind),a,b,origin),_vertex(profile,q1,height_factor*_h(q,kind),a,b,origin),_vertex(profile,p1,height_factor*_h(p,kind),a,b,origin)]
			_quad(st,v,(int(p.x+p.y)+card+half)%2==0,Color(tone_value,tone_value,tone_value,1))
func configure(profile:IrishDingleCoherentTerrain,active:bool)->bool:
	_reset()
	if not active:return true
	if profile==null or not profile.actual_dingle_c_active or profile.source_apron_sha!=IrishDingleCoherentTerrain.APRON_SHA:return _fail("exact C terrain authority")
	var rows:=_plan()
	if rows.size()!=COUNT or not _load_material():return _fail("source plan or original leaf material")
	var builders:Dictionary={};var class_counts:Dictionary={};var ids:Dictionary={}
	for r:Array in rows:
		if r.size()!=9 or int(r[0]) not in [11,20] or int(r[1])<=0:return _fail("source row identity")
		var a:=Vector2(float(r[2]),float(r[3]));var b:=Vector2(float(r[4]),float(r[5]));var m:Vector2=(a+b)*.5
		if not eligible_root(a) or not eligible_root(b) or not eligible_root(m):return _fail("source physical exclusion")
		if a.distance_to(b)>2.83 or a.distance_to(b)<1.99:return _fail("source segment length")
		max_source_seat_error=maxf(max_source_seat_error,maxf(absf(profile.surveyed_apron_height(a)-float(r[6])),maxf(absf(profile.surveyed_apron_height(m)-float(r[7])),absf(profile.surveyed_apron_height(b)-float(r[8])))))
		if max_source_seat_error>.001:return _fail("actual source terrain seat")
		var key:=Vector2i(floori(m.x/TILE),floori(m.y/TILE));var origin:=Vector3(float(key.x)*TILE,0,float(key.y)*TILE)
		if not builders.has(key):
			var new_st:=SurfaceTool.new();new_st.begin(Mesh.PRIMITIVE_TRIANGLES);new_st.set_material(leaf_material);builders[key]=new_st
		var st:SurfaceTool=builders[key]
		_emit(profile,st,a,b,int(r[0]),origin);class_counts[int(r[0])]=int(class_counts.get(int(r[0]),0))+1;ids[int(r[1])]=true
	if max_footprint>.651 or min_physical_margin<64.0 or min_apron_margin<64.0:return _fail("visual footprint beyond geographic exclusion")
	var tri_count:=0;var actual_vertex_count:=0;var invalid_tiles:=0
	for key:Vector2i in builders:
		var st:SurfaceTool=builders[key]
		st.index();st.generate_tangents()
		var mesh:=st.commit()
		if mesh==null or mesh.get_surface_count()!=1:return _fail("actual mesh")
		var arrays:=mesh.surface_get_arrays(0);var idx:PackedInt32Array=arrays[Mesh.ARRAY_INDEX];var vv:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		tri_count+=int(idx.size()/3);actual_vertex_count+=vv.size()
		var mi:=MeshInstance3D.new();mi.name="ExteriorHedge_%d_%d"%[key.x,key.y];mi.mesh=mesh
		mi.position=Vector3(float(key.x)*TILE,0,float(key.y)*TILE)
		# Engine AABB/frustum culling only; no distance-based removal or visible root changes.
		var bounds:=mesh.get_aabb()
		if bounds.size.x>TILE+4.0 or bounds.size.z>TILE+4.0 or bounds.size.y<=0:invalid_tiles+=1
		mi.visibility_range_begin=0;mi.visibility_range_end=0
		add_child(mi);tiles[key]=mi
	if tri_count!=MAX_TRIANGLES or invalid_tiles!=0:return _fail("actual triangle or tile budget")
	source_ok=true
	receipts={"actual_segments":rows.size(),"class_counts":class_counts,"actual_source_oids":ids.size(),"actual_triangles":tri_count,"actual_vertices":actual_vertex_count,"actual_tiles":tiles.size(),"invalid_tile_bounds":invalid_tiles,"max_footprint":max_footprint,"min_physical_margin":min_physical_margin,"min_apron_margin":min_apron_margin,"max_source_seat_error":max_source_seat_error,"source_alpha_fraction":source_alpha_fraction,"distance_cull":false,"actual_source_leaf_normal":leaf_material.normal_enabled and leaf_material.normal_texture!=null,"plan_sha":RAW_SHA}
	return true
