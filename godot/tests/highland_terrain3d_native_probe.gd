extends SceneTree
## Technical real native extension diagnostic, not gameplay footage. Every
## height is the exact measured Highland source; no synthetic terrain.
const N:=640
const S:=4.0
const MIN_POST:=Vector2(-1536,-1792)
var stage:Node3D
var eye:Camera3D
var profile:HighlandSurveyTerrain
var art:HighlandSurveyArt
var output:=""
var arm:="core"
var limited:=false
var safe_lookup:=false
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 bad+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func thread(label:String)->void:
 print("TERRAIN3D NATIVE THREAD ",JSON.stringify({"label":label,"caller":OS.get_thread_caller_id(),"main":OS.get_main_thread_id()}))
func source_images()->Array[Image]:
 var h:=PackedFloat32Array();h.resize(N*N)
 var c:=PackedInt32Array();c.resize(N*N)
 for z in N:
  for x in N:
   var q:=MIN_POST+Vector2(x,z)*S
   h[z*N+x]=profile.height(q.x,q.y)
 var hi:=Image.create_from_data(N,N,false,Image.FORMAT_RF,h.to_byte_array())
 var ci:=Image.create_from_data(N,N,false,Image.FORMAT_RF,c.to_byte_array())
 var col:=Image.create_empty(N,N,false,Image.FORMAT_RGBA8);col.fill(Color(1.,1.,1.,.5))
 return [hi,ci,col]
func pose(index:int)->void:
 var q:=Vector2(-12.0,0.0) if index==0 else Vector2(-654.636,-185.0218)
 eye.global_position=Vector3(q.x+14.,profile.height(q.x,q.y)+38.,q.y+18.)
 var look:=Vector2(q.x-100.,q.y-180.)
 eye.look_at(Vector3(look.x,profile.height(look.x,look.y)+4.,look.y));eye.fov=52.
func show(terrain:Object,label:String)->void:
 terrain.set_camera(eye);terrain.set_clipmap_target(eye)
 RenderingServer.render_loop_enabled=true
 await process_frame;thread(label+"-process-before")
 for i in 4:
  await RenderingServer.frame_post_draw
  thread(label+"-post-draw-"+str(i))
  await process_frame
 thread(label+"-main-readback")
 var im:=root.get_texture().get_image()
 check(im!=null and not im.is_empty() and im.save_png(output.path_join(label+".png"))==OK,"actual native diagnostic framebuffer "+label)
 RenderingServer.render_loop_enabled=false
 await process_frame
func safe_shader(terrain:Object)->bool:
 var m=terrain.material;m.shader_override_enabled=true
 var shader:Shader=m.shader_override
 if shader==null:return false
 var code:=shader.code
 var raw_map:="int map_val = _region_map[pos.y * _region_map_size + pos.x];"
 var index_header:="ivec3 get_index_coord(const vec2 uv) {"
 if code.count(raw_map)!=2 or code.count(index_header)!=1:return false
 code=code.replace(raw_map,"int map_val = 0; if (bounds > 0) { map_val = _region_map[pos.y * _region_map_size + pos.x]; }")
 # Preserve valid region samples byte-for-byte, clamp only invalid array
 # layers that upstream otherwise fetches before NONE-background clipping.
 var regex:=RegEx.new()
 if regex.compile("texelFetch\\(_height_maps, ([^,]+), 0\\)")!=OK:return false
 code=regex.sub(code,"highland_probe_safe_height($1)",true)
 if regex.compile("texelFetch\\(_control_maps, ([^,]+), 0\\)")!=OK:return false
 code=regex.sub(code,"highland_probe_safe_control($1)",true)
 var helper:="""vec4 highland_probe_safe_height(ivec3 coord){
  if(coord.z<0||coord.z>=MAX_REGIONS)return vec4(0.0);
  return texelFetch(_height_maps,coord,0);
 }
 vec4 highland_probe_safe_control(ivec3 coord){
  if(coord.z<0||coord.z>=MAX_REGIONS)return vec4(uintBitsToFloat(4u),0.,0.,0.);
  return texelFetch(_control_maps,coord,0);
 }
 ivec3 get_index_coord(const vec2 uv) {"""
 code=code.replace(index_header,helper);shader.code=code;m.shader_override=shader
 print("TERRAIN3D SAFE LOOKUP PROBE exact generated invalid region bounds guard; valid source samples unchanged")
 return true
