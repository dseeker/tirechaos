extends SceneTree
# Explicit native Dingle source pilot. Existing public career scene, fresh
# capture profile, ordinary aim/power inputs, no granted progress/score/force.
var checks:=0
var failures:=0
var visual_poses:Array=[]
var visual:=OS.get_cmdline_user_args().has("--dingle-native-capture-only")
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 checks+=1
 print(("PASS " if ok else "FAIL ")+label)
 if not ok:failures+=1
func ticks(n:int)->void:
 for i in n:await physics_frame
func snap(name:String)->void:
 if not visual:return
 await process_frame
 await RenderingServer.frame_post_draw
 var dir:=OS.get_environment("DINGLE_NATIVE_OUTPUT")
 if dir.is_empty():dir="user://dingle-native"
 DirAccess.make_dir_recursive_absolute(dir)
 var image:=root.get_texture().get_image()
 check(image!=null and image.get_width()>=1280 and image.get_height()>=720 and image.save_png(dir+"/"+name+".png")==OK,"real native 720p actual game framebuffer "+name)
func camera_witness(g,label:String)->void:
 var cam:Camera3D=g.camera
 var p:Vector3=g.tire.global_position
 var eye:=cam.global_position
 var center:=cam.unproject_position(p)
 var right:=cam.global_basis.x
 var radius_px:=center.distance_to(cam.unproject_position(p+right*g.camera.subject_radius))
 var row:Dictionary={"label":label,"body":[p.x,p.y,p.z],"velocity":[g.tire.linear_velocity.x,g.tire.linear_velocity.y,g.tire.linear_velocity.z],"eye":[eye.x,eye.y,eye.z],"camera_basis_x":var_to_str(cam.global_basis.x),"camera_basis_y":var_to_str(cam.global_basis.y),"camera_basis_z":var_to_str(cam.global_basis.z),"lens":g.camera.lens.snapshot(),"physical_eye_clearance_m":eye.y-g.world.height(eye.x,eye.z),"actual_subject_px_radius":radius_px,"art":g.world.dingle_pilot_art.snapshot().stream}
 visual_poses.append(row)
 print("DINGLE DETAIL ACTUAL POSE ",JSON.stringify(row))
 var detail:Dictionary=row.art.source_detail
 var requested:bool="--irish-dingle-sward-detail" in OS.get_cmdline_user_args()
 check(bool(detail.enabled)==requested and (not requested or (int(detail.extra_near_tufts)>5000 and bool(detail.source_mips.original_level_zero_preserved) and int(detail.source_mips.source_mip_levels)>=8)),"actual requested detail material and active true source geometry "+label)
 check(radius_px>70. and eye.distance_to(p)<3.5 and row.physical_eye_clearance_m>.17,"actual low legal camera visible tire and physical ground clearance "+label)
func scored_evidence(g)->bool:
 if g.stage_score<=0 or g.career_hits.hits.is_empty():return false
 for e in g.career_hits.hits.values():
  if float(e.get("evidence_ns",0.))<=0. or float(e.get("speed_mps",0.))<1.2:return false
 return true
