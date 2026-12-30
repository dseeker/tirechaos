class_name IrishSligoNativeGrid
extends RefCounted
## Exact official 2017 GSI source posts and 2018 National Land Cover.
## Independent recordless native review only; never substituted for normal Irish terrain.
const ROOT:="res://assets/elevation/irish_sligo_native"
const MANIFEST_SHA:="b155ead3d175a2033d6327279b8e38acf4b7418c5279e89734d16df9769abf15"
const HEIGHT_SHA:="012e1a15618ad1b0d5cf65cd19c2140d63f7b6c4e7e36689a3c560bfe67ba8cb"
const CLASS_SHA:="b20f4bd072c5c485f4eb7b76ccc5516dde21ab7aba9e9fc522d29e9c56ce00fb"
const WIDTH:=2241
const HEIGHT:=4641
const TILE:=160
const POSTS:=161
const TX:=14
const TY:=29
const SX:=0.9999891098139183
const SZ:=1.0000114147635402
const LAUNCH_I:=740
const LAUNCH_J:=2940
const MAX_SHARD:=614400
const MAX_SHARDS_IN_MEMORY:=4
const MAX_TILES_IN_MEMORY:=25
var loaded:=false
var fault:=""
var pack_root:=""
var manifest:Dictionary={}
var x_posts:PackedFloat32Array
var z_posts:PackedFloat32Array
var tile_cache:Dictionary={}
var tile_lru:Array[Vector2i]=[]
var shard_cache:Dictionary={}
var shard_lru:Array[int]=[]
var peak_tiles:=0
var peak_shards:=0
var verified_tiles:=0

static func supported()->bool:
	return not OS.has_feature("web") and not OS.has_feature("mobile") and OS.get_name() in ["Windows","macOS","Linux"]
static func requested()->bool:
	var args:=OS.get_cmdline_user_args()
	return supported() and "--irish-sligo-native-free-review" in args and not "--no-irish-sligo-native-free-review" in args
static func _sha(bytes:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(bytes);return h.finish().hex_encode()
static func _hash_shape(value:Variant)->bool:
	return value is String and value.length()==64 and value.is_valid_hex_number(false)
# JSON numbers are float Variants in Godot even for integral tokens.
# Compare the exact finite numeric value, not Array Variant type equality
# or an implicit truncating cast. This pack's metadata is also SHA-pinned.
static func _integer_number(value:Variant)->bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)==floor(float(value))
static func _exact_integer(value:Variant,expected:int)->bool:
	return _integer_number(value) and float(value)==float(expected)
static func _exact_pair(value:Variant,x:int,y:int)->bool:
	return value is Array and value.size()==2 and _exact_integer(value[0],x) and _exact_integer(value[1],y)
func _fail(reason:String)->bool:
	fault=reason;loaded=false;return false

