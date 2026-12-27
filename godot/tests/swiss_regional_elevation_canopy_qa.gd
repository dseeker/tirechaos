extends SceneTree
# Diagnostic orthographic map proof in addition to matched native play.
# Source area exactly 3360..4480 east, 320..1440 south, north-up.
var failures:=0
var out:=""
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("PASS " if ok else "FAIL ")+label);if not ok:failures+=1
func capture(game:Node3D,label:String,tick:int)->void:
 var p:Transform3D=game.tire.global_transform;var camera:Transform3D=game.director.global_transform;var v:Vector3=game.tire.linear_velocity;var score:int=game.stage_score
 paused=true;RenderingServer.render_loop_enabled=true
 for i in 24:await RenderingServer.frame_post_draw
 var im:=root.get_texture().get_image();check(im.save_png(out.path_join(label+".png"))==OK,"actual native uncropped gameplay capture "+label)
 check(game.tire.global_transform==p and game.tire.linear_velocity==v and game.director.global_transform==camera and game.stage_score==score,"actual play contact unchanged during settled capture")
 var q:Vector2=game.director.unproject_position(game.tire.global_position);var vr:=root.get_visible_rect()
 print("SWISS COMBINED PLAY ",JSON.stringify({"label":label,"tick":tick,"tire":str(p),"camera":str(camera),"velocity":str(v),"score":score,"hits":game.hit_ids.keys(),"framed":game.director.is_position_in_frustum(game.tire.global_position),"subject_screen":[q.x/vr.size.x,q.y/vr.size.y],"method":RenderingServer.get_current_rendering_method(),"aperture":game.director.attributes.exposure_aperture,"shutter":game.director.attributes.exposure_shutter_speed,"native":game.world.source_stream.owns(Vector2(p.origin.x,p.origin.z)),"photo":game.world.regional_photo.snapshot().verified_count}))
 RenderingServer.render_loop_enabled=false;paused=false
func ortho(game:Node3D)->void:
 paused=true
 for node in game.get_children():
  if node is CanvasLayer:node.visible=false
 var cam:=Camera3D.new();cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.keep_aspect=Camera3D.KEEP_HEIGHT;cam.size=1120.;cam.near=.1;cam.far=5000.;game.add_child(cam);cam.global_position=Vector3(3920,2500,880);cam.look_at(Vector3(3920,700,880),Vector3.FORWARD);cam.current=true
 RenderingServer.render_loop_enabled=true;for i in 32:await RenderingServer.frame_post_draw
 var im:=root.get_texture().get_image();check(im.save_png(out.path_join("03-georeferenced-north-up-full.png"))==OK,"actual north-up native orthographic mapping frame")
 var screen:=root.get_visible_rect().size;var scale:=Vector2(im.get_size())/screen
 var nw:=cam.unproject_position(Vector3(3360,700,320))*scale;var se:=cam.unproject_position(Vector3(4480,700,1440))*scale
 check(absf(nw.y)<.05 and absf(se.y-im.get_height())<.05 and absf(se.x-nw.x-im.get_height())<.05 and absf(nw.x+se.x-im.get_width())<.05,"actual orthographic regional source bounds match exact pixel extent")
 var exact:=true;var max_err:=0.;var sites:=0
 for key in game.landmarks.regional_canopy_sites:
  for site in game.landmarks.regional_canopy_sites[key]:
   var p:Vector3=site.p;var uv:=cam.unproject_position(p)*scale
   var want:=nw+Vector2((p.x-3360.)/1120.,(p.z-320.)/1120.)*im.get_height()
   max_err=maxf(max_err,uv.distance_to(want));sites+=1
   if uv.distance_to(want)>.05:exact=false
 check(exact and (sites==game.landmarks.regional_canopy_count),"all actual 3D source canopy seats project exactly to measured source coordinates")
 print("SWISS COMBINED ORTHO ",JSON.stringify({"source_world_bounds":[3360.,320.,4480.,1440.],"image_px":[im.get_width(),im.get_height()],"source_frame_pixel_bounds":[nw.x,nw.y,se.x,se.y],"projected_seats":sites,"max_seat_projection_error_px":max_err,"actual_camera":str(cam.global_transform),"actual_world_exposure_shutter":game.exposure.exposure_shutter_speed,"method":RenderingServer.get_current_rendering_method(),"native_forward":RenderingServer.get_current_rendering_method()=="forward_plus"}))
 game.director.current=true;cam.queue_free();RenderingServer.render_loop_enabled=false;paused=false
