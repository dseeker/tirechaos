extends SceneTree
const ROAD=preload("res://scripts/swiss/swiss_last_light_road_layout.gd")
const COVER=preload("res://scripts/swiss/swiss_last_light_measured_cover.gd")
const MATERIAL=preload("res://scripts/swiss/swiss_last_light_road_material.gd")
const ROOT:="res://assets/swiss_last_light_ground/gravel_floor_02/"
var passes:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	print(("PASS " if ok else "FAIL ")+label)
	if ok:passes+=1
	else:failures+=1
func run()->void:
	check(MATERIAL.neutral_gravel() and COVER.enabled() and ROAD.mask_verified(),"native explicit measured cover and independent neutral gray source flag")
	var world:=SwissTerrain.new();root.add_child(world);world.build()
	check(world.last_light_surface!=null and world.last_light_surface.data_sha==ROAD.DTM_SHA and FileAccess.get_sha256(ROAD.FILE)==ROAD.SHA,"same actual physical 0.5m surveyed DTM and source road layout")
	var mat:=world.visual_material as ShaderMaterial
	if mat==null:check(false,"actual native road shader material exists");quit(1);return
	check(mat.shader.resource_path=="res://shaders/swiss_last_light_road_ground_pbr.gdshader","exact prior terrain shader unchanged")
	var d:Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"SOURCES.json"))
	if not d is Dictionary or str(d.get("asset",""))!="gravel_floor_02" or str(d.get("license",""))!="CC0 1.0":check(false,"actual source metadata exists");quit(1);return
	check(true,"actual source metadata exists")
	for name in d.maps:
		check(FileAccess.get_sha256(ROOT+str(name))==str(d.maps[name].sha256),"actual original source SHA "+str(name))
	for parameter in {"gravel_color":"diff.jpg","gravel_normal":"nor_gl.jpg","gravel_arm":"arm.jpg","full_gravel_color":"diff.jpg","full_gravel_normal":"nor_gl.jpg","full_gravel_arm":"arm.jpg","full_gravel_height":"disp.png","full_gravel_roughness":"rough.jpg"}:
		var tex:Texture2D=mat.get_shader_parameter(parameter)
		check(tex!=null and tex.resource_path==ROOT+str({"gravel_color":"diff.jpg","gravel_normal":"nor_gl.jpg","gravel_arm":"arm.jpg","full_gravel_color":"diff.jpg","full_gravel_normal":"nor_gl.jpg","full_gravel_arm":"arm.jpg","full_gravel_height":"disp.png","full_gravel_roughness":"rough.jpg"}[parameter]) and tex.get_width()==4096 and tex.get_height()==4096 and tex.get_image().has_mipmaps(),"actual exact original gray road map and mips "+str(parameter))
	for parameter in ["full_forest_color","full_grass_color"]:
		var tex:Texture2D=mat.get_shader_parameter(parameter)
		check(tex!=null and tex.resource_path.contains("forrest_ground_03" if parameter=="full_forest_color" else "leafy_grass"),"prior original nonroad source unchanged "+parameter)
	var role:Texture2D=mat.get_shader_parameter("source_road_mask")
	if role==null:check(false,"actual measured role texture exists");quit(1);return
	var img:=role.get_image();img.clear_mipmaps();img.convert(Image.FORMAT_RGB8);var ctx:=HashingContext.new();ctx.start(HashingContext.HASH_SHA256);ctx.update(img.get_data());check(ctx.finish().hex_encode()==COVER.RAW_SHA,"exact R4 actual measured visual role remains identical")
	print("SWISS SOURCE R5 NEUTRAL GRAVEL QA ",passes,"/",passes+failures);quit(failures)
