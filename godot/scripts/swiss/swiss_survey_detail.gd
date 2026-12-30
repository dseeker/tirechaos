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

# Separate explicit native desktop geographic source-review archive.
# Default/negative/Web/mobile retain the exact released 42 pilot files.
const COMPLETE_FOLDER:="res://assets/elevation/swiss/detail_complete/"
const COMPLETE_MANIFEST:=COMPLETE_FOLDER+"manifest.json"
const COMPLETE_MANIFEST_SHA:="dbc03dd5e6387efba6578b5549443cd5d0597884458f20528f65a8616ad60c46"
const COMPLETE_FLAG:="--swiss-survey-complete-detail-review"
const COMPLETE_NEGATIVE:="--no-swiss-survey-complete-detail-review"
var complete_requested:=false
var complete_archive_active:=false
var complete_status:="not requested"
var complete_chunks:Dictionary={}
var complete_failed_chunks:Dictionary={}
static func complete_policy(args:PackedStringArray,web:bool,mobile:bool)->bool:
	return not web and not mobile and COMPLETE_FLAG in args and COMPLETE_NEGATIVE not in args
func _init()->void:
	complete_requested=complete_policy(OS.get_cmdline_user_args(),OS.has_feature("web"),OS.has_feature("mobile"))
	if complete_requested:_qualify_complete_archive()
func _qualify_complete_archive()->void:
	# Fail closed before exposing any new physical source. Actual content is
	# verified per chunk on load, so no additional giant memory residency.
	complete_status="exact complete source archive unavailable"
	if not FileAccess.file_exists(COMPLETE_MANIFEST) or FileAccess.get_sha256(COMPLETE_MANIFEST)!=COMPLETE_MANIFEST_SHA:return
	var m:Variant=JSON.parse_string(FileAccess.get_file_as_string(COMPLETE_MANIFEST))
	if not m is Dictionary or int(m.get("coverage_chunks",0))!=256 or int(m.get("original_pilot_chunks",0))!=42 or int(m.get("optional_new_chunks",0))!=214 or m.get("source_manifest_sha256","")!="047b07dcf11e3d859cc2843fbbfc9f0e69b4ea0aecbc72a8796c4572e008cdb8" or m.get("original_10m_raw_sha256","")!="25db3d3b378398beb2842ce84d2d422135db7d5030c640b4943791522449e96b":return
	var rows:Variant=m.get("chunks")
	if not rows is Array or rows.size()!=256:return
	var map:Dictionary={};var pilot_count:=0;var new_count:=0
	for q in rows:
		if not q is Dictionary or not q.get("key") is Array or q.key.size()!=2:return
		var k:=Vector2i(q.key[0],q.key[1])
		if k.x<0 or k.x>=16 or k.y<0 or k.y>=16 or map.has(k):return
		var file:="detail_%02d_%02d.bin"%[k.x,k.y]
		var original:=k.x>=4 and k.x<=10 and k.y>=6 and k.y<=11
		if q.get("file","")!=file or q.get("location","")!=("original_pilot" if original else "optional_complete"):return
		var bytes:=int(q.get("packed_bytes",0))
		if bytes<=0 or bytes>PACKED_BYTES+1024 or String(q.get("packed_sha256","")).length()!=64 or String(q.get("raw_sha256","")).length()!=64:return
		var path:=(FOLDER if original else COMPLETE_FOLDER)+file
		var f:=FileAccess.open(path,FileAccess.READ)
		if f==null:return
		var size:=f.get_length();f.close()
		if size!=bytes:return
		map[k]=q
		if original:pilot_count+=1
		else:new_count+=1
	if map.size()!=256 or pilot_count!=42 or new_count!=214:return
	complete_chunks=map;complete_archive_active=true;complete_status="full named 256 source chunks present; bytes validated on each load"
func _hash(data:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(data);return h.finish().hex_encode()
func _decoded_source(k:Vector2i)->PackedByteArray:
	var packed:=FileAccess.get_file_as_bytes(_path(k))
	if complete_archive_active:
		var q:Dictionary=complete_chunks.get(k,{})
		if q.is_empty() or packed.size()!=int(q.packed_bytes) or _hash(packed)!=String(q.packed_sha256):
			complete_failed_chunks[k]="packed source checksum mismatch";return PackedByteArray()
	var raw:=packed.decompress(PACKED_BYTES,FileAccess.COMPRESSION_DEFLATE)
	if raw.size()!=PACKED_BYTES:
		if complete_archive_active:complete_failed_chunks[k]="decoded source size mismatch"
		return PackedByteArray()
	if complete_archive_active and _hash(raw)!=String(complete_chunks[k].raw_sha256):
		complete_failed_chunks[k]="decoded source checksum mismatch";return PackedByteArray()
	return raw

func micro_at(p:Vector2)->Vector2i:
	var q:Vector2=(p-ORIGIN)/MICRO_M
	return Vector2i(floori(q.x),floori(q.y))
func micro_origin(key:Vector2i)->Vector2:return ORIGIN+Vector2(key)*MICRO_M
func chunk_at(micro:Vector2i)->Vector2i:return Vector2i(floori(micro.x/4.0),floori(micro.y/4.0))
func _path(k:Vector2i)->String:
	if complete_archive_active and complete_chunks.has(k) and complete_chunks[k].location=="optional_complete":return COMPLETE_FOLDER+"detail_%02d_%02d.bin"%[k.x,k.y]
	return FOLDER+"detail_%02d_%02d.bin"%[k.x,k.y]
func has_chunk(k:Vector2i)->bool:
	for key in active:
		if chunk_at(key)==k:return true
	return false
func _has_source(micro:Vector2i)->bool:
	return micro.x>=0 and micro.x<64 and micro.y>=0 and micro.y<64 and FileAccess.file_exists(_path(chunk_at(micro)))
func _load(k:Vector2i)->bool:
	if cache.has(k):return true
	var data:=_decoded_source(k)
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
			probe_data=_decoded_source(k);probe_tile=k
		data=probe_data
	if data.size()!=PACKED_BYTES:return 0.0
	var g:Vector2=(p-ORIGIN-Vector2(k)*TILE_M)/SOURCE_STEP
	var x:=clampi(roundi(g.x),0,TILE_POSTS-1);var z:=clampi(roundi(g.y),0,TILE_POSTS-1)
	return float(data.decode_s16((z*TILE_POSTS+x)*2))*.01*strength
func snapshot()->Dictionary:
	var out:Dictionary={"active_microtiles":active.size(),"cached_source_tiles":cache.size(),"peak_active":peak_active,"peak_cache":peak_cache,"total_source_loads":total_loads,"physical_micro_spacing_m":2,"base_post_spacing_m":10,"microtile_extent_m":160,"max_extra_triangles":active.size()*12800}
	if complete_requested:
		out["complete_source_review"]={"archive_active":complete_archive_active,"source_chunks":complete_chunks.size(),"status":complete_status,"failed_source_chunks":complete_failed_chunks.size()}
	return out
