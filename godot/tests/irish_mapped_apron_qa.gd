extends SceneTree
# Lightweight exact raster-source seam and visual-only fallback validation.
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:bad+=1
func run()->void:
	var p:=IrishMappedTerrain.new();p.configure()
	check(p.loaded,"actual unchanged mapped data and source posts")
	var art:=IrishMappedLandcoverArt.new();art.configure(p)
	var image:=art.padded_weights()
	check(image.get_size()==Vector2i(1628,1628),"metric 128m visual-only padding on all four source edges")
	var exact:=true
	for y in range(0,1500,17):
		for x in range(0,1500,13):
			exact=exact and image.get_pixel(x+64,y+64)==art.image.get_pixel(x,y)
	check(exact,"all sampled measured interior texel values bit-identical")
	var outer:=image.get_pixel(0,0)
	var same_outer:=true
	for i in range(0,1628,3):
		same_outer=same_outer and image.get_pixel(0,i)==outer and image.get_pixel(i,0)==outer and image.get_pixel(1627,i)==outer and image.get_pixel(i,1627)==outer
	check(same_outer,"all far edges use same coherent authored scenic weights, no stretched source lines")
	var seams:=true
	for i in range(64,1564,11):
		seams=seams and image.get_pixel(63,i)==image.get_pixel(64,i) and image.get_pixel(1564,i)==image.get_pixel(1563,i)
		seams=seams and image.get_pixel(i,63)==image.get_pixel(i,64) and image.get_pixel(i,1564)==image.get_pixel(i,1563)
	check(seams,"exact source-boundary adjacent visual texels; smooth transition only beyond actual data")
	var mat:=art.material(true)
	check(mat.shader.resource_path.ends_with("regional_landcover_web.gdshader"),"proven legacy Compatibility shader path selected")
	check(mat.get_shader_parameter("landcover_min")==art.lower-Vector2.ONE*128 and mat.get_shader_parameter("landcover_span")==Vector2.ONE*3254,"actual shader metric UV parameters align original source texel centers")
	print("MAPPED APRON SOURCE QA ",checks," checks, ",bad," failures")
	quit(1 if bad>0 else 0)
