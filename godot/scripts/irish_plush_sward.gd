class_name IrishPlushSward
extends Node3D
## Native opt-in close continuous short grass. Real source terrain seat and
## source photo reflectance; authored blade geometry, no synthetic collision.
const CELL:=2.0
const GRID:=24
const FADE_IN_M:=5.5
const FADE_OUT_M:=8.5
const LOAD_M:=11.5
const EXIT_M:=13.0
const MAX_CELLS:=180
const SOURCE_COLOR:="res://assets/irish_surface/grass_medium_01_color.png"
var eco:Node
var world:MountainWorld
var profile:RegionalTerrainScale
var material:ShaderMaterial
var mesh:ArrayMesh
var trail:OpenGrassTreadAtlas
var cells:Dictionary={}
var empty_cells:Dictionary={}
var last_focus:=Vector2.INF
var clock:=0.0
var roots:=0
var peak_roots:=0
var builds:=0
var retires:=0
var refused:=0
static func eligible(web:bool,renderer:String,low:bool,stage:int,requested:bool)->bool:
	return requested and not web and renderer=="forward_plus" and not low and stage==0
func configure(owner:Node)->bool:
	eco=owner;world=eco.world;profile=eco.profile
	var tex:=load(SOURCE_COLOR) as Texture2D
	if tex==null or tex.get_width()!=1024 or tex.get_height()!=1024:return false
	material=ShaderMaterial.new();material.shader=preload("res://shaders/irish_plush_sward.gdshader")
	material.set_shader_parameter("leaf_source",tex)
	mesh=blade_mesh();mesh.surface_set_material(0,material)
	trail=OpenGrassTreadAtlas.new(false)
	trail.configure_index(Rect2(profile.minimum,profile.dimensions()))
	material.set_shader_parameter("page_index",trail.page_index_texture)
	material.set_shader_parameter("page_index_min",Vector2(trail.page_index_min))
	material.set_shader_parameter("tread_atlas",trail.texture)
	material.set_shader_parameter("atlas_columns",trail.columns)
	material.set_shader_parameter("tread_pages",trail.uploaded_metadata)
	material.set_shader_parameter("trail_span",OpenGrassTreadAtlas.SPAN)
	material.set_shader_parameter("trail_recovery",OpenGrassTreadAtlas.RECOVERY)
	return true
static func blade_mesh()->ArrayMesh:
	# Units are the exact normalized blade coordinates used by the shader:
	# root/low bend/upper bend/tip, two side positions per ring except tip.
	# Geometry itself is the silhouette, not alpha-cutout tufts.
	var vertices:=PackedVector3Array()
	var uv:=PackedVector2Array()
	for t in [0.0,.38,.76]:
		vertices.append(Vector3(-.5,float(t),0));vertices.append(Vector3(.5,float(t),0))
		uv.append(Vector2(0,float(t)));uv.append(Vector2(1,float(t)))
	vertices.append(Vector3(0,1,0));uv.append(Vector2(.5,1))
	var normals:=PackedVector3Array()
	for i in vertices.size():normals.append(Vector3.UP)
	var arr:Array=[];arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=vertices;arr[Mesh.ARRAY_TEX_UV]=uv;arr[Mesh.ARRAY_NORMAL]=normals
	arr[Mesh.ARRAY_INDEX]=PackedInt32Array([0,2,1,1,2,3,2,4,3,3,4,5,4,6,5])
	var result:=ArrayMesh.new();result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	return result
func valid_site(p:Vector2)->bool:
	if not Rect2(profile.minimum,profile.dimensions()).has_point(p) or world.in_lake(p.x,p.y) or not eco._is_clear(p):return false
	if profile is IrishMappedTerrain and not (profile as IrishMappedTerrain).class_at(p) in [1,2,3,4]:return false
	var y:=world.surface_fx_height(p.x,p.y);var n:=profile.normal_at(p.x,p.y)
	if n.y<.83 or not is_finite(y):return false
	var cover:=world.regional_landcover_art.weights(p,y,n)
	return cover.r>=.34 and cover.a<.32
