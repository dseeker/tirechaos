class_name IrishSwardInterstitialLayer
extends Node3D
## Native opt-in near-only supplemental grass. The original source
## lattice remains the owner of every base root and its shared tread
## atlas. Additional positions occupy only unoccupied nested subcells
## of real accepted parent roots; no new collider, pressure or score.
const CELL:float=2.0
const BASE_GRID:int=24
const BASE_STEP:float=CELL/BASE_GRID
const HALF_STEP:float=BASE_STEP*.5
const MIN_PARENT_SEPARATION:float=.018
const FADE_START_M:float=1.6
const FADE_END_M:float=4.8
const LOAD_M:float=6.4
const RETIRE_M:float=7.6
const MAX_CELLS:int=52
const MAX_ROOTS_PER_CELL:int=BASE_GRID*BASE_GRID*3
const MAX_ROOTS:int=MAX_CELLS*MAX_ROOTS_PER_CELL
const TRIANGLES_PER_ROOT:int=21
const MAX_TRIANGLES:int=MAX_ROOTS*TRIANGLES_PER_ROOT
var base_owner:Node
var material:ShaderMaterial
var mesh:ArrayMesh
var cells:Dictionary={}
var empty_cells:Dictionary={}
var last_focus:Vector2=Vector2.INF
var roots:int=0
var peak_roots:int=0
var builds:int=0
var retires:int=0
var refused:int=0
var source_errors:int=0

static func eligible(web:bool,renderer:String,low:bool,stage:int,requested:bool,actual_complementary:bool,actual_lush:bool)->bool:
	return requested and actual_complementary and actual_lush and not web and renderer=="forward_plus" and not low and stage==0

static func nested_candidates(key:Vector2i,accepted_parent_roots:PackedVector3Array)->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	var corner:=Vector2(key)*CELL
	var used:Dictionary={}
	for parent_point in accepted_parent_roots:
		var parent_xz:=Vector2(parent_point.x,parent_point.z)
		var parent_slot:=Vector2i(((parent_xz-corner)/BASE_STEP).floor())
		if parent_slot.x<0 or parent_slot.y<0 or parent_slot.x>=BASE_GRID or parent_slot.y>=BASE_GRID or used.has(parent_slot):continue
		used[parent_slot]=true
		var origin:Vector2=corner+Vector2(parent_slot)*BASE_STEP
		var occupied:=Vector2i(((parent_xz-origin)/HALF_STEP).floor())
		if occupied.x<0 or occupied.y<0 or occupied.x>1 or occupied.y>1:continue
		# Independent deterministic salts per actual original world slot.
		# The original parent generator and accepted root hash stay intact.
		var rng:=RandomNumberGenerator.new()
		rng.seed=581233+k_seed(key,parent_slot)
		for y in 2:
			for x in 2:
				var p:=origin+(Vector2(x,y)+Vector2(rng.randf_range(.18,.82),rng.randf_range(.18,.82)))*HALF_STEP
				var custom:=Color(rng.randf(),rng.randf(),rng.randf(),rng.randf())
				if Vector2i(x,y)==occupied or p.distance_squared_to(parent_xz)<MIN_PARENT_SEPARATION*MIN_PARENT_SEPARATION:continue
				out.append({"point":p,"parent":parent_xz,"slot":parent_slot,"quadrant":Vector2i(x,y),"custom":custom})
	return out

static func k_seed(key:Vector2i,slot:Vector2i)->int:
	return key.x*73856093+key.y*19349663+slot.x*83492791+slot.y*26544357

func configure(sward:Node,blade_mesh:ArrayMesh)->bool:
	base_owner=sward;mesh=blade_mesh
	if mesh==null or mesh.get_faces().size()/3!=TRIANGLES_PER_ROOT:return false
	material=ShaderMaterial.new()
	material.shader=preload("res://shaders/irish_plush_lush_interstitial_sward.gdshader")
	for parameter in ["leaf_source","leaf_opacity","leaf_normal","leaf_roughness","leaf_scattering","page_index","page_index_min","tread_atlas","atlas_columns","tread_pages","trail_span","trail_recovery"]:
		var value:Variant=base_owner.material.get_shader_parameter(parameter)
		if value==null:return false
		material.set_shader_parameter(parameter,value)
	mesh.surface_set_material(0,material)
	return actual_shared_source()

func actual_shared_source()->bool:
	if material==null or not is_instance_valid(base_owner):return false
	for parameter in ["leaf_source","leaf_opacity","leaf_normal","leaf_roughness","leaf_scattering","page_index","tread_atlas","page_index_min","atlas_columns","trail_span","trail_recovery"]:
		if material.get_shader_parameter(parameter)!=base_owner.material.get_shader_parameter(parameter):return false
	return material.shader.resource_path=="res://shaders/irish_plush_lush_interstitial_sward.gdshader"

func drop_parent_cell(key:Vector2i)->void:
	empty_cells.erase(key)
	if not cells.has(key):return
	var part:Dictionary=cells[key]
	var node:MultiMeshInstance3D=part.node
	roots-=int(part.count);remove_child(node);node.queue_free();cells.erase(key);retires+=1

