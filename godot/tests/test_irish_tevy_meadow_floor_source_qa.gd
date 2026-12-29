extends SceneTree
## Actual existing classifier/material assembly and startup save test only.
## No game scene, physical solver, native framebuffer or real Browser claim.
var checks:=0
var fails:=0
const SOURCES:={
	"res://assets/tevy_meadow_ground_v1/color_srgb.png":"27be97558cfc08efda57cccabd012629f086bed79a6e0c247997b152f3c0cff0",
	"res://assets/tevy_meadow_ground_v1/normal_gl.png":"26883dda66b8d64a42919f09abd1824b9a594eac3812556a34b4946032c5e5b2",
	"res://assets/tevy_meadow_ground_v1/orm.png":"1c22cd93379a4a8d8ffe827aa2c4999bf6f999aac0efa6c4453065f3976708a1"
}
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:fails+=1
	print("PASS " if ok else "FAIL ",label)
func sha(bytes:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(bytes);return h.finish().hex_encode()
func texture_witness(mat:ShaderMaterial,key:String)->Dictionary:
	var tex:=mat.get_shader_parameter(key) as Texture2D
	if not is_instance_valid(tex):return {}
	return {"path":tex.resource_path,"size":[tex.get_width(),tex.get_height()]}
func material_witness(art:RegionalLandcoverArt,web:bool,positive:bool)->Dictionary:
	var mat:=art.material(web);var actual_stage:=art.profile.stage
	var expected:=positive and actual_stage==0
	check(art.tevy_meadow_source_active(web)==expected,"requested class-zero source only on Irish stage "+str(actual_stage)+" web="+str(web))
	var color_paths:=["res://assets/terrain/short_grass_albedo.jpg","res://assets/terrain/leafy_grass_albedo.jpg","res://assets/irish_surface/sparse_grass_albedo.jpg","res://assets/irish_surface/grass_path_3_albedo.jpg"] if actual_stage==0 else ["res://assets/terrain/leafy_grass_albedo.jpg","res://assets/terrain/regional_withered_albedo.jpg","res://assets/irish_surface/sparse_grass_albedo.jpg","res://assets/terrain/rock_ground_albedo.jpg"]
	var normal_paths:=["res://assets/terrain/short_grass_normal.jpg","res://assets/terrain/leafy_grass_normal.jpg","res://assets/irish_surface/sparse_grass_normal.jpg","res://assets/irish_surface/grass_path_3_normal.jpg"] if actual_stage==0 else ["res://assets/terrain/leafy_grass_normal.jpg","res://assets/terrain/regional_withered_normal.jpg","res://assets/irish_surface/sparse_grass_normal.jpg","res://assets/terrain/rock_ground_normal.jpg"]
	var orm_paths:=["res://assets/terrain/short_grass_roughness.jpg","res://assets/irish_surface/leafy_grass_orm.jpg","res://assets/irish_surface/sparse_grass_orm.jpg","res://assets/irish_surface/grass_path_3_orm.jpg"] if actual_stage==0 else ["res://assets/irish_surface/leafy_grass_orm.jpg","res://assets/terrain/regional_withered_orm.jpg","res://assets/irish_surface/sparse_grass_orm.jpg","res://assets/terrain/rock_ground_roughness.jpg"]
	if expected:
		color_paths[0]=RegionalLandcoverArt.TEVY_MEADOW_COLOR;normal_paths[0]=RegionalLandcoverArt.TEVY_MEADOW_NORMAL;orm_paths[0]=RegionalLandcoverArt.TEVY_MEADOW_ORM
	var metric:Vector4=mat.get_shader_parameter("metric_scale")
	var wanted:=Vector4(2.,2.,2.,1.) if expected else (Vector4(1.35,2.,2.,1.) if actual_stage==0 else Vector4(2.,2.,2.,1.5))
	check(metric==wanted,"exact metric scales for all classes, only source class0 changes")
	check(mat.shader.resource_path==("res://shaders/regional_landcover_web.gdshader" if web else "res://shaders/regional_landcover.gdshader"),"existing native/compatibility shader identity")
	var source_types:Dictionary={}
	for k in 4:
		var key:="color_"+str(k);var witness:=texture_witness(mat,key);source_types[key]=witness
		check(witness.get("path","")==color_paths[k],"actual class color "+str(k)+" source path")
		if not web:
			key="normal_"+str(k);witness=texture_witness(mat,key);source_types[key]=witness;check(witness.get("path","")==normal_paths[k],"actual native class normal "+str(k)+" source path")
			key="orm_"+str(k);witness=texture_witness(mat,key);source_types[key]=witness;check(witness.get("path","")==orm_paths[k],"actual native class ORM "+str(k)+" source path")
		else:
			check(mat.get_shader_parameter("normal_"+str(k))==null and mat.get_shader_parameter("orm_"+str(k))==null,"compatibility leaves native class maps unbound "+str(k))
	if expected:
		check(source_types["color_0"]["size"]==[1024,1024],"actual positive 1024² color resource")
		if not web:check(source_types["normal_0"]["size"]==[1024,1024] and source_types["orm_0"]["size"]==[1024,1024],"actual native 1024² PBR resource sizes")
	if not web:check(bool(mat.get_shader_parameter("turf_source_orm"))==expected,"actual positive typed full ORM flag; old grayscale roughness retained OFF")
	check(texture_witness(mat,"macro_15").get("path","")=="res://assets/terrain/regional_aerial_15m_albedo.jpg" and texture_witness(mat,"macro_90").get("path","")=="res://assets/terrain/regional_aerial_90m_albedo.jpg","existing exact macro material paths")
	check(mat.get_shader_parameter("landcover_min")==art.lower and mat.get_shader_parameter("landcover_span")==art.span and mat.get_shader_parameter("landcover_size")==Vector2(art.image.get_size()),"exact classifier field extent and size bound")
	return {"web_material_path_only":web,"stage":actual_stage,"source_types":source_types,"metric":[metric.x,metric.y,metric.z,metric.w],"typed_native_orm":bool(mat.get_shader_parameter("turf_source_orm")) if not web else false,"shader":mat.shader.resource_path}
func run()->void:
	var args:=OS.get_cmdline_user_args();var settings:=root.get_node("PlayerSettings")
	if args.has("--seed-floor-on") or args.has("--seed-floor-off"):
		var on:=args.has("--seed-floor-on");check(settings.set_experimental_value("irish_tevy_meadow_floor",on),"actual UI setter for independent source option")
		check(settings.experimental_persistence_snapshot().config_matches_preferences,"actual saved ConfigFile")
		print("FLOOR SAVED ",FileAccess.get_sha256("user://tirechaos-settings.cfg"));quit(1 if fails else 0);return
	var expected:=args.has("--expect-floor-on")
	var spec:=ExperimentalFeatures.find(&"irish_tevy_meadow_floor")
	check(spec!=null and not spec.default_on and settings.experimental_controls.has("irish_tevy_meadow_floor"),"actual registered default OFF UI option")
	check(ExperimentalFeatures.runtime_requested(&"irish_tevy_meadow_floor")==expected,"actual startup selection and explicit negative")
	if args.has("--expect-saved-floor-on") or args.has("--expect-saved-floor-off"):
		var want:=args.has("--expect-saved-floor-on");var cf:=ConfigFile.new();check(cf.load("user://tirechaos-settings.cfg")==OK and cf.get_value("experimental","irish_tevy_meadow_floor",not want)==want and settings.experimental_values["irish_tevy_meadow_floor"]==want,"actual saved preference and loaded boolean unaffected by CLI")
		print("FLOOR SAVED RESTART ",FileAccess.get_sha256("user://tirechaos-settings.cfg"))
	for p in SOURCES:check(FileAccess.get_sha256(p)==SOURCES[p],"immutable actual source PNG bytes "+p)
	if args.has("--floor-startup-only"):print("FLOOR STARTUP ONLY ",checks-fails,"/",checks);quit(1 if fails else 0);return
	var results:Array=[]
	# Actual existing Irish authored source and Highland actual terrain formulas;
	# configure their full real classifier, no synthetic placeholder weights.
	var irish:=IrishRegionalTerrain.new();irish.configure(0)
	var highland:=RegionalTerrainScale.new();highland.configure(1)
	for profile in [irish,highland]:
		var art:=RegionalLandcoverArt.new();art.configure(profile)
		var points:Array=[]
		for f in [Vector2(.05,.1),Vector2(.15,.55),Vector2(.31,.22),Vector2(.45,.71),Vector2(.65,.42),Vector2(.83,.88),Vector2(.95,.11)]:
			var p:Vector2=profile.minimum+(profile.maximum-profile.minimum)*f;var h:float=profile.height(p.x,p.y);var n:Vector3=profile.normal_at(p.x,p.y);var w:Color=art.weights(p,h,n)
			points.append({"xz":[p.x,p.y],"height":h,"collision_height":profile.collision_height(p.x,p.y),"normal":[n.x,n.y,n.z],"weights":[w.r,w.g,w.b,w.a]})
		var before:=sha(art.image.get_data());var native:=material_witness(art,false,expected);var compat:=material_witness(art,true,expected)
		check(sha(art.image.get_data())==before,"same exact complete CPU classifier bytes before/after both materials")
		results.append({"stage":profile.stage,"weight_sha256":before,"size":[art.image.get_width(),art.image.get_height()],"sample_points":points,"native_material_source_only":native,"compat_material_source_only":compat})
	print("ACTUAL CLASSIFIER MATERIAL SOURCE ONLY ",JSON.stringify({"scope":"no game/physics/render/Web execution","requested":expected,"checks":checks,"fails":fails,"stages":results}));quit(1 if fails else 0)
