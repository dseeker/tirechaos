class_name IrishDingleCPhotoSward
extends Node3D
## Independent genuine photo-source blade layer. Fixed map roots, native
## source/wet/seat authority; no camera/trajectory optimization, no colliders.
const ID:=&"irish_actual_dingle_c_photo_sward_review"
const TINT_PATH:="res://assets/elevation/irish_dingle_c_photo_sward/foliage008-original-uv-rgba.png"
const NORMAL_PATH:="res://assets/elevation/irish_dingle_c_photo_sward/foliage008-original-uv-normal-512.png"
const METRIC_PIXEL:=.06/1024.
const STRIPS:=[
	[Vector3(45,61.563291139240505,93.58860759493672),Vector3(282,92.4324894514768,130.69409282700423),Vector3(519,96.65822784810126,143.45569620253164),Vector3(756,90.40084388185655,138.75527426160338),Vector3(993,52.400843881856545,100.75527426160338)],
	[Vector3(56,191.4933920704846,228.4625550660793),Vector3(283,243.4933920704846,283.66079295154185),Vector3(510,264.8458149779736,311.9251101321586),Vector3(737,250.8458149779736,309),Vector3(964,151.54185022026434,209)],
	[Vector3(101,445.7560975609756,471.1951219512195),Vector3(295.75,389.6675224646983,431),Vector3(490.5,347.62772785622593,400.385109114249),Vector3(685.25,367.62772785622593,420.62451861360717),Vector3(880,432.4094993581515,479.12451861360717)],
	[Vector3(38,545.7513116474291,571.8300104931794),Vector3(276.25,491.75131164742913,525.1752360965372),Vector3(514.5,499.0923399790137,536.8614900314795),Vector3(752.75,525.5923399790137,570.6573976915005),Vector3(991,553.2172088142707,595.1573976915005)],
	[Vector3(71,667.4885057471264,689.8977011494253),Vector3(288.5,655.3103448275862,686.648275862069),Vector3(506,633.6436781609195,678.312643678161),Vector3(723.5,650.6436781609195,702.8666666666667),Vector3(941,686.7333333333333,731.8666666666667)],
	[Vector3(25,758.2283950617284,791.2119341563786),Vector3(268,796.7407407407408,832.2119341563786),Vector3(511,787.7736625514403,818.9958847736625),Vector3(754,785.7736625514403,820.8827160493827),Vector3(997,771.0308641975308,805.8827160493827)],
	[Vector3(108,920.5372781065089,946.8994082840237),Vector3(319.25,925.4065088757396,957.3994082840237),Vector3(530.5,920.8284023668639,952.8639053254437),Vector3(741.75,940.8284023668639,979.4727810650887),Vector3(953,924.0911242603551,960.9727810650887)]
]
const NEAR_TILE:=4.
const MID_TILE:=8.
const NEAR_GRID:=8
const MID_GRID:=8
const NEAR_BLADES:=80
const MID_BLADES:=32
const NEAR_LOAD:=20.5
const MID_LOAD:=46.
const NEAR_FADE_START:=8.
const NEAR_FADE_END:=14.
const MID_FADE_START:=24.
const MID_FADE_END:=34.
const MAX_TRIANGLES:=5310000
const VARIANTS:=2
const EMPTY_TILE_CAP:=4096
var world:Node3D
var authority:IrishDingleCSurfaceHabitat
var catalog:Array[Dictionary]=[]
var materials:Array[ShaderMaterial]=[]
var live:Dictionary={}
var previous_near:=Vector2i(-99999,-99999)
var previous_mid:=Vector2i(-99999,-99999)
var source_ok:=false
var source_failure:=""
var actual_roots:=0
var actual_triangles:=0
var peak_triangles:=0
var peak_roots:=0
var actual_batches:=0
var min_loaded_fade_margin:=INF
var actual_reloads:=0
var actual_unloads:=0
var initial_source_center:=Vector2(-12.,0.)
var actual_source_native_cell_reads:=0
var actual_source_native_cell_cache_hits:=0
var known_empty:Dictionary={}
var actual_empty_cache_hits:=0
var actual_empty_plan_probes:=0
var actual_empty_cache_peak:=0
var actual_empty_cache_evictions:=0
var hybrid_active:=false
var hybrid_requested:=false
var hybrid_failure:=""
var hybrid_texture_receipt:Dictionary={}

