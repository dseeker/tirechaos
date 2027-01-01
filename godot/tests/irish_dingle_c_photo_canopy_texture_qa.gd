extends SceneTree
# Actual isolated native lossless mip texture source test; no game/raster.
const DIR:="res://assets/elevation/irish_dingle_c_photo_canopy/"
const COLOR:="foliage008-hybrid-metric-cards-rgba.png"
const NORMAL:="foliage008-hybrid-metric-cards-normal.png"
var checks:=0
var errors:Array[String]=[]
func ck(ok:bool,msg:String)->void:
	checks+=1
	if not ok:errors.append(msg);push_error(msg)
func _initialize()->void:call_deferred("_run")
func digest(b:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(b);return h.finish().hex_encode()
func image_from_texture(path:String,format:Image.Format)->Image:
	var tex:=load(path) as Texture2D
	if tex==null:return null
	var im:=tex.get_image()
	if im==null:return null
	if im.is_compressed() and im.decompress()!=OK:return null
	im.convert(format);return im
func _run()->void:
	var c_raw:=Image.load_from_file(DIR+COLOR);c_raw.convert(Image.FORMAT_RGBA8)
	var n_raw:=Image.load_from_file(DIR+NORMAL);n_raw.convert(Image.FORMAT_RGB8)
	var c:=image_from_texture(DIR+COLOR,Image.FORMAT_RGBA8);var n:=image_from_texture(DIR+NORMAL,Image.FORMAT_RGB8)
	ck(FileAccess.get_sha256(DIR+COLOR)=="810371e76ade689d4074ea7d24aa20f1066d15246e3243b8ddd70289d1a5a75a" and FileAccess.get_sha256(DIR+NORMAL)=="f44e5bb50cda735b651a5bc4f08c240d07858ef51cca31bb0a1acaa09561ff85","exact original source-derived raw PNGs")
	ck(c!=null and n!=null and c.get_size()==Vector2i(1024,1024) and n.get_size()==Vector2i(1024,1024),"actual imported lossless native source texture dimensions")
	if c==null or n==null:quit(1);return
	ck(c.get_mipmap_count()==10 and n.get_mipmap_count()==10,"actual full original source mip chain")
	var base_c:PackedByteArray=c.get_data().slice(0,1024*1024*4)
	var base_n:PackedByteArray=n.get_data().slice(0,1024*1024*3)
	var raw_c:=c_raw.get_data();var raw_n:=n_raw.get_data()
	var mismatch_alpha:=0;var mismatch_opaque_rgb:=0;var base_count:=0;var counts:=[0,0,0,0]
	var alpha:=PackedByteArray();alpha.resize(1024*1024)
	for i in range(1024*1024):
		var q:=i*4;alpha[i]=base_c[q+3]
		if base_c[q+3]!=raw_c[q+3]:mismatch_alpha+=1
		if base_c[q+3]>=128:
			base_count+=1
			var x:=i%1024;var y:=int(i/1024);counts[int(x>=512)+2*int(y>=512)]+=1
			if base_c[q]!=raw_c[q] or base_c[q+1]!=raw_c[q+1] or base_c[q+2]!=raw_c[q+2]:mismatch_opaque_rgb+=1
	ck(mismatch_alpha==0 and digest(alpha)=="77e9d5db0c9d3d6a18a180f0bae59704de8fce94a713d435575f18f83bb6e233","all actual base alpha bytes exact source")
	ck(mismatch_opaque_rgb==0 and base_count==153831 and counts==[37001,39435,38326,39069],"actual original opaque source RGB and four source tile counts exact")
	ck(base_n==raw_n and digest(base_n)=="95cfc23c3ac64ee8b20e9adb1baed462ed8f63b2068de54e3e89f34fabde9484","all actual rotated source normal RGB bytes exact")
	var levels:Array=[];var base_fraction:=float(base_count)/(1024.*1024.)
	var cb:=c.get_data()
	for l in range(0,8):
		var w:=maxi(1,1024>>l);var offset:=c.get_mipmap_offset(l);var plus:=0;var per:=[0,0,0,0]
		for i in range(w*w):
			if cb[offset+i*4+3]<128:continue
			plus+=1;per[int((i%w)>=w/2)+2*int(int(i/w)>=w/2)]+=1
		var cov:=float(plus)/float(w*w);levels.append({"level":l,"width":w,"opaque":plus,"coverage_ratio":cov/base_fraction,"tile_opaque":per})
	ck(levels[0].opaque==153831 and levels[1].coverage_ratio>.8 and levels[1].coverage_ratio<1.2 and levels[2].coverage_ratio>.8 and levels[2].coverage_ratio<1.2,"actual first two filtered source mips remain bounded alpha coverage")
	print(JSON.stringify({"checks":checks,"errors":errors,"actual_imported_base_rgba_sha":digest(base_c),"actual_imported_base_normal_sha":digest(base_n),"actual_base_alpha_sha":digest(alpha),"actual_base_opaque_rgb_mismatch":mismatch_opaque_rgb,"actual_base_alpha_mismatch":mismatch_alpha,"actual_base_tile_opaque":counts,"actual_mips":levels,"scope":"actual isolated engine-native lossless source card texture imports; no game/raster/tread/GPU quality claim"}))
	quit(0 if errors.is_empty() else 1)

