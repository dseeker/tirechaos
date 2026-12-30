extends RefCounted
## Whole-playable-stage visual-only original measured source fan LOD.
## Active Jolt/fine terrain and 2m contact detail remain authoritative.
static func policy(requested:bool,renderer:String,web:bool,mobile:bool,actual_device:bool,complete_archive:bool,baseline_stride:int,terrain3d_requested:bool)->bool:
 return requested and renderer=="forward_plus" and not web and not mobile and actual_device and complete_archive and baseline_stride==4 and not terrain3d_requested
static func live_policy(complete_archive:bool,baseline_stride:int)->bool:
 return policy(ExperimentalFeatures.runtime_requested(&"swiss_complete_coarse20_review"),RenderingServer.get_current_rendering_method(),OS.has_feature("web"),OS.has_feature("mobile"),RenderingServer.get_rendering_device()!=null,complete_archive,baseline_stride,ExperimentalFeatures.runtime_requested(&"terrain3d_swiss"))
