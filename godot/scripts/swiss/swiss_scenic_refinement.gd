extends Node3D
## Native opt-in visual outer ring from the actual same two pinned GLO30
## surface-model COGs, sampled at 40m instead of 160m. Never modifies the
## physical terrain or activates a source/collision tile. No artificial noise.
const DATA_PATH="res://assets/elevation/swiss/scenic_40m/swiss_scenic_40m.bin"
const MANIFEST_PATH="res://assets/elevation/swiss/scenic_40m/manifest.json"
const MANIFEST_SHA="e35f1ba3f3abe92984c4cd1877a700eeb350de2eae14cc01747f9296e5c4e5ca"
const PACKED_SHA="18d222b67f0e913695c496d15c4ce734a9aaacd397a888c944f05fb7aed9dcdb"
const SOURCE_SHA_1="6a7eccb6d198f01a1fdfcca0e1cef837ef294456fb7243ec4d0966e089b1e7fc"
const SOURCE_SHA_2="d24d707f394668ef429b28b22d1afc51f7ac5047293de177e46d9dc186c6b448"
const ORIGIN:=Vector2(-15200,-15520)
const LOW:=Vector2(-4960,-5280)
const HIGH:=Vector2(5280,4960)
const STEP:=40
const DIM:=769
const GRID:=768
const INNER_LO:=256
const INNER_HI:=512
const TILE:=64
const PATCH_BLEND:=160.
var ring:Node3D
var raw:=PackedFloat32Array()
var display:=PackedFloat32Array()
var data_ready:=false
var triangles:=0
var tile_count:=0
var fan_cells:=0
var exact_source_posts:=0
var transition_posts:=0
var max_source_error_m:=0.
var max_inner_seam_error_m:=0.
var max_exterior_seam_error_m:=0.
var elapsed_ms:=0.
var asset_sha:=""

func configure(source_ring:Node3D,render:bool)->bool:
	var start:=Time.get_ticks_usec()
	ring=source_ring
	if OS.has_feature("web") or not FileAccess.file_exists(DATA_PATH) or not FileAccess.file_exists(MANIFEST_PATH):return false
	if FileAccess.get_sha256(MANIFEST_PATH)!=MANIFEST_SHA:return false
	var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	if not parsed is Dictionary:return false
	var m:Dictionary=parsed
	if not bool(m.get("complete",false)) or int(m.get("sample_spacing_m",0))!=STEP or m.get("sample_dimensions",[])!=[float(DIM),float(DIM)] or m.get("origin_m",[])!=[ORIGIN.x,ORIGIN.y]:return false
	var sources:Array=m.get("source_cog",[])
	if sources.size()!=2 or sources[0].sha256!=SOURCE_SHA_1 or sources[1].sha256!=SOURCE_SHA_2:return false
	var packed:=FileAccess.get_file_as_bytes(DATA_PATH)
	asset_sha=FileAccess.get_sha256(DATA_PATH)
	if asset_sha!=PACKED_SHA or asset_sha!=str(m.get("packed_sha256","")) or packed.size()!=int(m.get("packed_bytes",0)) or packed.size()<28:return false
	if packed.slice(0,4).get_string_from_ascii()!="SW40" or packed.decode_u32(4)!=1 or packed.decode_s32(8)!=int(ORIGIN.x) or packed.decode_s32(12)!=int(ORIGIN.y) or packed.decode_u32(16)!=STEP or packed.decode_u32(20)!=DIM or packed.decode_u32(24)!=DIM:return false
	var bytes:=packed.slice(28).decompress(DIM*DIM*4,FileAccess.COMPRESSION_DEFLATE)
	if bytes.size()!=DIM*DIM*4:return false
	var ctx:=HashingContext.new();ctx.start(HashingContext.HASH_SHA256);ctx.update(bytes)
	if ctx.finish().hex_encode()!=str(m.get("raw_sha256","")):return false
	raw=bytes.to_float32_array()
	for h in raw:
		if not is_finite(h) or h< -1000. or h>5000.:return false
	display=raw.duplicate()
	# Only the exterior grid and exact inner edge need display correction.
	# Adjacent playable cells are never drawn by this class.
	for z in DIM:
		for x in DIM:
			if x>INNER_LO and x<INNER_HI and z>INNER_LO and z<INNER_HI:continue
			var k:=z*DIM+x;var p:=ORIGIN+Vector2(x,z)*STEP
			var nearest:=p.clamp(LOW,HIGH);var gap:=p.distance_to(nearest)
			var patch_gap:=_patch_gap(p)
			if patch_gap<=0. and not _patch_boundary(p):continue
			var h:float=raw[k]
			if gap<640.:
				var delta:float=ring.source.height(nearest.x,nearest.y)-raw_height(nearest)
				h+=delta*(1.-smoothstep(0.,640.,gap))
			if patch_gap<PATCH_BLEND:
				h=lerpf(ring.legacy_rendered_ground(p),h,smoothstep(0.,PATCH_BLEND,patch_gap))
			display[k]=h
			if gap>=640. and patch_gap>=PATCH_BLEND:
				exact_source_posts+=1;max_source_error_m=maxf(max_source_error_m,absf(float(display[k])-float(raw[k])))
			else:transition_posts+=1
	data_ready=true
	if render:_build_meshes()
	elapsed_ms=float(Time.get_ticks_usec()-start)/1000.
	print("ACTUAL SWISS SCENIC 40M ",JSON.stringify(snapshot()))
	return true
