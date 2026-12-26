extends SceneTree
# Actual native and web shader resources, explicit opt-in binding; no world load.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func run()->void:
	var helper=load("res://scripts/kilauea_lava_surface.gd")
	var native:=ShaderMaterial.new();native.shader=load("res://shaders/mountain.gdshader")
	var web:=ShaderMaterial.new();web.shader=load("res://shaders/mountain_web.gdshader")
	check(native.shader!=null and web.shader!=null,"real project native/web shader resources")
	var names:=PackedStringArray()
	for u in native.shader.get_shader_uniform_list():names.append(u.name)
	check("kilauea_lava_surface" in names,"native explicit candidate uniform")
	for n in ["rock_albedo","rock_normal","rock_rough"]:check(n in names,"existing licensed PBR channel "+n)
	var web_names:=PackedStringArray()
	for u in web.shader.get_shader_uniform_list():web_names.append(u.name)
	check("kilauea_lava_surface" not in web_names,"Web shader has no candidate branch")
	check(not helper.configure(native,true,false) and not bool(native.get_shader_parameter("kilauea_lava_surface")),"default off")
	check(not helper.configure(native,false,true) and not bool(native.get_shader_parameter("kilauea_lava_surface")),"other terrain remains baseline")
	check(helper.configure(native,true,true)==not WebProfile.compatibility(),"actual native compatibility gate")
	check(bool(native.get_shader_parameter("kilauea_lava_surface"))==not WebProfile.compatibility(),"actual resource candidate selection")
	check(not helper.configure(web,true,true),"explicit candidate cannot mutate web shader")
	var terrain:KilaueaSurveyRegion=KilaueaSurveyRegion.new()
	terrain.configure(3)
	check(terrain.loaded,"real verified measured terrain source")
	if terrain.loaded:
		var hazard:=KilaueaSurveyRegion.AUTHORED_HAZARDS[0]
		var inside:=Vector2(hazard.x,hazard.y)
		var outside:=inside+Vector2(hazard.z+4.0,0.0)
		var sdf_before:=terrain.lava_signed_distance(inside.x,inside.y)
		var dry_before:=terrain.lava_signed_distance(outside.x,outside.y)
		var height_before:=terrain.height(inside.x,inside.y)
		helper.configure(native,true,false);helper.configure(native,true,true)
		check(sdf_before<0 and dry_before>0,"actual authored wet/dry SDF")
		check(sdf_before==terrain.lava_signed_distance(inside.x,inside.y) and dry_before==terrain.lava_signed_distance(outside.x,outside.y),"binding preserves actual SDF")
		check(height_before==terrain.height(inside.x,inside.y),"binding preserves actual survey elevation")
	for map in ["albedo","normal","roughness"]:
		var tex:Texture2D=load("res://assets/terrain/caldera_dark_rock_%s.jpg"%map)
		check(tex!=null and tex.get_width()>512,"actual source dark rock texture "+map)
	print("KILAUEA LAVA SURFACE RESOURCE QA ",checks-failures,"/",checks)
	quit(1 if failures>0 else 0)