func cycle(index:int)->void:
 thread("cycle-"+str(index)+"-before-construct")
 var terrain:Object
 var holder:=Node3D.new();stage.add_child(holder)
 var bridge:HighlandTerrain3DBridge
 var stream:RegionalTerrainStream
 pose(0)
 if arm=="hybrid":
  stream=RegionalTerrainStream.new();stream.profile=profile
  bridge=HighlandTerrain3DBridge.new();holder.add_child(bridge)
  var mat:=art.material(false)
  check(bridge.configure(profile,art,stream,mat),"actual exact Highland hybrid bridge active")
  if not bridge.enabled:holder.queue_free();stream.free();return
  terrain=bridge.terrain
 else:
  terrain=ClassDB.instantiate("Terrain3D");terrain.free_editor_textures=false;holder.add_child(terrain)
  terrain.vertex_spacing=S;terrain.region_size=64;terrain.collision.mode=0;terrain.mesh_size=64;terrain.mesh_lods=7;terrain.tessellation_level=0
  terrain.material.world_background=0;terrain.material.max_regions=128
  if arm=="pbr":
   bridge=HighlandTerrain3DBridge.new();bridge.art=art
   for k in 4:
    var pair:=bridge._pack_source_pair(k)
    check(pair.size()==2,"actual verified source texture pair "+str(k))
    if pair.size()!=2:holder.queue_free();bridge.free();return
    var a=ClassDB.instantiate("Terrain3DTextureAsset");a.name=HighlandTerrain3DBridge.ROLE_NAME[k];a.uv_scale=1.0/HighlandTerrain3DBridge.ROLE_SPAN[k];a.albedo_texture=pair[0];a.normal_texture=pair[1];terrain.assets.set_texture_asset(k,a)
   bridge.free()
  terrain.data.import_images(source_images(),Vector3(MIN_POST.x,0.,MIN_POST.y),0.,1.0)
 if limited:terrain.mesh_size=160;terrain.mesh_lods=2
 if safe_lookup:check(safe_shader(terrain),"exact generated safe invalid-region shader markers")
 check(terrain.data.get_regions_active().size()==100 and terrain.collision.mode==0,"actual official 100 regions and no collision")
 check(absf(float(terrain.data.get_height(Vector3(0,0,0)))-profile.height(0,0))<.025,"actual measured height aligned")
 print("TERRAIN3D NATIVE PROBE ",JSON.stringify({"arm":arm,"cycle":index,"regions":terrain.data.get_regions_active().size(),"renderer":RenderingServer.get_current_rendering_method(),"native_default_material":arm!="hybrid" and not safe_lookup,"mesh_size":terrain.mesh_size,"mesh_lods":terrain.mesh_lods,"safe_invalid_lookup":safe_lookup}))
 await show(terrain,arm+"-cycle-"+str(index)+"-first")
 pose(1);await process_frame
 if arm=="hybrid":bridge.sync(eye.global_position,Vector3.ZERO)
 await show(terrain,arm+"-cycle-"+str(index)+"-second")
 thread("cycle-"+str(index)+"-free")
 holder.queue_free();await process_frame;await physics_frame
 if is_instance_valid(stream):stream.free()
func run()->void:
 for a in OS.get_cmdline_user_args():
  if a.begins_with("--probe-arm="):arm=a.trim_prefix("--probe-arm=")
  if a=="--probe-limited":limited=true
  if a=="--probe-safe-lookup":safe_lookup=true
  if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
 if not arm in ["core","pbr","hybrid"] or output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
 RenderingServer.render_loop_enabled=false
 DirAccess.make_dir_recursive_absolute(output)
 check(ClassDB.class_exists("Terrain3D"),"actual official extension registered")
 profile=HighlandSurveyTerrain.new();profile.configure(1)
 check(profile.loaded and profile.field.snapshot().original_float32_hash==HighlandTerrain3DBridge.SOURCE_HASH,"exact original measured source posts")
 if arm!="core":
  art=HighlandSurveyArt.new();check(art.configure(profile) and art.regional_scan!=null,"actual original observed role and photographic PBR source")
  if art.regional_scan==null:quit(3);return
 stage=Node3D.new();root.add_child(stage)
 eye=Camera3D.new();stage.add_child(eye);eye.current=true;eye.far=10000.0
 var light:=DirectionalLight3D.new();stage.add_child(light);light.rotation_degrees=Vector3(-42,-35,0)
 await cycle(0)
 await cycle(1)
 print("TERRAIN3D NATIVE DIAGNOSTIC COMPLETE ",arm," failures=",bad)
 quit(int(bad>0))
