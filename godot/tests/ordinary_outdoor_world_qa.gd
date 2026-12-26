extends SceneTree
# Real production MountainWorld._lighting for all six ordinary biomes,
# including authored Dolomite/Caldera overrides. No meshes, terrain build
# or physics playtest; verify actual WorldEnvironment/Light/Camera resources.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func make_world(biome:int,detailed:bool)->MountainWorld:
	var w:=MountainWorld.new();w.biome=biome
	w.theme=int(MountainWorld.BIOMES[biome].theme)
	root.add_child(w);w._lighting(detailed)
	return w
func release_world(w:MountainWorld)->void:
	# The lighting-only fixture deliberately never calls build(), which
	# normally parents these two nodes. They remain fixture-owned here.
	if is_instance_valid(w.targets) and w.targets.get_parent()==null:w.targets.free()
	if is_instance_valid(w.debris) and w.debris.get_parent()==null:w.debris.free()
	w.free()
func environment(w:MountainWorld)->WorldEnvironment:
	for child in w.get_children():
		if child is WorldEnvironment:return child
	return null
func daylight(w:MountainWorld)->DirectionalLight3D:
	for child in w.get_children():
		if child is DirectionalLight3D:return child
	return null
func photometric_values(w:MountainWorld)->Dictionary:
	var e:=w.env;var c:=w.exposure;var sun:=daylight(w)
	return {"sky":e.sky,"sky_material":e.sky.sky_material,"sky_radiance":e.sky.radiance_size,"sky_mode":e.sky.process_mode,"sky_intensity":e.background_intensity,"sky_energy":e.background_energy_multiplier,"ambient":e.ambient_light_energy,"exposure":e.tonemap_exposure,"tone":e.tonemap_mode,"fog_density":e.fog_density,"fog_color":e.fog_light_color,"fog_energy":e.fog_light_energy,"fog_aerial":e.fog_aerial_perspective,"ao_radius":e.ssao_radius,"ao_intensity":e.ssao_intensity,"ao_sharpness":e.ssao_sharpness,"ao_light":e.ssao_light_affect,"il_radius":e.ssil_radius,"il_intensity":e.ssil_intensity,"volume_density":e.volumetric_fog_density,"volume_length":e.volumetric_fog_length,"volume_albedo":e.volumetric_fog_albedo,"glow_bloom":e.glow_bloom,"glow_intensity":e.glow_intensity,"aperture":c.exposure_aperture,"shutter":c.exposure_shutter_speed,"iso":c.exposure_sensitivity,"sun_lux":sun.light_intensity_lux,"sun_direction":sun.basis.z,"sun_temperature":sun.light_temperature}
func run()->void:
	var settings:=root.get_node("PlayerSettings")
	settings.set_value("outdoor_atmosphere",0,false)
	for biome in 6:
		settings.set_value("quality",2,false)
		var w:=make_world(biome,true)
		var en:=environment(w);var e:=w.env
		var authored:=DesktopVisualQuality.outdoor_effects(e)
		var baseline:=photometric_values(w)
		var name:=str(MountainWorld.BIOMES[biome].name)
		check(en!=null and en.is_in_group(DesktopVisualQuality.OUTDOOR_ENV_GROUP) and not en.is_in_group(DesktopVisualQuality.SURVEYED_ENV_GROUP),name+" actual stage registers independent ordinary environment")
		check(en.get_meta(DesktopVisualQuality.OUTDOOR_AUTHORED_META)==authored,name+" default High is exact authored effect selection")
		check(authored.ssao and authored.ssil and authored.volumetric_fog and authored.glow,name+" all original detailed desktop effects remain enabled")
		print("ACTUAL ORDINARY DAYLIGHT ",JSON.stringify({"biome":biome,"name":name,"sun_lux":baseline.sun_lux,"sky_intensity":baseline.sky_intensity,"fog_density":baseline.fog_density,"volume_density":baseline.volume_density,"volume_length":baseline.volume_length,"authored":authored}))
		for tier in [0,1,2,3,0,2]:
			settings.set_value("quality",tier,false)
			var actual:=DesktopVisualQuality.outdoor_effects(e)
			var expected:={"ssao":authored.ssao and tier>=1,"ssil":authored.ssil and tier>=2,"volumetric_fog":authored.volumetric_fog and tier>=2,"glow":authored.glow and (tier>=1 or biome==3)}
			check(actual==expected,name+" tier "+str(tier)+" actual resource budget")
			check(photometric_values(w)==baseline,name+" tier "+str(tier)+" exact authored photometric and material parameters")
		var report:Dictionary=root.get_node("GPUCapture").report()
		check(report.has("ordinary_outdoor_budget") and report.ordinary_outdoor_budget.active==authored and report.ordinary_outdoor_budget.biome==biome,name+" F7 reads stage's actual quality state")
		release_world(w)
	settings.set_value("quality",0,false)
	var low:=make_world(3,true);var low_en:=environment(low)
	check(low_en.get_meta(DesktopVisualQuality.OUTDOOR_AUTHORED_META).volumetric_fog and not low.env.volumetric_fog_enabled and low.env.glow_enabled,"actual initial Performance reload preserves Caldera glow and remembers authored volume")
	settings.set_value("quality",2,false)
	check(low.env.volumetric_fog_enabled and low.env.ssil_enabled,"actual initial Performance world restores High lighting live")
	release_world(low)
	var cheap:=make_world(0,false)
	check(DesktopVisualQuality.outdoor_effects(cheap.env)=={"ssao":false,"ssil":false,"volumetric_fog":false,"glow":false},"actual low-detail authored stage never forces effects on at High")
	release_world(cheap)
	# Exercise the actual atmosphere state update while the render pass is
	# disabled. Changing tier must not leave the old altitude's fog values
	# frozen until the next movement threshold.
	settings.set_value("outdoor_atmosphere",1,false)
	settings.set_value("quality",2,false)
	var dynamic:=make_world(0,true)
	var pilot:OutdoorAtmospherePilot=dynamic.get_node_or_null("OutdoorAtmospherePilot")
	check(is_instance_valid(pilot),"actual atmospheric HDRI profile installed")
	if is_instance_valid(pilot):
		settings.set_value("quality",0,false)
		check(not dynamic.env.volumetric_fog_enabled,"dynamic lower tier suspends volume draw")
		var previous:=dynamic.env.volumetric_fog_density
		pilot.set_view(4800.0,43.1,0.0,true)
		var wanted:=minf(.00012,dynamic.env.fog_density*.22)
		check(absf(dynamic.env.volumetric_fog_density-wanted)<.0000001 and absf(previous-wanted)>.0000001,"actual atmospheric altitude keeps authored density current while drawing disabled")
		settings.set_value("quality",2,false)
		check(dynamic.env.volumetric_fog_enabled and absf(dynamic.env.volumetric_fog_density-wanted)<.0000001,"High restores volume with latest altitude state and no stale fog")
	release_world(dynamic)
	settings.set_value("outdoor_atmosphere",0,false);settings.set_value("quality",2,false)
	print("ORDINARY OUTDOOR WORLD QA %d assertions, %d failures"%[checks,failures])
	quit(1 if failures>0 else 0)
