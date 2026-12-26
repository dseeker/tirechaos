extends SceneTree
# Real Godot environment, camera/light, settings and source HDR resources;
# this headless fixture does not claim rendered images or hardware FPS.
const SKY=preload("res://assets/skies/kloofendal_43d_clear_puresky.hdr")
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func close(a:float,b:float)->bool:return absf(a-b)<maxf(.0000001,absf(b)*.00001)
func run()->void:
	check(DesktopVisualQuality.surveyed_enabled(),"explicit desktop photometric candidate enabled")
	check(DesktopVisualQuality.surveyed_allowed(true,"forward_plus",false,true),"Forward+ physical desktop candidate allowed")
	check(not DesktopVisualQuality.surveyed_allowed(true,"gl_compatibility",false,true),"native GL remains original profile")
	check(not DesktopVisualQuality.surveyed_allowed(true,"forward_plus",true,true),"Web never receives unsupported effects")
	check(not DesktopVisualQuality.surveyed_allowed(true,"forward_plus",false,false),"nonphysical lighting remains original profile")
	check(not DesktopVisualQuality.surveyed_allowed(false,"forward_plus",false,true),"unrequested baseline untouched")
	_measure_source()
	var settings:=root.get_node("PlayerSettings")
	settings.set_value("quality",2,false);settings.set_value("contact_shadows",false,false)
	for stage in [4,5]:
		var owner:=Node3D.new();root.add_child(owner)
		var en:=WorldEnvironment.new();en.environment=Environment.new();owner.add_child(en)
		var env:=en.environment;env.sky=Sky.new()
		var original:=PanoramaSkyMaterial.new();original.panorama=SKY
		env.sky.sky_material=original
		var shared_swiss_sky:ShaderMaterial
		if stage==4:
			shared_swiss_sky=ShaderMaterial.new();shared_swiss_sky.shader=DesktopVisualQuality.SOLAR_IBL_SHADER
			shared_swiss_sky.set_shader_parameter("panorama",SKY);env.sky.sky_material=shared_swiss_sky
		var sun:=DirectionalLight3D.new();owner.add_child(sun)
		var camera:=CameraAttributesPhysical.new()
		if stage==4:SwissVisualCalibration.apply(en,sun,camera,false,true)
		else:EverestVisualCalibration.apply(en,sun,camera,false,true)
		var day:=[sun.light_intensity_lux,env.background_intensity,env.background_energy_multiplier,env.ambient_light_energy,env.fog_density,camera.exposure_aperture,camera.exposure_shutter_speed,camera.exposure_sensitivity]
		var prefix:="stage "+str(stage+1)+" "
		check(DesktopVisualQuality.install_surveyed(owner,en,sun,stage),prefix+"production resource installer accepts calibrated stage")
		check(en.is_in_group(DesktopVisualQuality.SURVEYED_ENV_GROUP) and sun.is_in_group(DesktopVisualQuality.SUN_GROUP),prefix+"genuine live quality group registrations")
		var sm:ShaderMaterial=env.sky.sky_material
		check(sm.shader==DesktopVisualQuality.SOLAR_IBL_SHADER and sm.get_shader_parameter("panorama")==SKY,prefix+"real HDR sky uses cubemap-only solar luminance limit")
		if stage==4:check(sm==shared_swiss_sky,prefix+"existing Swiss shader identity preserved")
		else:check(sm!=original,prefix+"raw Everest panorama replaced by same photographed-sky shader")
		check(close(env.fog_density,day[4]) and env.fog_sky_affect<=.04001 and env.fog_aerial_perspective>=.2,prefix+"original extinction preserved with calibrated sky perspective")
		for tier in [0,1,2,3]:
			settings.set_value("quality",tier,false)
			var shadow_preset:Dictionary=DesktopVisualQuality.profile(tier)
			var span:float=shadow_preset.shadow_distance
			check(sun.directional_shadow_mode==DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS and sun.directional_shadow_blend_splits and close(sun.directional_shadow_max_distance,span*1.5),prefix+"tier "+str(tier)+" four blended survey cascades")
			check(close(sun.directional_shadow_max_distance*sun.directional_shadow_split_1,span*.075) and close(sun.directional_shadow_max_distance*sun.directional_shadow_split_2,span*.22) and close(sun.directional_shadow_max_distance*sun.directional_shadow_split_3,span*.48),prefix+"tier "+str(tier)+" ordinary near cascade resolution retained")
			check(env.ssao_enabled==(tier>=1) and env.ssil_enabled==(tier>=2) and env.volumetric_fog_enabled==(tier>=2),prefix+"tier "+str(tier)+" live effect budget")
			check(env.sky.radiance_size==(Sky.RADIANCE_SIZE_256 if tier>=2 else Sky.RADIANCE_SIZE_128),prefix+"tier "+str(tier)+" live environment radiance budget")
			check(not sun.shadow_contact_shadows_allow,prefix+"tier "+str(tier)+" no noisy contact pass without explicit setting")
		settings.set_value("contact_shadows",true,false);check(sun.shadow_contact_shadows_allow,prefix+"explicit Ultra contact option live")
		settings.set_value("quality",0,false);check(not sun.shadow_contact_shadows_allow,prefix+"Performance suppresses contact pass")
		settings.set_value("quality",2,false);settings.set_value("contact_shadows",false,false)
		check(en.camera_attributes==camera and not camera.auto_exposure_enabled and close(sun.light_intensity_lux,day[0]) and close(env.background_intensity,day[1]) and close(env.background_energy_multiplier,day[2]) and close(env.ambient_light_energy,day[3]) and close(camera.exposure_aperture,day[5]) and close(camera.exposure_shutter_speed,day[6]) and close(camera.exposure_sensitivity,day[7]),prefix+"authored physical light and manual daylight EV remain invariant at every tier")
		var report:=DesktopVisualQuality.surveyed_report(en)
		check(report.stage==stage and report.ssao and report.ssil and report.volumetric_fog and report.physical_exposure and report.sky_shader.ends_with("outdoor_sky.gdshader"),prefix+"F7 environment report reads real resources")
		owner.free()
	# The actual normalized browser calibration is not altered by the pilot.
	for stage in [4,5]:
		var en:=WorldEnvironment.new();en.environment=Environment.new();en.environment.sky=Sky.new()
		var photo:=PanoramaSkyMaterial.new();photo.panorama=SKY;en.environment.sky.sky_material=photo
		var sun:=DirectionalLight3D.new();var camera:=CameraAttributesPhysical.new()
		if stage==4:SwissVisualCalibration.apply(en,sun,camera,true,false)
		else:EverestVisualCalibration.apply(en,sun,camera,true,false)
		check(en.camera_attributes==null and not en.environment.volumetric_fog_enabled and not en.environment.ssil_enabled and not en.environment.ssao_enabled and sun.light_energy<=1.2 and close(en.environment.background_intensity,1.0),"stage "+str(stage+1)+" actual normalized Compatibility calibration retained")
		check(not DesktopVisualQuality.install_surveyed(en,en,sun,stage) and not en.is_in_group(DesktopVisualQuality.SURVEYED_ENV_GROUP),"stage "+str(stage+1)+" pilot refuses nonphotometric browser resources")
		en.free();sun.free()
	settings.set_value("quality",2,false)
	print("SURVEYED DAYLIGHT QUALITY QA %d assertions, %d failures"%[checks,failures])
	quit(1 if failures>0 else 0)

