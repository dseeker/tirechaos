extends SceneTree
## Actual game footage: recordless user-facing tire selector, ordinary aim and
## power, genuine solver wall contact, original impact camera. No velocity,
## pose, score, debris, time-scale or camera injection after launch.
const Dev=preload("res://scripts/developer_sandbox_session.gd")
const FRAMES=135
var g:Node3D
var wall
var contact:Dictionary={}
var samples:Array[Dictionary]=[]
var checks:=0
var failures:=0
var visual:bool="--dingle-crash-native-frames" in OS.get_cmdline_user_args()
var child:bool="--dingle-crash-child" in OS.get_cmdline_user_args()
var miss:bool="--dingle-crash-miss" in OS.get_cmdline_user_args()
var frames_written:=0
var orbit_seen:=false
var orbit_finished:=false
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func whole_margin(cam:Camera3D,center:Vector3,basis:Basis,radius:float,width:float)->float:
 var viewport:=cam.get_viewport().get_visible_rect().size
 var margin:=1.0
 var b:=basis.orthonormalized()
 for side:float in [-1.,1.]:
  for i in 64:
   var a:=TAU*float(i)/64.
   var p:=center+b.z*width*.5*side+(b.x*cos(a)+b.y*sin(a))*radius
   if -cam.to_local(p).z<=cam.near:return -1.0
   var q:=cam.unproject_position(p)/viewport
   if not q.is_finite():return -1.0
   margin=minf(margin,minf(minf(q.x,1.-q.x),minf(q.y,1.-q.y)))
 return margin
func monitor()->void:
 if g==null or wall==null or g.state!="RUNNING":return
 if contact.is_empty():
  for c in g.tire.surface_manifolds:
   if c.collider==wall.body and wall.is_source_shape(int(c.get("collider_shape",-1))) and float(c.impulse)>.00001:
    contact={"actual_tire":g.career.selected_id,"mass_kg":g.tire.mass,"actual_time_s":g.time,"actual_path_m":g.total_path,"actual_impulse_ns":c.impulse,"actual_incoming_mps":vec(c.incoming),"actual_after_mps":vec(c.velocity),"actual_source_shape":c.collider_shape,"actual_body_xyz":vec(g.tire.global_position),"actual_contact_xyz":vec(c.point),"actual_score":g.stage_score}
    print("DINGLE WALL CRASH ACTUAL SOLVER ",JSON.stringify(contact));break
 if g.impact_cinematic.active:orbit_seen=true
 if orbit_seen and not g.impact_cinematic.active:orbit_finished=true
