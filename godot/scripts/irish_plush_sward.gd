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
const FINE_SOURCE_COLOR:="res://assets/irish_surface/grass_medium_02_color.png"
const FINE_FADE_START:=3.4
const FINE_FADE_END:=12.5
const FINE_LOAD_M:=14.8
const FINE_EXIT_M:=16.5
const FINE_MAX_CELLS:=240
const FINE_LEAVES:=3
var fine_active:=false
var lush_active:=false
var complementary_coverage:IrishSwardComplementaryCoverage
var interstitial_layer:IrishSwardInterstitialLayer
const LUSH_LEAVES:=3
const LUSH_TRIS_PER_LEAF:=7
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
	fine_active=ExperimentalFeatures.runtime_requested(&"irish_plush_fine_sward")
	lush_active=fine_active and IrishLushSource.ready(false,profile.stage) and IrishLushSource.ground_bound(world.ground_material)
	if IrishSwardComplementaryCoverage.eligible(OS.has_feature("web"),RenderingServer.get_current_rendering_method(),eco.low,profile.stage,ExperimentalFeatures.runtime_requested(&"irish_sward_complementary_lod"),lush_active,"grass"):
		complementary_coverage=IrishSwardComplementaryCoverage.new()
	var tex:=load(IrishLushSource.LEAF_COLOR if lush_active else (FINE_SOURCE_COLOR if fine_active else SOURCE_COLOR)) as Texture2D
	if tex==null or tex.get_width()!=1024 or tex.get_height()!=1024:return false
	material=ShaderMaterial.new();material.shader=preload("res://shaders/irish_plush_lush_sward.gdshader") if lush_active else (preload("res://shaders/irish_plush_fine_sward.gdshader") if fine_active else preload("res://shaders/irish_plush_sward.gdshader"))
	material.set_shader_parameter("leaf_source",tex)
	if lush_active:
		material.set_shader_parameter("leaf_opacity",IrishLushSource.texture(IrishLushSource.LEAF_OPACITY))
		material.set_shader_parameter("leaf_normal",IrishLushSource.texture(IrishLushSource.LEAF_NORMAL))
		material.set_shader_parameter("leaf_roughness",IrishLushSource.texture(IrishLushSource.LEAF_ROUGH))
		material.set_shader_parameter("leaf_scattering",IrishLushSource.texture(IrishLushSource.LEAF_SCATTER))
	mesh=lush_blade_mesh() if lush_active else (fine_blade_mesh() if fine_active else blade_mesh());mesh.surface_set_material(0,material)
	trail=OpenGrassTreadAtlas.new(false)
	trail.configure_index(Rect2(profile.minimum,profile.dimensions()))
	material.set_shader_parameter("page_index",trail.page_index_texture)
	material.set_shader_parameter("page_index_min",Vector2(trail.page_index_min))
	material.set_shader_parameter("tread_atlas",trail.texture)
	material.set_shader_parameter("atlas_columns",trail.columns)
	material.set_shader_parameter("tread_pages",trail.uploaded_metadata)
	material.set_shader_parameter("trail_span",OpenGrassTreadAtlas.SPAN)
	material.set_shader_parameter("trail_recovery",OpenGrassTreadAtlas.RECOVERY)
	if IrishSwardInterstitialLayer.eligible(OS.has_feature("web"),RenderingServer.get_current_rendering_method(),eco.low,profile.stage,ExperimentalFeatures.runtime_requested(&"irish_sward_interstitial_density"),complementary_coverage!=null,lush_active):
		var layer:=IrishSwardInterstitialLayer.new()
		if layer.configure(self,lush_blade_mesh()):
			interstitial_layer=layer;add_child(interstitial_layer)
		else:layer.free()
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
static func fine_blade_mesh()->ArrayMesh:
	# Three distinct short leaf ribbons per rooted crown. UV2.x is the
	# leaf index; shader spreads them into low opposing natural arch shapes.
	var vertices:=PackedVector3Array();var normals:=PackedVector3Array()
	var uv:=PackedVector2Array();var uv2:=PackedVector2Array()
	var indices:=PackedInt32Array()
	for leaf in FINE_LEAVES:
		var offset:=vertices.size()
		for t in [0.0,.38,.76]:
			for side in [0,1]:
				vertices.append(Vector3(float(side)-.5,float(t),0))
				normals.append(Vector3.UP);uv.append(Vector2(float(side),float(t)));uv2.append(Vector2(float(leaf),0.))
		vertices.append(Vector3(0,1,0));normals.append(Vector3.UP);uv.append(Vector2(.5,1.));uv2.append(Vector2(float(leaf),0.))
		for ix in [0,2,1,1,2,3,2,4,3,3,4,5,4,6,5]:indices.append(offset+int(ix))
	var arr:Array=[];arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=vertices;arr[Mesh.ARRAY_TEX_UV]=uv;arr[Mesh.ARRAY_TEX_UV2]=uv2;arr[Mesh.ARRAY_NORMAL]=normals;arr[Mesh.ARRAY_INDEX]=indices
	var result:=ArrayMesh.new();result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	return result