func _measure_source()->void:
	# Weighted upper hemisphere source integral (not a rendered photometer).
	# The source shader clips only the cubemap pass. Full scene illumination
	# also depends on geometry, BRDF, camera and the separate direct sun.
	var im:=Image.new()
	var result:=im.load(ProjectSettings.globalize_path(SKY.resource_path))
	check(result==OK,"actual packaged source HDR decodes")
	if result!=OK:return
	var w:=im.get_width();var h:=im.get_height()
	var energy:=0.0;var capped:=0.0;var dome_weight:=0.0;var peak:=0.0;var peak_coord:=Vector2i.ZERO;var clipped_count:=0;var dome_count:=0
	for y in range(h/2):
		var theta:=PI*(float(y)+.5)/h
		var weight:=sin(theta)
		for x in range(w):
			var c:=im.get_pixel(x,y);var m:=maxf(c.r,maxf(c.g,c.b));var lum:=c.r*.2126+c.g*.7152+c.b*.0722
			var attenuation:=minf(1.0,2.8/maxf(m,.001))
			energy+=lum*weight;capped+=lum*attenuation*weight;dome_weight+=weight;dome_count+=1
			if attenuation<1.0:clipped_count+=1
			if m>peak:peak=m;peak_coord=Vector2i(x,y)
	var uv:=(Vector2(peak_coord)+Vector2(.5,.5))/Vector2(w,h)
	var removed:=1.0-capped/energy
	var elevation:=90.0-uv.y*180.0
	var azimuth:=uv.x*360.0
	check(w==2048 and h==1024 and peak>60000.0,"source is real high dynamic range 2K panorama, not RGB gradient")
	check(absf(elevation-43.1)<.25 and absf(azimuth-216.0)<.25,"solar disk direction matches calibrated geographic directional light")
	check(removed>.55 and removed<.70 and float(clipped_count)/dome_count<.01,"existing IBL ceiling removes solar-energy excess from a small fraction of sky texels")
	print("ACTUAL HDR SOURCE METRICS ",JSON.stringify({"image_size":[w,h],"upper_texels":dome_count,"clipped_texels":clipped_count,"peak_rgb":peak,"azimuth_deg":azimuth,"elevation_deg":elevation,"weighted_mean_luminance_raw":energy/dome_weight,"weighted_mean_luminance_capped":capped/dome_weight,"source_integral_removed_fraction":removed}))
