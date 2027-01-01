class_name IrishDingleCApronArt
extends RefCounted
## Existing official NLC 2m source registration and actual Sentinel 10m
## sample signal on the verified C render-only OPW apron. No physics or
## terrain mutation. Called only by the optional native visual owner.
const ID := &"irish_actual_dingle_c_apron_art_review"
const ROOT := "res://assets/elevation/irish_dingle_c_apron_art/"
const APRON_SHA := "0a14d05c3910d296d16da4abe84d734612c1b95b54a0ffd47aa107cfcdfb7f4d"
const CLASS_RAW := "da2354a09687e8f10ea7610b647f52a0252869d96ec7ef2b0a4e363642d930cc"
const CLASS_PACK := "d0abc024eb4c8cf5a2b15f4919531ee66caac7fce380e756f66cab15e055ed81"
const MACRO_RAW := "a20c1718b6d7d78d07c9fa47e6cafe8bc2da421f5da02551d95449c494a2a733"
const MACRO_PACK := "4159c42ed8b352d24a601f41bd6af34784e655bb77f0af055a56296c17f69569"
const LO := Vector2(-1376,-1552)
const HI := Vector2(1608,1440)
const SIZE := Vector2i(1493,1497)
const MACRO_FIRST := Vector2(-1375,-1545)
const MACRO_SIZE := Vector2i(299,299)
const ATLAS_SIZE := Vector2i(1493,1796)
const GRASS := [1,8,12,22]
const REF := Vector3(.05874458,.34218358395989973,.23765169201001113)
var profile:IrishDingleCoherentTerrain
var habitat:IrishDingleCSurfaceHabitat
var raw_classes := PackedByteArray()
var raw_macro := PackedByteArray()
var source_ok := false
var atlas:Image
var source_failure := ""
func _read(file:String,count:int,packed_sha:String,raw_sha:String)->PackedByteArray:
	var packed:=FileAccess.get_file_as_bytes(ROOT+file)
	if packed.is_empty() or IrishDingleCSurfaceHabitat.digest(packed)!=packed_sha:return PackedByteArray()
	var raw:=packed.decompress(count,FileAccess.COMPRESSION_DEFLATE)
	return raw if raw.size()==count and IrishDingleCSurfaceHabitat.digest(raw)==raw_sha else PackedByteArray()
func _fail(reason:String)->bool:
	source_failure=reason;source_ok=false;raw_classes.clear();raw_macro.clear();atlas=null
	return false
func configure(p:IrishDingleCoherentTerrain,h:IrishDingleCSurfaceHabitat,actual_native_material_active:bool,requested:bool)->bool:
	_fail("");profile=null;habitat=null
	if not requested or OS.has_feature("web") or not actual_native_material_active:return false
	if p==null or not p.actual_dingle_c_active or h==null or h.profile!=p or not h.source_ok:return false
	if p.source_height_sha!=IrishDingleCSurfaceHabitat.HEIGHT_SHA or p.source_class_sha!=IrishDingleCSurfaceHabitat.CLASS_SHA or p.source_apron_sha!=APRON_SHA or p.surveyed_apron_bounds()!=Rect2(LO,HI-LO):return _fail("exact C source geometry authority mismatch")
	profile=p;habitat=h
	raw_classes=_read("apron_class_oid.bin",SIZE.x*SIZE.y*4,CLASS_PACK,CLASS_RAW)
	raw_macro=_read("apron_macro_rgba.bin",MACRO_SIZE.x*MACRO_SIZE.y*4,MACRO_PACK,MACRO_RAW)
	if raw_classes.is_empty() or raw_macro.is_empty():return _fail("exact existing source package mismatch")
	# Single unfiltered data sampler: exact RGBA8 class/OID source rows and
	# macro rows occupy a non-overlapping atlas; no implicit colour transfer.
	var bytes:=raw_classes.duplicate();bytes.resize(ATLAS_SIZE.x*ATLAS_SIZE.y*4)
	for z in MACRO_SIZE.y:
		var offset:=(SIZE.y+z)*SIZE.x*4
		var m:=raw_macro.slice(z*MACRO_SIZE.x*4,(z+1)*MACRO_SIZE.x*4)
		for i in m.size():bytes[offset+i]=m[i]
	atlas=Image.create_from_data(ATLAS_SIZE.x,ATLAS_SIZE.y,false,Image.FORMAT_RGBA8,bytes)
	if atlas==null or atlas.is_empty():return _fail("exact apron data atlas unavailable")
	source_ok=true
	return true
func post(q:Vector2i)->Vector2i:
	if not source_ok or q.x<0 or q.y<0 or q.x>=SIZE.x or q.y>=SIZE.y:return Vector2i.ZERO
	var i:=(q.y*SIZE.x+q.x)*4
	return Vector2i(raw_classes[i],raw_classes[i+1]+(raw_classes[i+2]<<8)+(raw_classes[i+3]<<16))
func source_nearest(p:Vector2)->Vector2i:
	if not p.is_finite() or p.x<LO.x or p.y<LO.y or p.x>HI.x or p.y>HI.y:return Vector2i.ZERO
	return post(Vector2i(((p-LO)*.5+Vector2(.5,.5)).floor()))
