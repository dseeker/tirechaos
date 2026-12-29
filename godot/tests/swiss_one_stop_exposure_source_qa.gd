extends SceneTree
const Exposure=preload("res://scripts/swiss/swiss_one_stop_exposure.gd")
var checks:=0
var failed:=0
func check(ok:bool,label:String)->void:
 checks+=1;failed+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func _initialize()->void:
 check(Exposure.choice(true,"forward_plus",false,false,true,true,8.,100.,640.,false)==320.,"only exact qualified source camera receives one stop")
 check(Exposure.choice(false,"forward_plus",false,false,true,true,8.,100.,640.,false)==640.,"default and saved OFF keep source camera")
 check(Exposure.choice(true,"forward_plus",true,false,true,true,8.,100.,640.,false)==640.,"Web always original")
 check(Exposure.choice(true,"forward_plus",false,true,true,true,8.,100.,640.,false)==640.,"Compatibility always original")
 check(Exposure.choice(true,"mobile",false,false,true,true,8.,100.,640.,false)==640.,"mobile renderer original")
 check(Exposure.choice(true,"forward_plus",false,false,false,true,8.,100.,640.,false)==640.,"nonphysical lighting original")
 check(Exposure.choice(true,"forward_plus",false,false,true,false,8.,100.,640.,false)==640.,"missing actual native device original")
 check(Exposure.choice(true,"forward_plus",false,false,true,true,8.,100.,640.,true)==640.,"auto exposure camera original")
 check(Exposure.choice(true,"forward_plus",false,false,true,true,5.6,100.,640.,false)==640.,"different aperture original")
 check(Exposure.choice(true,"forward_plus",false,false,true,true,8.,200.,640.,false)==640.,"different ISO original")
 check(Exposure.choice(true,"forward_plus",false,false,true,true,8.,100.,500.,false)==500.,"different existing stage/source shutter never touched")
 check(Exposure.choice(true,"forward_plus",false,false,true,true,8.,100.,320.,false)==320.,"no double gain on already calibrated camera")
 check(not ExperimentalFeatures.defaults()["swiss_one_stop_exposure"] and not ExperimentalFeatures.validate({"swiss_one_stop_exposure":false})["swiss_one_stop_exposure"],"registered default and validated saved OFF")
 check(ExperimentalFeatures.cli_decision(&"swiss_one_stop_exposure",PackedStringArray(["--swiss-one-stop-exposure","--no-swiss-one-stop-exposure"]))==false,"explicit negative beats positive")
 var args:=OS.get_cmdline_user_args();var requested:bool="--swiss-one-stop-exposure" in args and "--no-swiss-one-stop-exposure" not in args
 check(ExperimentalFeatures.runtime_requested(&"swiss_one_stop_exposure")==requested,"actual source startup/CLI requested arm is explicit")
 var en:=WorldEnvironment.new();en.environment=Environment.new();var sun:=DirectionalLight3D.new();var cam:=CameraAttributesPhysical.new()
 SwissVisualCalibration.apply(en,sun,cam,false,true)
 check(cam.exposure_aperture==8. and cam.exposure_sensitivity==100. and cam.exposure_shutter_speed==640. and not cam.auto_exposure_enabled,"actual standard Swiss source physical camera unchanged in real dummy headless")
 check(en.environment.background_intensity==13000. and en.environment.ambient_light_sky_contribution==1. and absf(en.environment.ambient_light_energy-.88)<.00001 and sun.light_intensity_lux==82500. and en.environment.tonemap_exposure==1. and not en.environment.adjustment_enabled,"actual original physical source sky, ambient, direct and no post brightening")
 check(RenderingServer.get_rendering_device()==null and not Exposure.install(cam,false,true) and cam.exposure_shutter_speed==640.,"actual no native device keeps exact source camera and no native visual claim")
 en.free();sun.free()
 print("SWISS ONE STOP EXPOSURE SOURCE QA %d assertions, %d failures"%[checks,failed]);quit(failed)
