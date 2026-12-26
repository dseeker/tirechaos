extends SceneTree
# Lightweight actual Environment resource policy test. No GPU/render claim.
var passed:=0
var failed:=0
func _initialize()->void:
	call_deferred("run")
func check(ok:bool,label:String)->void:
	if ok:passed+=1
	else:failed+=1
	print(("PASS " if ok else "FAIL ")+label)
func fixture()->Environment:
	var env:=Environment.new()
	env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy=.94
	env.tonemap_mode=Environment.TONE_MAPPER_AGX
	env.tonemap_exposure=1.05
	env.background_intensity=14500.0
	env.ssao_enabled=true
	env.ssao_radius=1.15
	env.ssao_intensity=1.12
	env.ssil_enabled=true
	env.ssil_intensity=.48
	env.fog_enabled=true
	env.fog_density=.00044
	return env
func fields(e:Environment)->Array:
	return [e.ambient_light_energy,e.ssao_enabled,e.ssao_radius,e.ssao_intensity,e.ssao_power,e.ssao_sharpness,e.ssao_light_affect,e.ssao_ao_channel_affect,e.tonemap_mode,e.tonemap_exposure,e.background_intensity,e.ssil_enabled,e.ssil_intensity,e.fog_enabled,e.fog_density]
func run()->void:
	var base:=fixture()
	var original:=fields(base)
	check(not DesktopVisualQuality.apply_outdoor_contact_look(base,0,true,"forward_plus",true,false) and fields(base)==original,"default unchanged")
	for renderer in ["gl_compatibility","mobile","dummy"]:
		check(not DesktopVisualQuality.apply_outdoor_contact_look(base,0,true,renderer,true,true) and fields(base)==original,"renderer excluded: "+renderer)
	check(not DesktopVisualQuality.apply_outdoor_contact_look(base,0,false,"forward_plus",true,true) and fields(base)==original,"low visual path unchanged")
	check(not DesktopVisualQuality.apply_outdoor_contact_look(base,0,true,"forward_plus",false,true) and fields(base)==original,"nonphotometric path unchanged")
	for b in [2,3,4,5]:
		check(not DesktopVisualQuality.apply_outdoor_contact_look(base,b,true,"forward_plus",true,true) and fields(base)==original,"dedicated stage excluded %d"%b)
	var e:=fixture()
	check(DesktopVisualQuality.apply_outdoor_contact_look(e,0,true,"forward_plus",true,true),"sunny Irish profile applied")
	check(is_equal_approx(e.ambient_light_energy,.752),"Irish sky contribution 20% lower")
	check(is_equal_approx(e.ssao_radius,1.28) and is_equal_approx(e.ssao_intensity,1.50) and is_equal_approx(e.ssao_light_affect,.12) and is_equal_approx(e.ssao_ao_channel_affect,.12),"local cavity/contact calibration")
	check(fields(e).slice(8)==original.slice(8),"actual exposure, sky brightness, tonemapper, SSIL and fog preserved")
	var high:=fixture()
	high.ambient_light_energy=1.08
	check(DesktopVisualQuality.apply_outdoor_contact_look(high,1,true,"forward_plus",true,true) and is_equal_approx(high.ambient_light_energy,.972),"overcast Highland retains 90% indirect fill")
	var wrong:=fixture()
	wrong.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	var prior:=fields(wrong)
	check(not DesktopVisualQuality.apply_outdoor_contact_look(wrong,0,true,"forward_plus",true,true) and fields(wrong)==prior,"authored constant ambient override respected")
	print("DESKTOP OUTDOOR CONTACT QA %d assertions, %d failures"%[passed+failed,failed])
	quit(1 if failed>0 else 0)
