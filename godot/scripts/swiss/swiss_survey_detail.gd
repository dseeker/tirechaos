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

func micro_at(p:Vector2)->Vector2i:
	var q:Vector2=(p-ORIGIN)/MICRO_M
	return Vector2i(floori(q.x),floori(q.y))
func micro_origin(key:Vector2i)->Vector2:return ORIGIN+Vector2(key)*MICRO_M
func chunk_at(micro:Vector2i)->Vector2i:return Vector2i(floori(micro.x/4.0),floori(micro.y/4.0))
func _path(k:Vector2i)->String:return FOLDER+"detail_%02d_%02d.bin"%[k.x,k.y]
func has_chunk(k:Vector2i)->bool:
	for key in active:
		if chunk_at(key)==k:return true
	return false
func _has_source(micro:Vector2i)->bool:
	return micro.x>=0 and micro.x<64 and micro.y>=0 and micro.y<64 and FileAccess.file_exists(_path(chunk_at(micro)))
func _load(k:Vector2i)->bool:
	if cache.has(k):return true
	var packed:=FileAccess.get_file_as_bytes(_path(k));var data:=packed.decompress(PACKED_BYTES,FileAccess.COMPRESSION_DEFLATE)
	if data.size()!=PACKED_BYTES:
		push_error("Survey detail decode failed: "+str(k));return false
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
			probe_data=FileAccess.get_file_as_bytes(_path(k)).decompress(PACKED_BYTES,FileAccess.COMPRESSION_DEFLATE);probe_tile=k
		data=probe_data
	if data.size()!=PACKED_BYTES:return 0.0
	var g:Vector2=(p-ORIGIN-Vector2(k)*TILE_M)/SOURCE_STEP
	var x:=clampi(roundi(g.x),0,TILE_POSTS-1);var z:=clampi(roundi(g.y),0,TILE_POSTS-1)
	return float(data.decode_s16((z*TILE_POSTS+x)*2))*.01*strength
func snapshot()->Dictionary:
	return {"active_microtiles":active.size(),"cached_source_tiles":cache.size(),"peak_active":peak_active,"peak_cache":peak_cache,"total_source_loads":total_loads,"physical_micro_spacing_m":2,"base_post_spacing_m":10,"microtile_extent_m":160,"max_extra_triangles":active.size()*12800}
