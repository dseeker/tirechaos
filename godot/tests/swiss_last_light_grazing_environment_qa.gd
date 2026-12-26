extends SceneTree
# Resource/geometry-independent contract. Actual imported photo and physical settings.
const Light=preload("res://scripts/swiss/swiss_last_light_grazing_environment.gd")
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(label:String,ok:bool)->void:
	checks+=1
	if not ok:failures+=1;printerr("FAIL ",label)
	else:print("PASS ",label)
func run()->void:
	var en:=WorldEnvironment.new();en.environment=Environment.new();root.add_child(en)
	var sun:=DirectionalLight3D.new();root.add_child(sun)
	var exposure:=CameraAttributesPhysical.new()
	check("physical light units enabled",bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)))
	check("actual source apply",Light.apply(en,sun,exposure,72.0))
	var e:=en.environment
	var m:=e.sky.sky_material as ShaderMaterial if e.sky else null
	var photo:Texture2D=m.get_shader_parameter("panorama") if m else null
	check("exact photo asset imported",photo!=null and photo.get_width()==1024 and photo.get_height()==512 and photo.resource_path==Light.HDR_PATH)
	if photo:
		var img:=photo.get_image()
		if img.is_compressed():img.decompress()
		var p:=img.get_pixel(614,201)
		check("unclipped HDR source solar pixel",maxf(p.r,maxf(p.g,p.b))>1000.0)
	check("matched direct light axis",sun.basis.z.dot(Light.direction(72.0))>.99999)
	var uv:=Light.source_uv(Light.direction(72.0),72.0)
	check("photo/direct centroid UV alignment",absf(uv.x*1024.-614.3)<1. and absf(uv.y*512.-201.75)<1.)
	check("physical lux derived from relative source",is_equal_approx(sun.light_intensity_lux,Light.SUN_LUX) and is_equal_approx(sun.light_temperature,Light.SUN_TEMPERATURE_K))
	check("real IBL from sky",e.ambient_light_source==Environment.AMBIENT_SOURCE_SKY and e.reflected_light_source==Environment.REFLECTION_SOURCE_SKY and not e.adjustment_enabled)
	check("fixed physical exposure and agx",exposure.exposure_aperture==8.0 and exposure.exposure_shutter_speed==200.0 and exposure.exposure_sensitivity==100.0 and not exposure.auto_exposure_enabled and e.tonemap_mode==Environment.TONE_MAPPER_AGX)
	check("metric distance haze without sky tint",is_equal_approx(e.fog_density,.000105) and e.fog_aerial_perspective>.4 and e.fog_aerial_perspective<.6 and e.fog_sky_affect==0.0)
	var lens:=Light.capture_lens(exposure,4.0,50.0,4.0)
	check("separate preview lens retains exposure EV",lens!=exposure and lens.frustum_focal_length==50.0 and lens.frustum_focus_distance==4.0 and is_equal_approx(lens.exposure_shutter_speed*lens.exposure_aperture*lens.exposure_aperture,exposure.exposure_shutter_speed*exposure.exposure_aperture*exposure.exposure_aperture))
	check("foreground and distance extinction physically separated",exp(-Light.FOG_EXTINCTION_M*30.)>.99 and exp(-Light.FOG_EXTINCTION_M*4000.)>.60 and exp(-Light.FOG_EXTINCTION_M*8000.)<.50)
	print("SWISS LAST LIGHT GRAZING RESOURCE QA ",checks-failures,"/",checks," ",JSON.stringify(Light.metadata()))
	en.free();sun.free();quit(0 if failures==0 else 1)
