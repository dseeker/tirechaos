class_name TajogaiteSurveyField
extends RefCounted
## Historical July 2024 real DSM, on an exact 1 m resampling grid.
## The source mask is immutable. No fabrication of nodata heights.
const ROOT:="res://assets/elevation/tajogaite_survey/"
const WIDTH:=1178
const HEIGHT:=933
const COL0:=848
const ROW0:=470
const NODATA:=-9999.0
const DATUM:=700.0
const RAW_SHA:="bfc3029cdf33a45101e415049da5c69c6279a2dd1ed1019a1cdec1c5969b28e2"
const PHOTO_SHA:="912741c8c52661bf58138f81722b14b669755a148b8d03f62307fb5f089f9b9a"
const MINIMUM:=Vector2(-142,-240)
const MAXIMUM:=Vector2(658,240)
const UTM_ORIGIN_E:=219748.5
const UTM_ORIGIN_N:=3168621.5
var status:="unloaded"
var values:=PackedFloat32Array()
var manifest:Dictionary={}
var photo_texture:ImageTexture
func initialize()->bool:
	var source=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"manifest.json"))
	if not source is Dictionary or int(source.get("width",0))!=WIDTH or int(source.get("height",0))!=HEIGHT or str(source.get("raw_sha256",""))!=RAW_SHA:
		status="invalid survey manifest";return false
	manifest=source
	if FileAccess.get_sha256(ROOT+"pnoa2024.bin")!=PHOTO_SHA:
		status="missing or mismatched 2024 source photograph";return false
	var raw:=PackedByteArray()
	var row:=0
	for part in manifest.chunks:
		var file:=str(part.file)
		var count:=int(part.rows)
		var byte_count:=count*WIDTH*4
		if int(part.first_row)!=row or count<=0 or row+count>HEIGHT or int(part.raw_bytes)!=byte_count or file!="survey_%02d.bin"%(row/96):
			status="invalid source chunk index";return false
		var path:=ROOT+file
		if FileAccess.get_sha256(path)!=str(part.compressed_sha256):
			status="missing or mismatched measured chunk "+file;return false
		var block:=FileAccess.get_file_as_bytes(path).decompress(byte_count,FileAccess.COMPRESSION_DEFLATE)
		var one:=HashingContext.new();one.start(HashingContext.HASH_SHA256);one.update(block)
		if block.size()!=byte_count or one.finish().hex_encode()!=str(part.raw_sha256):
			status="invalid decoded source chunk "+file;return false
		raw.append_array(block);row+=count
	var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(raw)
	if row!=HEIGHT or raw.size()!=WIDTH*HEIGHT*4 or hash.finish().hex_encode()!=RAW_SHA:
		status="complete source hash mismatch";return false
	values=raw.to_float32_array()
	raw.clear()
	var valid:=0
	for h in values:
		if h==NODATA:continue
		if not is_finite(h) or h<700. or h>1100.:
			values.clear();status="unexpected source elevation";return false
		valid+=1
	if valid!=891768:
		values.clear();status="source coverage mismatch";return false
	for z in range(int(MINIMUM.y),int(MAXIMUM.y)+1):
		for x in range(int(MINIMUM.x),int(MAXIMUM.x)+1):
			if not measured_post(x,z):
				values.clear();status="physical extent includes nodata";return false
	if DisplayServer.get_name()!="headless":
		var im:=Image.new()
		if im.load_jpg_from_buffer(FileAccess.get_file_as_bytes(ROOT+"pnoa2024.bin"))!=OK or im.get_size()!=Vector2i(3924,3104):
			values.clear();status="source photograph decode failed";return false
		im.generate_mipmaps();photo_texture=ImageTexture.create_from_image(im)
	status="verified 891768 measured source posts; 385281 complete physical posts; exact 2024 source image"
	return true
func sample_post(x:int,z:int)->float:
	var col:=COL0-x;var row:=ROW0-z
	if values.is_empty() or col<0 or col>=WIDTH or row<0 or row>=HEIGHT:return NODATA
	return values[row*WIDTH+col]
func measured_post(x:int,z:int)->bool:return sample_post(x,z)!=NODATA
# Match world triangulation even though source raster axes are rotated.
func absolute_height(x:float,z:float)->float:
	var ix:=floori(x);var iz:=floori(z);var fx:=x-ix;var fz:=z-iz
	var a:=sample_post(ix,iz);var b:=sample_post(ix+1,iz);var c:=sample_post(ix,iz+1);var d:=sample_post(ix+1,iz+1)
	if a==NODATA or b==NODATA or c==NODATA or d==NODATA:
		# Only generic out-of-domain callers may query here. No mesh can
		# consume this fallback: measured exterior tests posts before use.
		var q:=Vector2(x,z).clamp(MINIMUM,MAXIMUM)
		ix=floori(q.x);iz=floori(q.y);fx=q.x-ix;fz=q.y-iz
		a=sample_post(ix,iz);b=sample_post(ix+1,iz);c=sample_post(ix,iz+1);d=sample_post(ix+1,iz+1)
	if fx+fz<=1.0:return a+(b-a)*fx+(c-a)*fz
	return d+(c-d)*(1.0-fx)+(b-d)*(1.0-fz)
func source_normal(x:int,z:int)->Vector3:
	var h:=sample_post(x,z)
	var a:=sample_post(x-1,z);var b:=sample_post(x+1,z);var c:=sample_post(x,z-1);var d:=sample_post(x,z+1)
	return Vector3((h if a==NODATA else a)-(h if b==NODATA else b),2.,(h if c==NODATA else c)-(h if d==NODATA else d)).normalized()
func snapshot()->Dictionary:
	return {"status":status,"dataset":"OTDS.022026.4083.6","doi":"10.5069/G9M61HHW","survey_date":"2024-07-18","source_resolution_m":.200114,"playable_resolution_m":1.0,"source_posts":891768,"nodata_posts":207306,"physical_posts":385281,"field_sha256":RAW_SHA,"pnoa_2024_photo_sha256":PHOTO_SHA,"world_origin_easting_northing":[UTM_ORIGIN_E,UTM_ORIGIN_N],"world_axes":"+x west, +z north","height_datum_m":DATUM,"authored_heat_not_survey":true}
