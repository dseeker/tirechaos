class_name IrishDingleCoherentTerrain
extends RegionalTerrainScale
## Coherent OPW ISA58 bare-earth source, 2m native nearest georeferenced posts.
## OSGM02 elevation preserved; no synthetic terrain, slope or old source blend.
const FLAG:=&"irish_actual_dingle_c_review"
const POND_FLAG:=&"irish_actual_dingle_c_authored_ponds"
const BASE:="res://assets/elevation/irish_dingle_c/"
const HEIGHT_SHA:="5cad70471c6d1da4d924805bfae7027d83ce077fecb9d624241742b257f77440"
const CLASS_SHA:="5637141d21676b2719f7a1bb95e16c995b8c607ab8fc9032964325d8c9603646"
const APRON_SHA:="0a14d05c3910d296d16da4abe84d734612c1b95b54a0ffd47aa107cfcdfb7f4d"
const COLUMNS:=481
const ROWS:=721
const APRON_MIN:=Vector2(-1376,-1552)
const APRON_MAX:=Vector2(1608,1440)
var actual_dingle_c_active:=false
var loaded:=false
var authored_pond_active:=false
var visual_normal_active:=false
var visual_normal_source:IrishDingleCVisualNormals
var source_height_sha:=""
var source_class_sha:=""
var source_apron_sha:=""
var metadata:Dictionary={}
var heights:=PackedFloat32Array()
var classes:=PackedByteArray()
var apron:=PackedFloat32Array()
var ponds:Array=[]
var pond_triangles:Dictionary={}
static func allowed()->bool:
	return ExperimentalFeatures.runtime_requested(FLAG)
func _read_packet(key:String,expected:String,count:int)->PackedByteArray:
	var recipe:Dictionary=metadata.get("files",{}).get(key,{})
	if recipe.get("raw_sha256","")!=expected or int(recipe.get("raw_bytes",0))!=count:return PackedByteArray()
	var compressed:=PackedByteArray()
	for chunk:Dictionary in recipe.get("chunks",[]):
		var path:=BASE+str(chunk.file)
		if FileAccess.get_sha256(path)!=str(chunk.sha256):return PackedByteArray()
		var bytes:=FileAccess.get_file_as_bytes(path)
		if bytes.size()!=int(chunk.bytes):return PackedByteArray()
		compressed.append_array(bytes)
	if compressed.size()!=int(recipe.compressed_bytes):return PackedByteArray()
	var context:=HashingContext.new();context.start(HashingContext.HASH_SHA256);context.update(compressed)
	if context.finish().hex_encode()!=str(recipe.compressed_sha256):return PackedByteArray()
	var raw:=compressed.decompress(count,FileAccess.COMPRESSION_DEFLATE)
	if raw.size()!=count:return PackedByteArray()
	context.start(HashingContext.HASH_SHA256);context.update(raw)
	if context.finish().hex_encode()!=expected:return PackedByteArray()
	return raw
func configure(index:int)->void:
	stage=index
	if index!=0 or not allowed():return
	var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(BASE+"manifest.json"))
	if not parsed is Dictionary:return
	metadata=parsed
	var h:=_read_packet("height",HEIGHT_SHA,ROWS*COLUMNS*4)
	var c:=_read_packet("classes",CLASS_SHA,ROWS*COLUMNS*2)
	var a:=_read_packet("apron",APRON_SHA,374*375*4)
	if h.is_empty() or c.is_empty() or a.is_empty():return
	heights=h.to_float32_array();classes=c;apron=a.to_float32_array()
	minimum=Vector2(-160,-480);maximum=Vector2(1280,480)
	fine_spacing_m=2;coarse_spacing_m=8;dense_geometry=false;radial_launch=false
	finish_x=900.0;valley_y=6.435726642608643;drop=63.57500076293945-valley_y
	source_height_sha=HEIGHT_SHA;source_class_sha=CLASS_SHA;source_apron_sha=APRON_SHA
	actual_dingle_c_active=true;loaded=true
	if ExperimentalFeatures.runtime_requested(POND_FLAG):_load_ponds()
	if ExperimentalFeatures.runtime_requested(IrishDingleCVisualNormals.FLAG):
		var actual_visual:=IrishDingleCVisualNormals.new()
		if actual_visual.configure(source_height_sha,source_apron_sha,heights):
			visual_normal_source=actual_visual;visual_normal_active=true
func enable_dense_geometry()->void:
	# Source native 2m triangulation must never acquire invented relief.
	pass
func _triangle(x:float,z:float)->Vector4:
	var q:=((Vector2(x,z)-minimum)/2.0).clamp(Vector2.ZERO,Vector2(720,480))
	var i:=mini(floori(q.x),719);var j:=mini(floori(q.y),479)
	return Vector4(i,j,q.x-i,q.y-j)
func height(x:float,z:float)->float:
	if not loaded:return 0.0
	var t:=_triangle(x,z);var i:=int(t.x)*COLUMNS+int(t.y)
	var a:=heights[i];var b:=heights[i+COLUMNS];var c:=heights[i+1]
	if t.z+t.w<=1.0:return a+(b-a)*t.z+(c-a)*t.w
	var d:=heights[i+COLUMNS+1]
	return d+(c-d)*(1.0-t.z)+(b-d)*(1.0-t.w)
func collision_height(x:float,z:float)->float:return height(x,z)
func destination(_p:Vector3)->int:return -1
func destination_positions()->Array[Vector3]:return []
func class_at(p:Vector2)->int:
	if not loaded or not Rect2(minimum,maximum-minimum).has_point(p):
		if not loaded or p.x<minimum.x or p.x>maximum.x or p.y<minimum.y or p.y>maximum.y:return 0
	var q:=((p-minimum)/2.0).round().clamp(Vector2.ZERO,Vector2(720,480))
	return classes.decode_u16((int(q.x)*COLUMNS+int(q.y))*2)