func _patch_gap(p:Vector2)->float:
	if not is_instance_valid(ring.exterior_patch) or not ring.exterior_patch.data_ready:return INF
	return p.distance_to(p.clamp(SwissExteriorSurveyPatch.ORIGIN,SwissExteriorSurveyPatch.END))
func _patch_boundary(p:Vector2)->bool:
	if not is_instance_valid(ring.exterior_patch) or not ring.exterior_patch.data_ready:return false
	return ring.exterior_patch.contains(p) and ring.exterior_patch.edge_distance(p)<.001
func _inner_boundary(p:Vector2)->bool:
	return p.x>=LOW.x and p.x<=HIGH.x and p.y>=LOW.y and p.y<=HIGH.y and (is_equal_approx(p.x,LOW.x) or is_equal_approx(p.x,HIGH.x) or is_equal_approx(p.y,LOW.y) or is_equal_approx(p.y,HIGH.y))
func _sample(grid:PackedFloat32Array,p:Vector2)->float:
	var uv:Vector2=(p-ORIGIN)/STEP
	var x:=clampi(floori(uv.x),0,DIM-2);var z:=clampi(floori(uv.y),0,DIM-2)
	var u:=clampf(uv.x-x,0.,1.);var v:=clampf(uv.y-z,0.,1.)
	var k:=z*DIM+x;var a:=grid[k];var b:=grid[k+1];var c:=grid[k+DIM];var d:=grid[k+DIM+1]
	return a+(b-a)*u+(c-a)*v if u+v<=1. else d+(c-d)*(1.-u)+(b-d)*(1.-v)
func raw_height(p:Vector2)->float:return _sample(raw,p)
func _vertex_height(p:Vector2)->float:
	if _inner_boundary(p):return ring.source.height(p.x,p.y)
	if _patch_boundary(p):return ring.legacy_rendered_ground(p)
	return _sample(display,p)
func _normal_at(p:Vector2)->Vector3:
	if _inner_boundary(p):return ring.source.normal_at(p.x,p.y)
	if _patch_boundary(p):return ring.legacy_rendered_normal(p)
	return Vector3(_vertex_height(p-Vector2(STEP,0))-_vertex_height(p+Vector2(STEP,0)),2.*STEP,_vertex_height(p-Vector2(0,STEP))-_vertex_height(p+Vector2(0,STEP))).normalized()
func _inside_cell(x:int,z:int)->bool:return x>=INNER_LO and x<INNER_HI and z>=INNER_LO and z<INNER_HI
func _replaced(p:Vector2)->bool:return is_instance_valid(ring.exterior_patch) and ring.exterior_patch.data_ready and ring.exterior_patch.contains_cell(p)
func _steps(p:Vector2)->Vector4i:
	# top, right, bottom, left. True existing inner and exterior boundaries
	# remain every 10m, whereas regular exterior cells use 40m source posts.
	var top:=10 if is_equal_approx(p.y,HIGH.y) and p.x>=LOW.x and p.x<HIGH.x else STEP
	var right:=10 if is_equal_approx(p.x+STEP,LOW.x) and p.y>=LOW.y and p.y<HIGH.y else STEP
	var bottom:=10 if is_equal_approx(p.y+STEP,LOW.y) and p.x>=LOW.x and p.x<HIGH.x else STEP
	var left:=10 if is_equal_approx(p.x,HIGH.x) and p.y>=LOW.y and p.y<HIGH.y else STEP
	if is_instance_valid(ring.exterior_patch) and ring.exterior_patch.data_ready:
		var lo:=SwissExteriorSurveyPatch.ORIGIN;var hi:=SwissExteriorSurveyPatch.END
		if is_equal_approx(p.y,hi.y) and p.x>=lo.x and p.x<hi.x:top=10
		if is_equal_approx(p.x+STEP,lo.x) and p.y>=lo.y and p.y<hi.y:right=10
		if is_equal_approx(p.y+STEP,lo.y) and p.x>=lo.x and p.x<hi.x:bottom=10
		if is_equal_approx(p.x,hi.x) and p.y>=lo.y and p.y<hi.y:left=10
	return Vector4i(top,right,bottom,left)