func records(k:Vector2i)->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	var rng:=RandomNumberGenerator.new();rng.seed=7124439+k.x*73856093+k.y*19349663
	var ori:=Vector2(k)*CELL
	# Independent jittered subcells, no clump centers, no camera-facing roots.
	# Actual source vegetation and collision-height check for every accepted root.
	for ix in GRID:
		for iz in GRID:
			var p:=ori+Vector2(float(ix)+rng.randf_range(.15,.85),float(iz)+rng.randf_range(.15,.85))*(CELL/GRID)
			var rank:=rng.randf();var hue:=rng.randf();var form:=rng.randf();var yaw:=rng.randf()
			if rank<.10 or not valid_site(p):continue
			var h:=world.surface_fx_height(p.x,p.y)
			var c:=Color(hue,form,rank,yaw)
			out.append({"root":Vector3(p.x,h-.006,p.y),"custom":c})
	return out
func _key(p:Vector2)->Vector2i:return Vector2i((p/CELL).floor())
func _center(k:Vector2i)->Vector2:return (Vector2(k)+Vector2.ONE*.5)*CELL
func _drop(k:Vector2i)->void:
	var part:Dictionary=cells[k];var n:MultiMeshInstance3D=part.node
	roots-=int(part.count);remove_child(n);n.queue_free();cells.erase(k);retires+=1
func _add(k:Vector2i)->void:
	if cells.size()>=MAX_CELLS:refused+=1;return
	var data:=records(k)
	if data.is_empty():empty_cells[k]=true;return
	var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_custom_data=true;mm.mesh=mesh;mm.instance_count=data.size()
	var origin:=Vector3(float(k.x)*CELL,0.,float(k.y)*CELL)
	var bounds:=AABB()
	var hash_context:=HashingContext.new();hash_context.start(HashingContext.HASH_SHA256)
	for i in data.size():
		var p:Vector3=data[i].root
		mm.set_instance_transform(i,Transform3D(Basis.IDENTITY,p-origin))
		mm.set_instance_custom_data(i,data[i].custom)
		var b:=AABB(p-origin,Vector3.ZERO)
		bounds=b if i==0 else bounds.merge(b)
		hash_context.update(var_to_bytes(data[i]))
	# Conservative actual world-coordinate gust/bend envelope; no far
	# phantom cells, shadow-pass or viewpoint-relative mesh displacement.
	mm.custom_aabb=bounds.grow(.35)
	var inst:=MultiMeshInstance3D.new();inst.name="PlushSward_%d_%d"%[k.x,k.y]
	inst.multimesh=mm;inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst);inst.position=origin
	cells[k]={"node":inst,"count":data.size(),"root_sha":hash_context.finish().hex_encode()}
	roots+=data.size();peak_roots=maxi(peak_roots,roots);builds+=1
func sync(eye:Vector3)->void:
	var p:=Vector2(eye.x,eye.z)
	material.set_shader_parameter("sward_eye",eye)
	if last_focus.is_finite() and p.distance_to(last_focus)<.65:return
	last_focus=p
	for k:Vector2i in cells.keys():
		if _center(k).distance_to(p)>EXIT_M:_drop(k)
	for k:Vector2i in empty_cells.keys():
		if _center(k).distance_to(p)>EXIT_M:empty_cells.erase(k)
	var a:=_key(p-Vector2.ONE*LOAD_M);var b:=_key(p+Vector2.ONE*LOAD_M)
	var wanted:Array[Vector2i]=[]
	for x in range(a.x,b.x+1):
		for z in range(a.y,b.y+1):
			var k:=Vector2i(x,z)
			if _center(k).distance_to(p)<=LOAD_M and not cells.has(k) and not empty_cells.has(k):wanted.append(k)
	wanted.sort_custom(func(x,y):return _center(x).distance_squared_to(p)<_center(y).distance_squared_to(p))
	for k in wanted:_add(k)
func observe(tire:TireDeformableBody,spec:Dictionary,active:bool)->void:
	trail.observe(world,tire,spec,active,valid_site)
func step(delta:float,eye:Vector3)->void:
	clock+=delta
	trail.step(delta,eye,false)
	material.set_shader_parameter("sward_clock",clock)
	material.set_shader_parameter("trail_now",trail.now)
	material.set_shader_parameter("tread_pages",trail.uploaded_metadata)
	sync(eye)
func snapshot()->Dictionary:
	var hashes:Dictionary={}
	for k in cells:hashes[str(k)]=cells[k].root_sha
	return {"enabled":true,"resident_cells":cells.size(),"roots":roots,"peak_roots":peak_roots,"triangles":roots*5,"builds":builds,"retires":retires,"refused":refused,"root_hashes":hashes,"cell_m":CELL,"grid":GRID,"fade_m":[FADE_IN_M,FADE_OUT_M],"load_m":LOAD_M,"retire_m":EXIT_M,"contact":trail.snapshot(),"source_leaf":SOURCE_COLOR}
