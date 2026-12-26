class_name SwissSurveyDetail
extends RefCounted
## Verified native2m source detail archive. Residuals are stored against the
## established actual 10m triangles, but decode genuine source 2m posts.
## Dynamic physical coverage follows only the subject, never a camera or aim.
const ORIGIN:=Vector2(-4960,-5280)
const MICRO_M:=160.0
const TILE_M:=640.0
const SOURCE_STEP:=2.0
const TILE_POSTS:=321
const PACKED_BYTES:=TILE_POSTS*TILE_POSTS*2
const FOLDER:="res://assets/elevation/swiss/detail/"
const FULL_FOLDER:="res://assets/elevation/swiss/detail_full/"
const FULL_MANIFEST:=FULL_FOLDER+"manifest.json"
const FULL_MANIFEST_SHA:="2b6fef5f1e800f2f99a6f614b16b9b5abb383387e2cd3c74b930f82c965e36e3"
const FULL_SOURCE_SHA:="047b07dcf11e3d859cc2843fbbfc9f0e69b4ea0aecbc72a8796c4572e008cdb8"
const FULL_BASE_SHA:="25db3d3b378398beb2842ce84d2d422135db7d5030c640b4943791522449e96b"
var full_coverage_requested:=false
var full_coverage_enabled:=false
const BOUNDARY_FEATHER:=8.0
var active:Dictionary={}
var cache:Dictionary={}
var center:=Vector2i(-999,-999)
var predicted:=Vector2i(-999,-999)
var total_loads:=0
var peak_active:=0
var peak_cache:=0
var probe_tile:=Vector2i(-999,-999)
var probe_data:=PackedByteArray()
var rejected_chunks:Dictionary={}

func micro_at(p:Vector2)->Vector2i:
	var q:Vector2=(p-ORIGIN)/MICRO_M
	return Vector2i(floori(q.x),floori(q.y))
func micro_origin(key:Vector2i)->Vector2:return ORIGIN+Vector2(key)*MICRO_M
func chunk_at(micro:Vector2i)->Vector2i:return Vector2i(floori(micro.x/4.0),floori(micro.y/4.0))
func configure_full_coverage(requested:bool)->bool:
	# Configure only before streaming begins; never change a live collider
	# set or source underneath an existing tire. Web always uses the pilot.
	if not active.is_empty() or not cache.is_empty():return full_coverage_enabled
	full_coverage_requested=requested
	full_coverage_enabled=false
	if not requested or OS.has_feature("web") or not FileAccess.file_exists(FULL_MANIFEST):return false
	if FileAccess.get_sha256(FULL_MANIFEST)!=FULL_MANIFEST_SHA:return false
	var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(FULL_MANIFEST))
	if not parsed is Dictionary:return false
	var manifest:Dictionary=parsed
	if not bool(manifest.get("complete",false)) or int(manifest.get("chunk_count",0))!=256 or int(manifest.get("pilot_chunk_count",0))!=42 or int(manifest.get("full_chunk_count",0))!=214:return false
	if int(manifest.get("shared_boundaries_verified",0))!=480 or int(manifest.get("shared_boundary_error_cm",-1))!=0:return false
	if str(manifest.get("source_manifest_sha256",""))!=FULL_SOURCE_SHA or str(manifest.get("base_10m_raw_sha256",""))!=FULL_BASE_SHA:return false
	# Verify every packed source entry against the exact pinned manifest,
	# before claiming complete coverage. This reads ~30MB once per opt-in
	# world, never fetches remotely, and catches incomplete/corrupt PCK data.
	var pilot_count:=0;var full_count:=0
	for row:Dictionary in manifest.chunks:
		var name:String=row.file
		var path:String=FOLDER+name if row.location=="pilot" else FULL_FOLDER+name
		if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=str(row.packed_sha256):return false
		if row.location=="pilot":pilot_count+=1
		else:full_count+=1
	if pilot_count!=42 or full_count!=214:return false
	full_coverage_enabled=true
	return true

func _path(k:Vector2i)->String:
	var name:="detail_%02d_%02d.bin"%[k.x,k.y]
	var pilot:=FOLDER+name
	if full_coverage_enabled and not FileAccess.file_exists(pilot):return FULL_FOLDER+name
	return pilot
func has_chunk(k:Vector2i)->bool:
	for key in active:
		if chunk_at(key)==k:return true
	return false
func _has_source(micro:Vector2i)->bool:
	return micro.x>=0 and micro.x<64 and micro.y>=0 and micro.y<64 and not rejected_chunks.has(chunk_at(micro)) and FileAccess.file_exists(_path(chunk_at(micro)))