func configure(recordless_free:bool,source_path:String=ROOT)->bool:
	loaded=false;fault="";manifest.clear();tile_cache.clear();tile_lru.clear();shard_cache.clear();shard_lru.clear()
	peak_tiles=0;peak_shards=0;verified_tiles=0
	if not recordless_free or not requested():return _fail("native recordless Sligo explicit review required")
	pack_root=source_path
	var raw:=FileAccess.get_file_as_bytes(pack_root.path_join("manifest.json"))
	if raw.is_empty() or _sha(raw)!=MANIFEST_SHA:return _fail("exact official source-pack manifest unavailable")
	var p:Variant=JSON.parse_string(raw.get_string_from_utf8())
	if not p is Dictionary:return _fail("invalid native source manifest")
	manifest=p
	var g:Dictionary=p.get("native_grid",{})
	if p.get("schema","")!="irish_sligo_gsi_native_v1" or not _exact_integer(p.get("epsg",null),2157) or not p.get("recordless_native_only",false) or not p.get("verified_round_trip_shared_endpoints",false):return _fail("source pack identity")
	if not _exact_pair(g.get("posts",null),WIDTH,HEIGHT) or not _exact_pair(g.get("tiles",null),TX,TY) or not _exact_integer(g.get("tile_intervals",null),TILE) or g.get("height_unique_grid_sha256","")!=HEIGHT_SHA or g.get("landcover_unique_grid_sha256","")!=CLASS_SHA or not g.get("all_finite_no_nodata",false):return _fail("exact native lattice dimensions/hash")
	var shards:Array=p.get("shards",[]);var tiles:Array=p.get("tiles",[])
	if shards.size()!=31 or tiles.size()!=TX*TY:return _fail("exact tile/shard count")
	var cursor:PackedInt32Array=PackedInt32Array();cursor.resize(shards.size())
	for i in shards.size():
		var s:Dictionary=shards[i]
		if s.get("file","")!="sligo-native-%03d.bin"%i or not _integer_number(s.get("bytes",null)) or int(s.get("bytes",0))<=0 or int(s.get("bytes",0))>MAX_SHARD or not _hash_shape(s.get("sha256",null)):return _fail("bounded exact shard metadata")
	for i in tiles.size():
		var t:Dictionary=tiles[i]
		if not _exact_integer(t.get("tx",null),i%TX) or not _exact_integer(t.get("ty",null),floori(float(i)/TX)):return _fail("ordered exact native tile keys")
		for kind in ["height","landcover"]:
			var q:Dictionary=t.get(kind,{})
			if not _integer_number(q.get("shard",null)) or not _integer_number(q.get("offset",null)) or not _integer_number(q.get("compressed_bytes",null)):return _fail("exact numeric source chunk range")
			var sid:=int(q.get("shard",-1));var offset:=int(q.get("offset",-1));var n:=int(q.get("compressed_bytes",0));var expected:=POSTS*POSTS*(4 if kind=="height" else 1)
			if sid<0 or sid>=shards.size() or offset!=cursor[sid] or n<=0 or offset+n>int(shards[sid].bytes) or not _exact_integer(q.get("raw_bytes",null),expected) or not _hash_shape(q.get("raw_sha256",null)) or not _hash_shape(q.get("compressed_sha256",null)):return _fail("exact contiguous bounded native tile range")
			cursor[sid]+=n
	for i in shards.size():
		if cursor[i]!=int(shards[i].bytes):return _fail("all native shard bytes accounted")
	# Absolute affine source lattice expressed once as real Godot float32
	# vertices. All tiles share these exact post coordinates, no cumulative
	# per-tile origin rounding or invented metre-grid resample.
	x_posts.resize(WIDTH);z_posts.resize(HEIGHT)
	for i in WIDTH:x_posts[i]=-12.0+float(i-LAUNCH_I)*SX
	for j in HEIGHT:z_posts[j]=float(j-LAUNCH_J)*SZ
	loaded=true
	var launch_value:=post(LAUNCH_I,LAUNCH_J)
	if not loaded or launch_value!=209.63999938964844 or class_post(LAUNCH_I,LAUNCH_J)!=13:return _fail("exact native launch post/class")
	return loaded

func _shard(id:int)->PackedByteArray:
	if not loaded:return PackedByteArray()
	if shard_cache.has(id):
		shard_lru.erase(id);shard_lru.append(id);return shard_cache[id]
	var s:Dictionary=manifest.shards[id]
	var raw:=FileAccess.get_file_as_bytes(pack_root.path_join(String(s.file)))
	if raw.size()!=int(s.bytes) or _sha(raw)!=s.sha256:
		_fail("native source shard mismatch: "+str(id));return PackedByteArray()
	while shard_lru.size()>=MAX_SHARDS_IN_MEMORY:shard_cache.erase(shard_lru.pop_front())
	shard_cache[id]=raw;shard_lru.append(id);peak_shards=maxi(peak_shards,shard_lru.size())
	return raw

func _chunk(q:Dictionary)->PackedByteArray:
	var raw:=_shard(int(q.shard))
	if not loaded:return PackedByteArray()
	var comp:=raw.slice(int(q.offset),int(q.offset)+int(q.compressed_bytes))
	if comp.size()!=int(q.compressed_bytes) or _sha(comp)!=q.compressed_sha256:
		_fail("native compressed tile chunk mismatch");return PackedByteArray()
	var unpacked:=comp.decompress(int(q.raw_bytes),FileAccess.COMPRESSION_DEFLATE)
	if unpacked.size()!=int(q.raw_bytes) or _sha(unpacked)!=q.raw_sha256:
		_fail("native lossless tile chunk mismatch");return PackedByteArray()
	return unpacked

func has_key(k:Vector2i)->bool:return k.x>=0 and k.x<TX and k.y>=0 and k.y<TY
func tile(k:Vector2i)->Dictionary:
	if not loaded or not has_key(k):return {}
	if tile_cache.has(k):
		tile_lru.erase(k);tile_lru.append(k);return tile_cache[k]
	var t:Dictionary=manifest.tiles[k.y*TX+k.x]
	var height_bytes:=_chunk(t.height);var classes:=_chunk(t.landcover)
	if not loaded:return {}
	var heights:=height_bytes.to_float32_array()
	if heights.size()!=POSTS*POSTS or classes.size()!=POSTS*POSTS:
		_fail("native tile dimensions");return {}
	for i in heights.size():
		if not is_finite(heights[i]) or heights[i]<60.0 or heights[i]>225.0 or int(classes[i])<1 or int(classes[i])>22:
			_fail("native tile invalid source post");return {}
	var item:Dictionary={"height":heights,"class":classes}
	while tile_lru.size()>=MAX_TILES_IN_MEMORY:tile_cache.erase(tile_lru.pop_front())
	tile_cache[k]=item;tile_lru.append(k);peak_tiles=maxi(peak_tiles,tile_lru.size());verified_tiles+=1
	return item

