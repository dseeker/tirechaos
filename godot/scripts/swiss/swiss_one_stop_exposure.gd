extends RefCounted
## Exact separately qualified Swiss physical source-camera exposure only.
## Actual prior native scenic evidence: one stop (f/8 ISO100 640 ->320)
## improved real scene readability while preserving highlight headroom.
## No ambient/lighting/sky/post-processing changes, no other stages.
const STOCK_SHUTTER:=640.0
const REVIEW_SHUTTER:=320.0
static func choice(requested:bool,renderer:String,web:bool,compatibility:bool,physical:bool,actual_device:bool,aperture:float,iso:float,shutter:float,auto:bool)->float:
 if not requested or renderer!="forward_plus" or web or compatibility or not physical or not actual_device or auto:return shutter
 # Only the actual previously measured Swiss source baseline is qualified.
 # Never amplify or override another camera exposure/calibration.
 if aperture!=8.0 or iso!=100.0 or shutter!=STOCK_SHUTTER:return shutter
 return REVIEW_SHUTTER
static func install(camera:CameraAttributesPhysical,compatibility:bool,physical:bool)->bool:
 if camera==null or not ExperimentalFeatures.runtime_requested(&"swiss_one_stop_exposure"):return false
 var actual_device:=RenderingServer.get_rendering_device()!=null
 var old:=camera.exposure_shutter_speed
 var next:=choice(true,RenderingServer.get_current_rendering_method(),OS.has_feature("web"),compatibility,physical,actual_device,camera.exposure_aperture,camera.exposure_sensitivity,old,camera.auto_exposure_enabled)
 if next==old:return false
 camera.exposure_shutter_speed=next
 return true