func _reject(k:Vector2i,status:String)->void:
	if rejected_chunks.has(k):return
	rejected_chunks[k]=status
	if status.begins_with("corrupt"):push_warning("Swiss survey source rejected "+str(k)+": "+status)
func _read_optional(k:Vector2i)->PackedByteArray:
	var path:=_path(k)
	if not FileAccess.file_exists(path):
		_reject(k,"unavailable");return PackedByteArray()
	var packed:=FileAccess.get_file_as_bytes(path)
	if packed.is_empty():
		_reject(k,"corrupt_empty");return PackedByteArray()
	var data:=packed.decompress(PACKED_BYTES,FileAccess.COMPRESSION_DEFLATE)
	if data.size()!=PACKED_BYTES:
		_reject(k,"corrupt_decode");return PackedByteArray()
	return data
func _load(k:Vector2i)->bool:
	if cache.has(k):return true
	if rejected_chunks.has(k):return false
	var data:=_read_optional(k)
	if data.size()!=PACKED_BYTES:return false
	cache[k]=data;total_loads+=1;return true
# Actual 3x3 160m microtile ring plus one predictive tile. At 2m this
# bounds extra triangles to 128,000, not 1.8 million in nine640m tiles.
func update(p:Vector3,v:Vector3)->Array[Vector2i]:
	var c:=micro_at(Vector2(p.x,p.z));var ahead:=micro_at(Vector2(p.x+v.x*1.5,p.z+v.z*1.5))
	var changed:Array[Vector2i]=[]
	if c==center and ahead==predicted:return changed
	center=c;predicted=ahead
	var wanted:Dictionary={};var needed:Dictionary={}
	for dz in range(-1,2):
		for dx in range(-1,2):
			var k:=c+Vector2i(dx,dz)
			if _has_source(k):wanted[k]=true
	if _has_source(ahead):wanted[ahead]=true
	for k in wanted.keys():
		var tile:=chunk_at(k)
		if _load(tile):needed[tile]=true
		else:wanted.erase(k)
	for k in active:
		if not wanted.has(k):changed.append(k)
	for k in wanted:
		if not active.has(k):changed.append(k)
	active=wanted
	for k in cache.keys():
		if not needed.has(k):cache.erase(k)
	peak_active=maxi(peak_active,active.size());peak_cache=maxi(peak_cache,cache.size());return changed
func weight(p:Vector2,micro:Vector2i)->float:
	var q:=p-micro_origin(micro)
	var edge:=minf(minf(q.x,MICRO_M-q.x),minf(q.y,MICRO_M-q.y))
	return smoothstep(0.0,BOUNDARY_FEATHER,edge)
func residual(p:Vector2,micro:Vector2i)->float:
	var strength:=weight(p,micro)
	if strength<=0:return 0.0
	var k:=chunk_at(micro)
	if not cache.has(k):return 0.0
	var g:Vector2=(p-ORIGIN-Vector2(k)*TILE_M)/SOURCE_STEP
	var x:=clampi(roundi(g.x),0,TILE_POSTS-1);var z:=clampi(roundi(g.y),0,TILE_POSTS-1)
	var data:PackedByteArray=cache[k]
	return float(data.decode_s16((z*TILE_POSTS+x)*2))*.01*strength
# One independent bounded probe tile for fixed structure foundations.
# It never changes active physical tiles or the collision streaming cache.
func probe_residual(p:Vector2,micro:Vector2i)->float:
	var strength:=weight(p,micro)
	if strength<=0 or not _has_source(micro):return 0.0
	var k:=chunk_at(micro);var data:PackedByteArray
	if cache.has(k):data=cache[k]
	else:
		if probe_tile!=k:
			probe_data=_read_optional(k);probe_tile=k
		data=probe_data
	if data.size()!=PACKED_BYTES:return 0.0
	var g:Vector2=(p-ORIGIN-Vector2(k)*TILE_M)/SOURCE_STEP
	var x:=clampi(roundi(g.x),0,TILE_POSTS-1);var z:=clampi(roundi(g.y),0,TILE_POSTS-1)
	return float(data.decode_s16((z*TILE_POSTS+x)*2))*.01*strength
func snapshot()->Dictionary:
	return {"active_microtiles":active.size(),"cached_source_tiles":cache.size(),"peak_active":peak_active,"peak_cache":peak_cache,"total_source_loads":total_loads,"physical_micro_spacing_m":2,"base_post_spacing_m":10,"microtile_extent_m":160,"max_extra_triangles":active.size()*12800,"full_coverage_requested":full_coverage_requested,"full_coverage_enabled":full_coverage_enabled}
