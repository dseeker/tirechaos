class_name IrishDingleCSurfaceMaterial
extends RefCounted
## C-only optical material attached to the exact shared geographic habitat
## authority; no Wicklow atlas, no procedural Irish earth, no geometry writes.
const ID:=&"irish_actual_dingle_c_material_review"
const SHADER:="res://shaders/irish_dingle_c_surface_material.gdshader"
const DIRT_ID:=&"irish_actual_dingle_c_dirt_pbr_review"
const DIRT_SHADER:="res://shaders/irish_dingle_c_dirt_pbr.gdshader"
const GRASS_RELIEF_ID:=&"irish_actual_dingle_c_grass_relief_review"
const GRASS_RELIEF_SHADER:="res://shaders/irish_dingle_c_grass_relief.gdshader"
const GRASS_HEIGHT_0:="res://assets/irish_turf_relief/grass005_height.jpg"
const GRASS_HEIGHT_1:="res://assets/irish_turf_relief/grass001_height.jpg"
const WIDTH:=721
const POST_Y:=0
const CELL_Y:=481
const FIELD_Y:=961
const MACRO_Y:=1082
const SIZE:=Vector2i(WIDTH,1178)
const MINIMUM:=Vector2(-160,-480)
const MAXIMUM:=Vector2(1280,480)
const FIELD_SIZE:=Vector2i(181,121)
const CELL_SIZE:=Vector2i(720,480)
const SOURCE_GRASS:=[1,8,12,22]
var profile:IrishDingleCoherentTerrain
var habitat:IrishDingleCSurfaceHabitat
var atlas:Image
var source_ok:=false
var receipt:Dictionary={}
var pond_levels:=Vector2(-999,-999)
var stream_recipe_count:=0

static func allowed(p:IrishDingleCoherentTerrain,h:IrishDingleCSurfaceHabitat)->bool:
	return p!=null and p.actual_dingle_c_active and h!=null and h.profile==p and h.source_ok and ExperimentalFeatures.runtime_requested(ID) and ExperimentalFeatures.unavailable_reason(ID).is_empty()

static func _put(data:PackedFloat32Array,x:int,z:int,y0:int,c:Vector4)->void:
	var i:=((z+y0)*WIDTH+x)*4
	data[i]=c.x;data[i+1]=c.y;data[i+2]=c.z;data[i+3]=c.w

static func _field_kind(c:int)->int:
	if c in [1,12]:return 0
	if c==8:return 1
	if c==22:return 2
	return -1

static func _cached_support(codes:PackedInt32Array,x:int,z:int)->int:
	if x<0 or x>=CELL_SIZE.x or z<0 or z>=CELL_SIZE.y:return 0
	return codes[x*CELL_SIZE.y+z]

static func _field_type(codes:PackedInt32Array,x:int,z:int)->Vector3:
	# Same exact source_support nearest-cell class and same 7x7 4m
	# Gaussian kernel as the real habitat. Cache each source cell once.
	var k:=_field_kind(_cached_support(codes,x,z))
	if k<0:return Vector3.ZERO
	var w:=Vector3.ZERO
	for dx in range(-3,4):
		for dz in range(-3,4):
			var kind:=_field_kind(_cached_support(codes,x+dx*2,z+dz*2))
			if kind<0:continue
			w[kind]+=exp(-float(dx*dx+dz*dz)*.24)
	var total:=w.x+w.y+w.z
	return w/total if total>.00001 else Vector3.ZERO

