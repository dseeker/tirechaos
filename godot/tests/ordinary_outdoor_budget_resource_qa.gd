extends SceneTree
# Small real-resource regression for the desktop policy; no terrain or
# renderer draw is needed, and no FPS or pixel claim is made.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func parameters(en:WorldEnvironment)->Dictionary:
	var e:=en.environment;var c:CameraAttributesPhysical=en.camera_attributes
	return {"sky":e.sky,"sky_material":e.sky.sky_material,"sky_radiance":e.sky.radiance_size,"sky_mode":e.sky.process_mode,"sky_intensity":e.background_intensity,"sky_energy":e.background_energy_multiplier,"ambient":e.ambient_light_energy,"exposure":e.tonemap_exposure,"fog_density":e.fog_density,"fog_color":e.fog_light_color,"ao_radius":e.ssao_radius,"ao_intensity":e.ssao_intensity,"il_radius":e.ssil_radius,"il_intensity":e.ssil_intensity,"volume_density":e.volumetric_fog_density,"volume_length":e.volumetric_fog_length,"glow_bloom":e.glow_bloom,"glow_intensity":e.glow_intensity,"aperture":c.exposure_aperture,"shutter":c.exposure_shutter_speed,"iso":c.exposure_sensitivity}
func run()->void:
	check(DesktopVisualQuality.outdoor_budget_allowed("forward_plus",false,true),"physical desktop policy enabled")
	check(not DesktopVisualQuality.outdoor_budget_allowed("gl_compatibility",false,true),"native GL untouched")
	check(not DesktopVisualQuality.outdoor_budget_allowed("forward_plus",true,true),"Web untouched")
	check(not DesktopVisualQuality.outdoor_budget_allowed("forward_plus",false,false),"nonphysical desktop untouched")
	var settings:=root.get_node("PlayerSettings")
	for biome in 6:
		# Distinct authored subsets (including all-off and volcanic glow)
		# prove we never force a previously disabled effect on.
		var en:=WorldEnvironment.new();en.environment=Environment.new();en.environment.sky=Sky.new()
		var env:=en.environment;env.sky.sky_material=ProceduralSkyMaterial.new()
		env.background_intensity=11000.0+biome*1000.0;env.background_energy_multiplier=.94;env.ambient_light_energy=.81
		env.tonemap_exposure=1.05;env.fog_density=.00022+biome*.00003;env.fog_light_color=Color("#b2c7d7")
		env.ssao_enabled=biome!=4;env.ssil_enabled=biome not in [1,4];env.volumetric_fog_enabled=biome not in [2,4];env.glow_enabled=biome!=4
		env.ssao_radius=1.15;env.ssao_intensity=1.12;env.ssil_radius=2.2;env.ssil_intensity=.48
		env.volumetric_fog_density=.00015+biome*.00001;env.volumetric_fog_length=110.0+biome*10
		env.glow_bloom=.018;env.glow_intensity=.18
		var camera:=CameraAttributesPhysical.new();camera.exposure_aperture=8.0;camera.exposure_shutter_speed=250+biome*50;camera.exposure_sensitivity=125
		en.camera_attributes=camera
		root.add_child(en)
		var authored:=DesktopVisualQuality.outdoor_effects(env)
		var before:=parameters(en)
		settings.set_value("quality",biome%2,false)
		check(DesktopVisualQuality.install_outdoor_budget(en,en,biome),"biome "+str(biome)+" actual authored subset registered")
		check(en.get_meta(DesktopVisualQuality.OUTDOOR_AUTHORED_META)==authored,"actual authored effect snapshot before applying low tier")
		for tier in [0,1,2,3,0,2]:
			settings.set_value("quality",tier,false)
			var active:=DesktopVisualQuality.outdoor_effects(env)
			var expected:={"ssao":authored.ssao and tier>=1,"ssil":authored.ssil and tier>=2,"volumetric_fog":authored.volumetric_fog and tier>=2,"glow":authored.glow and (tier>=1 or biome==3)}
			check(active==expected,"biome "+str(biome)+" tier "+str(tier)+" genuine effect flags "+str(active))
			check(parameters(en)==before,"physical/material/atmosphere numeric parameters invariant")
		settings.set_value("quality",0,false)
		check(DesktopVisualQuality.install_outdoor_budget(en,en,biome),"repeat registration supported")
		settings.set_value("quality",2,false)
		check(DesktopVisualQuality.outdoor_effects(env)==authored,"repeat registration cannot snapshot disabled state")
		var report:=DesktopVisualQuality.outdoor_budget_report(en)
		check(report.authored==authored and report.active==authored and report.biome==biome,"real resource report exposes both actual and authored effects")
		en.free()
	settings.set_value("quality",2,false)
	print("ORDINARY OUTDOOR BUDGET RESOURCE QA %d assertions, %d failures"%[checks,failures])
	quit(1 if failures>0 else 0)
