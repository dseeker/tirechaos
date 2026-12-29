extends "res://tests/swiss_calibrated_scene_exposure_ambient.gd"
## Same native scenic physical/temporary meter/source projection and two
## real ordinary views, but never changes exposure from the QA code.
## Actual production opt-in must already have been applied by source stage.
func apply_scene_arm()->void:
 assert(meter_arm in ["stock","exposure","negative"])
 var a:=OS.get_cmdline_user_args();var active:=meter_arm=="exposure"
 assert(("--swiss-one-stop-exposure" in a)==(meter_arm!="stock") and ("--no-swiss-one-stop-exposure" in a)==(meter_arm=="negative"))
 assert(ExperimentalFeatures.runtime_requested(&"swiss_one_stop_exposure")==active and RenderingServer.get_rendering_device()!=null)
 var settings:=root.get_node("PlayerSettings");assert(not settings.experimental_values["swiss_one_stop_exposure"])
 var q:=meter_env()
 assert(q.camera_aperture==8.0 and q.camera_iso==100.0 and q.camera_shutter_inverse_s==(320.0 if active else 640.0) and not q.auto_exposure)
 assert(absf(q.sky_intensity-13000.0)<.0001 and absf(q.sun_lux-82500.0)<.0001 and absf(q.ambient_sky_contribution-1.0)<.0001 and absf(q.ambient_energy-.88)<.0001 and q.exposure==1.0 and not q.adjustments_enabled)
 # Intentionally no setter here. Original and active source environment
 # must be identical within each arm and differ only shutter/EV across.
 print("ACTUAL SWISS ONE STOP SOURCE CAMERA BINDING ",JSON.stringify({"arm":meter_arm,"actual_native_source_binding":active,"actual_saved_off":not settings.experimental_values["swiss_one_stop_exposure"],"source_shutter_inverse_s":q.camera_shutter_inverse_s,"source_no_qa_mutation":true}))
