extends SceneTree
## Small genuine native shader first-draw preflight, no game project,
## no gameplay/art claim. Compile actual original/positive shader paths and
## bind actual signed source resource on temporary source-position plane.
const PATHS:=["res://shaders/swiss_geospatial.gdshader","res://shaders/swiss_geospatial_local_residual.gdshader","res://shaders/swiss_geospatial_detail.gdshader","res://shaders/swiss_geospatial_detail_local_residual.gdshader"]
const DATA:="res://assets/elevation/swiss/local_residual/normal_delta.res"
const DATA_SOURCE_SHA:="c75cc35fa0aad23ee5e54641918008b54778411bd7409aa809d8642e3a6397f3"
const DATA_RUNTIME_SHA:="718bf8616f3d38536575075b187e331a66b71d8fe2d83e21b846d81c11f9b5d3"
func _initialize()->void:call_deferred("run")
func digest(raw:PackedByteArray)->String:
 var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(raw);return h.finish().hex_encode()
func run()->void:
 var out:="";var idx:=-1
 for a in OS.get_cmdline_user_args():
  if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
  elif a.begins_with("--selected-cpu-index="):idx=a.trim_prefix("--selected-cpu-index=").to_int()
 if out.is_empty() or idx<0 or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan":quit(2);return
 assert(FileAccess.get_sha256(DATA)==DATA_SOURCE_SHA)
 var im:=load(DATA) as Image;assert(im!=null and im.get_size()==Vector2i(400,400) and im.get_format()==Image.FORMAT_RGBAH and im.has_mipmaps() and digest(im.get_data())==DATA_RUNTIME_SHA)
 var tx:=ImageTexture.create_from_image(im);assert(tx!=null and tx.get_size()==Vector2(400,400))
 var device:=RenderingServer.get_rendering_device();assert(device!=null)
 var capacity:int=device.limit_get(RenderingDevice.LIMIT_MAX_TEXTURES_PER_SHADER_STAGE);assert(capacity>=12)
 var plane:=MeshInstance3D.new();var geom:=PlaneMesh.new();geom.size=Vector2(3,3);plane.mesh=geom;root.add_child(plane)
 var point:=Vector3(-457.25,1563.07543945312,461.25);var normal:=Vector3(-.394055902957916,.597998201847076,-.697938442230225).normalized()
 var x:=normal.cross(Vector3.FORWARD).normalized();var z:=x.cross(normal).normalized();plane.global_transform=Transform3D(Basis(x,normal,z),point)
 var sun:=DirectionalLight3D.new();root.add_child(sun);sun.basis=Basis.looking_at(-Vector3(-.43,.68,.59).normalized(),Vector3.UP);sun.light_intensity_lux=82500.0;sun.light_energy=1.0;sun.shadow_enabled=false
 var cam:=Camera3D.new();root.add_child(cam);cam.global_position=point+normal*5.0+Vector3.UP*2.;cam.look_at(point);cam.current=true
 var physical:=CameraAttributesPhysical.new();physical.exposure_aperture=8.;physical.exposure_sensitivity=100.;physical.exposure_shutter_speed=640.;physical.auto_exposure_enabled=false;cam.attributes=physical
 var result:Array=[]
 for i in PATHS.size():
  var enhanced:=i>=2;var positive:=i%2==1;var expected:int=11+(5 if enhanced else 0)+(1 if positive else 0)
  if capacity<expected:
   assert(enhanced);result.append({"path":PATHS[i],"capacity_fallback_unrendered":true,"required_samplers":expected});continue
  var s:=load(PATHS[i]) as Shader;assert(s!=null)
  var m:=ShaderMaterial.new();m.shader=s
  if positive:m.set_shader_parameter("swiss_local_normal_delta",tx)
  if enhanced:m.set_shader_parameter("swiss_surface_detail_enabled",true)
  plane.material_override=m
  # Actual native submit and draw (not headless shader parsing only).
  for frame in 8:await RenderingServer.frame_post_draw
  var image:=root.get_texture().get_image();assert(image!=null and not image.is_empty() and image.get_size()==Vector2i(320,180))
  var dest:=out.path_join("shader-%d.png"%i);assert(image.save_png(dest)==OK)
  var names:Array[String]=[]
  for u in s.get_shader_uniform_list():
   if int(u.type)==TYPE_OBJECT:names.append(String(u.name))
  names.sort();assert(names.size()==expected and ("swiss_local_normal_delta" in names)==positive)
  var actual_texture:={}
  if positive:
   var actual_tx:=m.get_shader_parameter("swiss_local_normal_delta") as Texture2D;assert(actual_tx==tx)
   var runtime_image:=actual_tx.get_image();assert(runtime_image!=null and runtime_image.has_mipmaps() and runtime_image.get_format()==Image.FORMAT_RGBAH and digest(runtime_image.get_data())==DATA_RUNTIME_SHA)
   actual_texture={"actual_runtime_texture_readback_sha":digest(runtime_image.get_data()),"actual_runtime_texture_mips":runtime_image.get_mipmap_count(),"actual_runtime_readback_not_user_gpu_proof":true}
  result.append({"path":PATHS[i],"source_shader_sha":FileAccess.get_sha256(PATHS[i]),"actual_draw":true,"actual_source_plane_not_gameplay":true,"actual_sampler_names":names,"actual_sampler_count":names.size(),"actual_texture_binding":actual_texture,"raw_png_sha256":FileAccess.get_sha256(dest)})
  # Keep partially successful real source preflight results on any RED.
  var partial:=FileAccess.open(out.path_join("partial.json"),FileAccess.WRITE);partial.store_string(JSON.stringify(result));partial.close()
 var report:={"actual_native_tiny_first_draw":true,"actual_gameplay_claim":false,"actual_art_acceptance":false,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"requested_cpu_index":idx,"actual_device_texture_stage_limit":capacity,"rows":result}
 var f:=FileAccess.open(out.path_join("report.json"),FileAccess.WRITE);f.store_string(JSON.stringify(report));f.close();print("SWISS ACTUAL NATIVE SOURCE SHADER FIRST DRAW ",JSON.stringify(report));quit(0)
