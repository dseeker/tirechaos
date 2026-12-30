extends SceneTree
# Isolated actual readback and native capability fallback; not a raster test.
const R=preload("res://scripts/swiss/swiss_source_rock_reflectance.gd")
const E=preload("res://scripts/swiss/swiss_one_stop_exposure.gd")
var failures:=0
var checks:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func run()->void:
 check(R.eligible(true,"forward_plus",false,false,false,true,R.STOCK,true),"exact named native baseline policy")
 check(not R.eligible(false,"forward_plus",false,false,false,true,R.STOCK,true),"default OFF policy")
 check(not R.eligible(true,"forward_plus",true,false,false,true,R.STOCK,true),"Web rejected")
 check(not R.eligible(true,"forward_plus",false,true,false,true,R.STOCK,true),"mobile rejected")
 check(not R.eligible(true,"forward_plus",false,false,true,true,R.STOCK,true),"Compatibility rejected")
 check(not R.eligible(true,"forward_plus",false,false,false,false,R.STOCK,true),"no actual device rejected")
 check(not R.eligible(true,"forward_plus",false,false,false,true,"res://shaders/swiss_geospatial_detail.gdshader",true),"existing detail shader wins")
 check(not R.eligible(true,"forward_plus",false,false,false,true,R.STOCK,false),"explicit original baseline visual wins")
 check(ExperimentalFeatures.cli_decision(&"swiss_source_rock_reflectance",PackedStringArray(["--swiss-source-rock-reflectance","--no-swiss-source-rock-reflectance"]))==false,"rock explicit negative wins")
 check(ExperimentalFeatures.cli_decision(&"swiss_one_stop_exposure",PackedStringArray(["--swiss-one-stop-exposure","--no-swiss-one-stop-exposure"]))==false,"exposure explicit negative wins")
 check(ExperimentalFeatures.defaults().get("swiss_source_rock_reflectance")==false and ExperimentalFeatures.defaults().get("swiss_one_stop_exposure")==false,"both saved defaults OFF")
 check(E.choice(true,"forward_plus",false,false,true,true,8.,100.,640.,false)==320.,"exact existing exposure policy")
 check(E.choice(true,"forward_plus",false,false,true,true,8.,100.,400.,false)==400.,"no foreign exposure override")
 var stock:=FileAccess.get_file_as_string(R.STOCK);var review:=FileAccess.get_file_as_string(R.REVIEW)
 check(not stock.is_empty() and not review.is_empty() and stock.count("uniform sampler2D")==review.count("uniform sampler2D") and stock.count("uniform sampler2D")==10,"no added source samplers")
 check(stock.substr(stock.find(" vec2 xy="),stock.find(" ROUGHNESS=")-stock.find(" vec2 xy="))==review.substr(review.find(" vec2 xy="),review.find(" // Match the exact triplanar projections")-review.find(" vec2 xy=")),"original actual terrain normal shader code unchanged")
 check(review.contains("return (snow_c*c.x+grass_c*c.z)*exposure+rock*c.y;") and review.contains("if(!swiss_visual_grade||c.y<=0.0)return swiss_palette"),"source rock contribution replaces only synthetic multiplier")
 check(review.contains("swiss_detail(rock_roughness,world_p.zy,4.5,b,far_m)") and review.contains("swiss_detail(rock_roughness,world_p.xz,4.5,b,far_m)") and review.contains("swiss_detail(rock_roughness,world_p.xy,4.5,b,far_m)"),"actual source roughness uses same three original albedo projections")
 for path in R.SCAN:
  var tex:=load(path) as Texture2D
  check(FileAccess.get_sha256(path)==R.SCAN[path] and tex!=null and tex.resource_path==path and tex.get_size()==Vector2(2048,2048),"actual original scan bytes and imported dimensions "+path)
 var material:=ShaderMaterial.new();material.shader=load(R.STOCK)
 check(DisplayServer.get_name()=="headless" and RenderingServer.get_rendering_device()==null and not R.select_shader(material,false) and material.shader.resource_path==R.STOCK,"actual headless device fallback unchanged, no native compile claim")
 print("SWISS_FULL_REGION_SOURCE_ROCK_CPU "+JSON.stringify({"checks":checks,"failures":failures,"actual_headless_fallback":true,"actual_raster_claim":false}))
 quit(failures)