func _post_key(i:int,j:int)->Vector2i:
	return Vector2i(mini(TX-1,floori(float(i)/TILE)),mini(TY-1,floori(float(j)/TILE)))
func _post_index(i:int,j:int,k:Vector2i)->int:return (j-k.y*TILE)*POSTS+i-k.x*TILE
func post(i:int,j:int)->float:
	if not loaded or i<0 or j<0 or i>=WIDTH or j>=HEIGHT:return NAN
	var k:=_post_key(i,j);var t:=tile(k)
	return NAN if t.is_empty() else float(t.height[_post_index(i,j,k)])
func class_post(i:int,j:int)->int:
	if not loaded or i<0 or j<0 or i>=WIDTH or j>=HEIGHT:return 0
	var k:=_post_key(i,j);var t:=tile(k)
	return 0 if t.is_empty() else int(t["class"][_post_index(i,j,k)])
func position_at_post(i:int,j:int)->Vector3:
	if not loaded or i<0 or j<0 or i>=WIDTH or j>=HEIGHT:return Vector3(NAN,NAN,NAN)
	return Vector3(x_posts[i],post(i,j),z_posts[j])
func normal_at_post(i:int,j:int)->Vector3:
	var l:=maxi(0,i-1);var r:=mini(WIDTH-1,i+1);var n:=maxi(0,j-1);var s:=mini(HEIGHT-1,j+1)
	var dx:float=(post(r,j)-post(l,j))/float(x_posts[r]-x_posts[l])
	var dz:float=(post(i,s)-post(i,n))/float(z_posts[s]-z_posts[n])
	return Vector3(-dx,1.0,-dz).normalized()

func contains_world(x:float,z:float)->bool:
	return loaded and is_finite(x) and is_finite(z) and x>=x_posts[0] and x<=x_posts[WIDTH-1] and z>=z_posts[0] and z<=z_posts[HEIGHT-1]
func _cell(v:float,axis:PackedFloat32Array,guess:int)->int:
	var i:=clampi(guess,0,axis.size()-2)
	while i>0 and v<axis[i]:i-=1
	while i<axis.size()-2 and v>axis[i+1]:i+=1
	return i
func cell_at(x:float,z:float)->Vector2i:
	if not contains_world(x,z):return Vector2i(-1,-1)
	return Vector2i(_cell(x,x_posts,floori((x+12.0)/SX+LAUNCH_I)),_cell(z,z_posts,floori(z/SZ+LAUNCH_J)))
func key_at(x:float,z:float)->Vector2i:
	var q:=cell_at(x,z)
	return Vector2i(-1,-1) if q.x<0 else Vector2i(floori(float(q.x)/TILE),floori(float(q.y)/TILE))
func height_at(x:float,z:float)->float:
	var q:=cell_at(x,z)
	if q.x<0:return NAN
	var u:float=(x-x_posts[q.x])/(x_posts[q.x+1]-x_posts[q.x])
	var v:float=(z-z_posts[q.y])/(z_posts[q.y+1]-z_posts[q.y])
	var a:=post(q.x,q.y);var b:=post(q.x+1,q.y);var c:=post(q.x,q.y+1);var d:=post(q.x+1,q.y+1)
	if u+v<=1.0:return a+(b-a)*u+(c-a)*v
	return d+(c-d)*(1.0-u)+(b-d)*(1.0-v)
func class_at(x:float,z:float)->int:
	var q:=cell_at(x,z)
	if q.x<0:return 0
	var i:=q.x+int(x-x_posts[q.x]>x_posts[q.x+1]-x)
	var j:=q.y+int(z-z_posts[q.y]>z_posts[q.y+1]-z)
	return class_post(i,j)
func bounds()->Rect2:
	if not loaded:return Rect2()
	return Rect2(Vector2(x_posts[0],z_posts[0]),Vector2(x_posts[WIDTH-1]-x_posts[0],z_posts[HEIGHT-1]-z_posts[0]))
func receipt()->Dictionary:
	return {"loaded":loaded,"fault":fault,"manifest_sha":MANIFEST_SHA,"source_height_sha":HEIGHT_SHA,"source_class_sha":CLASS_SHA,"verified_tile_loads":verified_tiles,"peak_tiles":peak_tiles,"peak_shards":peak_shards,"recordless_native_only":true,"playable_qualified":false}
