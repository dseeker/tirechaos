extends SceneTree
## Public actual free exploration placement + ordinary user aim/power only.
## No post-release body velocity, transform, camera, score or effect injection.
var g:Node3D
var supplied_segment:=1
var miss:=false
var visual:=false
var extension_requested:=false
var power_mps:=8.
var forced_side:=0.
var distance_m:=5.
var swept:=false
var reset_requested:=false
var result_contact:Dictionary={}
var old_contact:=false
var orbit_seen:=false
var wall_score_seen:=false
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func monitor()->void:
 if g==null or g.state!="RUNNING":return
 var art=g.world.dingle_pilot_art;var extension=art.source_wall_extension
 for c in g.tire.surface_manifolds:
  if c.collider==art.source_wall.body and float(c.impulse)>.00001:old_contact=true
  if extension!=null and c.collider==extension.body and extension.is_source_shape(int(c.get("collider_shape",-1))) and float(c.impulse)>.00001 and float(c.impulse)>float(result_contact.get("actual_solver_impulse_ns",0.)):
   result_contact={"actual_segment":extension.source_segment_for_shape(int(c.collider_shape)),"actual_shape":c.collider_shape,"actual_solver_impulse_ns":c.impulse,"actual_incoming_mps":vec(c.incoming),"actual_after_mps":vec(c.velocity),"actual_position_xyz":vec(c.point),"actual_body_xyz":vec(g.tire.global_position),"actual_time_s":g.time,"actual_path_m":g.total_path}
   print("FULL SOURCE WALL ACTUAL SOLVER ",JSON.stringify(result_contact))
 if g.impact_cinematic.active and g.impact_cinematic.trigger_id=="rigid:dingle-source-wall":orbit_seen=true
 if g.career_hits.hits.has("rigid:dingle-source-wall"):wall_score_seen=true
func snap(name:String)->void:
 if not visual:return
 await process_frame;await RenderingServer.frame_post_draw
 var out:=OS.get_environment("FULL_WALL_NATIVE_OUTPUT")
 if out.is_empty():out="user://full-wall"
 DirAccess.make_dir_recursive_absolute(out)
 var img:=root.get_texture().get_image();check(img!=null and img.get_width()==1280 and img.get_height()==720 and img.save_png(out+"/"+name+".png")==OK,"actual 1280x720 framebuffer "+name)