func configure(p:IrishDingleCoherentTerrain,h:IrishDingleCSurfaceHabitat)->bool:
	source_ok=false;receipt.clear();atlas=null;pond_levels=Vector2(-999,-999);stream_recipe_count=0
	var started:=Time.get_ticks_usec()
	if not allowed(p,h):return false
	profile=p;habitat=h
	if p.minimum!=MINIMUM or p.maximum!=MAXIMUM or p.source_height_sha!=IrishDingleCSurfaceHabitat.HEIGHT_SHA or p.source_class_sha!=IrishDingleCSurfaceHabitat.CLASS_SHA:return false
	if p.heights.size()!=721*481 or p.classes.size()!=721*481*2:return false
	var macro:=h.macro_atlas()
	if macro==null or macro.get_size()!=Vector2i(144,96):return false
	var data:=PackedFloat32Array();data.resize(SIZE.x*SIZE.y*4)
	var post_counts:Dictionary={}
	for x in 721:
		for z in 481:
			var i:=x*481+z
			var c:=p.classes.decode_u16(i*2);var altitude:=p.heights[i]
			if not is_finite(altitude):return false
			_put(data,x,z,POST_Y,Vector4(c,altitude,0,0))
			var label:=str(c);post_counts[label]=int(post_counts.get(label,0))+1
	var water_recipes:Dictionary={}
	# Source ponds still exact if the newer stream authority is absent.
	# Every listed native triangle stores site+1; no fabricated water.
	if p.authored_pond_active:
		for site in p.ponds.size():
			pond_levels[site]=float(p.ponds[site].authored_water_level)
		for key in p.pond_triangles:
			water_recipes[int(key)]=int(p.pond_triangles[key])+1
	# Future/source-authoritative streams supply ONLY their actual list and
	# exact recipe keys. Ground class16 uses damp substrate on both dry
	# and wet parts; physical stream surface geometry remains its owner.
	if p.has_method("water_triangle_keys") and p.has_method("water_triangle_recipe"):
		var keys:Array=p.call("water_triangle_keys")
		for item in keys:
			var key:=int(item)
			if key<0 or key>=720*480*2:return false
			if water_recipes.has(key):continue # actual pond priority, recipe method supplies streams only
			var cell:=floori(float(key)/2.0);var x:=floori(float(cell)/480.0);var z:=cell%480
			var recipe:Dictionary=p.call("water_triangle_recipe",x,z,key%2)
			if recipe.is_empty():return false
			var site:=int(recipe.get("site",-1))
			if site<0:return false
			if site>=2:stream_recipe_count+=1
			water_recipes[key]=site+1
	# Fail closed on any newly active unbound stream authority.
	for property in p.get_property_list():
		if str(property.name)=="authored_stream_active" and bool(p.get("authored_stream_active")) and stream_recipe_count==0:return false
	var codes:=PackedInt32Array();codes.resize(720*480)
	var supported:=0;var grass_support:=0;var max_oid:=0
	for x in 720:
		for z in 480:
			var i:=x*480+z
			var q:=MINIMUM+Vector2(x*2+1,z*2+1)
			var exact:=h.source_support(q)
			var c:=int(exact.get("source_class",0));var oid:=int(exact.get("source_oid",0))
			if oid>=16777216 or oid<0 or c<0:return false
			if oid>0:supported+=1;max_oid=maxi(max_oid,oid)
			if c in SOURCE_GRASS:grass_support+=1
			codes[i]=c
			_put(data,x,z,CELL_Y,Vector4(c,int(water_recipes.get(i*2,0)),int(water_recipes.get(i*2+1,0)),oid))
	if supported!=302112 or grass_support!=249082:return false
	var field_valid:=0
	for x in FIELD_SIZE.x:
		for z in FIELD_SIZE.y:
			var w:=_field_type(codes,x*4,z*4)
			if w.x+w.y+w.z>.01:field_valid+=1
			_put(data,x,z,FIELD_Y,Vector4(w.x,w.y,w.z,1.0 if w.x+w.y+w.z>.01 else 0.0))
	var macro_valid:=0
	for x in 144:
		for z in 96:
			var raw:=macro.get_pixel(x,z)
			if raw.a>.5:macro_valid+=1
			_put(data,x,z,MACRO_Y,Vector4(raw.r,raw.g,raw.b,raw.a))
	if macro_valid!=9949:return false
	atlas=Image.create_from_data(SIZE.x,SIZE.y,false,Image.FORMAT_RGBAF,data.to_byte_array())
	if atlas==null or atlas.is_empty():return false
	source_ok=true
	receipt={"source_name":"actual_dingle_c","height_sha":p.source_height_sha,"class_sha":p.source_class_sha,"macro_sha":IrishDingleCSurfaceHabitat.MACRO_RAW,"polygon_sha":IrishDingleCSurfaceHabitat.IDS_RAW,"native_posts":721*481,"post_classes":post_counts,"source_cells":720*480,"source_support_cells":supported,"physical_grass_support_cells":grass_support,"source_oid_max":max_oid,"field_posts":FIELD_SIZE.x*FIELD_SIZE.y,"field_valid":field_valid,"macro_valid":macro_valid,"water_recipe_triangles":water_recipes.size(),"actual_stream_recipe_triangles":stream_recipe_count,"atlas_size":[SIZE.x,SIZE.y],"atlas_bytes":atlas.get_data().size(),"atlas_sha":IrishDingleCSurfaceHabitat.digest(atlas.get_data()),"actual_new_colliders":0,"physics_or_score_writes":0,"build_usec":Time.get_ticks_usec()-started}
	return true

