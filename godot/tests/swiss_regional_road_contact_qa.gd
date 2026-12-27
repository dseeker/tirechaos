extends SceneTree
# Real public legal free exploration road placement and actual native
# terrain collision material support. No road collider strips or body forcing.
var failures:=0
var out:=""
var role:="ROAD_HARD"
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("PASS " if ok else "FAIL ")+label);if not ok:failures+=1
func capture(game:Node3D,label:String)->void:
 if out.is_empty():return
 var pose:Transform3D=game.tire.global_transform;var vel:Vector3=game.tire.linear_velocity
 paused=true;RenderingServer.render_loop_enabled=true
 for i in 24:await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image();check(img.save_png(out.path_join(label+".png"))==OK,"actual native uncropped road-contact gameplay "+label)
 check(game.tire.global_transform==pose and game.tire.linear_velocity==vel,"actual road solver pose held only during diagnostic screenshot")
 print("SWISS ROAD FRAME ",JSON.stringify({"label":label,"camera":str(game.director.global_transform),"tire":str(pose),"velocity":str(vel),"renderer":RenderingServer.get_current_rendering_method(),"framed":game.director.is_position_in_frustum(game.tire.global_position)}))
 RenderingServer.render_loop_enabled=false;paused=false
func run()->void:
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
  if arg=="--road-natural":role="ROAD_NATURAL"
 if not out.is_empty():DirAccess.make_dir_recursive_absolute(out);RenderingServer.render_loop_enabled=false
 var runtime:=CareerRuntime.new();runtime.setup_exploration();set_meta("swiss_stage_runtime",runtime)
 var game:Node3D=load("res://scenes/swiss_nextgen_stage.tscn").instantiate();root.add_child(game)
 for i in 12:await physics_frame
 var world:SwissTerrain=game.world;var landmarks:SwissLandmarks=game.landmarks
 check(world.regional_source and world.regional_road!=null and world.regional_road.loaded,"actual terrain uses verified official road roles")
 if world.regional_road==null:quit(1);return
 check(landmarks.regional_canopy_count==7645 and landmarks.tree_count==16371 and landmarks.forest_fill_count==10291 and game.targets.source_count==8977,"all previously admitted canopy, authored forest and target registries retained")
 if not out.is_empty():check(world.regional_road.gpu_bytes>0 and world.regional_road.gpu_bytes<=SwissRegionalRoadMask.GPU_LIMIT and world.visual_material.get_shader_parameter("regional_road_enabled"),"actual bounded native 2K PBR textures and road role sampler bound")
 print("SWISS ROAD GPU ",JSON.stringify({"role":role,"gpu_bytes":world.regional_road.gpu_bytes,"mask_bytes":world.regional_road.roles.size(),"actual_native":not out.is_empty()}))
 # Candidates ordered from official centerline/width, actual DTM slope and
 # measured canopy clearing distance; no post-release trajectory retries.
 var candidates:=[Vector3(3532.75,355.,381.25),Vector3(3541.75,0.,350.75),Vector3(3523.25,0.,411.75)] if role=="ROAD_HARD" else [Vector3(3412.25,0.,531.25),Vector3(3413.25,0.,498.75),Vector3(3397.25,350.,430.25)]
 var selected:=false;var heading:=0.;var q:=Vector2.ZERO
 for row in candidates:
  q=Vector2(row.x,row.z);heading=row.y
  if world.contact_surface_kind(q.x,q.y)!=role:continue
  game.heading=heading
  # The software native renderer can take >4s in a single frame, so the
  # normal user-bounded preparation correctly falls back. For exact
  # source-at-contact QA, let the same real source-ready API complete in
  # separate bounded waits while the old tire stays frozen and unmoved.
  # Never directly mutate ownership or body motion.
  if not out.is_empty() and not world.source_stream.owns(q):
   var old_pose:Transform3D=game.tire.global_transform
   for attempt in 4:
    var readiness:Dictionary=await world.prepare_regional_exploration_destination(q,heading)
    print("SWISS ROAD NATIVE PREFETCH ",JSON.stringify({"role":role,"attempt":attempt,"actual":readiness,"original_pose_unchanged":game.tire.global_transform==old_pose}))
    check(game.tire.freeze and game.tire.global_transform==old_pose,"public source prewarm does not move frozen original tire")
    if world.source_stream.owns(q):break
   if not world.source_stream.owns(q):continue
  var placed:Dictionary=await game.explore_place(q,"suv")
  print("SWISS ROAD LEGAL PLACEMENT ",JSON.stringify({"role":role,"point":[q.x,q.y],"heading":heading,"actual":placed}))
  if not placed.get("ok",false):continue
  if is_instance_valid(game.exploration_panel):game.exploration_panel.close()
  for i in 5:await physics_frame
  if not world.source_stream.owns(q):continue
  selected=true;break
 check(selected,"actual legal public road placement seated on live native 0.5m source terrain")
 if not selected:quit(1);return
 # Check real support ray on the actual assigned physical road material,
 # not just the shader or role map.
 var ground:=world.height(q.x,q.y)
 var query:=PhysicsRayQueryParameters3D.create(Vector3(q.x,ground+2.,q.y),Vector3(q.x,ground-2.,q.y),1,[game.tire.get_rid()])
 var hit:=root.world_3d.direct_space_state.intersect_ray(query)
 check(not hit.is_empty() and hit.collider.is_in_group("swiss_snow_surface") and hit.collider.get_meta("surface_kind","")==role and absf(hit.position.y-ground)<.002,"actual native ground ray confirms true road material and source geometry")
 if hit.is_empty():quit(1);return
 var mat:PhysicsMaterial=hit.collider.physics_material_override
 check(is_equal_approx(mat.friction,SwissRegionalRoadMask.friction(role)),"actual Jolt support material friction is selected road design role")
 check(game.launch(8.,heading),"actual normal early public legal SUV road rolling release")
 if game.state!="RUNNING":quit(1);return
 var hits:=0;var impulse:=0.;var captured:=false;var ray_error:=0.;var hits_native:=0
 for tick in 1600:
  await physics_frame
  for m in game.tire.surface_manifolds:
   if not is_instance_valid(m.collider) or not m.collider.is_in_group("swiss_snow_surface") or m.impulse<=.00001:continue
   if m.collider.get_meta("surface_kind","")!=role or not world.source_stream.owns(Vector2(m.point.x,m.point.z)):continue
   if world.contact_surface_kind(m.point.x,m.point.z)!=role:continue # actual road interior, not blurred edge
   var pm:PhysicsMaterial=m.collider.physics_material_override
   if not is_equal_approx(pm.friction,SwissRegionalRoadMask.friction(role)):continue
   hits+=1;impulse+=m.impulse;hits_native+=1
   ray_error=maxf(ray_error,absf(m.point.y-world.height(m.point.x,m.point.z)))
   if not captured and game.path_length>.5:
    print("SWISS ROAD CONTACT ",JSON.stringify({"role":role,"tick":tick,"point":str(m.point),"impulse_ns":m.impulse,"actual_physical_friction":pm.friction,"native":true,"speed_mps":game.tire.linear_velocity.length(),"path_m":game.path_length,"target_score":game.stage_score,"target_hits":game.hit_ids.keys()}))
    await capture(game,"01-actual-road-solver-contact");captured=true
  if hits>=12 and captured and game.path_length>2.:break
  if game.state!="RUNNING":break
 check(hits>=12 and captured and hits_native==hits and impulse>0.,"actual positive Jolt native road-role support over moving normal tire")
 check(world.source_stream.snapshot().live_source_microtiles<=2 and not game.hit_ids.keys().any(func(id):return str(id).begins_with("ROAD_")),"bounded exact source colliders and no invented road scoring")
 print("SWISS ROAD PHYSICAL ",JSON.stringify({"role":role,"contacts":hits,"native_contacts":hits_native,"impulse_ns":impulse,"point_height_error_m":ray_error,"path_m":game.path_length,"target_score":game.stage_score,"target_hits":game.hit_ids.keys(),"state":game.state}))
 # Real mode departure cancels the observation run without granting an
 # unearned result, releases actual transient material references, then
 # flushes one native render after scene deletion.
 game.prepare_navigation_departure(false)
 mat=null;hit.clear();query=null;runtime=null
 game.queue_free();for i in 3:await process_frame
 if not out.is_empty():
  RenderingServer.render_loop_enabled=true
  await RenderingServer.frame_post_draw
  await process_frame
 quit(0 if failures==0 else 1)
