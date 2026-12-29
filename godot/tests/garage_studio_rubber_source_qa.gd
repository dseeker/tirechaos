extends SceneTree
const Review=preload("res://scripts/garage_studio_rubber_source_review.gd")
const Original=preload("res://shaders/career_tire_preview.gdshader")
var checks:=0
var fails:=0
func check(ok:bool,m:String)->void:
	checks+=1;fails+=int(not ok);print(("PASS " if ok else "FAIL ")+m)
func _initialize()->void:
	var yes:=PackedStringArray([Review.POSITIVE]);var no:=PackedStringArray([Review.POSITIVE,Review.NEGATIVE]);var src:=ShaderMaterial.new();src.shader=Original
	var im:=Image.create(2,2,false,Image.FORMAT_RGBA8);im.fill(Color(.4,.6,.8));var texture:=ImageTexture.create_from_image(im)
	src.set_shader_parameter("source_art_v2",true);src.set_shader_parameter("source_art_v1",true);src.set_shader_parameter("radius",2.0145);src.set_shader_parameter("livery_index",14);src.set_shader_parameter("livery_primary",Vector3(.1,.2,.3));src.set_shader_parameter("scan_color",texture);src.set_shader_parameter("scan_normal",texture);src.set_shader_parameter("scan_arm",texture);src.set_shader_parameter("tread_atlas",texture);src.set_shader_parameter("soil_sectors",texture)
	var review:=Review.derive(src,yes,"forward_plus",false,true)
	check(review!=src and review.shader==Review.REVIEW_SHADER and src.shader==Original,"only selected Studio instance receives derived shader")
	for args in [[PackedStringArray(),"forward_plus",false,true],[no,"forward_plus",false,true],[yes,"gl_compatibility",false,true],[yes,"forward_plus",true,true],[yes,"forward_plus",false,false]]:check(Review.derive(src,args[0],args[1],args[2],args[3])==src,"original material identity on default/negative/unsupported")
	var a:Array[String]=[];var b:Array[String]=[]
	for line in Original.code.split("\n"):
		if line.begins_with("uniform "):
			a.append(line);var name:=String(line.split(" ",false)[2]).split(":")[0].split("=")[0].trim_suffix(";");check(src.get_shader_parameter(name)==review.get_shader_parameter(name),"exact original uniform/override "+name)
	for line in Review.REVIEW_SHADER.code.split("\n"):
		if line.begins_with("uniform "):b.append(line)
	check(a==b,"all declarations/defaults exact")
	src.set_shader_parameter("source_art_v2",false);check(Review.derive(src,yes,"forward_plus",false,true)==src,"legacy source retains original")
	print("GARAGE RUBBER SOURCE PROBE ",checks," assertions, ",fails," failures");quit(int(fails>0))
