extends RefCounted
## Existing authored width variation is already used by the far source
## impostor. Preserve the same variation on near/mid mature tree instances.
## No tree sites, heights, collision/trunk cylinders or physics state change.
static func choice(requested:bool,renderer:String,web:bool,mobile:bool,device:bool,mature:bool,yaw:float,scale:float,width:float)->Basis:
 var coherent:=requested and renderer=="forward_plus" and not web and not mobile and device and mature and is_finite(width) and width>=.65 and width<=1.05
 # Existing far width range uses float32/64 values from deterministic RNG.
 # Leave out-of-range or unknown source values on original uniform path.
 return Basis(Vector3.UP,yaw).scaled(Vector3(scale*width,scale,scale*width) if coherent else Vector3.ONE*scale)
static func live_basis(yaw:float,scale:float,width:float,mature:bool)->Basis:
 return choice(ExperimentalFeatures.runtime_requested(&"swiss_foliage_width_coherent"),RenderingServer.get_current_rendering_method(),OS.has_feature("web"),OS.has_feature("mobile"),RenderingServer.get_rendering_device()!=null,mature,yaw,scale,width)
