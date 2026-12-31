extends SceneTree
# Original real Free Exploration placement and ordinary launch. Native fixed
# inspection camera only for rendered water substrate, never physics writes.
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
func pond(p:Vector3,q:Dictionary)->float:
 var offset:=Vector2(p.x,p.z)-Vector2(q.center);var radii:Vector2=q.radii;var level:float=q.level
 if absf(offset.x)>radii.x*1.2 or absf(offset.y)>radii.y*1.2:return 0.
 var rel:=offset/radii
 var angle:=atan2(rel.y,rel.x) if rel.length()>.00001 else 0.
 var shore:=rel.length()/(1.+.07*sin(angle*3.+level*.041)+.04*cos(angle*5.-.8))
 var depth:=level-p.y
 if shore>=1.02 or depth<=.025:return 0.
 return smoothstep(.025,.065,depth)
func brook(p:Vector3)->float:
 var x:=p.x
 if x<=99. or x>=808.:return 0.
 var center:=67.+22.*sin(x*.011+.7)+15.*sin(x*.024+.5)
 var width:float=(3.8+.65*sin(x*.022)+.35*cos(x*.039))*smoothstep(99.,116.,x)*(1.-smoothstep(792.,808.,x))
 if width<.25 or absf(p.z-center)/width>=1.:return 0.
 var t:=clampf((x+12.)/912.,0.,1.)
 var level:=9.+135.*(1.-.82*t-.18*smoothstep(.03,.94,t))-2.3
 var depth:=level-p.y
 return smoothstep(.025,.065,depth) if depth>.025 else 0.
func audit(p:IrishRegionalTerrain,x:float,z:float,row:Dictionary)->void:
 var v:=Vector3(x,p.collision_height(x,z),z);var mask:=brook(v)
 for q in p.meadow_pond_sites:mask=maxf(mask,pond(v,q))
 var actual:=p.meadow_water_site_at(x,z)>=0
 row.count+=1
 if actual:
  row.wet+=1
  if mask>0.:row.wet_masked+=1
  if mask>.9999:row.full+=1
  row.mask_sum+=mask
 else:
  row.dry+=1
  if mask>0.:row.dry_leak+=1
 if (mask>0.)!=actual:row.bad+=1

func source_audit(p:IrishRegionalTerrain)->Dictionary:
 var rows:Array=[]
 for q:Dictionary in p.meadow_pond_sites:
  var c:Vector2=q.center;var r:Vector2=q.radii
  var x0:=floori((c.x-r.x*1.3)*2.);var x1:=ceili((c.x+r.x*1.3)*2.)
  var z0:=floori((c.y-r.y*1.3)*2.);var z1:=ceili((c.y+r.y*1.3)*2.)
  var row:Dictionary={"count":0,"wet":0,"wet_masked":0,"full":0,"mask_sum":0.,"dry":0,"dry_leak":0,"bad":0}
  for xi in range(x0,x1+1):
   for zi in range(z0,z1+1):audit(p,xi*.5,zi*.5,row)
  rows.append(row)
 var river:Dictionary={"count":0,"wet":0,"wet_masked":0,"full":0,"mask_sum":0.,"dry":0,"dry_leak":0,"bad":0}
 for xi in range(90*2,817*2+1):
  var x:=xi*.5;var c:=IrishRegionalTerrain.MEADOWS.river_center(x)
  for off in range(-24,25):audit(p,x,c+off*.25,river)
 rows.append(river)
 var area:Dictionary={"count":0,"wet":0,"wet_masked":0,"full":0,"mask_sum":0.,"dry":0,"dry_leak":0,"bad":0}
 for z in range(-480,481,16):
  for x in range(-160,1281,16):audit(p,x,z,area)
 rows.append(area)
 var bad:=0;var wet:=0;var dry:=0
 for row in rows:
  row.mean_wet=row.mask_sum/maxi(1,row.wet)
  bad+=row.bad;wet+=row.wet;dry+=row.dry
 return {"rows":rows,"wet":wet,"dry":dry,"bad":bad}