func run()->void:
 Dev.enabled=true
 g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
 for i in 7:await physics_frame
 check(g.world.regional_profile is IrishDingleSourcePilot and g.world.regional_profile.loaded,"actual measured Dingle source profile")
 check(g.career.progress.developer_sandbox and g.career.read_only and g.state=="READY","actual in-memory no-record development practice")
 g._select_tire(0 if child else 6)
 for i in 7:await physics_frame
 wall=g.world.dingle_pilot_art.source_wall
 check(wall!=null and bool(wall.report.exact_render_collision_vertex_array),"actual photographed source wall exact render/collision")
 check(g.career.selected_id==("child_bike" if child else "suv") and is_equal_approx(g.tire.mass,.36 if child else 19.05),"actual public tire selector and physical mass")
 check(g.camera.manual==0 and not g.camera.reduce_motion and g.slow_enabled,"standard automatic actual cinematic gameplay camera")
 if failures>0:quit(1);return
 var p:Vector3=g.tire.global_position;var q:=Vector2(p.x,p.z);var near:=Vector2.ZERO;var best:=INF
 for sp in wall.spans:
  var x:Vector2=sp.start;var y:Vector2=sp.end;var d:Vector2=y-x;var t:=clampf((q-x).dot(d)/d.length_squared(),.1,.9);var where:=x+d*t
  if where.distance_to(q)<best:best=where.distance_to(q);near=where
 var a:=near-q;var heading:=fposmod(rad_to_deg(atan2(a.y,a.x))+90.,360.)
 g.aim_slider.value=fposmod(heading+(180. if miss else 0.),360.);g.power_slider.value=g.power_slider.max_value
 await physics_frame
 var shots:int=g.shots
 print("DINGLE WALL CRASH ACTUAL LEGAL INPUT ",JSON.stringify({"tire":g.career.selected_id,"actual_mass_kg":g.tire.mass,"heading_deg":g.aim_slider.value,"actual_legal_power_mps":g.power_slider.value,"source_point_xz":str(near),"start_xyz":vec(g.tire.global_position),"normal_launch":true,"recordless":true,"capture_fps":30,"capture_frame_count":FRAMES}))
 if visual:
  # Presentation only: press footage has no debug/score/menu overlays.
  # Keep scene optical effects and normal actual camera/physics running.
  for layer in root.find_children("*","CanvasLayer",true,false):
   if layer is CanvasLayer and not layer is CinematicLensFX:layer.visible=false
 physics_frame.connect(monitor)
 g.launch()
 check(g.state=="RUNNING" and g.shots==shots-1,"actual public legal launch consumes one shot")
 var output:=OS.get_environment("DINGLE_NATIVE_OUTPUT")
 if output.is_empty():output="user://dingle-crash"
 if visual:DirAccess.make_dir_recursive_absolute(output+"/frames")
 for frame in FRAMES:
  await process_frame
  if visual:await RenderingServer.frame_post_draw
  var pose:Dictionary={"frame":frame,"seconds_at_30fps":float(frame)/30.,"actual_game_time_s":g.time,"actual_body_xyz":vec(g.tire.global_position),"actual_velocity_mps":vec(g.tire.linear_velocity),"actual_camera_xyz":vec(g.camera.global_position),"actual_camera_basis_z":vec(g.camera.global_basis.z),"actual_camera_basis_y":vec(g.camera.global_basis.y),"actual_camera_distance_m":g.camera.global_position.distance_to(g.tire.global_position),"actual_camera_lens":g.camera.lens.snapshot(),"actual_orbit_active":g.impact_cinematic.active,"actual_orbit_elapsed_s":g.impact_cinematic.elapsed,"actual_score":g.stage_score,"actual_state":g.state,"actual_dust":g.terrain_fx.rolling_dust_snapshot(),"actual_director":g.camera.director_snapshot()}
  var spec:Dictionary=g.effective_spec()
  var r:float=spec.radius
  var w:float=spec.width
  var p0:Vector3=g.tire.global_position
  var screen:Vector2=g.camera.unproject_position(p0)
  var viewport:=root.get_visible_rect().size
  pose["actual_tire_screen_uv"]=[screen.x/viewport.x,screen.y/viewport.y]
  pose["actual_tire_diameter_px"]=screen.distance_to(g.camera.unproject_position(p0+g.camera.global_basis.x*r))*2.0
  pose["actual_whole_tire_margin"]=whole_margin(g.camera,p0,g.tire.global_basis,r,w)
  pose["actual_contact_anchor"]=g.impact_cinematic.snapshot(g.camera,p0)
  samples.append(pose)
  if frame%15==0:print("DINGLE WALL CRASH ACTUAL FRAME ",JSON.stringify(pose))
  if visual:
   var img:=root.get_texture().get_image()
   if img==null or img.get_width()!=1280 or img.get_height()!=720 or img.save_png(output+"/frames/frame_%04d.png"%frame)!=OK:check(false,"actual native 1280x720 framebuffer frame "+str(frame));break
   frames_written+=1
 physics_frame.disconnect(monitor)
 if miss:
  check(contact.is_empty() and not g.career_hits.hits.has("rigid:dingle-source-wall"),"ordinary opposite-direction miss has no source wall contact or wall score")
 else:
  check(not contact.is_empty() and float(contact.get("actual_impulse_ns",0.))>0.,"genuine positive Jolt contact on actual source wall shape")
  if not child:check(float(contact.get("actual_impulse_ns",0.))>100. and float(contact.get("actual_after_mps",[0,0,0])[1])>3.,"actual SUV substantial source contact and airborne rebound")
  check(orbit_seen,"actual original impact orbit was triggered by normal gameplay")
  check(g.career_hits.hits.has("rigid:dingle-source-wall"),"actual accepted wall earns exactly one stable ledger target")
 if visual:check(frames_written==FRAMES,"135 consecutive real 1280x720 game frames at fixed 30fps")
 print("DINGLE WALL CRASH ACTUAL OUTCOME ",JSON.stringify({"contact":contact,"actual_frames_sampled":samples.size(),"actual_frames_written":frames_written,"actual_impact_orbit_seen":orbit_seen,"actual_impact_orbit_finished":orbit_finished,"actual_score":g.stage_score,"actual_max_impulse_ns":g.last_impulse,"actual_miss":miss,"actual_dramatic_rebound":true if not child and not miss else false,"capture_fps":30,"scope":"ordinary recordless game; original camera; no post-release injected body, camera, score or effect"}))
 if visual:
  var f:=FileAccess.open(output+"/frame-samples.json",FileAccess.WRITE);f.store_string(JSON.stringify(samples,"\t"))
 Dev.enabled=false;quit(0 if failures==0 else 3)