func class_name_at(p:Vector2)->String:return str(metadata.get("landcover_class_ids",{}).get(str(class_at(p)),"Unclassified source"))
func mapped_stream_at(p:Vector2)->bool:return class_at(p)==16
func wet_grassland_at(p:Vector2)->bool:return class_at(p)==22
func source_grass_at(p:Vector2)->bool:return class_at(p) in [1,8,12,22]
func open_site(p:Vector2)->bool:
	# Full native cell corner coverage, not just one nearest source class.
	if not Rect2(minimum+Vector2(8,8),maximum-minimum-Vector2(16,16)).has_point(p):return false
	var t:=_triangle(p.x,p.y);var q:=minimum+Vector2(t.x,t.y)*2.0
	for offset in [Vector2.ZERO,Vector2(2,0),Vector2(0,2),Vector2(2,2)]:
		var post:=q+Vector2(offset)
		if post in [Vector2(-14,-316),Vector2(-12,-316),Vector2(-10,-316),Vector2(608,-338)] or class_at(post) not in [8,12]:return false
	return water_site_at(p.x,p.y)<0 and normal_at(p.x,p.y).y>.8
func surface_kind(x:float,z:float)->String:
	if water_site_at(x,z)>=0:return "WATER"
	return "GRASS" if source_grass_at(Vector2(x,z)) else "DIRT"
func surveyed_apron_spacing()->float:return 8.0
func surveyed_apron_bounds()->Rect2:return Rect2(APRON_MIN,APRON_MAX-APRON_MIN)
func surveyed_apron_height(p:Vector2)->float:
	if p.x>=minimum.x and p.x<=maximum.x and p.y>=minimum.y and p.y<=maximum.y:return height(p.x,p.y)
	var f:=((p-APRON_MIN)/8.0).clamp(Vector2.ZERO,Vector2(373,374))
	var i:=mini(floori(f.x),372);var j:=mini(floori(f.y),373)
	var u:=f.x-i;var v:=f.y-j;var k:=i*375+j
	var a:=apron[k];var b:=apron[k+375];var c:=apron[k+1];var d:=apron[k+376]
	if u+v<=1.0:return a+(b-a)*u+(c-a)*v
	return d+(c-d)*(1.0-u)+(b-d)*(1.0-v)
func visual_normal_at(p:Vector2)->Vector3:
	return visual_normal_source.visual_normal_at(p) if visual_normal_active else normal_at(p.x,p.y)
func surveyed_apron_normal(p:Vector2)->Vector3:
	if visual_normal_active:return visual_normal_source.visual_normal_at(p)
	return Vector3(surveyed_apron_height(p-Vector2(2,0))-surveyed_apron_height(p+Vector2(2,0)),4,surveyed_apron_height(p-Vector2(0,2))-surveyed_apron_height(p+Vector2(0,2))).normalized()
func _load_ponds()->void:
	for row:Dictionary in metadata.get("authored_seasonal_pond_options",[]):
		if not bool(row.get("not_observed_water",false)):return
		var level:=float(row.authored_water_level)
		if level>=float(row.source_spill_level) or level-float(row.source_floor)>.35:return
		for key:Variant in row.native_triangle_ids:
			var id:=int(key)
			if id<0 or id>=720*480*2 or pond_triangles.has(id):return
			pond_triangles[id]=ponds.size()
		ponds.append(row)
	authored_pond_active=ponds.size()==2
func water_site_at(x:float,z:float)->int:
	if not authored_pond_active or x<minimum.x or x>maximum.x or z<minimum.y or z>maximum.y:return -1
	var t:=_triangle(x,z);var key:=(int(t.x)*480+int(t.y))*2+(0 if t.z+t.w<=1.0 else 1)
	var site:=int(pond_triangles.get(key,-1))
	if site>=0 and height(x,z)<float(ponds[site].authored_water_level)-.025:return site
	return -1
func water_level(x:float,z:float)->float:
	var site:=water_site_at(x,z)
	return float(ponds[site].authored_water_level) if site>=0 else -999.0
func water_distance(x:float,z:float)->float:return 0.0 if water_site_at(x,z)>=0 else 999.0
func pond_mesh(site:int)->ArrayMesh:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var row:Dictionary=ponds[site];var level:=float(row.authored_water_level);var threshold:=level-.025
	for key:Variant in row.native_triangle_ids:
		var id:=int(key);var cell:=floori(id/2.0);var i:=floori(cell/480.0);var j:=cell%480
		var q:=minimum+Vector2(i,j)*2.0
		var corners:Array=[q,q+Vector2(2,0),q+Vector2(0,2)] if id%2==0 else [q+Vector2(2,0),q+Vector2(2,2),q+Vector2(0,2)]
		var clipped:Array[Vector2]=[]
		for k in 3:
			var a:Vector2=corners[k];var b:Vector2=corners[(k+1)%3];var ah:=height(a.x,a.y);var bh:=height(b.x,b.y)
			if ah<threshold:clipped.append(a)
			if (ah<threshold)!=(bh<threshold):clipped.append(a.lerp(b,(threshold-ah)/(bh-ah)))
		for k in range(1,clipped.size()-1):
			for point:Vector2 in [clipped[0],clipped[k],clipped[k+1]]:
				st.set_normal(Vector3.UP);st.set_uv(point*.1);st.add_vertex(Vector3(point.x,level,point.y))
	return st.commit()