func snap(name:String,cam:Camera3D)->void:
 RenderingServer.render_loop_enabled=true
 await process_frame
 await RenderingServer.frame_post_draw
 var im:=root.get_texture().get_image()
 check(im!=null and im.get_size()==Vector2i(1280,720) and im.save_png(out.path_join(name+".png"))==OK,"actual native "+name+" 1280x720")
 frames.append({"file":name+".png","eye":vec(cam.global_position),"forward":vec(-cam.global_basis.z),"fov":cam.fov,"resolution":[1280,720]})
 RenderingServer.render_loop_enabled=false
func run()->void:
 arm=arg("--wetbed-arm");out=arg("--capture-dir");source=arg("--source-sha")
 if arm not in ["stock","positive","negative"] or out.is_empty() or source.length()!=40:quit(2);return
 native=DisplayServer.get_name()!="headless";DirAccess.make_dir_recursive_absolute(out)
 if native:RenderingServer.render_loop_enabled=false
 var save_before:=FileAccess.get_sha256("user://descent_career_v2.cfg") if FileAccess.file_exists("user://descent_career_v2.cfg") else "absent"
 g=load("res://scenes/descent_explore.tscn").instantiate();root.add_child(g);current_scene=g
 for i in 18:await physics_frame
 var world:MountainWorld=g.world;var p:=world.regional_profile as IrishRegionalTerrain
 check(g.state=="READY" and g.tire.freeze and g.exploration_mode and world.biome==0 and p!=null and p.rolling_meadows_active,"actual same Irish Free Exploration READY")
 check(world.has_irish_meadow_water() and world.lake_materials.size()==4 and world.regional_stream.irish_visual_spacings.size()==54,"same actual all-water and exact wetland LOD")
 var art:=world.regional_landcover_art as RegionalLandcoverArt;var mat:=world.ground_material as ShaderMaterial;var on:=arm=="positive"
 check(art!=null and mat!=null and art.opening_atlas!=null and art.distance_damping_active,"same current physical habitat source atlas and far art in every arm")
 if art==null or mat==null:quit(2);return
 check(art.wetbed_active==on and ExperimentalFeatures.runtime_requested(&"irish_meadow_wetbed_review")==on,"actual latched wetbed feature and explicit OFF/negative")
 check(mat.shader.resource_path==("res://shaders/irish_meadow_wetbed.gdshader" if on else "res://shaders/regional_landcover.gdshader"),"actual matched native shader variant")
 var texs:Array=[]
 if on:
  check(art.wetbed_sites.size()==3,"actual all three dynamic pond source metadata")
  for k in 3:
   var q:Dictionary=p.meadow_pond_sites[k];var c:Vector2=q.center;var r:Vector2=q.radii
   check(mat.get_shader_parameter("wetbed_pond"+str(k))==Vector4(c.x,c.y,r.x,r.y),"actual pond center/radii bound "+str(k))
  var levels:Vector3=mat.get_shader_parameter("wetbed_levels")
  check(is_equal_approx(levels.x,p.meadow_pond_sites[0].level) and is_equal_approx(levels.y,p.meadow_pond_sites[1].level) and is_equal_approx(levels.z,p.meadow_pond_sites[2].level),"actual water surface levels bound")
  for key in ["color","normal","orm"]:
   var tex:=mat.get_shader_parameter("wetbed_"+key) as Texture2D
   var base:String="res://assets/terrain/highland_survey/wet_mud_"+("albedo" if key=="color" else key)+".jpg"
   check(tex!=null and tex.resource_path==base and tex.get_size()==Vector2(2048,2048),"actual original metric PBR "+key+" 2K")
   texs.append({"key":key,"path":tex.resource_path if tex!=null else "","size":[tex.get_width(),tex.get_height()] if tex!=null else []})
 var geometry:=source_audit(p)
 check(geometry.bad==0 and geometry.wet==38985 and geometry.dry==50230,"actual 89,215 source collision plane points, zero wet missed/dry mask leakage")
 var atlas_sha:=digest(art.opening_atlas.get_data())
 var panel:=g.exploration_panel as FreeExplorePanel
 check(panel!=null and panel.visible,"actual Free Exploration user map available")
 if panel==null:quit(2);return
 # Fixed native visual inspection (actual source water rendered, not hidden).
 if native:
  panel.cancel_button.pressed.emit()
  var cam:=Camera3D.new();g.add_child(cam);cam.current=true
  var t:Vector3=g.tire.position
  cam.fov=52;cam.near=.04;cam.far=8000.
  cam.global_position=t+Vector3(-1.4,1.25,1.4);cam.look_at(t+Vector3(.4,-.14,0))
  await snap("dry",cam)
  var pond:Dictionary=p.meadow_pond_sites[0];var center:Vector2=pond.center;var h:float=pond.level
  var pos:=Vector3(center.x,h,center.y)
  world.sync_region(pos,Vector3.ZERO)
  cam.global_position=pos+Vector3(-.9,6.2,-.6);cam.look_at(pos+Vector3(0.,-.12,0.));await snap("pond",cam)
  var x:=440.;var z:=IrishRegionalTerrain.MEADOWS.river_center(x);var level:=IrishRegionalTerrain.MEADOWS.river_level(x)
  pos=Vector3(x,level,z);world.sync_region(pos,Vector3.ZERO)
  cam.global_position=pos+Vector3(-.8,5.5,-.4);cam.look_at(pos+Vector3(0.,-.10,0.));await snap("brook",cam)
  g.camera.current=true;cam.queue_free();panel.open()
 # Ordinary UI controls: actual independently qualified dry-bank placement,
 # no direct tire transform/velocity writes, actual validator must pass.
 var bank:=Vector2(127.,-58.);var center:Vector2=p.meadow_pond_sites[0].center
 panel.tire_picker.select(CareerProgress.TIRE_IDS.find("child_bike"))
 panel.x_spin.value=bank.x;panel.z_spin.value=bank.y
 await process_frame
 check(not panel.confirm_button.disabled and not world.in_lake(bank.x,bank.y),"independently authored source dry bank accepted")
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
 if native:await snap("bank",g.camera)
 g.launch_button.pressed.emit()
 check(g.state=="RUNNING" and not g.tire.freeze,"actual ordinary launch")
 var motion:Array=[];var wet:=false;var exited:=false;var first:=-1
 for i in 1200:
  await physics_frame
  var k:int=g.tick
  if g.visited_water_sites.has(0):
   if not wet:wet=true;first=k
   if wet and not g.in_water and world.water_site_at(g.tire.position.x,g.tire.position.z)<0 and (Vector2(g.tire.position.x,g.tire.position.z)-center).dot((center-bank).normalized())>6.8:exited=true
  if k%12==0 or g.in_water or exited:
   motion.append({"tick":k,"p":vec(g.tire.position),"v":vec(g.tire.linear_velocity),"wet":g.in_water,"surface":g.surface_name,"site":g.active_water_site,"entries":g.water_entries})
  if exited or g.state=="RESULTS":break
 check(wet and exited and g.water_entries>0 and first>=0,"actual tire entered physical wetland and continued to dry far bank")
 var save_after:=FileAccess.get_sha256("user://descent_career_v2.cfg") if FileAccess.file_exists("user://descent_career_v2.cfg") else "absent"
 check(save_before==save_after,"actual Free Exploration no career save mutation")
 var receipt={"source":source,"arm":arm,"native":native,"renderer":RenderingServer.get_current_rendering_method(),"device":RenderingServer.get_video_adapter_name(),"checks":checks,"failures":failures,"atlas_sha":atlas_sha,"geometry":geometry,"textures":texs,"motion":motion,"first_wet":first,"wet_entries":g.water_entries,"exited":exited,"frames":frames}
 var file:=FileAccess.open(out.path_join("receipt.json"),FileAccess.WRITE)
 if file==null:quit(2);return
 file.store_string(JSON.stringify(receipt));file.close()
 print("IRISH WETBED QA ",checks-failures,"/",checks)
 if native:RenderingServer.render_loop_enabled=true
 quit(0 if failures==0 else 1)
