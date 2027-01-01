extends SceneTree
# Actual editor-imported source texture/mip and base-pixel readback only.
# No native scene/raster, GPU, gameplay or performance claim.
const COLOR:="res://assets/elevation/irish_dingle_c_photo_sward/foliage008-original-uv-rgba.png"
const NORMAL:="res://assets/elevation/irish_dingle_c_photo_sward/foliage008-original-uv-normal-512.png"
const COLOR_SHA:="7f5c92523876f7c406dc4f7055598ca97bbe725c38816b1ae5f555f77fb7b623"
const NORMAL_SHA:="e385c7ee7629dc265c58e1c5dc49b925f35c9d2998b4783a18b43a140ccc5f74"
var checks:=0
var errors:Array[String]=[]
func _initialize()->void:call_deferred("_run")
func check(v:bool,n:String)->void:
	checks+=1
	if not v:errors.append(n);push_error(n)
func _read(path:String)->Image:
	var texture:=load(path) as Texture2D
	if texture==null:return null
	var image:=texture.get_image()
	if image==null or image.is_empty():return null
	if image.is_compressed() and image.decompress()!=OK:return null
	image.convert(Image.FORMAT_RGBA8)
	return image
func _sidecar(path:String)->ConfigFile:
	var c:=ConfigFile.new()
	if c.load(path+".import")!=OK:return null
	return c
func _alpha_count(image:Image,level:int)->int:
	var w:=maxi(1,image.get_width()>>level);var h:=maxi(1,image.get_height()>>level)
	var offset:=image.get_mipmap_offset(level)
	var bytes:=image.get_data();var count:=0
	for i in range(offset+3,offset+w*h*4,4):
		if bytes[i]>=128:count+=1
	return count
func _run()->void:
	check(FileAccess.get_sha256(COLOR)==COLOR_SHA and FileAccess.get_sha256(NORMAL)==NORMAL_SHA,"actual exact unchanged source photo pixels PNG")
	var color:=_read(COLOR);var normal:=_read(NORMAL)
	check(color!=null and normal!=null,"actual imported photo and normal textures")
	if color==null or normal==null:quit(1);return
	check(color.get_size()==Vector2i(1024,1024) and normal.get_size()==Vector2i(512,512),"actual original metric atlas imported dimensions")
	check(color.has_mipmaps() and color.get_mipmap_count()==10 and normal.has_mipmaps() and normal.get_mipmap_count()==9,"actual full photo and normal mip chain")
	var cc:=_sidecar(COLOR);var nc:=_sidecar(NORMAL)
	check(cc!=null and nc!=null and int(cc.get_value("params","compress/mode",-1))==0 and int(nc.get_value("params","compress/mode",-1))==0 and bool(cc.get_value("params","mipmaps/preserve_alpha_test_coverage",false)) and int(nc.get_value("params","compress/normal_map",-1))==1 and int(cc.get_value("params","detect_3d/compress_to",-1))==0 and int(nc.get_value("params","detect_3d/compress_to",-1))==0,"exact native lossless mip/coverage/normal import policies")
	var original:=Image.new();check(original.load_png_from_buffer(FileAccess.get_file_as_bytes(COLOR))==OK,"actual untouched original source RGBA read")
	original.convert(Image.FORMAT_RGBA8)
	var orig:=original.get_data();var actual:=color.get_data();var alpha_bad:=0;var opaque_rgb_bad:=0;var opaque:=0
	for i in range(0,1024*1024*4,4):
		if orig[i+3]!=actual[i+3]:alpha_bad+=1
		if orig[i+3]==255:
			opaque+=1
			if orig[i]!=actual[i] or orig[i+1]!=actual[i+1] or orig[i+2]!=actual[i+2]:opaque_rgb_bad+=1
	check(alpha_bad==0 and opaque_rgb_bad==0 and opaque>0,"actual base alpha and original fully opaque source RGB byte-exact")
	var base_count:=_alpha_count(color,0);var base_coverage:=float(base_count)/(1024.*1024.)
	var levels:Array[Dictionary]=[]
	var covered:=true
	for level in range(0,7):
		var w:=maxi(1,1024>>level);var count:=_alpha_count(color,level)
		var coverage:=float(count)/float(w*w);var ratio:=coverage/maxf(.000001,base_coverage)
		levels.append({"level":level,"side":w,"opaque_alpha_centers":count,"coverage":coverage,"ratio_to_actual_base":ratio})
		if level<=4 and (ratio<.75 or ratio>1.25):covered=false
		if level==5 and count<=0:covered=false
	check(covered,"actual source narrow alpha coverage preserved through useful lower mip levels")
	var src_normal:=Image.new();check(src_normal.load_png_from_buffer(FileAccess.get_file_as_bytes(NORMAL))==OK,"actual original source normal PNG read")
	src_normal.convert(Image.FORMAT_RGBA8)
	var normal_base:=normal.get_data();var normal_src:=src_normal.get_data();var normal_rgb_bad:=0
	for i in range(0,512*512*4,4):
		if normal_base[i]!=normal_src[i] or normal_base[i+1]!=normal_src[i+1] or normal_base[i+2]!=normal_src[i+2]:normal_rgb_bad+=1
	print(JSON.stringify({"checks":checks,"errors":errors,"scope":"actual lossless source texture import/mip readback only; actual matched native raster pending","color_mips":color.get_mipmap_count(),"normal_mips":normal.get_mipmap_count(),"actual_source_base_alpha_mismatches":alpha_bad,"actual_fully_opaque_rgb_mismatches":opaque_rgb_bad,"actual_fully_opaque_source_pixels":opaque,"actual_normal_rgb_differences":normal_rgb_bad,"actual_alpha_mip_coverage":levels}))
	quit(0 if errors.is_empty() else 1)
