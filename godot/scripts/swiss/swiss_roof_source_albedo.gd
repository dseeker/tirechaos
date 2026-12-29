extends RefCounted
## Existing CC0 photographic roof scans have their own measured-looking
## source color variation; preserve most reflectance instead of multiplying
## by dark colored profile tints. Authored subtle neutral variation only,
## never above the source, no emission, HDR, lighting, texture or UV change.
const BASE:="res://assets/terrain/alpine_architecture/"
const FACTORS:=[1.0,.90,.88,.96] # authored neutral linear factors, not surveyed buildings
static func allowed(requested:bool,realist:bool,renderer:String,web:bool,compatibility:bool,physical:bool,actual_device:bool)->bool:
 return requested and realist and renderer=="forward_plus" and not web and not compatibility and physical and actual_device
static func neutral_tint(profile:int)->Color:
 var f:float=FACTORS[posmod(profile,FACTORS.size())]
 return Color(f,f,f,1.0).linear_to_srgb()
static func exact_source(material:StandardMaterial3D,role:String)->bool:
 if material==null or role not in ["slate","terracotta"] or not material.normal_enabled or material.uv1_triplanar:return false
 for row in [[material.albedo_texture,"_albedo.jpg"],[material.normal_texture,"_normal.jpg"],[material.roughness_texture,"_roughness.jpg"]]:
  var t:=row[0] as Texture2D
  if t==null or t.resource_path!=BASE+role+row[1] or t.get_width()!=1024 or t.get_height()!=1024:return false
 return true
static func apply_if_qualified(slate:StandardMaterial3D,terracotta:StandardMaterial3D,profile:int,requested:bool,realist:bool,renderer:String,web:bool,compatibility:bool,physical:bool,actual_device:bool)->bool:
 if not allowed(requested,realist,renderer,web,compatibility,physical,actual_device) or not exact_source(slate,"slate") or not exact_source(terracotta,"terracotta"):return false
 var tint:=neutral_tint(profile)
 slate.albedo_color=tint;terracotta.albedo_color=tint
 return true
static func install(slate:StandardMaterial3D,terracotta:StandardMaterial3D,profile:int,realist:bool,compatibility:bool)->bool:
 if not ExperimentalFeatures.runtime_requested(&"swiss_roof_source_albedo"):return false
 return apply_if_qualified(slate,terracotta,profile,true,realist,RenderingServer.get_current_rendering_method(),OS.has_feature("web"),compatibility,bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)),RenderingServer.get_rendering_device()!=null)