func source_support(p:Vector2)->Vector2i:
	if not p.is_finite() or p.x<LO.x or p.y<LO.y or p.x>=HI.x or p.y>=HI.y:return Vector2i.ZERO
	var q:=Vector2i(((p-LO)*.5).floor());var a:=post(q)
	if a.x<=0 or a.y<=0:return Vector2i.ZERO
	for d:Vector2i in [Vector2i(1,0),Vector2i(0,1),Vector2i.ONE]:
		if post(q+d)!=a:return Vector2i.ZERO
	return a
func source_visual_weight(p:Vector2)->float:
	# Keep exact physical source and exact apron boundary material at the
	# interfaces. Source influence is *only* within certified exterior.
	if source_nearest(p)==Vector2i.ZERO:return 0.
	var physical:=p.clamp(IrishDingleCSurfaceHabitat.MINIMUM,IrishDingleCSurfaceHabitat.MAXIMUM)
	var edge:=Vector2(minf(p.x-LO.x,HI.x-p.x),minf(p.y-LO.y,HI.y-p.y))
	return smoothstep(0.,64.,p.distance_to(physical))*smoothstep(0.,64.,minf(edge.x,edge.y))
func _macro(q:Vector2i,owner:Vector2i)->Vector4:
	if q.x<0 or q.y<0 or q.x>=MACRO_SIZE.x or q.y>=MACRO_SIZE.y:return Vector4.ZERO
	if source_support(MACRO_FIRST+Vector2(q)*10.)!=owner:return Vector4.ZERO
	var i:=(q.y*MACRO_SIZE.x+q.x)*4
	if raw_macro[i+3]!=255:return Vector4.ZERO
	return Vector4(raw_macro[i]/255.,raw_macro[i+1]/255.,raw_macro[i+2]/255.,1.)
func _spectral(l:float,g:float,b:float)->Vector3:
	var f:=Vector3((1.-b)*(1.-g)*.5,(1.-b)*(1.+g)*.5,b)
	return f*l/maxf(.00001,f.dot(Vector3(.2126,.7152,.0722)))
func sample_macro(p:Vector2)->Vector4:
	var owner:=source_support(p)
	if source_visual_weight(p)<=0 or owner.x not in GRASS or owner.y<=0:return Vector4(1.,1.,1.,0.)
	var f:=(p-MACRO_FIRST)/10.;var q:=Vector2i(f.floor());var t:=f-Vector2(q)
	var v:=_macro(q,owner).lerp(_macro(q+Vector2i(1,0),owner),t.x).lerp(_macro(q+Vector2i(0,1),owner).lerp(_macro(q+Vector2i.ONE,owner),t.x),t.y)
	if v.w<=.00001:return Vector4(1.,1.,1.,0.)
	var sig:=(Vector3(v.x,v.y,v.z)/v.w*2.-Vector3.ONE).clamp(-Vector3.ONE,Vector3.ONE)
	var rgb:=_spectral(REF.x*pow(2.,sig.x),REF.y+sig.y*.16,REF.z+sig.z*.10)/_spectral(REF.x,REF.y,REF.z)
	return Vector4(rgb.x,rgb.y,rgb.z,v.w)
func receipt()->Dictionary:
	if not source_ok:return {}
	return {"source": "actual_dingle_c_verified_local_apron", "source_class_oid_sha": CLASS_RAW, "source_macro_sha": MACRO_RAW, "source_apron_sha": APRON_SHA, "source_posts":SIZE.x*SIZE.y, "macro_posts":MACRO_SIZE.x*MACRO_SIZE.y, "atlas_size":[ATLAS_SIZE.x,ATLAS_SIZE.y], "atlas_bytes":ATLAS_SIZE.x*ATLAS_SIZE.y*4, "physical_edits":0, "source_exterior_only":true, "water_or_traction_writes":0, "source_failure":source_failure}
## Caller owns actual flags and selected visual-only mesh. If source or
## current original shader does not match, refuse and retain exact old mat.
## Current independently held photo-palette variant is not required.
func visual_material(original:ShaderMaterial,official_water_classes:Texture2D=null)->ShaderMaterial:
	if not source_ok or original==null or original.shader==null or original.shader.resource_path!="res://shaders/irish_dingle_c_surface_material.gdshader":return null
	var next:=ShaderMaterial.new()
	next.shader=load("res://shaders/irish_dingle_c_apron_art.gdshader") as Shader
	if next.shader==null:return null
	for name:String in ["c_source_atlas","c_pond_levels","distant_backdrop","wind_clock"]:
		next.set_shader_parameter(name,original.get_shader_parameter(name))
	for i in 6:
		for kind:String in ["c_color_","c_normal_","c_orm_"]:
			var n:=kind+str(i);var value:Variant=original.get_shader_parameter(n)
			if not value is Texture2D:return null
			next.set_shader_parameter(n,value)
	next.set_shader_parameter("c_apron_source",ImageTexture.create_from_image(atlas))
	next.set_shader_parameter("c_apron_wbm_active",official_water_classes!=null)
	if official_water_classes!=null:next.set_shader_parameter("c_apron_water_classes",official_water_classes)
	return next
