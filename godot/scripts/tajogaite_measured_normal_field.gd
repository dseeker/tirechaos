class_name TajogaiteMeasuredNormalField
extends RefCounted
## Pure visual real 0.30 m slope derivatives of the 20.0114 cm source DSM.
## No collision, synthetic height, lithology inference or survey filling.
const FLAG:="--tajogaite-measured-normals"
const ROOT:="res://assets/elevation/tajogaite_survey/"
const SOURCE_SHA:="8d96fb8d9eeaba259081aca8da329fee622aba5debed0a727176d3ef1e9915f9"
const PNG_SHA:="339af508c65c9ab00956d855e8ae7d11ef09c5d0f4132d3248e712a3aabee929"
const SIZE:=Vector2i(3924,3104)
const WITNESSES:Dictionary={
	Vector2i(2866,1566):Vector3i(136,91,255),Vector2i(2243,1730):Vector3i(124,129,255),
	Vector2i(2586,1666):Vector3i(183,126,255),Vector2i(3299,2366):Vector3i(166,140,255),
	Vector2i(632,766):Vector3i(153,167,255),Vector2i(2826,1566):Vector3i(118,122,255),
	Vector2i(1493,1833):Vector3i(168,109,255),Vector2i(2,0):Vector3i(128,128,0),
	Vector2i(92,167):Vector3i(128,128,0),Vector2i(3826,2899):Vector3i(128,128,0)}
var status:="unloaded"
var verified:=false
var texture:ImageTexture
var witness_count:=0
static func requested()->bool:return not OS.has_feature("web") and FLAG in OS.get_cmdline_user_args() and not "--no-tajogaite-measured-normals" in OS.get_cmdline_user_args()
func initialize()->bool:
	var m=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"measured_normal_manifest.json"))
	if not m is Dictionary or str(m.get("source_sha256",""))!=SOURCE_SHA or str(m.get("png_sha256",""))!=PNG_SHA or int(m.get("valid_posts",0))!=9874585 or int(m.get("invalid_posts",0))!=2305511:
		status="invalid measured normal manifest";return false
	var dims:Array=m.get("grid_shape",[])
	var box:Array=m.get("photo_bbox_epsg4083",[])
	if dims.size()!=2 or int(dims[0])!=3924 or int(dims[1])!=3104 or box.size()!=4 or m.get("chunks",[]).size()!=10 or int(m.get("png_bytes",0))!=11034240:
		status="invalid measured normal registration";return false
	var expected:Array=[218900.634,3168160.28,220077.704,3169091.611]
	for i in 4:
		if absf(float(box[i])-float(expected[i]))>1e-6:
			status="measured normal geographic bounding box mismatch";return false
	var bytes:=PackedByteArray()
	for i in 10:
		var part:Dictionary=m.chunks[i]
		var file:="measured_normal_%02d.bin"%i
		if str(part.file)!=file or FileAccess.get_sha256(ROOT+file)!=str(part.sha256):
			status="missing/mismatched measured normal "+file;return false
		var b:=FileAccess.get_file_as_bytes(ROOT+file)
		if b.size()!=int(part.bytes):
			status="measured normal chunk byte mismatch";return false
		bytes.append_array(b)
	var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(bytes)
	if bytes.size()!=11034240 or hash.finish().hex_encode()!=PNG_SHA:
		status="complete measured normal digest mismatch";return false
	var im:=Image.new()
	if im.load_png_from_buffer(bytes)!=OK or im.get_size()!=SIZE:
		status="measured normal decode mismatch";return false
	for p:Vector2i in WITNESSES:
		var c:=im.get_pixelv(p)
		var encoded:=Vector3i(roundi(c.r*255.),roundi(c.g*255.),roundi(c.b*255.))
		if encoded!=WITNESSES[p]:
			status="measured normal witness mismatch";return false
		witness_count+=1
	bytes.clear()
	if DisplayServer.get_name()!="headless":
		im.generate_mipmaps();texture=ImageTexture.create_from_image(im)
	verified=true
	status="verified 9874585 valid measured normals; 2305511 masked; 10 registration/void witnesses"
	return true
func snapshot()->Dictionary:
	return {"status":status,"verified":verified,"png_sha256":PNG_SHA,"witness_count":witness_count,"source_spacing_m":.200114,"visual_normal_spacing_m":[.299966870540267,.300042203608324],"valid_posts":9874585,"masked_posts":2305511,"physics_unchanged":true}