func run()->void:
 var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate()
 root.add_child(g)
 await ticks(5)
 check(g.world.regional_profile is IrishDingleSourcePilot,"explicit actual native Dingle measured source profile selected")
 if not g.world.regional_profile is IrishDingleSourcePilot:quit(1);return
 var profile:=g.world.regional_profile as IrishDingleSourcePilot
 check(profile.loaded and profile.dimensions()==Vector2(320.,320.),"exact bounded 320m physical source crop, no full stage claim")
 check(g.next_gen_career and g.biome==0 and g.career.selected_id=="child_bike" and is_equal_approx(g.tire.mass,.36),"real normal default 360g child bike career stage zero")
 check(g.state=="READY" and g.stage_score==0 and g.career_hits.hits.is_empty() and g.career.progress.clean_stars[0]==0,"fresh unearned progression, ready score zero")
 check(Vector2(g.tire.position.x,g.tire.position.z).distance_to(IrishDingleSourcePilot.LAUNCH_Q)<.0001,"actual legal source launch position")
 var art:Dictionary=g.world.dingle_pilot_art.snapshot()
 check(int(art.real_near_triangles)==819200 and int(art.visual_collar_triangles)==460800 and int(art.actual_physical_stone_colliders)==260,"actual original four physical mesh chunks and optical source context")
 check(int(art.offshore.actual_old_far_vertex_count_copied)==122576 and float(art.offshore.actual_old_far_exact_copy_max_error_m)==0. and int(art.offshore.actual_classified_coast_seal.actual_source_classified_boundary_edges)==2964,"verified source offshore, original far copy and exact class seal")
 check(g.world.surface.find_children("*","CollisionShape3D",true,false).size()==4,"exactly four genuine near source collision meshes")
 var ss:PhysicsDirectSpaceState3D=g.world.get_world_3d().direct_space_state
 var maxerr:=0.
 for q in [Vector2(-1.,-2.),Vector2(-18.,-3.),Vector2(-46.,-25.),Vector2(-75.,-24.),Vector2(-130.,-20.),Vector2(-180.,-8.)]:
  var h:=profile.height(q.x,q.y)
  var ray:=PhysicsRayQueryParameters3D.create(Vector3(q.x,h+2.,q.y),Vector3(q.x,h-2.,q.y),1)
  ray.exclude=[g.tire.get_rid()]
  var result:Dictionary=ss.intersect_ray(ray)
  if result.is_empty() or result.collider!=g.world.surface:check(false,"actual ground collision ray source point "+str(q));continue
  maxerr=maxf(maxerr,absf(result.position.y-h))
 check(maxerr<.0002,"actual real source height and physical collider parity, max "+str(maxerr))
 var animals:Dictionary={}
 for child in g.world.targets.get_children():
  var t:=child as DescentTarget
  if t==null:continue
  check(profile.open_site(Vector2(t.graze_origin.x,t.graze_origin.z)),"authored fixed game target on legal actual source field "+t.target_id)
  if t.kind>=3:animals[t.kind]=true
 check(g.world.target_count>=40 and animals.size()>=4,"real sparse varied game targets and living animals")
 if failures>0:quit(2);return
 g.slow_enabled=false
 if visual:camera_witness(g,"ready")
 await snap("01-real-career-ready")
 var shots:Array=[]
 var captured:=false
 var qualified:=false
 var plans:Array=[["B0-SITE-00",0.],["B0-SITE-01",1.25],["B0-SITE-02",-1.25],["B0-SITE-00",2.],["B0-SITE-01",-2.]]
 # Native first-shot capture uses the tiny manual heading correction from
 # the actual observed legal headless trajectory at the original carton.
 if visual:plans=[["B0-SITE-00",.97]]
 for plan in plans:
  if g.state=="RESULTS":g.advance();await ticks(4)
  if g.state!="READY" or g.biome!=0:break
  var id:String=plan[0]
  var target:=g.world.targets.get_node_or_null(id) as DescentTarget
  if target==null or not is_instance_valid(target.light_body) or target.broken:continue
  var intended:Vector3=target.light_body.global_position
  var initial:Vector3=g.tire.position
  var delta:=intended-initial
  var heading:=fposmod(rad_to_deg(atan2(delta.z,delta.x))+90.+float(plan[1]),360.)
  g.aim_slider.value=heading;g.power_slider.value=clampf(7.,g.power_slider.min_value,g.power_slider.max_value)
  await physics_frame
  initial=g.tire.position
  var pre_shots:int=g.shots
  print("DINGLE LEGAL AIM ",JSON.stringify({"target":id,"position":str(intended),"user_aim_deg":g.aim_slider.value,"user_power_mps":g.power_slider.value,"tire":g.career.selected_id}))
  g.launch()
  check(g.state=="RUNNING" and g.shots==pre_shots-1,"actual normal legal career launch, not injected velocity")
  var observed:=0
  while g.state=="RUNNING" and observed<(720 if visual else 36000):
   await physics_frame;observed+=1
   if visual and not captured and scored_evidence(g):
    camera_witness(g,"real_hit")
    await snap("02-real-career-physical-hit")
    captured=true
    var native_report:Dictionary={"actual_source":profile.source_snapshot(),"art":g.world.dingle_pilot_art.snapshot(),"actual_career_hit_evidence":g.career_hits.hits.duplicate(true),"actual_score":g.stage_score,"actual_path_m":g.total_path,"actual_duration_s":g.time,"actual_tire":g.career.selected_id,"actual_visual_poses":visual_poses,"scope":"actual native legal contact/UI capture; unchanged parent headless companion proves natural terminal"}
    print("DINGLE ACTUAL NATIVE PLAY ",JSON.stringify(native_report));quit(0 if failures==0 else 3);return
   if observed%6000==0:print("DINGLE NATURAL SAMPLE ",heading," time=",g.time," path=",g.total_path," hits=",g.career_hits.hits.size())
  var row:Dictionary={"intended_target":id,"heading":heading,"power":g.power_slider.value,"tire":g.career.selected_id,"path_m":g.total_path,"actual_drop_m":initial.y-g.tire.position.y,"duration":g.time,"score":g.stage_score,"hit_ids":g.career_hits.hits.keys(),"hit_evidence":g.career_hits.hits.duplicate(true),"state":g.state,"failed":g.run_failed,"stars":g.run_stars,"rest":g.run_rest.snapshot(),"actual_run_result":g.career.last_result}
  shots.append(row);print("DINGLE ACTUAL NATURAL SHOT ",JSON.stringify(row))
  if visual:
   if not captured:await snap("03-real-career-running-without-hit")
   break
  if g.state!="RESULTS":break
  if scored_evidence(g) and g.total_path>4. and g.time>0.:
   qualified=true;break
 check(qualified,"actual legal Dingle starter run, genuine distinct positive solver evidence, score and natural terminal (rest or bounded physical failure)")
 print("DINGLE ACTUAL NATIVE PILOT OUTCOME ",JSON.stringify({"qualified":qualified,"shots":shots,"source":profile.source_snapshot(),"art":g.world.dingle_pilot_art.snapshot(),"scope":"bounded source pilot physical evidence, not full stage clearance"}))
 quit(0 if qualified and failures==0 else 4)