func run()->void:
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
 if out.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
 DirAccess.make_dir_recursive_absolute(out);RenderingServer.render_loop_enabled=false
 var runtime:=CareerRuntime.new();runtime.setup_exploration();set_meta("swiss_stage_runtime",runtime)
 var game:Node3D=load("res://scenes/swiss_nextgen_stage.tscn").instantiate();root.add_child(game)
 for i in 12:await physics_frame
 var candidate:bool="--swiss-regional-canopy-source" in OS.get_cmdline_user_args()
 var elevation:bool="--swiss-regional-elevation-canopy" in OS.get_cmdline_user_args()
 var world:SwissTerrain=game.world
 check(world.regional_source and world.regional_photo!=null and (game.landmarks.regional_canopy_count>0)==candidate,"verified source region and opt-in canopy behavior")
 check(game.exposure.exposure_shutter_speed==(200. if candidate else 640.),"actual candidate calibrated physical shutter or original baseline")
 check(candidate and game.landmarks.regional_canopy_count==7645,"both actual native arms retain all admitted measured canopy sites")
 var far_count:=0;var exact_faces:=true;var exact_shader:=true
 for key in game.landmarks.regional_canopy_far:
  var batch:MultiMeshInstance3D=game.landmarks.regional_canopy_far[key]
  far_count+=batch.multimesh.instance_count
  var mesh:Mesh=batch.multimesh.mesh;var arr:=mesh.surface_get_arrays(0)
  var count:int=arr[Mesh.ARRAY_INDEX].size() if arr[Mesh.ARRAY_INDEX]!=null else arr[Mesh.ARRAY_VERTEX].size()
  if count!=6 or mesh.get_surface_count()!=1:exact_faces=false
  var mat:=mesh.surface_get_material(0) as ShaderMaterial
  var desired:="res://shaders/swiss_regional_spruce_elevation_impostor.gdshader" if elevation else "res://shaders/swiss_spruce_impostor.gdshader"
  if mat==null or mat.shader.resource_path!=desired:exact_shader=false
  if elevation and mat!=null:
   var tex:Texture2D=mat.get_shader_parameter("source_atlas")
   if tex==null or tex.get_size()!=Vector2(768,576):exact_shader=false
 check(far_count==7645 and exact_faces and exact_shader,"actual source distant canopy uses bounded two triangles per admitted source tree and correct measured atlas shader")
 if elevation:check(FileAccess.get_sha256("res://assets/models/mature_spruce/spruce_regional_elevation_atlas.png")=="504efc890316fe69eb051e358c621764196bf57db457ee500c566e99c316cb79","actual source atlas PNG matches pinned deterministic raster digest")
 print("SWISS ELEVATION ATLAS ",JSON.stringify({"elevation":elevation,"far_source_capacity":far_count,"triangles_total":far_count*2,"atlas_size":[768,576] if elevation else [512,256],"native_renderer":RenderingServer.get_current_rendering_method()}))

 game.heading=57.
 var placed:Dictionary=await game.explore_place(Vector2(3380,430),"suv")
 check(placed.get("ok",false),"actual public legal clearing placement")
 if not placed.get("ok",false):quit(1);return
 if "--swiss-regional-road-source" in OS.get_cmdline_user_args():check(not placed.has("regional_source"),"verified nonroad placement retains ordinary source-stream behavior")
 if is_instance_valid(game.exploration_panel):game.exploration_panel.close()
 for i in 12:await physics_frame
 await capture(game,"00-actual-ready",-1)
 check(game.launch(CareerLaunchProfile.speed_range(game.spec).y,57.),"actual public legal capped SUV clearing release")
 if game.state!="RUNNING":quit(1);return
 var first:=false;var drone:=false;var drone_start:=-1;var target:=false;var contacts:=0;var source_contacts:=0;var source_hits:=0;var last_hit:=0
 for tick in 18000:
  await physics_frame
  var p:Vector3=game.tire.position
  var live:bool=game.tire.get_colliding_bodies().size()>0
  if live:contacts+=1
  if live and world.source_stream.owns(Vector2(p.x,p.z)):
   source_contacts+=1
   if not first:
    await capture(game,"01-actual-rolling-native-contact",tick);first=true
    game.director.cycle_camera();drone_start=tick
  if first and not drone and drone_start>=0 and game.director.formation_enabled and tick-drone_start>40:
   var offset:Vector3=game.director.global_position-game.tire.global_position
   if offset.y>maxf(2.0,Vector2(offset.x,offset.z).length()*.65):
    await capture(game,"01b-actual-elevated-formation-drone",tick);drone=true
    game.director.cycle_camera()
  if game.hit_ids.size()>last_hit and not target:
   await capture(game,"02-actual-authored-target-contact",tick);target=true
  last_hit=game.hit_ids.size()
  for m in game.tire.surface_manifolds:
   if is_instance_valid(m.collider) and m.collider.has_meta("swiss_source_canopy_id") and m.impulse>.00001:source_hits+=1
  if game.state!="RUNNING":break
 check(game.state=="RUN COMPLETE" and first and drone and target and contacts>0 and source_contacts>0 and source_hits==0,"actual clearing route still supports natural rest, source contacts and previously authored target")
 if "--swiss-regional-road-source" in OS.get_cmdline_user_args():check(game.hit_ids.has("SWISS-TARGET-4292") and game.stage_score==590,"actual known clearing target identity and original score are preserved")
 print("SWISS COMBINED NATURAL ",JSON.stringify({"candidate":candidate,"elevation_atlas":elevation,"actual_drone_capture":drone,"state":game.state,"path_m":game.path_length,"score":game.stage_score,"target_hits":game.hit_ids.keys(),"contacts":contacts,"source_contacts":source_contacts,"source_tree_hits":source_hits}))
 await ortho(game)
 game.queue_free();for i in 3:await process_frame
 quit(0 if failures==0 else 1)