func _center(key:Vector2i)->Vector2:
	return (Vector2(key)+Vector2(.5,.5))*CELL

func _add(key:Vector2i)->void:
	if not base_owner.cells.has(key):return
	if cells.size()>=MAX_CELLS:refused+=1;return
	var parent_cell:Dictionary=base_owner.cells[key]
	var parent_positions:PackedVector3Array=parent_cell.get("interstitial_base_roots",PackedVector3Array())
	if parent_positions.size()!=int(parent_cell.count) or parent_positions.is_empty():
		source_errors+=1;return
	var planned:=nested_candidates(key,parent_positions)
	if planned.size()>MAX_ROOTS_PER_CELL or planned.size()>parent_positions.size()*3:
		source_errors+=1;return
	var data:Array[Dictionary]=[]
	for item in planned:
		var p:Vector2=item.point
		# Same strict original terrain and complementary source dominance,
		# never fill lake, clearing, unqualified/mixed/bare habitat.
		if not base_owner._complementary_source_site(p):continue
		var h:float=base_owner.world.surface_fx_height(p.x,p.y)
		if not is_finite(h):continue
		data.append({"root":Vector3(p.x,h-.006,p.y),"custom":item.custom,"parent":item.parent,"slot":item.slot,"quadrant":item.quadrant})
	if data.is_empty():
		empty_cells[key]=true;return
	if roots+data.size()>MAX_ROOTS:
		refused+=1;return
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_custom_data=true;mm.mesh=mesh;mm.instance_count=data.size()
	var origin:=Vector3(float(key.x)*CELL,0.,float(key.y)*CELL)
	var bounds:=AABB()
	var digest:=HashingContext.new();digest.start(HashingContext.HASH_SHA256)
	for i in data.size():
		var p:Vector3=data[i].root
		mm.set_instance_transform(i,Transform3D(Basis.IDENTITY,p-origin))
		mm.set_instance_custom_data(i,data[i].custom)
		var b:=AABB(p-origin,Vector3.ZERO)
		bounds=b if i==0 else bounds.merge(b)
		digest.update(var_to_bytes(data[i]))
	# Conservative actual world gust/bend envelope, same existing source.
	mm.custom_aabb=bounds.grow(.35)
	var node:=MultiMeshInstance3D.new()
	node.name="SwardInterstitial_%d_%d"%[key.x,key.y]
	node.multimesh=mm;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node);node.position=origin
	cells[key]={"node":node,"count":data.size(),"root_sha":digest.finish().hex_encode(),"parent_sha":parent_cell.root_sha,"parent_count":parent_positions.size(),"planned":planned.size()}
	roots+=data.size();peak_roots=maxi(peak_roots,roots);builds+=1

func sync(eye:Vector3)->void:
	var focus:=Vector2(eye.x,eye.z)
	if last_focus.is_finite() and focus.distance_to(last_focus)<.35:return
	last_focus=focus
	for key_variant in cells.keys():
		var key:Vector2i=key_variant
		if not base_owner.cells.has(key) or _center(key).distance_to(focus)>RETIRE_M:drop_parent_cell(key)
	for key_variant in empty_cells.keys():
		var key:Vector2i=key_variant
		if not base_owner.cells.has(key) or _center(key).distance_to(focus)>RETIRE_M:empty_cells.erase(key)
	var wanted:Array[Vector2i]=[]
	for key_variant in base_owner.cells:
		var key:Vector2i=key_variant
		if _center(key).distance_to(focus)<=LOAD_M and not cells.has(key) and not empty_cells.has(key):wanted.append(key)
	wanted.sort_custom(func(a,b):return _center(a).distance_squared_to(focus)<_center(b).distance_squared_to(focus))
	for key in wanted:_add(key)

func step(eye:Vector3)->void:
	material.set_shader_parameter("sward_eye",eye)
	material.set_shader_parameter("sward_clock",base_owner.clock)
	material.set_shader_parameter("trail_now",base_owner.trail.now)
	material.set_shader_parameter("tread_pages",base_owner.trail.uploaded_metadata)
	sync(eye)

func snapshot()->Dictionary:
	var hashes:Dictionary={}
	var parents:Dictionary={}
	for key in cells:
		hashes[str(key)]=cells[key].root_sha
		parents[str(key)]=cells[key].parent_sha
	return {"active":true,"resident_cells":cells.size(),"roots":roots,"peak_roots":peak_roots,"leaves":roots*3,"triangles":roots*TRIANGLES_PER_ROOT,"max_roots":MAX_ROOTS,"max_cells":MAX_CELLS,"max_triangles":MAX_TRIANGLES,"builds":builds,"retires":retires,"refused":refused,"source_errors":source_errors,"fade_m":[FADE_START_M,FADE_END_M],"load_m":LOAD_M,"retire_m":RETIRE_M,"root_hashes":hashes,"parent_root_hashes":parents,"actual_shared_source":actual_shared_source()}
