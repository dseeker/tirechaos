extends SceneTree
# Original real scene and unchanged physics. Headless/Forward+ arm. Native
# inspection camera is read-only showcase after launch witness, not gameplay.
var g:Variant
var checks:=0
var failures:=0
var arm:=""
var out:=""
var source:=""
var frames:Array[Dictionary]=[]
var native:=false
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1
 print(("PASS " if ok else "FAIL ")+label)
func arg(key:String)->String:
 for a in OS.get_cmdline_user_args():
  if a.begins_with(key+"="):return a.trim_prefix(key+"=")
 return ""
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func digest(data:PackedByteArray)->String:
 var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(data);return h.finish().hex_encode()
func snap(name:String,cam:Camera3D)->void:
 RenderingServer.render_loop_enabled=true
 await process_frame
 await RenderingServer.frame_post_draw
 var im:=root.get_texture().get_image()
 check(im!=null and im.get_size()==Vector2i(1280,720) and im.save_png(out.path_join(name+".png"))==OK,"actual native "+name+" 1280x720")
 frames.append({"file":name+".png","eye":vec(cam.global_position),"forward":vec(-cam.global_basis.z),"fov":cam.fov,"resolution":[1280,720]})
 RenderingServer.render_loop_enabled=false
func shot(world:MountainWorld,index:int)->DirectionalLight3D:
 for child in world.get_children():
  if child is DirectionalLight3D:return child
 return null
