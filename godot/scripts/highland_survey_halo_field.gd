class_name HighlandSurveyHaloField
extends RefCounted
## Exact additional original 1m LiDAR posts and NoData; the central original
## source remains owned by HighlandSurveyField, with no overlapping overwrite.
const ROOT:="res://assets/elevation/highland_survey_halo/"
const SOURCE_NODATA:=-9999.
var manifest:Dictionary={}
var bands:Array[Dictionary]=[]
var origin:=Vector2.ZERO
var spacing:=.9999944
var status:="unloaded"
var posts:=0
var valid_posts:=0
func initialize(central_hash:String)->bool:
	var m:Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"manifest.json"))
	if not m is Dictionary or m.original_central_float32_sha256!=central_hash or int(m.grid_size)!=3981 or absf(float(m.spacing_m)-.9999944)>1.e-10:status="invalid exact halo manifest";return false
	manifest=m;origin=Vector2(m.source_world_origin_xz[0],m.source_world_origin_xz[1]);spacing=float(m.spacing_m)
	for row in m.bands:
		var r:Array=row.rect_posts_xzwh;var rect:=Rect2i(int(r[0]),int(r[1]),int(r[2]),int(r[3]))
		var path:=ROOT+str(row.name)+".bin";var count:=rect.size.x*rect.size.y
		var bytes_needed:=count*4+int(row.exceptions)*8
		if FileAccess.get_sha256(path)!=row.compressed_sha256:status="halo compressed checksum mismatch";return false
		var raw:=FileAccess.get_file_as_bytes(path).decompress(bytes_needed,FileAccess.COMPRESSION_DEFLATE)
		if raw.size()!=bytes_needed:status="halo source decompression mismatch";return false
		var pred:=raw.slice(0,count*4).to_int32_array();var exceptions:=raw.slice(count*4);raw.clear()
		var values:=PackedFloat32Array();values.resize(count)
		for z in rect.size.y:
			var left:=0;var upper_left:=0;var offset:=z*rect.size.x
			for x in rect.size.x:
				var i:=offset+x
				var above:=pred[i-rect.size.x] if z>0 else 0
				var value:=pred[i]+left+above-upper_left
				pred[i]=value;values[i]=float(value)/100.
				left=value;upper_left=above
		pred.clear()
		for i in range(0,exceptions.size(),8):
			var index:=exceptions.decode_u32(i)
			if index>=count:status="halo exceptional original index invalid";return false
			values[index]=exceptions.decode_float(i+4)
		exceptions.clear()
		var digest:=HashingContext.new();digest.start(HashingContext.HASH_SHA256);digest.update(values.to_byte_array())
		if digest.finish().hex_encode()!=row.exact_float32_sha256:status="halo original Float32 checksum mismatch";return false
		var valid:=0;var packed_mask:=PackedByteArray();packed_mask.resize(ceili(float(count)/8.))
		for i in count:
			if is_finite(values[i]) and values[i]!=SOURCE_NODATA:
				valid+=1;packed_mask[i>>3]=packed_mask[i>>3]|(1<<(i&7))
		var mh:=HashingContext.new();mh.start(HashingContext.HASH_SHA256);mh.update(packed_mask)
		if valid!=int(row.valid_posts) or mh.finish().hex_encode()!=row.valid_mask_sha256:status="halo original NoData mask mismatch";return false
		bands.append({"rect":rect,"values":values})
		posts+=count;valid_posts+=valid
	if posts!=6962000 or valid_posts!=4888120:status="unexpected halo coverage";return false
	status="all additional 1m LiDAR original Float32 posts and NoData masks verified";return true
func point(ix:int,iz:int)->Vector2:return origin+Vector2(ix,iz)*spacing
func post(ix:int,iz:int)->float:
	var key:=Vector2i(ix,iz)
	for band in bands:
		var r:Rect2i=band.rect
		if not r.has_point(key):continue
		var v:float=band.values[(iz-r.position.y)*r.size.x+ix-r.position.x]
		return v if is_finite(v) and v!=SOURCE_NODATA else NAN
	return NAN
func exact_value(p:Vector2)->float:
	var f:Vector2=(p-origin)/spacing;var i:=Vector2i(roundi(f.x),roundi(f.y))
	# Actual source points only. No nearest-neighbour fill across holes.
	if f.distance_to(Vector2(i))>.003:return NAN
	return post(i.x,i.y)
func snapshot()->Dictionary:
	return {"status":status,"outside_original_posts":posts,"outside_original_valid":valid_posts,"raw_outside_nodata":posts-valid_posts,"spacing_m":spacing,"source_hash":manifest.get("raw_window_sha256","")}
