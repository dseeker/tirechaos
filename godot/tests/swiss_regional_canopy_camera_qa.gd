extends SceneTree
# Separate ordinary legal Free Exploration launch toward an admitted real
# canopy-representative collidable trunk. Never move or force rolling tire.
var failures:=0
var out:=""
var probe:Variant=null
var blocked_baseline:=0
var safe_candidate:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("PASS " if ok else "FAIL ")+label);if not ok:failures+=1
func capture(game:Node3D,name:String,audit:bool=true)->void:
 if out.is_empty():return
 var p:Transform3D=game.tire.global_transform
 var v:Vector3=game.tire.linear_velocity
 var c:Transform3D=game.director.global_transform
 paused=true;RenderingServer.render_loop_enabled=true
 for i in 24:await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 check(img.save_png(out.path_join(name+".png"))==OK,"actual native settled canopy capture "+name)
 check(game.tire.global_transform==p and game.tire.linear_velocity==v and game.director.global_transform==c,"actual physical contact and camera unchanged for canopy screenshot")
 print("SWISS CANOPY FRAME ",JSON.stringify({"name":name,"tire":str(p),"velocity":str(v),"camera":str(c),"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name()}))
 if probe!=null:
  var target:Vector3=game.tire.global_position;var eye:Vector3=game.director.global_position
  var rows:Array=probe._nearby(target,target.distance_to(eye)+2.)
  var witness:Dictionary=probe._candidate(target,eye,rows,game.tire)
  var uv:Vector2=game.director.unproject_position(target)/root.get_visible_rect().size
  var corrected:bool="--swiss-regional-camera-canopy-clearance" in OS.get_cmdline_user_args()
  var inside:bool=uv.x>.05 and uv.x<.95 and uv.y>.10 and uv.y<.85 and game.director.is_position_in_frustum(target)
  if corrected and audit:
   var snapshot:Dictionary=game.regional_canopy_camera.snapshot() if game.regional_canopy_camera!=null else {}
   check(witness.clear and inside and int(snapshot.get("corrections",0))>0,"actual game camera clears real source mesh geometry, alpha mask and actual world colliders with tire framed "+name)
   if witness.clear and inside:safe_candidate+=1
  elif not corrected and not witness.clear:blocked_baseline+=1
  print("SWISS CANOPY CAMERA WITNESS ",JSON.stringify({"name":name,"physical_camera":str(c),"actual_tire":str(p),"mesh_and_physical_visibility":witness,"subject_fraction":[uv.x,uv.y],"candidate":corrected,"pre_process_diagnostic":not audit,"clearance_policy":game.regional_canopy_camera.snapshot() if game.regional_canopy_camera!=null else {}}))

 RenderingServer.render_loop_enabled=false;paused=false
# Normal displayed gameplay frame after the actual solver event. The
# previously frozen diagnostic captured before the camera's _process and
# could display the prior body position; never claim it was a displayed
# camera response. Keep it as exact solver diagnostic then verify the real
# rendered frame after the actual game camera has processed new motion.
func capture_displayed_rebound(game:Node3D,hit_pose:Vector3)->void:
 var corrected:bool="--swiss-regional-camera-canopy-clearance" in OS.get_cmdline_user_args()
 var begin:=Engine.get_physics_frames();var sampled:=false;var witness:Dictionary={}
 RenderingServer.render_loop_enabled=true
 for frame in 8:
  await RenderingServer.frame_post_draw
  var target:Vector3=game.tire.global_position;var eye:Vector3=game.director.global_position
  var rows:Array=probe._nearby(target,target.distance_to(eye)+2.)
  witness=probe._candidate(target,eye,rows,game.tire)
  var uv:Vector2=game.director.unproject_position(target)/root.get_visible_rect().size
  var inside:bool=uv.x>.05 and uv.x<.95 and uv.y>.10 and uv.y<.85 and game.director.is_position_in_frustum(target)
  var delta_frames:=Engine.get_physics_frames()-begin
  var movement:=target.distance_to(hit_pose)
  print("SWISS CANOPY DISPLAYED REBOUND ",JSON.stringify({"candidate":corrected,"display_index":frame,"simulation_ticks_after_hit":delta_frames,"movement_after_solver_m":movement,"state":game.state,"tire":str(game.tire.global_transform),"velocity":str(game.tire.linear_velocity),"camera":str(game.director.global_transform),"subject_fraction":[uv.x,uv.y],"mesh_and_physical_visibility":witness,"actual_camera_policy":game.regional_canopy_camera.snapshot() if game.regional_canopy_camera!=null else {}}))
  if not corrected or (witness.clear and inside and movement<5. and delta_frames<=64 and game.state=="RUNNING"):
   var img:=root.get_texture().get_image()
   check(img.save_png(out.path_join("03-actual-displayed-solver-rebound.png"))==OK,"actual native displayed post-solver camera frame, no freeze or pose writes")
   if corrected:check(witness.clear and inside,"actual displayed dynamic camera clears real geometry and physical collider after solver");safe_candidate+=1
   sampled=true;break
 if not sampled:check(false,"actual displayed camera visibility recovered within eight real frames and bounded simulation time")
 RenderingServer.render_loop_enabled=false
func run()->void:
 Engine.max_fps=100
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
 if not out.is_empty():
  if DisplayServer.get_name()=="headless":quit(2);return
  DirAccess.make_dir_recursive_absolute(out);RenderingServer.render_loop_enabled=false
 var runtime:=CareerRuntime.new();runtime.setup_exploration()
 set_meta("swiss_stage_runtime",runtime)
 var game:Node3D=load("res://scenes/swiss_nextgen_stage.tscn").instantiate();root.add_child(game)
 for i in 12:await physics_frame
 var world:SwissTerrain=game.world;var landmarks:SwissLandmarks=game.landmarks
 check(game.state=="READY" and landmarks.regional_canopy_count>0,"actual stage contains verified canopy physical proxy seats")
 probe=load("res://scripts/swiss/swiss_regional_canopy_camera.gd").new()
 check(probe.configure(landmarks),"actual rendered source tree geometry profile available for an independent read-only camera witness")

 if landmarks.regional_canopy_count==0:quit(1);return
 var pool:Array[Dictionary]=[]
 for k in landmarks.regional_canopy_sites:
  for site in landmarks.regional_canopy_sites[k]:
   var p:=Vector2(site.p.x,site.p.z);var n:=world.normal_at(p.x,p.y)
   if n.y<.94 or site.height<8.:continue
   pool.append({"site":site,"flatness":n.y,"n":n})
 pool.sort_custom(func(a,b):return a.flatness>b.flatness if a.flatness!=b.flatness else str(a.site.id)<str(b.site.id))
 var selected:Dictionary={};var selected_q:=Vector2.ZERO;var selected_heading:=0.;var attempts:=0;var original_body:StaticBody3D
 # Choose first actual legal pre-release route with clear straight trunk
 # witness, ordered by near-flat measured terrain (no post-release retries).
 for row in pool:
  if attempts>=20:break
  var site:Dictionary=row.site;var p:=Vector2(site.p.x,site.p.z)
  var n:Vector3=row.n;var dir:=Vector2(n.x,n.z)
  if dir.length_squared()<.0001:dir=Vector2(1,0)
  else:dir=dir.normalized()
  var q:=p-dir*4.5
  if world.normal_at(q.x,q.y).y<.94 or world.in_lake(q.x,q.y):continue
  var heading:=fposmod(rad_to_deg(atan2(dir.x,-dir.y)),360.)
  game.heading=heading;attempts+=1
  var placed:Dictionary=await game.explore_place(q,"suv")
  print("SWISS CANOPY APPROACH ",JSON.stringify({"id":site.id,"point":str(q),"heading":heading,"legal":placed}))
  if not placed.get("ok",false):continue
  if "--swiss-regional-road-source" in OS.get_cmdline_user_args() and SwissRegionalRoadMask.kind_at(world.regional_road.roles,q).is_empty():check(not placed.has("regional_source"),"nonroad canopy approach retains ordinary source-stream placement")
  if is_instance_valid(game.exploration_panel):game.exploration_panel.close()
  for i in 5:await physics_frame
  if not landmarks.active_trunks.has(site.id):continue
  var trunk:StaticBody3D=landmarks.active_trunks[site.id]
  if trunk.get_meta("swiss_source_canopy_id","")!=site.id:continue
  var height:=trunk.position.y+.9
  var ray:=PhysicsRayQueryParameters3D.create(Vector3(q.x,height,q.y),Vector3(p.x,height,p.y),1,[game.tire.get_rid()])
  var hit:=root.world_3d.direct_space_state.intersect_ray(ray)
  if hit.is_empty() or hit.collider!=trunk:continue
  var reason:=FreeExplorePlacement.release_safe(game,world,q,game.spec,deg_to_rad(heading-90.0))
  if not reason.is_empty():continue
  selected=site;selected_q=q;selected_heading=heading;original_body=trunk;break
 check(not selected.is_empty(),"first legal ordinary approach to measured canopy representative trunk found")
 if selected.is_empty():print("SWISS CANOPY NO APPROACH ",attempts," of ",pool.size());quit(1);return
 check(absf(original_body.position.y-world.height(original_body.position.x,original_body.position.z))<.002,"actual source trunk seat matches physical world height")
 if not out.is_empty():
  var exact:=true;var measured_active:=0
  for id in landmarks.active_trunks:
   var b:StaticBody3D=landmarks.active_trunks[id]
   if not b.has_meta("swiss_source_canopy_id"):continue
   measured_active+=1
   var collision:=b.get_child(0) as CollisionShape3D
   var shape:=collision.shape as CylinderShape3D
   var desired:=Transform3D(Basis.IDENTITY.scaled(Vector3(shape.radius,shape.height,shape.radius)),collision.global_position)
   var actual:Transform3D=landmarks.regional_canopy_trunk_records.get(id,Transform3D.IDENTITY)
   if not landmarks.regional_canopy_trunk_records.has(id) or not actual.is_equal_approx(desired):exact=false
  var extras:int=landmarks.regional_canopy_extra_trunks.multimesh.visible_instance_count
  check(exact and measured_active==landmarks.regional_canopy_trunk_records.size() ,"every actual source collider has exact seated visible trunk")
  print("SWISS CANOPY VISIBLE TRUNKS ",JSON.stringify({"active_measured":measured_active,"exact_visible":landmarks.regional_canopy_trunk_records.size(),"beyond_crown_lod":extras}))
 await capture(game,"01-real-canopy-approach")
 check(game.launch(CareerLaunchProfile.speed_range(game.spec).y,selected_heading),"ordinary public capped SUV launch toward real canopy representative")
 if game.state!="RUNNING":quit(1);return
 var witness:Dictionary={}
 for tick in 2400:
  await physics_frame
  for h in game.tire.surface_manifolds:
   if not is_instance_valid(h.collider) or h.collider.get_meta("swiss_source_canopy_id","")!=selected.id:continue
   if h.impulse<=.00001:continue
   witness={"id":selected.id,"tick":tick,"point":str(h.point),"incoming":str(h.incoming),"outgoing":str(h.velocity),"impulse_ns":h.impulse,"path_m":game.path_length,"mass_kg":game.tire.mass,"score":game.stage_score,"previously_authored_target_hits":game.hit_ids.size(),"tree_canopy_height_m":selected.height,"representative_trunk_radius":selected.radius,"world_p":str(selected.p),"launch_q":str(selected_q),"launch_heading":selected_heading}
   break
  if not witness.is_empty():break
  if game.state!="RUNNING":break
 check(not witness.is_empty(),"actual nonzero Jolt solver contact on representative source canopy trunk")
 if not witness.is_empty():
  var hit_pose:Vector3=game.tire.global_position
  await capture(game,"02-actual-source-canopy-trunk-impact",false)
  if not out.is_empty():await capture_displayed_rebound(game,hit_pose)
 print("SWISS CANOPY IMPACT ",JSON.stringify(witness))
 if "--swiss-regional-camera-canopy-clearance" in OS.get_cmdline_user_args():check(safe_candidate==2,"both actual legal READY and actual displayed dynamic solver-rebound frames clear source geometry and texture-mask rays")
 else:check(blocked_baseline>0,"original camera obstruction actually reproduced on legal source canopy approach")

 var result:Dictionary=landmarks.regional_canopy_stats
 print("SWISS CANOPY SOURCE RUNTIME ",JSON.stringify(result))
 game.queue_free();for i in 3:await process_frame
 quit(0 if failures==0 else 1)