func run()->void:
 arm=arg("--afternoon-arm");out=arg("--capture-dir");source=arg("--source-sha")
 if arm not in ["stock","positive","negative"] or out.is_empty() or source.length()!=40:quit(2);return
 native=DisplayServer.get_name()!="headless";DirAccess.make_dir_recursive_absolute(out)
 if native:RenderingServer.render_loop_enabled=false
 g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);current_scene=g
 for i in 12:await physics_frame
 var world:MountainWorld=g.world;var p:=world.regional_profile as IrishRegionalTerrain
 check(g.state=="READY" and g.tire.freeze and world.biome==0 and p!=null and p.rolling_meadows_active,"actual same Irish READY and rolling world")
 check(world.has_irish_meadow_water() and world.lake_materials.size()==4 and world.regional_stream.irish_visual_spacings.size()==54,"same actual all-water and 2m wetland source LOD")
 var on:=arm=="positive"
 check(world.irish_meadow_afternoon_active==on and ExperimentalFeatures.runtime_requested(&"irish_meadow_afternoon_review")==on,"actual latched source opt-in or explicit negative")
 var env:Environment=world.env;var mat:=env.sky.sky_material as ShaderMaterial;var sun:=shot(world,0)
 if mat==null or sun==null:check(false,"missing actual sky/sun");quit(2);return
 var photo:=mat.get_shader_parameter("panorama") as Texture2D
 var path:=MountainWorld.IRISH_AFTERNOON_SKY if on else "res://assets/skies/sunflowers_puresky.hdr"
 check(photo!=null and photo.resource_path==path and photo.get_size()==Vector2(2048,1024),"actual original HDR resource and 2K size")
 check(mat.shader.resource_path==("res://shaders/irish_afternoon_horizon.gdshader" if on else "res://shaders/irish_regional_sky.gdshader"),"actual corrected optional source-horizon shader, original OFF exact")
 var az:=deg_to_rad(214.892578125 if on else 216.0);var e:=deg_to_rad(28.388671875 if on else 43.1)
 var direct:=Vector3(sin(az)*cos(e),sin(e),-cos(az)*cos(e))
 check(world.sky_sun_direction.distance_to(direct)<.00001 and sun.global_basis.z.distance_to(direct)<.00001,"actual real source solar vector and light basis")
 check(is_equal_approx(sun.light_intensity_lux,76000. if on else 64000.) and is_equal_approx(sun.light_temperature,5500. if on else 5900.),"actual authored physical sun calibration")
 var water:Array=[]
 for m in world.lake_materials:
  var tex:=m.get_shader_parameter("sky_panorama") as Texture2D;var d:Vector3=m.get_shader_parameter("sun_direction")
  check(tex!=null and tex.resource_path==path and d.distance_to(direct)<.00001,"actual water material matches chosen HDR and sun")
  water.append({"photo":tex.resource_path if tex!=null else "","direction":vec(d)})
 var geo:Array=[]
 for j in 17:
  for i in 25:
   var q:Vector2=p.minimum+p.dimensions()*Vector2(float(i)/24,float(j)/16)
   geo.append([q.x,q.y,p.height(q.x,q.y),p.collision_height(q.x,q.y),world.surface_kind(q.x,q.y)])
 var targets:Array=[]
 for child in world.targets.get_children():
  if child is Node3D:targets.append([String(child.name),vec(child.global_position)])
 var collision:Array=[]
 for k:Vector2i in world.regional_stream.fine:
  var shape:CollisionShape3D=world.regional_stream.fine[k].shape
  var concave:=shape.shape as ConcavePolygonShape3D
  collision.append({"key":[k.x,k.y],"position":vec(shape.position),"sha":digest(concave.get_faces().to_byte_array()) if concave!=null else "missing"})
 collision.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return str(a.key)<str(b.key))
 check(not collision.is_empty() and not targets.is_empty(),"actual collision and target witness")
 var camera_attributes:=world.exposure
 var camera_policy:Dictionary={"aperture":camera_attributes.exposure_aperture,"shutter":camera_attributes.exposure_shutter_speed,"iso":camera_attributes.exposure_sensitivity,"tonemap":env.tonemap_mode,"exposure":env.tonemap_exposure,"shadow_distance":sun.directional_shadow_max_distance,"splits":[sun.directional_shadow_split_1,sun.directional_shadow_split_2,sun.directional_shadow_split_3],"shadow_mode":sun.directional_shadow_mode}
 if native:await snap("ready",g.camera)
 check(g.launch_button.visible and not g.launch_button.disabled,"actual ordinary launch UI available")
 g.launch_button.pressed.emit()
 check(g.state=="RUNNING" and not g.tire.freeze,"actual ordinary launch accepted")
 var motion:Array=[]
 for i in 360:
  await physics_frame
  var k:int=g.tick
  if k in [30,60,120,180,240] and (motion.is_empty() or int(motion[-1].tick)!=k):
   var ids:Array=g.career_hits.hits.keys();ids.sort()
   motion.append({"tick":k,"p":vec(g.tire.position),"v":vec(g.tire.linear_velocity),"score":g.stage_score,"hit_ids":ids,"state":g.state})
  if k>=240 or g.state!="RUNNING":break
 check(motion.size()==5 and float(g.tire.linear_velocity.length())>0.1,"actual 240 solver ticks with motion")
 if native:
  await snap("run",g.camera)
  g.set_process(false);g.set_physics_process(false)
  for child in g.get_children():
   if child is CanvasLayer:child.hide()
  var cam:=Camera3D.new();g.add_child(cam);cam.current=true
  cam.fov=60;cam.near=.15;cam.far=8000.
  var sites:Array[Vector2]=[Vector2(105,-30),Vector2(337,-87)]
  for i in sites.size():
   var q:Vector2=sites[i];var pos:=Vector3(q.x,p.height(q.x,q.y),q.y)
   world.sync_region(pos,Vector3.ZERO)
   var look:=q+Vector2(85,30 if i==0 else -18)
   cam.global_position=pos+Vector3(-12,18,-7)
   cam.look_at(Vector3(look.x,p.height(look.x,look.y)+3,look.y))
   await snap("wide"+str(i),cam)
 var receipt:Dictionary={"source":source,"arm":arm,"native":native,"renderer":RenderingServer.get_current_rendering_method(),"device":RenderingServer.get_video_adapter_name(),"checks":checks,"failures":failures,"photo":path,"direction":vec(direct),"sun":vec(sun.global_basis.z),"water":water,"camera_policy":camera_policy,"geometry":geo,"targets":targets,"collision":collision,"motion":motion,"frames":frames}
 var file:=FileAccess.open(out.path_join("receipt.json"),FileAccess.WRITE)
 if file==null:quit(2);return
 file.store_string(JSON.stringify(receipt));file.close()
 print("IRISH AFTERNOON QA ",checks-failures,"/",checks)
 if native:RenderingServer.render_loop_enabled=true
 quit(0 if failures==0 else 1)
