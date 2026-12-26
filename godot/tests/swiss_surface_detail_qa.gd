extends SceneTree
# Real Godot source texture/material bindings and source-data inspection;
# no SwissTerrain build, rendered image, physical shape or GPU claim.
const Detail=preload("res://scripts/swiss/swiss_surface_detail.gd")
const NATIVE=preload("res://shaders/swiss_geospatial.gdshader")
const CANDIDATE=preload("res://shaders/swiss_geospatial_detail.gdshader")
const WEB=preload("res://shaders/swiss_geospatial_web.gdshader")
const SOURCE_COMMON="res://shaders/swiss_surface_common.gdshaderinc"
const SOURCE_DETAIL="res://shaders/swiss_surface_detail.gdshaderinc"
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func run()->void:
	var native:=ShaderMaterial.new();native.shader=NATIVE
	var base_snow:=preload("res://assets/terrain/snow_02_albedo.jpg")
	check(not Detail.select_shader(native,false,false) and native.shader==NATIVE and not Detail.configure(native,false,false),"original native shader remains untouched without flag")
	check(Detail.select_shader(native,true,false) and native.shader==CANDIDATE,"explicit candidate dynamically selects separate shader")
	native.set_shader_parameter("snow_albedo",base_snow)
	check(Detail.configure(native,true,false) and native.get_shader_parameter("swiss_surface_detail_enabled")==true,"actual native candidate accepts credited maps")
	check(native.get_shader_parameter("snow_albedo")==base_snow,"original base material binding retained")
	for key in Detail.MAPS:
		var texture:Texture2D=native.get_shader_parameter(key)
		var expected:=2048 if key.begins_with("swiss_weathered") else 1024
		check(texture!=null and texture.resource_path==Detail.MAPS[key] and texture.get_width()==expected and texture.get_height()==expected,key+" existing actual map dimensions/path")
		check(texture!=null and texture.get_image().has_mipmaps(),key+" actual imported texture mipmaps")
	check(not Detail.configure(native,false,false) and native.get_shader_parameter("swiss_surface_detail_enabled")==false,"candidate reversibly disabled")
	var browser:=ShaderMaterial.new();browser.shader=WEB
	check(not Detail.select_shader(browser,true,true) and browser.shader==WEB,"Compatibility shader selection explicitly refused")
	check(not Detail.configure(browser,true,true),"Compatibility binding explicitly refused")
	check(not Detail.configure(browser,true,false),"unmatched shader cannot accept candidate")
	check(browser.get_shader_parameter("swiss_weathered_snow_albedo")==null and browser.get_shader_parameter("swiss_layered_rock_surface")==null,"additional maps never assigned to Web shader")
	var detail_source:=FileAccess.get_file_as_string(SOURCE_DETAIL)
	var common_source:=FileAccess.get_file_as_string(SOURCE_COMMON)
	var native_source:=NATIVE.code
	var candidate_source:=CANDIDATE.code
	var web_source:=WEB.code
	check(detail_source.count("uniform sampler2D ")==5 and candidate_source.count("uniform sampler2D ")+common_source.count("uniform sampler2D ")+detail_source.count("uniform sampler2D ")==16,"explicit candidate sampler budget exactly 16 bindings")
	check(native_source.count("uniform sampler2D ")+common_source.count("uniform sampler2D ")==11 and not "swiss_surface_detail.gdshaderinc" in native_source,"original native shader remains independent 11 sampler baseline")
	check(web_source.count("uniform sampler2D ")+common_source.count("uniform sampler2D ")==8 and not "swiss_surface_detail.gdshaderinc" in web_source,"Web shader sampler budget and include set unchanged")
	check("SWISS_POWDER_SPAN=2.0" in detail_source and "SWISS_WEATHERED_SPAN=2.0" in detail_source and "SWISS_MARBLE_SPAN=5.7" in detail_source,"provider physical source widths encoded")
	check("transpose(r)" in detail_source and "transpose(bed)" in detail_source and "rough_map" in detail_source,"coherent rotated projection applied to genuine normal and roughness channels")
	check("src.a" in detail_source and "c.x-=transfer;c.y+=transfer" in detail_source and "swiss_apply_photo" in detail_source,"actual source height drives bounded paint blend and orthophoto retained")
	var original_vertex:="void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}"
	check(not "VERTEX" in detail_source and not "Physics" in detail_source and original_vertex in native_source and original_vertex in candidate_source,"only fragment BRDF/visual cover altered; vertex stage remains existing")
	var uniforms:=CANDIDATE.get_shader_uniform_list()
	var candidate_names:Array[String]=[];var native_names:Array[String]=[];var web_names:Array[String]=[]
	for info in uniforms:candidate_names.append(str(info.name))
	for info in NATIVE.get_shader_uniform_list():native_names.append(str(info.name))
	for info in WEB.get_shader_uniform_list():web_names.append(str(info.name))
	var actual_names:=true
	for key in Detail.MAPS:actual_names=actual_names and key in candidate_names and key not in native_names and key not in web_names
	check(actual_names and "swiss_surface_detail_enabled" in candidate_names and "swiss_surface_detail_enabled" not in native_names and "swiss_surface_detail_enabled" not in web_names,"Godot shader resource parser exposes candidate uniforms only on separate candidate shader")
	print("CANDIDATE/NATIVE/WEB SHADER RESOURCE REPORTED UNIFORMS ",uniforms.size(),"/",native_names.size(),"/",web_names.size())
	_source_metrics()
	print("SWISS SURFACE DETAIL QA %d assertions, %d failures"%[checks,failures])
	quit(1 if failures>0 else 0)