static func lush_blade_mesh()->ArrayMesh:
	# Two source UV axes are longitudinal x and transverse y. Three
	# individual leaves per crown; four width rings and real taper tip.
	var vertices:=PackedVector3Array();var normals:=PackedVector3Array()
	var uv:=PackedVector2Array();var uv2:=PackedVector2Array()
	var tangents:=PackedFloat32Array();var indices:=PackedInt32Array()
	for leaf in LUSH_LEAVES:
		var offset:=vertices.size()
		for t in [0.0,.28,.56,.82]:
			for side in [0,1]:
				vertices.append(Vector3(float(side)-.5,float(t),0))
				normals.append(Vector3.UP);uv.append(Vector2(float(t),float(side)));uv2.append(Vector2(float(leaf),0.))
				tangents.append_array(PackedFloat32Array([1.,0.,0.,1.]))
		vertices.append(Vector3(0,1,0));normals.append(Vector3.UP);uv.append(Vector2(1.,.5));uv2.append(Vector2(float(leaf),0.))
		tangents.append_array(PackedFloat32Array([1.,0.,0.,1.]))
		for ix in [0,2,1,1,2,3,2,4,3,3,4,5,4,6,5,5,6,7,6,8,7]:indices.append(offset+int(ix))
	var arr:Array=[];arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=vertices;arr[Mesh.ARRAY_TEX_UV]=uv;arr[Mesh.ARRAY_TEX_UV2]=uv2;arr[Mesh.ARRAY_NORMAL]=normals;arr[Mesh.ARRAY_TANGENT]=tangents;arr[Mesh.ARRAY_INDEX]=indices
	var result:=ArrayMesh.new();result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	return result
func _maximum_cells()->int:return FINE_MAX_CELLS if fine_active else MAX_CELLS
func _load_m()->float:return FINE_LOAD_M if fine_active else LOAD_M
func _exit_m()->float:return FINE_EXIT_M if fine_active else EXIT_M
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
	if complementary_coverage!=null:complementary_coverage.remove_cell(k)
	if interstitial_layer!=null:interstitial_layer.drop_parent_cell(k)
	var part:Dictionary=cells[k];var n:MultiMeshInstance3D=part.node
	roots-=int(part.count);remove_child(n);n.queue_free();cells.erase(k);retires+=1
func _add(k:Vector2i)->void:
	if cells.size()>=_maximum_cells():refused+=1;return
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
	# Only the optional dense layer retains compact actual parent positions;
	# original RNG, transforms, charge and root hash are unchanged.
	if interstitial_layer!=null:
		var base_roots:=PackedVector3Array();base_roots.resize(data.size())
		for i in data.size():base_roots[i]=data[i].root
		cells[k]["interstitial_base_roots"]=base_roots
	roots+=data.size();peak_roots=maxi(peak_roots,roots);builds+=1
	if complementary_coverage!=null:
		var counts:=IrishSwardComplementaryCoverage.root_counts(k,data)
		var qualified:=PackedByteArray();qualified.resize(counts.size());qualified.fill(0)
		# An actual non-empty accepted-root bin is necessary, but not
		# sufficient. Source-dominant class 0 must also cover the center
		# and all inset corners. Other habitats keep their legacy stems.
		for by in IrishSwardComplementaryCoverage.BINS:
			for bx in IrishSwardComplementaryCoverage.BINS:
				var index:int=by*IrishSwardComplementaryCoverage.BINS+bx
				if counts[index]<4:continue
				var center:Vector2=Vector2(k)*CELL+(Vector2(bx,by)+Vector2(.5,.5))*IrishSwardComplementaryCoverage.SUBCELL
				var all_qualified:bool=true
				for offset in [Vector2.ZERO,Vector2(-.11,-.11),Vector2(.11,-.11),Vector2(-.11,.11),Vector2(.11,.11)]:
					var point:Vector2=center+offset
					if not _complementary_source_site(point):all_qualified=false;break
				if all_qualified:qualified[index]=1
		complementary_coverage.add_cell(k,counts,qualified)