func _edge_points(p:Vector2,steps:Vector4i)->Array[Vector2]:
	var points:Array[Vector2]=[]
	for u in range(0,STEP,steps.x):points.append(p+Vector2(u,0))
	for u in range(0,STEP,steps.y):points.append(p+Vector2(STEP,u))
	for u in range(0,STEP,steps.z):points.append(p+Vector2(STEP-u,STEP))
	for u in range(0,STEP,steps.w):points.append(p+Vector2(0,STEP-u))
	return points
func _fan_height(p:Vector2,origin:Vector2,steps:Vector4i)->float:
	var points:=_edge_points(origin,steps);var center:=origin+Vector2.ONE*STEP*.5
	for i in points.size():
		var b:=points[i];var c:=points[(i+1)%points.size()];var ab:=b-center;var ac:=c-center;var ap:=p-center
		var denom:=ab.cross(ac);var u:=ap.cross(ac)/denom;var v:=ab.cross(ap)/denom
		if u>=-.00001 and v>=-.00001 and u+v<=1.00001:return _vertex_height(center)*(1.-u-v)+_vertex_height(b)*u+_vertex_height(c)*v
	return _sample(display,p)
# Visual-only exact current mesh seating query for scenic architecture, not
# physical world height. The source ring keeps its original legacy function.
func rendered_ground(p:Vector2)->float:
	if _inner_boundary(p) or _patch_boundary(p):return _vertex_height(p)
	var q:=((p-ORIGIN)/STEP).floor().clamp(Vector2.ZERO,Vector2.ONE*(GRID-1));var origin:=ORIGIN+q*STEP;var steps:=_steps(origin)
	return _sample(display,p) if steps==Vector4i(STEP,STEP,STEP,STEP) else _fan_height(p,origin,steps)
func _append(v:PackedVector3Array,n:PackedVector3Array,p:Vector2)->void:
	var h:=_vertex_height(p)
	v.append(Vector3(p.x,h,p.y));n.append(_normal_at(p))
	if _inner_boundary(p):max_inner_seam_error_m=maxf(max_inner_seam_error_m,absf(h-ring.source.height(p.x,p.y)))
	if _patch_boundary(p):max_exterior_seam_error_m=maxf(max_exterior_seam_error_m,absf(h-ring.exterior_patch.height_at(p)))
func _build_meshes()->void:
	for tz in range(0,GRID,TILE):
		for tx in range(0,GRID,TILE):
			if _inside_cell(tx,tz):continue
			var v:=PackedVector3Array();var n:=PackedVector3Array();var indices:=PackedInt32Array()
			var side:=TILE+1
			for z in side:
				for x in side:_append(v,n,ORIGIN+Vector2(tx+x,tz+z)*STEP)
			for z in TILE:
				for x in TILE:
					var p:=ORIGIN+Vector2(tx+x,tz+z)*STEP
					if _replaced(p):continue
					var steps:=_steps(p)
					if steps==Vector4i(STEP,STEP,STEP,STEP):
						var k:=z*side+x;indices.append_array(PackedInt32Array([k,k+1,k+side,k+1,k+side+1,k+side]))
					else:
						var base:=v.size();var points:=_edge_points(p,steps);_append(v,n,p+Vector2.ONE*STEP*.5)
						for point in points:_append(v,n,point)
						for i in points.size():indices.append(base);indices.append(base+1+i);indices.append(base+1+(i+1)%points.size())
						fan_cells+=1
			if indices.is_empty():continue
			var arrays:=[];arrays.resize(Mesh.ARRAY_MAX);arrays[Mesh.ARRAY_VERTEX]=v;arrays[Mesh.ARRAY_NORMAL]=n;arrays[Mesh.ARRAY_INDEX]=indices
			var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			var instance:=MeshInstance3D.new();instance.name="Scenic40_%02d_%02d"%[tx/TILE,tz/TILE];instance.mesh=mesh;instance.material_override=ring.source.visual_material;instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(instance)
			triangles+=indices.size()/3;tile_count+=1
func snapshot()->Dictionary:
	return {"enabled":data_ready,"source_spacing_m":STEP,"source_posts":raw.size(),"packed_sha256":asset_sha,"exact_source_posts":exact_source_posts,"transition_posts":transition_posts,"max_core_source_error_m":max_source_error_m,"visual_triangles":triangles,"cullable_tiles":tile_count,"fan_cells":fan_cells,"max_inner_seam_error_m":max_inner_seam_error_m,"max_exterior_seam_error_m":max_exterior_seam_error_m,"build_ms":elapsed_ms,"collision_shapes":0}
