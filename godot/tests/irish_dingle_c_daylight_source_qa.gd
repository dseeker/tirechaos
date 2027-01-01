extends SceneTree
## Actual source identity, flag and allowed-mutation boundaries. No game
## geometry or native image quality claim. Renderer-specific native A/B separate.
var checks:=0
var errors:Array[String]=[]
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:errors.append(label)
func _initialize()->void:call_deferred("run")
func snapshot(e:Environment,s:DirectionalLight3D,c:CameraAttributesPhysical)->Array:
	var sm:=e.sky.sky_material as ShaderMaterial
	return [sm.get_shader_parameter("panorama").resource_path,e.sky_rotation,e.background_intensity,e.ambient_light_energy,e.ambient_light_sky_contribution,e.tonemap_mode,e.tonemap_exposure,e.tonemap_agx_contrast,e.tonemap_agx_white,e.fog_light_color,e.fog_light_energy,e.fog_aerial_perspective,e.fog_sky_affect,e.fog_sun_scatter,e.volumetric_fog_enabled,e.volumetric_fog_density,e.volumetric_fog_length,e.ssao_enabled,e.ssil_enabled,s.light_intensity_lux,s.light_temperature,s.light_energy,s.shadow_enabled,s.shadow_bias,s.shadow_normal_bias,s.directional_shadow_max_distance,c.exposure_aperture,c.exposure_sensitivity,c.exposure_shutter_speed,sm.get_shader_parameter("irish_film_ibl_balance"),sm.get_shader_parameter("diffuse_ceiling")]
func run()->void:
	var p:=IrishDingleCoherentTerrain.new();p.configure(0)
	var expected:=ExperimentalFeatures.runtime_requested(IrishDingleCDaylight.ID)
	check(p.actual_dingle_c_active,"actual C terrain source required")
	if not p.actual_dingle_c_active:quit(2);return
	var sun:=DirectionalLight3D.new();root.add_child(sun)
	var sky:=Sky.new();var sm:=ShaderMaterial.new();sm.shader=load("res://shaders/outdoor_sky.gdshader") as Shader
	sm.set_shader_parameter("panorama",load(IrishDingleCDaylight.PANORAMA));sky.sky_material=sm
	var e:=Environment.new();e.sky=sky;e.sky_rotation=Vector3.ZERO;e.background_mode=Environment.BG_SKY;e.ambient_light_source=Environment.AMBIENT_SOURCE_SKY;e.tonemap_mode=Environment.TONE_MAPPER_AGX;e.fog_enabled=true;e.fog_density=IrishDingleCDaylight.STOCK_FOG_DENSITY;e.background_intensity=14500.;e.ambient_light_energy=.94;e.ambient_light_sky_contribution=1.;e.tonemap_exposure=1.05;e.volumetric_fog_enabled=true;e.volumetric_fog_density=.00015;e.volumetric_fog_length=110.;sun.light_intensity_lux=72000.;sun.light_temperature=5550.;sun.light_angular_distance=.86;sun.shadow_enabled=true
	var camera:=CameraAttributesPhysical.new();camera.exposure_aperture=8.;camera.exposure_sensitivity=125.;camera.exposure_shutter_speed=250.
	var before:=snapshot(e,sun,camera);var before_basis:=sun.global_basis;var before_angle:=sun.light_angular_distance;var before_fog:=e.fog_density
	var actual:=IrishDingleCDaylight.apply(p,e,sun,camera)
	check(actual==expected,"actual requested/negative C-only source activation")
	check(before==snapshot(e,sun,camera),"all existing sky/lux/IBL/exposure/fog color/quality unchanged")
	if actual:
		check(sun.global_basis==before_basis,"actual existing sun basis exact; measured solar direction diagnostic only")
		check(sun.light_angular_distance==before_angle,"actual existing sun angular diameter exact; measured solar diameter diagnostic only")
		check(absf(e.fog_density-IrishDingleCDaylight.CLEAR_FOG_DENSITY)<1.e-8,"clear-air density design value")
	else:check(sun.global_basis==before_basis and sun.light_angular_distance==before_angle and e.fog_density==before_fog,"actual explicit OFF leaves exact source values")
	var changed_before:=sun.global_basis;var changed_angle:=sun.light_angular_distance;var changed_fog:=e.fog_density
	var foreign:=RegionalTerrainScale.new()
	check(not IrishDingleCDaylight.apply(foreign,e,sun,camera) and sun.global_basis==changed_before and sun.light_angular_distance==changed_angle and e.fog_density==changed_fog,"foreign terrain fail closed")
	# Alter the source rotation: even positive may not duplicate or misalign sun.
	e.sky_rotation=Vector3(0,.1,0);e.fog_density=IrishDingleCDaylight.STOCK_FOG_DENSITY;var rotated_fog:=e.fog_density
	check(not IrishDingleCDaylight.apply(p,e,sun,camera) and e.fog_density==rotated_fog,"unknown sky rotation fail closed")
	var report:=IrishDingleCDaylight.source_receipt();report.merge({"active":actual,"checks":checks,"errors":errors,"native_raster":false},true)
	print("IRISH_DINGLE_C_DAYLIGHT_SOURCE ",JSON.stringify(report));sun.queue_free();quit(0 if errors.is_empty() else 1)