static func allowed(a:IrishDingleCSurfaceHabitat)->bool:
	return a!=null and a.source_ok and ExperimentalFeatures.runtime_requested(ID) and ExperimentalFeatures.unavailable_reason(ID).is_empty()

func _init_catalog()->bool:
	var color:=load(TINT_PATH) as Texture2D
	var normal:=load(NORMAL_PATH) as Texture2D
	if color==null or normal==null or color.get_width()!=1024 or color.get_height()!=1024 or normal.get_width()!=512 or normal.get_height()!=512:return false
	var pixels:=color.get_image()
	if pixels==null or pixels.is_empty():return false
	if pixels.is_compressed() and pixels.decompress()!=OK:return false
	if pixels.get_pixel(500,110).a<.7 or pixels.get_pixel(500,10).a>.05:return false
	hybrid_requested=ExperimentalFeatures.runtime_requested(IrishDingleCPhotoCanopy.ID)
	var retain_hybrid_raw:=hybrid_requested and IrishDingleCPhotoCanopy.allowed()
	for tier in 2:
		var mat:=ShaderMaterial.new();mat.shader=preload("res://shaders/irish_dingle_c_photo_sward.gdshader")
		mat.set_shader_parameter("leaf_color",color);mat.set_shader_parameter("leaf_normal",normal)
		mat.set_shader_parameter("has_normal",true);mat.set_shader_parameter("source_roughness",.46)
		mat.set_shader_parameter("height_m",.083);mat.set_shader_parameter("bend_response",.32)
		mat.set_shader_parameter("lod_near",NEAR_FADE_START if tier==0 else MID_FADE_START)
		mat.set_shader_parameter("lod_far",NEAR_FADE_END if tier==0 else MID_FADE_END)
		mat.set_shader_parameter("begin_near",0. if tier==0 else NEAR_FADE_START)
		mat.set_shader_parameter("begin_far",0. if tier==0 else NEAR_FADE_END)
		materials.append(mat)
		var count:=NEAR_BLADES if tier==0 else MID_BLADES
		var cell:=NEAR_TILE/float(NEAR_GRID) if tier==0 else MID_TILE/float(MID_GRID)
		for variant in VARIANTS:
			var row:=_patch_mesh(tier,variant,count,cell,retain_hybrid_raw)
			if row.is_empty():return false
			var mesh:ArrayMesh=row.mesh;mesh.surface_set_material(0,mat);catalog.append(row)
	if catalog.size()!=4 or materials.size()!=2:return false
	if hybrid_requested:
		if retain_hybrid_raw:_install_hybrid_catalog()
		else:hybrid_failure="optional source canopy unavailable; original photo retained"
	# Temporary pre-pack arrays never remain in the catalog after setup,
	# including a failed optional source. Stock never allocates this field.
	for row in catalog:row.erase("_hybrid_original_raw_arrays")
	return true

func _install_hybrid_catalog()->void:
	# Prepare all source assets/materials/geometry independently. If any
	# optional source fails, retain original actual photo catalog verbatim.
	var tex:=IrishDingleCPhotoCanopy.source_textures()
	if tex.is_empty():hybrid_failure="optional exact canopy source texture unavailable";return
	var candidate_materials:Array[ShaderMaterial]=[];var candidate_catalog:Array[Dictionary]=[]
	for tier in 2:
		var mat:=IrishDingleCPhotoCanopy.material(materials[tier],tier,tex)
		if mat==null:hybrid_failure="optional source canopy material unavailable";return
		candidate_materials.append(mat)
		for variant in VARIANTS:
			var original:Dictionary=catalog[tier*VARIANTS+variant]
			var row:=IrishDingleCPhotoCanopy.build(original,tier,variant)
			if row.is_empty():hybrid_failure="optional source canopy topology or footprint rejected";return
			var mesh:ArrayMesh=row.mesh;mesh.surface_set_material(0,mat);candidate_catalog.append(row)
	if candidate_catalog.size()!=4 or candidate_materials.size()!=2:hybrid_failure="optional source canopy catalog incomplete";return
	catalog=candidate_catalog;materials=candidate_materials;hybrid_active=true
	hybrid_texture_receipt={"actual_color_base_sha":tex.actual_color_base_sha,"actual_normal_base_sha":tex.actual_normal_base_sha,"actual_color_mips":tex.actual_color_mips,"actual_normal_mips":tex.actual_normal_mips,"actual_source_card_counts":tex.actual_source_card_counts}