func raw(path:String)->Image:
	var im:=Image.new()
	var result:=im.load(ProjectSettings.globalize_path(path))
	check(result==OK,"actual packaged source decodes "+path.get_file())
	return im
func quantile(values:Array[float],q:float)->float:
	values.sort()
	return values[clampi(roundi(float(values.size()-1)*q),0,values.size()-1)]
func normal_p90(im:Image)->float:
	var rows:Array[float]=[]
	for y in range(0,im.get_height(),8):
		for x in range(0,im.get_width(),8):
			var c:=im.get_pixel(x,y)
			rows.append(Vector2(c.r*2.0-1.0,c.g*2.0-1.0).length())
	return quantile(rows,.9) if not rows.is_empty() else 0.0
func channel_range(im:Image,channel:int)->Vector2:
	var rows:Array[float]=[]
	for y in range(0,im.get_height(),8):
		for x in range(0,im.get_width(),8):
			rows.append(im.get_pixel(x,y)[channel])
	if rows.is_empty():return Vector2.ZERO
	return Vector2(quantile(rows,.1),quantile(rows,.9))
func _source_metrics()->void:
	var powder:=raw("res://assets/terrain/snow_02_normal.jpg")
	var weathered:=raw(Detail.MAPS.swiss_weathered_snow_normal)
	var cliff:=raw("res://assets/terrain/marble_cliff_03_normal.jpg")
	var layered:=raw(Detail.MAPS.swiss_layered_rock_surface)
	var height:=raw(Detail.MAPS.swiss_layered_rock_color_height)
	var powder_rough:=raw("res://assets/terrain/snow_02_roughness.jpg")
	var dirty_rough:=raw(Detail.MAPS.swiss_weathered_snow_roughness)
	var powder_q:=normal_p90(powder);var dirty_q:=normal_p90(weathered);var cliff_q:=normal_p90(cliff);var layered_q:=normal_p90(layered)
	var height_range:=channel_range(height,3);var layered_rough:=channel_range(layered,2)
	var powder_r:=channel_range(powder_rough,0);var dirty_r:=channel_range(dirty_rough,0)
	check(powder_q>.40 and powder_q<.60 and dirty_q>.75 and dirty_q>powder_q+.25,"weathered source has substantially stronger actual tangent normal variation than clean powder")
	check(cliff_q>.65 and layered_q>.82 and layered_q>cliff_q+.08,"layered source has stronger scanned normal details than marble")
	check(height_range.x<.42 and height_range.y>.80 and height_range.y-height_range.x>.42,"packed real height alpha contains genuine crevices and ridges")
	check(layered_rough.x<.65 and layered_rough.y>.72 and layered_rough.y-layered_rough.x>.15,"packed roughness channel genuinely spatially variable")
	check(dirty_r.y-dirty_r.x>powder_r.y-powder_r.x+.08,"weathered source adds actual roughness contrast, not uniform scalar")
	# Analytic single-projection illustration at the observed source p90:
	# not a shader frame, normal buffer, or claim about the blended terrain.
	var baseline_angle:=rad_to_deg(atan(powder_q*.39))
	var proposed_angle:=rad_to_deg(atan(minf(1.55,powder_q/sqrt(maxf(.065,1.0-powder_q*powder_q)))*.65))
	check(proposed_angle>baseline_angle*1.6 and proposed_angle<30.0,"reference powder p90 normal slope increases without introducing a steep false face")
	var transfer_low:=clampf((height_range.x-.5)*.34*(.72+.28*.60),-.14,.14)
	var transfer_high:=clampf((height_range.y-.5)*.34*(.72+.28*.60),-.14,.14)
	check(transfer_low<-.035 and transfer_high>.075 and transfer_high<=.14,"reference mixed snow/stone contact resolves actual high/low scan alpha within bounded transfer")
	print("REFERENCE SINGLE-PROJECTION POLICY ",JSON.stringify({"kind":"analytic illustration, not rendered pixel","powder_normal_p90_baseline_angle_deg":baseline_angle,"powder_normal_p90_candidate_angle_deg":proposed_angle,"mixed_contact_rock_weight_delta_p10":transfer_low,"mixed_contact_rock_weight_delta_p90":transfer_high}))
	print("ACTUAL SWISS SOURCE MAP QUANTILES ",JSON.stringify({"sampling":"stride 8 source texture texels","powder_normal_xy_p90":powder_q,"weathered_normal_xy_p90":dirty_q,"marble_normal_xy_p90":cliff_q,"layered_normal_xy_p90":layered_q,"layered_height_p10_p90":[height_range.x,height_range.y],"layered_rough_p10_p90":[layered_rough.x,layered_rough.y],"powder_rough_p10_p90":[powder_r.x,powder_r.y],"weathered_rough_p10_p90":[dirty_r.x,dirty_r.y]}))