func run()->void:
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--full-wall-segment="):supplied_segment=clampi(arg.trim_prefix("--full-wall-segment=").to_int(),0,1)
  if arg=="--full-wall-miss":miss=true
  if arg.begins_with("--full-wall-power="):power_mps=float(arg.trim_prefix("--full-wall-power="))
  if arg.begins_with("--full-wall-side="):forced_side=clampf(float(arg.trim_prefix("--full-wall-side=")),-1.,1.)
  if arg.begins_with("--full-wall-distance="):distance_m=clampf(float(arg.trim_prefix("--full-wall-distance=")),3.,16.)
  if arg=="--full-wall-swept":swept=true
  if arg=="--full-wall-reset":reset_requested=true
  if arg=="--full-wall-native":visual=true
  if arg=="--irish-dingle-full-source-wall":extension_requested=true
 g=load("res://scenes/descent_explore.tscn").instantiate();root.add_child(g)
 for i in 7:await physics_frame
 check(g.world.regional_profile is IrishDingleSourcePilot and g.world.regional_profile.loaded,"actual measured Dingle source selected in public free exploration scene")
 if not g.world.regional_profile is IrishDingleSourcePilot:quit(1);return
 check(g.career.exploring() and g.career.read_only and g.state=="READY","public exploration read-only actual game ready")
 var old=g.world.dingle_pilot_art.source_wall;var ext=g.world.dingle_pilot_art.source_wall_extension
 check(old!=null and int(old.report.actual_render_faces)==893928 and old.shapes.size()==20 and bool(old.report.exact_render_collision_vertex_array),"existing accepted 74.74m actual source wall exact old geometry untouched")
 check((ext!=null)==extension_requested,"explicit full wall source option")
 if extension_requested:check(ext!=null and bool(ext.report.actual_streamed_matching_collision) and int(ext.report.actual_render_faces)==1937876 and int(ext.report.actual_potential_collision_shapes)==108 and ext.shapes.is_empty(),"new 159.30m exact visual source mesh, no extra Jolt body before approaching")
 if failures>0:quit(2);return
 var line:Array=g.world.regional_profile.source_info.interpreted_stone_path_local_xz;var start:=Vector2(line[supplied_segment][0],line[supplied_segment][1]);var end:=Vector2(line[supplied_segment+1][0],line[supplied_segment+1][1]);var along:Vector2=(end-start).normalized();var side:=Vector2(-along.y,along.x);var target:=start.lerp(end,.5)
 if "--full-wall-blocked-placement" in OS.get_cmdline_user_args():
  var old_pose:Vector3=g.tire.global_position
  var denied:Dictionary=await g.explore_place(target,"suv")
  check(not denied.get("ok",true) and g.tire.global_position==old_pose and g.state=="READY","public placement directly on the real visible wall is denied without moving tire")
  if extension_requested:check(is_instance_valid(ext.body) and ext.shapes.size()>0 and bool(ext.report.exact_render_collision_vertex_array),"placement validation activates exact matching source shapes before its physical ray")
  print("FULL SOURCE WALL ACTUAL BLOCKED PLACEMENT ",JSON.stringify({"actual_reason":denied.get("reason"),"actual_target_xz":[target.x,target.y],"actual_tire_pose_unchanged":g.tire.global_position==old_pose,"actual_checks":checks,"actual_failures":failures}));quit(0 if failures==0 else 5);return
 var q:=Vector2.ZERO;var chosen:=false;var placement:Dictionary={}
 # Two georeferenced actual player-selected clear start spots, not a velocity
 # fixture. Try deterministic uphill side first and use public placement guard.
 var side_sign:float=1. if g.world.height((target+side*5.).x,(target+side*5.).y)>g.world.height((target-side*5.).x,(target-side*5.).y) else -1.
 if absf(forced_side)>0.:side_sign=forced_side
 for dist in [distance_m,distance_m+1.,distance_m+2.,distance_m+3.]:
  for sign_value in [side_sign,-side_sign]:
   q=target+side*float(dist)*float(sign_value)
   var delta:=target-q;var heading:=fposmod(rad_to_deg(atan2(delta.y,delta.x))+90.+(180. if miss else 0.),360.)
   g.aim_slider.value=heading
   placement=await g.explore_place(q,"suv")
   if placement.get("ok",false):chosen=true;break
  if chosen:break
 check(chosen,"actual user free-mode placement accepted by existing physical ground/clearance guard")
 if not chosen:print("ACTUAL PLACEMENT REJECT ",placement);quit(3);return
 g.exploration_panel.close()
 for i in 7:await physics_frame
 g.power_slider.value=clampf(power_mps,g.power_slider.min_value,g.power_slider.max_value)
 await physics_frame
 var initial:Vector3=g.tire.global_position
 check(Vector2(initial.x,initial.z).distance_to(q)<.05 and g.tire.freeze and g.career.selected_id=="suv" and is_equal_approx(g.tire.mass,19.05),"actual legal public tire position and mass before release")
 if extension_requested:
  if swept:check(ext.shapes.is_empty() and not is_instance_valid(ext.body),"outside stationary activation margin before high-speed release")
  else:check(is_instance_valid(ext.body) and ext.shapes.size()>0 and bool(ext.report.exact_render_collision_vertex_array) and int(ext.report.actual_collision_faces)>0,"actual matching source collision chunks activated before player release near course")
 print("FULL SOURCE WALL ACTUAL LEGAL INPUT ",JSON.stringify({"intended_segment":supplied_segment,"miss":miss,"extension_requested":extension_requested,"actual_start":vec(initial),"actual_target_xz":[target.x,target.y],"actual_heading_deg":g.aim_slider.value,"actual_power_mps":g.power_slider.value,"physical_placement_ground_y":placement.get("ground_y",0.),"tire":g.career.selected_id,"save_records":false}))
 await snap("01-ready-real-source")
 var shots:int=g.shots;physics_frame.connect(monitor);g.launch()
 check(g.state=="RUNNING" and g.shots==shots-1 and not g.tire.freeze,"normal public aim/power release consumes one real shot")
 var contact_snap:=false
 var orbit_snap:=false
 for i in 150:
  await process_frame
  if not result_contact.is_empty() and not contact_snap:
   contact_snap=true;await snap("02-actual-source-contact")
  if g.impact_cinematic.active and g.impact_cinematic.trigger_id=="rigid:dingle-source-wall" and not orbit_snap:
   orbit_snap=true;await snap("03-actual-source-orbit")
  if i==22:await snap("03-actual-post-release")
  if i==55:await snap("04-actual-impact-camera")
  if i==105:await snap("05-actual-rebound")
 physics_frame.disconnect(monitor)
 if extension_requested and not miss:
  check(not result_contact.is_empty() and result_contact.actual_segment==supplied_segment and float(result_contact.actual_solver_impulse_ns)>10.,"actual substantial legal solver contact on intended newly reachable source span")
  check(wall_score_seen and orbit_seen and not old_contact,"one real stable source wall hit/impact camera and no old source collision confound")
 else:
  check(result_contact.is_empty() and not wall_score_seen and not orbit_seen,"actual same legal baseline/miss does not invent an extension collision, wall score or orbit")
 if visual:
  # Independent real geographic camera after the actual run; does not move
  # the body or inject a score. Identical georeferenced view in both arms.
  paused=true
  var eye_q:=start+side*8.-along*6.
  var focus_q:=start.lerp(end,.70)
  var eye:=Vector3(eye_q.x,g.world.height(eye_q.x,eye_q.y)+2.7,eye_q.y)
  var focus:=Vector3(focus_q.x,g.world.height(focus_q.x,focus_q.y)+.22,focus_q.y)
  var cam:=Camera3D.new();g.add_child(cam);cam.global_position=eye;cam.look_at(focus,Vector3.UP)
  var lens:=g.world.exposure.duplicate(true) as CameraAttributesPhysical
  lens.frustum_focal_length=36.;lens.frustum_focus_distance=eye.distance_to(focus);lens.exposure_aperture=8.;lens.exposure_shutter_speed=250.;lens.exposure_sensitivity=100.;lens.auto_exposure_enabled=false;lens.frustum_near=.05;lens.frustum_far=40000.
  cam.attributes=lens;cam.near=.05;cam.far=40000.;cam.make_current();g.world.dingle_pilot_art.sync(g.tire.global_position)
  print("FULL SOURCE WALL REAL GEOGRAPHIC VIEW ",JSON.stringify({"eye":vec(eye),"focus":vec(focus),"body":vec(g.tire.global_position),"actual_segment":supplied_segment,"actual_score":g.stage_score,"lens_mm":36.,"scope":"actual independent paused source view after public legal player run"}))
  await snap("06-actual-geographic-wall-span")
 var reset_ok:=false
 if reset_requested and not visual:
  var wait_ticks:=0
  while g.state=="RUNNING" and wait_ticks<18000:
   await physics_frame;wait_ticks+=1
  check(g.state=="RESULTS","actual direct run reaches natural result before navigation reset")
  if g.state=="RESULTS":
   var prior_extension=ext
   g.explore_switch_stage(0)
   for i in 7:await physics_frame
   var fresh=g.world.dingle_pilot_art.source_wall_extension
   reset_ok=fresh!=null and fresh!=prior_extension and fresh.shapes.is_empty() and not is_instance_valid(fresh.body) and fresh.active_chunks.is_empty() and g.state=="READY"
   check(reset_ok,"actual public stage reset recreates visual route with no stale extension collision chunks")
 var report:Dictionary={"actual_requested_segment":supplied_segment,"actual_extension":extension_requested,"actual_miss":miss,"actual_contact":result_contact,"actual_old_contact":old_contact,"actual_wall_score_seen":wall_score_seen,"actual_orbit_seen":orbit_seen,"actual_final_position":vec(g.tire.global_position),"actual_final_velocity":vec(g.tire.linear_velocity),"actual_score":g.stage_score,"actual_hit_ids":g.career_hits.hits.keys(),"actual_sim_time_s":g.time,"actual_path_m":g.total_path,"actual_checks":checks,"actual_failures":failures,"actual_public_reset_ok":reset_ok,"actual_swept_requested":swept,"actual_active_extension_shapes":ext.shapes.size() if ext!=null else 0,"scope":"ordinary public free exploration placement, actual legal launch and solver only; no career save"}
 print("FULL SOURCE WALL ACTUAL PLAYTEST ",JSON.stringify(report));quit(0 if failures==0 else 4)