func _patch_mesh(tier:int,variant:int,count:int,cell:float,retain_original_raw:=false)->Dictionary:
	# Original 7 single-photo blade source contours; no fern/fan card
	# meshes, no opaque triangle approximation. All source UVs preserved.
	var rng:=RandomNumberGenerator.new();rng.seed=612029+tier*82031+variant*19173
	var verts:=PackedVector3Array();var normals:=PackedVector3Array();var tex:=PackedVector2Array();var tangent:=PackedFloat32Array();var indices:=PackedInt32Array()
	var rows:=8 if tier==0 else 4
	var cols:=int(count/rows)
	var span:=cell*.94
	var shortest:=INF;var longest:=0.
	for i in count:
		var iz:=int(i/cols);var ix:=i%cols
		var base:=Vector3(((float(ix)+rng.randf_range(.04,.96))/float(cols)-.5)*span,0.,((float(iz)+rng.randf_range(.04,.96))/float(rows)-.5)*span)
		var source:Array=STRIPS[rng.randi_range(0,STRIPS.size()-1)]
		var scale_value:=rng.randf_range(.83,1.52)
		var x0:float=source[0].x;var x1:float=source[4].x
		var length_m:float=(x1-x0)*METRIC_PIXEL*scale_value
		shortest=minf(shortest,length_m);longest=maxf(longest,length_m)
		var angle:=rng.randf()*TAU
		var bend:=rng.randf_range(.10,.48)*length_m
		var forward:=Vector3(cos(angle),0.,sin(angle));var side:=Vector3(-sin(angle),0.,cos(angle))
		var y0:float=(source[0].y+source[0].z)*.5
		var start:=verts.size()
		for si in 5:
			var uv:Vector3=source[si];var t:float=(uv.x-x0)/maxf(1.,x1-x0)
			var center:=base+Vector3.UP*(length_m*t)+forward*(bend*t*t)
			var along:Vector3=(Vector3.UP*length_m+forward*(2.*bend*t)).normalized()
			var n:=along.cross(side).normalized()
			for edge in [uv.y,uv.z]:
				verts.append(center+side*((float(edge)-y0)*METRIC_PIXEL*scale_value))
				tex.append(Vector2(uv.x,float(edge))/1024.)
				normals.append(n);tangent.append_array(PackedFloat32Array([along.x,along.y,along.z,1.]))
		for si in 4:
			var k:=start+si*2
			indices.append_array(PackedInt32Array([k,k+2,k+1,k+1,k+2,k+3]))
	var arr:=[];arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=verts;arr[Mesh.ARRAY_NORMAL]=normals;arr[Mesh.ARRAY_TANGENT]=tangent;arr[Mesh.ARRAY_TEX_UV]=tex;arr[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	if mesh.get_faces().size()!=count*8*3:return {}
	var aabb:=mesh.get_aabb()
	var result:Dictionary={"mesh":mesh,"tier":tier,"variant":variant,"blades":count,"triangles":count*8,"min_blade_m":shortest,"max_blade_m":longest,"footprint":Vector2(maxf(absf(aabb.position.x),absf(aabb.end.x)),maxf(absf(aabb.position.z),absf(aabb.end.z)))}
	if retain_original_raw:result["_hybrid_original_raw_arrays"]=arr
	return result

func _key(p:Vector2,tier:int)->Vector2i:
	return Vector2i((p/(NEAR_TILE if tier==0 else MID_TILE)).floor())

func _tile_center(k:Vector2i,tier:int)->Vector2:
	return (Vector2(k)+Vector2.ONE*.5)*(NEAR_TILE if tier==0 else MID_TILE)

func _cached_source_support(p:Vector2,cache:Dictionary)->Dictionary:
	# Exact source_support is invariant inside one native 2m cell: it
	# verifies all four original post classes and source polygon IDs.
	# Local per-plan cache only; physical terrain/soil/water still queried
	# directly, no density or source eligibility changes.
	if not p.is_finite() or p.x<IrishDingleCSurfaceHabitat.MINIMUM.x or p.y<IrishDingleCSurfaceHabitat.MINIMUM.y or p.x>=IrishDingleCSurfaceHabitat.MAXIMUM.x or p.y>=IrishDingleCSurfaceHabitat.MAXIMUM.y:return {}
	var cell:=Vector2i(((p-IrishDingleCSurfaceHabitat.MINIMUM)*.5).floor())
	if cache.has(cell):actual_source_native_cell_cache_hits+=1;return cache[cell]
	var s:=authority.source_support(p);cache[cell]=s;actual_source_native_cell_reads+=1
	return s

func _terrain_seat(p:Vector2,half:Vector2,yaw:float,source:Dictionary,cache:Dictionary)->Dictionary:
	# Same complete exact source grass footprint as previous helper; the
	# prior exact_grass_footprint repeated these nine source reads before
	# the actual physical soil/height/wet checks. Verify each once here.
	if source.is_empty() or int(source.source_class) not in IrishDingleCSurfaceHabitat.PHYSICAL_GRASS:return {}
	if world.surface_kind(p.x,p.y)!="GRASS" or world.in_lake(p.x,p.y):return {}
	var y:float=world.surface_fx_height(p.x,p.y);var normal:Vector3=world.normal_at(p.x,p.y)
	if not is_finite(y) or not normal.is_finite() or normal.y<.82:return {}
	var direction:=Vector2.from_angle(yaw);var side:=direction.orthogonal();var gap:=0.
	for x in [-1.,0.,1.]:
		for z in [-1.,0.,1.]:
			var q:=p+direction*half.x*float(x)+side*half.y*float(z)
			if world.in_lake(q.x,q.y) or world.surface_kind(q.x,q.y)!="GRASS":return {}
			var s:=_cached_source_support(q,cache)
			if s.is_empty() or int(s.source_oid)!=int(source.source_oid) or int(s.source_class)!=int(source.source_class):return {}
			var native:Vector2i=s.cell;var ti:=(native.x*480+native.y)*2
			if authority.profile.pond_triangles.has(ti) or authority.profile.pond_triangles.has(ti+1):return {}
			var actual:float=world.surface_fx_height(q.x,q.y)
			if not is_finite(actual):return {}
			var d:=q-p;var plane:=y-(normal.x*d.x+normal.z*d.y)/normal.y
			gap=maxf(gap,plane-actual)
	if gap>.024:return {}
	var along:=Vector3(direction.x,0.,direction.y).slide(normal).normalized()
	if along.length_squared()<.75:return {}
	return {"basis":Basis(along,normal,along.cross(normal).normalized()),"y":y,"embed":.003+gap}

func plan(k:Vector2i,tier:int)->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	if authority==null or not authority.source_ok or catalog.size()!=4 or tier<0 or tier>1:return out
	var tile:=NEAR_TILE if tier==0 else MID_TILE
	var grid:=NEAR_GRID if tier==0 else MID_GRID
	var step:=tile/float(grid)
	var native_cache:Dictionary={}
	# Geographic world lattice has no 8m tile-row reset/random pattern.
	# Each fine cell has independent deterministic seed; adjacent patches
	# fill their whole area with photographed blades, not fan bundles.
	for x in grid:
		for z in grid:
			var gx:=k.x*grid+x;var gz:=k.y*grid+z
			var rng:=RandomNumberGenerator.new();rng.seed=128357+gx*73856093+gz*19349663+tier*917689
			var p:=Vector2((float(gx)+.5+rng.randf_range(-.08,.08))*step,(float(gz)+.5+rng.randf_range(-.08,.08))*step)
			var support:=_cached_source_support(p,native_cache)
			if support.is_empty() or int(support.source_class) not in IrishDingleCSurfaceHabitat.PHYSICAL_GRASS:continue
			var role:=tier*VARIANTS+rng.randi_range(0,VARIANTS-1);var mesh:Dictionary=catalog[role]
			var c:int=support.source_class
			# Whole geographic patch geometry remains present. Only natural
			# physical source class changes leaf height/lean, not density rows.
			var height_scale:=rng.randf_range(.82,1.05) if c==8 else rng.randf_range(.95,1.18)
			if c==22:height_scale*=1.08
			var yaw:=float(rng.randi_range(0,3))*PI*.5+rng.randf_range(-.08,.08)
			var half:Vector2=mesh.footprint+Vector2.ONE*.015
			var seat:=_terrain_seat(p,half,yaw,support,native_cache)
			if seat.is_empty():continue
			var shape_basis:Basis=seat.basis
			var tr:=Transform3D(shape_basis*Basis.from_scale(Vector3(1.,height_scale,1.)),Vector3(p.x,float(seat.y)-float(seat.embed),p.y))
			out.append({"root_id":"%d:%d:%d"%[tier,gx,gz],"p":p,"source_oid":int(support.source_oid),"source_class":c,"role":role,"tier":tier,"pose":tr,"triangles":int(mesh.triangles),"seat_y":float(seat.y),"embed":float(seat.embed),"blade_count":int(mesh.blades),"max_blade_m":float(mesh.max_blade_m)*height_scale})
			if hybrid_active:
				out[-1]["hybrid_card_count"]=int(mesh.hybrid_cards)
				out[-1]["represented_photo_samples"]=int(mesh.represented_photo_samples)
	return out

func _add_tile(k:Vector2i,tier:int,id:String)->bool:
	# Exact immutable source-only empty tile. No source geometry, no
	# resource prefetch, no visible delay; eviction merely recomputes.
	if known_empty.has(id):actual_empty_cache_hits+=1;return true
	var rows:=plan(k,tier)
	if rows.is_empty():
		actual_empty_plan_probes+=1
		if known_empty.size()>=EMPTY_TILE_CAP:known_empty.erase(known_empty.keys()[0]);actual_empty_cache_evictions+=1
		known_empty[id]=true;actual_empty_cache_peak=maxi(actual_empty_cache_peak,known_empty.size());return true
	var tri:=0
	for r in rows:tri+=int(r.triangles)
	if actual_triangles+tri>MAX_TRIANGLES:return false
	var tile:=Node3D.new();tile.name="PhotoSward_%d_%d_%d"%[tier,k.x,k.y];add_child(tile)
	var groups:Dictionary={}
	for r in rows:
		var role:int=r.role
		if not groups.has(role):groups[role]=[]
		groups[role].append(r)
	for role in groups:
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=catalog[role].mesh;mm.instance_count=groups[role].size()
		var bounds:=AABB()
		for i in groups[role].size():
			var tr:Transform3D=groups[role][i].pose;mm.set_instance_transform(i,tr)
			var box:=tr*mm.mesh.get_aabb();bounds=box if i==0 else bounds.merge(box)
		mm.custom_aabb=bounds.grow(.12)
		var node:=MultiMeshInstance3D.new();node.name="PhotoSource_%d"%role;node.multimesh=mm;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;tile.add_child(node)
	actual_batches+=groups.size();actual_roots+=rows.size();actual_triangles+=tri;actual_reloads+=1
	live[id]={"node":tile,"tier":tier,"key":k,"roots":rows,"triangles":tri,"batches":groups.size()}
	return true

func _clear()->void:
	for row in live.values():remove_child(row.node);row.node.queue_free()
	live.clear();known_empty.clear();actual_roots=0;actual_triangles=0;actual_batches=0

func sync(center:Vector2)->bool:
	if not source_ok:return false
	var nk:=_key(center,0);var mk:=_key(center,1)
	if nk==previous_near and mk==previous_mid:return true
	previous_near=nk;previous_mid=mk
	var wanted:Dictionary={}
	for tier in 2:
		var focus:=nk if tier==0 else mk;var radius:=NEAR_LOAD if tier==0 else MID_LOAD
		var tile:=NEAR_TILE if tier==0 else MID_TILE;var reach:=ceili(radius/tile)
		var far_fade:=NEAR_FADE_END if tier==0 else MID_FADE_END
		# Guaranteed full fade-out before any deterministic loaded tile edge:
		# center/tile half diagonal each, plus root jitter remains in cell.
		min_loaded_fade_margin=minf(min_loaded_fade_margin,radius-far_fade-tile*sqrt(2.))
		var origin:=_tile_center(focus,tier)
		for x in range(-reach,reach+1):
			for z in range(-reach,reach+1):
				var k:=focus+Vector2i(x,z)
				if _tile_center(k,tier).distance_to(origin)>radius:continue
				if not Rect2(Vector2(k)*tile,Vector2.ONE*tile).intersects(Rect2(IrishDingleCSurfaceHabitat.MINIMUM,IrishDingleCSurfaceHabitat.MAXIMUM-IrishDingleCSurfaceHabitat.MINIMUM)):continue
				wanted["%d:%d:%d"%[tier,k.x,k.y]]={"tier":tier,"key":k}
	for id in live.keys():
		if wanted.has(id):continue
		var old:Dictionary=live[id];remove_child(old.node);old.node.queue_free()
		actual_roots-=old.roots.size();actual_triangles-=int(old.triangles);actual_batches-=int(old.batches);actual_unloads+=1;live.erase(id)
	for id in wanted:
		if live.has(id):continue
		var row:Dictionary=wanted[id]
		if not _add_tile(row.key,int(row.tier),id):
			_clear();source_ok=false;source_failure="fixed photo sward geometry budget";return false
	peak_triangles=maxi(peak_triangles,actual_triangles);peak_roots=maxi(peak_roots,actual_roots)
	return true

func configure(land:Node3D,a:IrishDingleCSurfaceHabitat,initial_center:=Vector2(-12.,0.))->bool:
	if not allowed(a) or land.regional_profile!=a.profile:return false
	world=land;authority=a;initial_source_center=initial_center
	if not _init_catalog():source_failure="actual photo blade asset/topology unavailable";return false
	source_ok=true
	return sync(initial_source_center)

func snapshot()->Dictionary:
	var blades:=0;var class_counts:Dictionary={};var oids:Dictionary={};var max_height:=0.
	var hybrid_cards:=0;var hybrid_samples:=0
	for r in live.values():
		for q in r.roots:
			blades+=int(q.blade_count);max_height=maxf(max_height,float(q.max_blade_m));oids[int(q.source_oid)]=true
			var c:=str(q.source_class);class_counts[c]=int(class_counts.get(c,0))+1
			if hybrid_active:
				hybrid_cards+=int(q.hybrid_card_count);hybrid_samples+=int(q.represented_photo_samples)
	var report:Dictionary={"source_ok":source_ok,"source_failure":source_failure,"actual_source_geometry_roots":actual_roots,"actual_photo_blades":blades,"actual_triangles":actual_triangles,"actual_batches":actual_batches,"actual_live_tiles":live.size(),"peak_roots":peak_roots,"peak_triangles":peak_triangles,"fixed_triangle_cap":MAX_TRIANGLES,"source_classes":class_counts,"actual_source_polygon_count":oids.size(),"max_actual_blade_m":max_height,"actual_loaded_fade_safety_m":min_loaded_fade_margin,"actual_tile_reloads":actual_reloads,"actual_tile_unloads":actual_unloads,"actual_source_native_cell_reads":actual_source_native_cell_reads,"actual_source_native_cell_cache_hits":actual_source_native_cell_cache_hits,"actual_empty_cache_hits":actual_empty_cache_hits,"actual_empty_plan_probes":actual_empty_plan_probes,"actual_empty_cache_peak":actual_empty_cache_peak,"actual_empty_cache_evictions":actual_empty_cache_evictions,"actual_known_empty_count":known_empty.size(),"fixed_empty_tile_cache_cap":EMPTY_TILE_CAP,"initial_source_center":initial_source_center,"last_near_source_key":previous_near,"last_mid_source_key":previous_mid,"actual_new_colliders":0,"physics_or_score_writes":0,"source_photo":"ambientCG Foliage008; original UV/metric authored bent blade geometry"}
	if hybrid_requested:
		report["hybrid_canopy_active"]=hybrid_active;report["hybrid_canopy_failure"]=hybrid_failure
		if hybrid_active:
			report["actual_hybrid_cards"]=hybrid_cards;report["represented_photo_leaf_samples"]=hybrid_samples;report["actual_hybrid_individual_blades"]=blades;report["actual_hybrid_source_textures"]=hybrid_texture_receipt.duplicate(true);report["source_photo"]="ambientCG Foliage008; original UV/metric actual individual geometry plus genuine derived metric multi-leaf cards"
	return report
