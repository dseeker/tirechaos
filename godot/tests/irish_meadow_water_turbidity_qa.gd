extends SceneTree
# Original real Free Exploration game scene; read-only fixed camera and
# temporary diagnostic VISUAL water hiding only for source-bed reference.
# No terrain, tire transform, collider, physics or career state writes.
var g:Variant
var checks:=0
var failures:=0
var arm:=""
var out:=""
var source:=""
var native:=false
var frames:Array[Dictionary]=[]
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
func snap(name:String,cam:Camera3D,diagnostic:bool=false)->void:
 RenderingServer.render_loop_enabled=true
 await process_frame
 await RenderingServer.frame_post_draw
 var im:=root.get_texture().get_image()
 check(im!=null and im.get_size()==Vector2i(1280,720) and im.save_png(out.path_join(name+".png"))==OK,"actual native "+name+" 1280x720")
 frames.append({"file":name+".png","eye":vec(cam.global_position),"forward":vec(-cam.global_basis.z),"fov":cam.fov,"resolution":[1280,720],"diagnostic_hidden_water":diagnostic})
 RenderingServer.render_loop_enabled=false
func point_clear(world:MountainWorld,eye:Vector3,focus:Vector3)->bool:
 for i in range(1,20):
  var at:=eye.lerp(focus,float(i)/20.)
  if at.y<world.surface_fx_height(at.x,at.z)+.035:return false
 return true
func oblique(world:MountainWorld,cam:Camera3D,eye_xz:Vector2,focus:Vector3,label:String)->void:
 var eye:=Vector3(eye_xz.x,maxf(world.height(eye_xz.x,eye_xz.y),focus.y)+3.5,eye_xz.y)
 for i in 12:
  if point_clear(world,eye,focus):break
  eye.y+=.75
 check(point_clear(world,eye,focus),"actual terrain-clear fixed "+label+" camera ray")
 cam.global_position=eye;cam.look_at(focus);cam.fov=52.
 await snap(label,cam)
func geometry(world:MountainWorld,p:IrishRegionalTerrain)->Dictionary:
 var result={"wet":[],"meshes":[],"lod":world.regional_stream.irish_visual_spacings.size()}
 for q in p.meadow_pond_sites:
  var c:Vector2=q.center;var r:Vector2=q.radii
  for x in range(-ceili(r.x*1.5),ceili(r.x*1.5)+1):
   for z in range(-ceili(r.y*1.5),ceili(r.y*1.5)+1):
    var at:=c+Vector2(x,z)
    result.wet.append([at.x,at.y,p.collision_height(at.x,at.y),p.meadow_water_site_at(at.x,at.y)])
 for i in range(99,809,4):
  var x:=float(i);var c:=IrishRegionalTerrain.MEADOWS.river_center(x)
  for z in range(-9,10):
   result.wet.append([x,c+z,p.collision_height(x,c+z),p.meadow_water_site_at(x,c+z)])
 for child in world.get_children():
  if child is MeshInstance3D and (str(child.name).begins_with("IrishMeadowPond_") or child.name=="IrishMeadowBrook"):
   var arr:Array=child.mesh.surface_get_arrays(0)
   result.meshes.append({"name":str(child.name),"vertices":arr[Mesh.ARRAY_VERTEX].size(),"indices":arr[Mesh.ARRAY_INDEX].size(),"positions_sha":digest(arr[Mesh.ARRAY_VERTEX].to_byte_array()),"indices_sha":digest(arr[Mesh.ARRAY_INDEX].to_byte_array()),"visible":child.visible})
 result["wet_count"]=result.wet.size();result["wet_sha"]=digest(JSON.stringify(result.wet).to_utf8_buffer());result.erase("wet")
 return result
