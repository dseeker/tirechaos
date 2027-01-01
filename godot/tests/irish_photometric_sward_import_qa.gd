extends SceneTree
# Actual Godot imported image/mips, not a native renderer or game.
var errors:Array[String]=[]
var checks:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:errors.append(label)
func read_source(path:String)->Dictionary:
	var raw:=Image.load_from_file(path)
	var tex:=load(path) as Texture2D
	var i:=tex.get_image()
	var b:=raw.get_data();var got:=i.get_data()
	var exact:=got.slice(0,b.size())==b
	check(Vector2i(i.get_size())==Vector2i(2048,2048),"actual imported dimensions "+path)
	check(i.get_format()==Image.FORMAT_RGBA8 and exact,"lossless actual source base bytes "+path)
	check(i.get_mipmap_count()==11,"full actual mip count "+path)
	var sums:Array[Array]=[]
	var total:=0
	for level in range(i.get_mipmap_count()+1):
		var side:=2048>>level;var offset:=i.get_mipmap_offset(level)
		var red:int=0;var green:int=0;var blue:int=0;var alpha:int=0
		for j in side*side:
			var idx:=offset+j*4
			red+=got[idx];green+=got[idx+1];blue+=got[idx+2];alpha+=got[idx+3]
		var div:=float(side*side)*255.
		sums.append([red/div,green/div,blue/div,alpha/div]);total+=side*side*4
	check(total==22369620 and got.size()==total,"actual raw RGBA complete mip bytes")
	for row in sums:
		for channel in 4:check(absf(float(row[channel])-float(sums[0][channel]))<.009,"actual linear-data mip mean bound")
	return {"format":i.get_format(),"base_bytes_equal":exact,"mips":i.get_mipmap_count(),"total_rgba_bytes":total,"mean_by_mip":sums}
func _initialize()->void:
	var c:=read_source("res://assets/irish_photometric_sward/sward_color_premul_linear.webp")
	var d:=read_source("res://assets/irish_photometric_sward/sward_normal_rough_premul.webp")
	print("IRISH_PHOTOMETRIC_SWARD_ACTUAL_IMPORT ",JSON.stringify({"checks":checks,"errors":errors,"source_color":c,"source_data":d,"native_raster":false}))
	quit(0 if errors.is_empty() else 1)