func _complementary_source_site(p:Vector2)->bool:
	if not Rect2(profile.minimum,profile.dimensions()).has_point(p) or world.in_lake(p.x,p.y) or not eco._is_clear(p):return false
	if profile is IrishMappedTerrain and not (profile as IrishMappedTerrain).class_at(p) in [1,2,3,4]:return false
	var y:float=world.surface_fx_height(p.x,p.y)
	var n:Vector3=profile.normal_at(p.x,p.y)
	if n.y<.83 or not is_finite(y):return false
	var cover:Color=world.regional_landcover_art.weights(p,y,n)
	return IrishSwardComplementaryCoverage.source_qualified(cover)
func sync(eye:Vector3)->void:
	var p:=Vector2(eye.x,eye.z)
	material.set_shader_parameter("sward_eye",eye)
	if last_focus.is_finite() and p.distance_to(last_focus)<.65:return
	last_focus=p
	for k:Vector2i in cells.keys():
		if _center(k).distance_to(p)>_exit_m():_drop(k)
	for k:Vector2i in empty_cells.keys():
		if _center(k).distance_to(p)>_exit_m():empty_cells.erase(k)
	var a:=_key(p-Vector2.ONE*_load_m());var b:=_key(p+Vector2.ONE*_load_m())
	var wanted:Array[Vector2i]=[]
	for x in range(a.x,b.x+1):
		for z in range(a.y,b.y+1):
			var k:=Vector2i(x,z)
			if _center(k).distance_to(p)<=_load_m() and not cells.has(k) and not empty_cells.has(k):wanted.append(k)
	wanted.sort_custom(func(x,y):return _center(x).distance_squared_to(p)<_center(y).distance_squared_to(p))
	for k in wanted:_add(k)
	if complementary_coverage!=null:complementary_coverage.refresh(p)
func observe(tire:TireDeformableBody,spec:Dictionary,active:bool)->void:
	trail.observe(world,tire,spec,active,valid_site)
func step(delta:float,eye:Vector3)->void:
	clock+=delta
	trail.step(delta,eye,false)
	material.set_shader_parameter("sward_clock",clock)
	material.set_shader_parameter("trail_now",trail.now)
	material.set_shader_parameter("tread_pages",trail.uploaded_metadata)
	sync(eye)
	if interstitial_layer!=null:interstitial_layer.step(eye)
func snapshot()->Dictionary:
	var hashes:Dictionary={}
	for k in cells:hashes[str(k)]=cells[k].root_sha
	var result:Dictionary={"enabled":true,"resident_cells":cells.size(),"roots":roots,"peak_roots":peak_roots,"triangles":roots*(LUSH_LEAVES*LUSH_TRIS_PER_LEAF if lush_active else (FINE_LEAVES*5 if fine_active else 5)),"individual_leaves":roots*(LUSH_LEAVES if lush_active else (FINE_LEAVES if fine_active else 1)),"fine_active":fine_active,"lush_active":lush_active,"builds":builds,"retires":retires,"refused":refused,"root_hashes":hashes,"cell_m":CELL,"grid":GRID,"fade_m":[FINE_FADE_START,FINE_FADE_END] if fine_active else [FADE_IN_M,FADE_OUT_M],"load_m":_load_m(),"retire_m":_exit_m(),"max_cells":_maximum_cells(),"contact":trail.snapshot(),"source_leaf":IrishLushSource.LEAF_COLOR if lush_active else (FINE_SOURCE_COLOR if fine_active else SOURCE_COLOR)}
	if complementary_coverage!=null:result["complementary_coverage"]=complementary_coverage.snapshot()
	if interstitial_layer!=null:result["interstitial_density"]=interstitial_layer.snapshot()
	return result
