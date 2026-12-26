extends SceneTree
# Actual environment resources and terrain material binding, no simulated
# image or FPS claim. Native capture independently verifies visible clipping.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func run()->void:
	for compat in [false,true]:
		for physical in [false,true]:
			var en:=WorldEnvironment.new()
			en.environment=Environment.new()
			en.environment.sky=Sky.new()
			var pano:=PanoramaSkyMaterial.new()
			pano.panorama=preload("res://assets/skies/kloofendal_43d_clear_puresky.hdr")
			en.environment.sky.sky_material=pano
			var sun:=DirectionalLight3D.new()
			var camera:=CameraAttributesPhysical.new()
			EverestVisualCalibration.apply(en,sun,camera,compat,physical)
			var label:="compat=%s physical=%s"%[compat,physical]
			var env:=en.environment
			check(not camera.auto_exposure_enabled and is_equal_approx(camera.exposure_aperture,8.0) and is_equal_approx(camera.exposure_shutter_speed,800.0) and is_equal_approx(camera.exposure_sensitivity,100.0),label+" stable manual daylight EV")
			if physical:
				check(en.camera_attributes==camera and is_equal_approx(sun.light_intensity_lux,90000.0),label+" actual physical camera assigned and daylight lux")
				check((env.sky.sky_material is ProceduralSkyMaterial if compat else env.sky.sky_material==pano) and env.ambient_light_source==Environment.AMBIENT_SOURCE_SKY and env.background_intensity==(18000.0 if compat else 12500.0),label+" actual physical sky intensity and ambient")
			else:
				check(is_equal_approx(sun.light_intensity_lux,1.0) and sun.light_energy<=1.2 and env.background_intensity==1.0,label+" bounded normalized sun and sky")
				check(env.sky.sky_material is ProceduralSkyMaterial and env.ambient_light_sky_contribution==0.0 and env.ambient_light_energy<.5,label+" normalized blue sky and no HDR ambient blowout")
				if compat:check(en.camera_attributes==null,label+" nonphysical Web-compatible fixed camera")
			if compat:check(not env.volumetric_fog_enabled and not env.sdfgi_enabled and env.tonemap_mode==Environment.TONE_MAPPER_FILMIC,label+" safe actual GL profile")
			print("EVEREST VISUAL CALIBRATION ",label," sun_lux=",sun.light_intensity_lux," sun_energy=",sun.light_energy," sky_intensity=",env.background_intensity," ambient=",env.ambient_light_energy," exposure=",is_instance_valid(en.camera_attributes))
			en.free();sun.free()
	var world:=EverestTerrain.new()
	root.add_child(world)
	world.build()
	await physics_frame
	check(world.visual_material.shader.resource_path=="res://shaders/everest_geospatial.gdshader","actual terrain material matched")
	for name in ["snow_albedo","snow_normal","snow_roughness","rock_albedo","rock_normal","rock_roughness","snow_patch_albedo","scree_albedo","ice_albedo","ice_roughness"]:
		var tex=world.visual_material.get_shader_parameter(name)
		check(tex is Texture2D and tex.get_width()>=1024,name+" actual photographic texture bound")
	var summit:=world.summit_position()
	check(absf(world.altitude_m(summit.y)-8736.64)<1.0,"unchanged real survey summit altitude")
	var q:=PhysicsRayQueryParameters3D.create(summit+Vector3.UP*30,summit-Vector3.UP*30,1)
	var hit:=root.world_3d.direct_space_state.intersect_ray(q)
	check(not hit.is_empty() and absf(float(hit.position.y)-summit.y)<.05,"actual survey Jolt summit collision unchanged")
	print("EVEREST VISUAL CALIBRATION QA ",checks," checks, ",failures," failures.")
	quit(1 if failures>0 else 0)