func run()->void:
 arm=arg("--turbidity-arm");out=arg("--capture-dir");source=arg("--source-sha")
 if arm not in ["stock","positive","negative"] or out.is_empty() or source.length()!=40:quit(2);return
 native=DisplayServer.get_name()!="headless";DirAccess.make_dir_recursive_absolute(out)
 var staged_proof:="--staged-web-lighting-proof" in OS.get_cmdline_user_args()
 var physical_units:=bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",true))
 if staged_proof:
  check(native and RenderingServer.get_current_rendering_method()=="gl_compatibility" and not physical_units,"actual renderer startup uses the exact staged Web lighting project, not native physical lux")
  if failures>0:quit(2);return
 if native:RenderingServer.render_loop_enabled=false
 var save_before:=FileAccess.get_sha256("user://descent_career_v2.cfg") if FileAccess.file_exists("user://descent_career_v2.cfg") else "absent"
 g=load("res://scenes/descent_explore.tscn").instantiate();root.add_child(g);current_scene=g
 for i in 18:await physics_frame
 var world:MountainWorld=g.world;var p:=world.regional_profile as IrishRegionalTerrain
 check(g.state=="READY" and g.tire.freeze and g.exploration_mode and world.biome==0 and p!=null and p.rolling_meadows_active and p.natural_banks_active and p.pool_riffle_active,"actual same Irish Free Exploration READY and active pool")
 check(world.has_irish_meadow_water() and world.lake_materials.size()==4 and world.regional_stream.irish_visual_spacings.size()==54,"same actual all-water and wetland LOD")
 var art:=world.regional_landcover_art as RegionalLandcoverArt;var mat:=world.ground_material as ShaderMaterial;var on:=arm=="positive"
 check(art!=null and mat!=null and art.opening_atlas!=null and art.wetbed_active,"actual underlying physical wetbed in every optics arm")
 if art==null or mat==null:quit(2);return
 check(world._irish_water_optics_active() and ExperimentalFeatures.runtime_requested(&"irish_meadow_water_optics_review"),"actual same active real optical refraction in all arms")
 check(world._irish_water_turbidity_active()==on and ExperimentalFeatures.runtime_requested(&"irish_meadow_water_turbidity_review")==on,"actual independent turbidity latch default and negative")
 var textures:Array=[]
 for key in ["color","normal","orm"]:
  var t:=mat.get_shader_parameter("wetbed_"+key) as Texture2D
  check(t!=null and t.get_size()==Vector2(2048,2048),"real source wetbed "+key+" 2K")
  textures.append({"path":t.resource_path if t!=null else "","size":[t.get_width(),t.get_height()] if t!=null else []})
 var water:Array=[]
 for i in world.lake_materials.size():
  var m:ShaderMaterial=world.lake_materials[i]
  var expected_path:="res://shaders/irish_meadow_brook_optical.gdshader"
  if i<3:
   expected_path="res://shaders/irish_meadow_pond_optical_web.gdshader" if WebProfile.compatibility() else "res://shaders/irish_meadow_pond_optical.gdshader"
  check(m.shader.resource_path==expected_path and bool(m.get_shader_parameter("meadow_turbidity_review"))==on,"actual real optical shader and turbidity uniform site "+str(i))
  var sky:=m.get_shader_parameter("sky_panorama") as Texture2D
  var direction:Vector3=m.get_shader_parameter("sun_direction")
  check(sky!=null and sky.resource_path=="res://assets/skies/sunflowers_puresky.hdr" and direction.distance_to(world.sky_sun_direction)<.00001,"real cloudy HDR and sun site "+str(i))
  water.append({"shader":m.shader.resource_path,"sky":sky.resource_path if sky!=null else "","direction":vec(direction),"turbidity":bool(m.get_shader_parameter("meadow_turbidity_review"))})
 var geom:=geometry(world,p)
 var atlas_sha:=digest(art.opening_atlas.get_data())
 var panel:=g.exploration_panel as FreeExplorePanel
 check(panel!=null and panel.visible,"actual Free Exploration map UI")
 if panel==null:quit(2);return
 if native:
  panel.cancel_button.pressed.emit()
  var cam:=Camera3D.new();g.add_child(cam);cam.current=true
  cam.fov=52.;cam.near=.04;cam.far=8000.
  var t:Vector3=g.tire.position
  # Freeze only editor/test visual clock and camera; all captures occur
  # before ordinary launch and source water mesh visibility is restored.
  paused=true
  cam.global_position=t+Vector3(-1.4,1.25,1.4);cam.look_at(t+Vector3(.4,-.14,0));await snap("dry",cam)
  var pond:Dictionary=p.meadow_pond_sites[0];var center:Vector2=pond.center;var h:float=pond.level
  var pos:=Vector3(center.x,h,center.y);world.sync_region(pos,Vector3.ZERO)
  cam.global_position=pos+Vector3(-.9,8.5,-.6);cam.look_at(pos+Vector3(0.,-.12,0.));cam.fov=52.;await snap("pond_overhead",cam)
  if on:
   var mesh:=world.get_node("IrishMeadowPond_0") as MeshInstance3D;mesh.visible=false
   await snap("pond_real_opaque_bed_reference",cam,true)
   mesh.visible=true
  await oblique(world,cam,Vector2(119.5,-43.),Vector3(132.,h,-50.),"pond_oblique")
  var x:=440.;var z:=IrishRegionalTerrain.MEADOWS.river_center(x);var level:=IrishRegionalTerrain.MEADOWS.river_level(x)
  pos=Vector3(x,level,z);world.sync_region(pos,Vector3.ZERO)
  cam.global_position=pos+Vector3(-.8,7.5,-.4);cam.look_at(pos+Vector3(0.,-.10,0.));cam.fov=52.;await snap("brook_overhead",cam)
  if on:
   var mesh:=world.get_node("IrishMeadowBrook") as MeshInstance3D;mesh.visible=false
   await snap("brook_real_opaque_bed_reference",cam,true)
   mesh.visible=true
  var fx:=446.;var fz:=IrishRegionalTerrain.MEADOWS.river_center(fx);var fy:=IrishRegionalTerrain.MEADOWS.river_level(fx)
  await oblique(world,cam,Vector2(430.,25.),Vector3(fx,fy,fz),"brook_oblique")
  paused=false
  g.camera.current=true;cam.queue_free();panel.open()
  check(geometry(world,p)==geom,"all actual geometry and source mesh visibility restored after diagnostic capture")
 # Actual source-qualified pool-riffle near pond route; normal UI controls.
 var bank:=Vector2(125.,-45.);var center:Vector2=p.meadow_pond_sites[0].center
 panel.tire_picker.select(CareerProgress.TIRE_IDS.find("child_bike"))
 panel.x_spin.value=bank.x;panel.z_spin.value=bank.y
 await process_frame
 check(not panel.confirm_button.disabled and not world.in_lake(bank.x,bank.y),"independent actual dry bank accepted")
 if panel.confirm_button.disabled:quit(2);return
 panel.confirm_button.pressed.emit()
 for i in 60:
  if not panel.busy:break
  await physics_frame
 check(not panel.visible and not panel.busy and g.tire.freeze and g.exploration_origin.distance_to(bank)<.2,"actual placement applied via product")
 if panel.visible:quit(2);return
 g.aim_slider.value=rad_to_deg((center-bank).angle());g.power_slider.value=12.
 await process_frame
 check(absf(g.aim-(center-bank).angle())<.035 and absf(g.speed-12.)<.01 and g.launch_button.visible and not g.launch_button.disabled,"actual normal aim and launch controls")
 g.launch_button.pressed.emit()
 check(g.state=="RUNNING" and not g.tire.freeze,"actual ordinary launch")
 var motion:Array=[];var wet:=false;var exited:=false;var first:=-1
 for i in 1200:
  await physics_frame
  var k:int=g.tick
  if g.visited_water_sites.has(0):
   if not wet:wet=true;first=k
   if wet and not g.in_water and world.water_site_at(g.tire.position.x,g.tire.position.z)<0 and (Vector2(g.tire.position.x,g.tire.position.z)-center).dot((center-bank).normalized())>6.8:exited=true
  if k%12==0 or g.in_water or exited:motion.append({"tick":k,"p":vec(g.tire.position),"v":vec(g.tire.linear_velocity),"wet":g.in_water,"surface":g.surface_name,"site":g.active_water_site,"entries":g.water_entries})
  if exited or g.state=="RESULTS":break
 check(wet and exited and g.water_entries>0 and first>=0,"actual tire entered physical wetland and continued to dry far bank")
 var save_after:=FileAccess.get_sha256("user://descent_career_v2.cfg") if FileAccess.file_exists("user://descent_career_v2.cfg") else "absent"
 check(save_before==save_after,"actual Free Exploration no career save mutation")
 var receipt={"source":source,"arm":arm,"native":native,"renderer":RenderingServer.get_current_rendering_method(),"device":RenderingServer.get_video_adapter_name(),"staged_web_lighting_proof":staged_proof,"physical_units":physical_units,"checks":checks,"failures":failures,"atlas_sha":atlas_sha,"geometry":geom,"textures":textures,"water":water,"motion":motion,"first_wet":first,"wet_entries":g.water_entries,"exited":exited,"frames":frames}
 var file:=FileAccess.open(out.path_join("receipt.json"),FileAccess.WRITE)
 if file==null:quit(2);return
 file.store_string(JSON.stringify(receipt));file.close()
 print("IRISH WATER TURBIDITY QA ",checks-failures,"/",checks)
 if native:RenderingServer.render_loop_enabled=true
 quit(0 if failures==0 else 1)
