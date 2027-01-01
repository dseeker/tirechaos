extends SceneTree
# Actual source resource + assembled ordinary Ireland world, not a raster.
const T=preload("res://scripts/irish_ticknock_daylight.gd")
var failures:Array[String]=[]
func ck(ok:bool,label:String)->void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures.append(label)
func sha(a:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(a);return h.finish().hex_encode()
func _initialize()->void:call_deferred("run")
func run()->void:
	var requested:=ExperimentalFeatures.runtime_requested(T.ID)
	var actual_source:=load(T.PANORAMA) as Texture2D
	ck(actual_source!=null and Vector2i(actual_source.get_width(),actual_source.get_height())==Vector2i(2048,1024),"actual lossless imported 2K source")
	ck(FileAccess.get_sha256(T.PANORAMA)==T.DERIVED_SHA,"exact derived raw asset bytes in source")
	var actual:=T.enabled()
	ck(actual==requested,"actual independent source flag default/positive/negative")
	var game:Variant=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);current_scene=game
	for i in 12:await physics_frame
	var world:MountainWorld=game.world
	ck(game.state=="READY" and game.next_gen_career and game.biome==0 and game.tire.freeze and game.stage_score==0 and game.career_hits.hits.is_empty(),"ordinary actual Ireland READY")
	ck(world.irish_ticknock_daylight_active==requested and not world.irish_meadow_afternoon_active and not world.irish_natural_film_active,"actual source weather owner")
	var sun:DirectionalLight3D;var en:WorldEnvironment
	for node in world.get_children():
		if node is DirectionalLight3D:sun=node
		if node is WorldEnvironment:en=node
	ck(sun!=null and en!=null and en.environment.sky!=null,"actual environment and direct source")
	var sky:=en.environment.sky.sky_material as ShaderMaterial
	var sky_image=sky.get_shader_parameter("panorama") if sky!=null else null
	var expected_path:String=T.PANORAMA if requested else "res://assets/skies/sunflowers_puresky.hdr"
	ck(sky_image!=null and sky_image.resource_path==expected_path,"actual visible and environment sky same source")
	var water_paths:Array=[]
	for mat in world.lake_materials:
		var texture=mat.get_shader_parameter("sky_panorama")
		if texture!=null:water_paths.append(texture.resource_path)
	ck(water_paths.size()>=4 and water_paths.all(func(x):return x==expected_path),"actual pond/brook source reflections match sky")
	if requested:
		ck(sky.shader.resource_path=="res://shaders/irish_ticknock_sky.gdshader" and absf(float(sky.get_shader_parameter("ibl_balance"))-T.IBL_BALANCE)<.00001,"actual native source-specific indirect calibration")
		ck(world.sky_sun_direction.distance_to(T.direction())<.00001 and sun.global_basis.z.distance_to(T.direction())<.00002,"actual measured retained cloud opening direction")
		ck(absf(sun.light_intensity_lux-T.DIRECT_LUX)<.001 and absf(sun.light_temperature-T.DIRECT_K)<.01 and absf(sun.light_angular_distance-T.ANGULAR_DIAMETER_DEG)<.001,"actual soft cloud opening source values")
	else:
		ck(absf(sun.light_intensity_lux-64000.)<.001 and absf(sun.light_temperature-5900.)<.01,"actual ordinary stock source values")
	var colliders:Array=[]
	for child in world.surface.get_children():
		if child is CollisionShape3D and child.shape is ConcavePolygonShape3D:colliders.append([str(child.global_position),sha(child.shape.get_faces().to_byte_array())])
	colliders.sort_custom(func(a,b):return str(a)<str(b))
	var art:=world.regional_landcover_art as RegionalLandcoverArt
	var record={"active":requested,"geometry":colliders,"ground_atlas":sha(art.opening_atlas.get_data()),"score":game.stage_score,"hits":game.career_hits.hits.size(),"tire":str(game.tire.global_position),"sky":sky_image.resource_path,"water":water_paths,"direction":str(world.sky_sun_direction),"lux":sun.light_intensity_lux,"temperature":sun.light_temperature,"angular":sun.light_angular_distance,"exposure":en.environment.tonemap_exposure,"agx":en.environment.tonemap_agx_contrast,"white":en.environment.tonemap_agx_white,"shadow_enabled":sun.shadow_enabled,"failure_count":failures.size()}
	print("TICKNOCK_ACTUAL_SOURCE ",JSON.stringify(record));game.trace.close();quit(1 if not failures.is_empty() else 0)
