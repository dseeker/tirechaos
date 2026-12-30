extends SceneTree
# Actual CPU source decode and policy review. Headless must NOT activate the
# native shader. This does not claim shader compile/native texture or raster.
const Review=preload("res://scripts/dolomite_horizon_optical_cliff_review.gd")
const STOCK=preload("res://shaders/dolomite_geographic_horizon.gdshader")
const SAMPLES:=[
	[Vector2i(655,875),[255,128,173,255],"actual nearest full-weight source bright rock"],
	[Vector2i(660,768),[243,222,135,255],"actual positive bounded source contrast"],
	[Vector2i(858,408),[255,1,173,255],"actual negative bounded source contrast"],
	[Vector2i(656,880),[0,128,0,255],"actual dark cast-shadow source known but no class/material"],
	[Vector2i(655,878),[0,128,142,255],"actual bright candidate at class feather, no current material weight"],
	[Vector2i(1010,1010),[0,128,0,0],"actual unknown source transparent corner"],
	[Vector2i(100,100),[0,128,0,0],"outside exterior ring, unchanged"],
	[Vector2i(0,900),[0,128,0,255],"valid source boundary, unchanged"],
	[Vector2i(639,1004),[255,133,229,255],"actual steepest predeclared sunlit mapped-bare candidate"],
	[Vector2i(900,900),[0,128,0,255],"actual known unclassified source, unchanged"],
	[Vector2i(1023,500),[0,128,0,255],"valid source outer edge, unchanged"]]
var tests:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	tests+=1;failed+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func run()->void:
	var named:=PackedStringArray(["--dolomite-geographic-native",Review.FLAG])
	var negative:=PackedStringArray(["--dolomite-geographic-native",Review.FLAG,Review.NEGATIVE])
	check(not Review.native_policy(PackedStringArray(),false,false,"forward_plus",true),"default inactive")
	check(Review.native_policy(named,false,false,"forward_plus",true),"pure qualified desktop named source policy")
	check(not Review.native_policy(negative,false,false,"forward_plus",true),"explicit negative wins")
	check(not Review.native_policy(named,true,false,"forward_plus",true) and not Review.native_policy(named,false,true,"forward_plus",true),"Web/mobile ineligible")
	check(not Review.native_policy(named,false,false,"gl_compatibility",true) and not Review.native_policy(named,false,false,"forward_plus",false),"actual renderer/device gates")
	check(not Review.native_policy(PackedStringArray([Review.FLAG]),false,false,"forward_plus",true),"no named source ineligible")
	for parent in ["--no-dolomite-geographic-native","--no-dolomite-survey","--no-dolomite-survey-geographic-horizon","--no-dolomite-survey-geographic-landcover"]:
		var x:=named.duplicate();x.append(parent)
		check(not Review.native_policy(x,false,false,"forward_plus",true),"existing parent source negative wins "+parent)
	var image:=Review.source_image()
	check(image!=null and image.get_size()==Vector2i(1024,1024) and image.get_format()==Image.FORMAT_RGBA8 and not image.has_mipmaps(),"actual source exact linear RGBA image, no GPU claim")
	if image==null:quit(failed);return
	var raw:=image.get_data()
	check(raw.size()==Review.MASK_RAW_BYTES and Review.digest(raw)==Review.MASK_RAW_SHA,"actual runtime CPU texture source readback exact raw SHA")
	var weights:=0;var contrast:=0;var slopes:=0;var valid:=0;var unknown_nonzero:=0;var weight_without_slope:=0
	for i in range(0,raw.size(),4):
		var r:=int(raw[i]);var g:=int(raw[i+1]);var b:=int(raw[i+2]);var a:=int(raw[i+3])
		weights+=int(r>0);contrast+=int(g!=128);slopes+=int(b>0);valid+=int(a==255)
		if a!=255 and (r!=0 or g!=128 or b!=0):unknown_nonzero+=1
		if r>0 and b==0:weight_without_slope+=1
	check(weights==87012 and contrast==78042 and slopes==111562 and valid==585214 and unknown_nonzero==0 and weight_without_slope==0,"actual all1,048,576 RGBA source pixels and exact no-data neutrality")
	var sample_rows:Array=[]
	for q in SAMPLES:
		var p:Vector2i=q[0];var off:=4*(p.y*1024+p.x)
		var actual:Array=[int(raw[off]),int(raw[off+1]),int(raw[off+2]),int(raw[off+3])]
		check(actual==q[1],String(q[2]))
		sample_rows.append({"pixel":[p.x,p.y],"world_xz":[(p.x+.5)*6.25,(p.y+.5)*6.25],"rgba":actual,"role":q[2]})
	for name in Review.SCAN:
		var path:String=Review.SCAN[name][0]
		var t:=load(path) as Texture2D
		check(FileAccess.get_sha256(path)==Review.SCAN[name][1] and t!=null and t.resource_path==path and t.get_size()==Vector2(2048,2048),"actual licensed original scan/source texture resource "+name)
	var shader_source:=FileAccess.get_file_as_string(Review.SHADER_PATH)
	check(shader_source.contains("texelFetch(optical_cliff_mask,optical_pixel,0)") and shader_source.contains("source_class.a>.999") and shader_source.contains("source_class.r>0.0") and shader_source.contains("detail-=n*dot(n,detail)") and shader_source.contains("/5.7;"),"actual held source shader contains strict mask/metric tangent review; not native compile")
	var material:=ShaderMaterial.new();material.shader=STOCK
	var actual_configuration:=Review.configure(material)
	check(DisplayServer.get_name()=="headless" and not actual_configuration.get("active",false) and material.shader==STOCK,"actual headless source fail-closed, no native shader installation")
	print("DOLOMITE_OPTICAL_CLIFF_SOURCE "+JSON.stringify({"tests":tests,"failures":failed,"actual_runtime_cpu_mask_readback_sha":Review.digest(raw),"actual_nonzero_weight":weights,"actual_contrast_nonneutral":contrast,"actual_source_slope_nonzero":slopes,"actual_paired_known_outer":valid,"actual_unknown_nonzero":unknown_nonzero,"samples":sample_rows,"actual_headless_fallback":not actual_configuration.get("active",false),"actual_source_shader_compile_claim":false,"actual_source_material_gpu_claim":false,"geology_claim":false}))
	quit(failed)