static func source_abi_shader(path:String)->bool:
	return path==SHADER or (path==DIRT_SHADER and ExperimentalFeatures.runtime_requested(DIRT_ID) and ExperimentalFeatures.unavailable_reason(DIRT_ID).is_empty()) or (path==GRASS_RELIEF_SHADER and ExperimentalFeatures.runtime_requested(GRASS_RELIEF_ID) and ExperimentalFeatures.unavailable_reason(GRASS_RELIEF_ID).is_empty())

func material()->ShaderMaterial:
	if not source_ok or atlas==null or not ResourceLoader.exists(SHADER):return null
	var dirt_active:=ExperimentalFeatures.runtime_requested(DIRT_ID) and ExperimentalFeatures.unavailable_reason(DIRT_ID).is_empty() and ResourceLoader.exists(DIRT_SHADER)
	var chosen:=DIRT_SHADER if dirt_active else SHADER
	var height0:Texture2D;var height1:Texture2D
	if ExperimentalFeatures.runtime_requested(GRASS_RELIEF_ID) and ExperimentalFeatures.unavailable_reason(GRASS_RELIEF_ID).is_empty() and ResourceLoader.exists(GRASS_RELIEF_SHADER):
		height0=load(GRASS_HEIGHT_0) as Texture2D;height1=load(GRASS_HEIGHT_1) as Texture2D
		if height0!=null and height1!=null:chosen=GRASS_RELIEF_SHADER
	var m:=ShaderMaterial.new();m.shader=load(chosen) as Shader
	if m.shader==null:return null
	if dirt_active:receipt["dirt_pbr_active"]=true
	if chosen==GRASS_RELIEF_SHADER:
		m.set_shader_parameter("c_dirt_pbr_enabled",dirt_active)
		m.set_shader_parameter("c_height_0",height0);m.set_shader_parameter("c_height_1",height1)
		receipt["grass_relief_active"]=true
	m.set_shader_parameter("c_source_atlas",ImageTexture.create_from_image(atlas))
	m.set_shader_parameter("c_pond_levels",pond_levels)
	var t:="res://assets/terrain/";var i:="res://assets/irish_surface/"
	var bases:Array=[t+"short_grass","res://assets/irish_meadow_material/grass001",i+"sparse_grass",i+"grass_path_3",t+"rock_ground",t+"highland_survey/wet_mud"]
	var maps:Array=[t+"short_grass_roughness.jpg","res://assets/irish_meadow_material/grass001_orm.jpg",i+"sparse_grass_orm.jpg",i+"grass_path_3_orm.jpg",t+"rock_ground_roughness.jpg",t+"highland_survey/wet_mud_orm.jpg"]
	for k in bases.size():
		var c:=load(str(bases[k])+"_albedo.jpg") as Texture2D
		var n:=load(str(bases[k])+"_normal.jpg") as Texture2D
		var r:=load(str(maps[k])) as Texture2D
		if c==null or n==null or r==null:return null
		m.set_shader_parameter("c_color_"+str(k),c);m.set_shader_parameter("c_normal_"+str(k),n);m.set_shader_parameter("c_orm_"+str(k),r)
	return m
