extends SceneTree
## Actual ordinary game launch, physical solver contact and actual stable
## per-blade native MultiMesh evidence. No post-launch tire mutation.
const Runtime=preload("res://scripts/career_runtime.gd")
var g:Node3D
var output:=""
var stage:=0
var candidate:=false
var fails:=0
var checks:=0
var trace:Array=[]
var samples:Array=[]
var prior:Dictionary={}
var prior_eye:=Vector3.INF
var root_added:=0
var root_removed:=0
var root_changed:=0
var support_error:=0.
var roots_checked:=0
var mark:Dictionary={}
var diag_pose:Transform3D
var contact_ticks:=0
var no_contact_ticks:=0
var unexpected_stamps:=0
var previous_positive:=false
var prior_contact:Dictionary={}
var last_stamp_count:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 checks+=1;if not ok:fails+=1
 print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
 for i in n:await physics_frame
func setup()->bool:
 g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(6)
 g.career.read_only=true
 for i in 6:
  g.career.progress.clean_stars[i]=3
  g.career.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
 # Actual practice garage selection of the largest tire through the existing
 # developer sandbox in this read-only test, not a forged physical body.
 if stage==1:g.career.progress.developer_sandbox=true
 if not g._career_set_stage(stage,Runtime.Progress.Mode.PRACTICE if stage==1 else Runtime.Progress.Mode.CAREER):return false
 g._select_tire(14 if stage==1 else 0)
 await ticks(8)
 if g.career.selected_id!=("ultra_mining_truck" if stage==1 else "child_bike"):return false
 g.slow_enabled=false;g.camera.manual=DescentCamera.Shot.SKATE
 g.aim_slider.value=0.0;g.power_slider.value=g.power_slider.max_value
 return g.state=="READY" and is_instance_valid(g.world.regional_upland_landscape) and is_instance_valid(g.world.regional_upland_landscape.ground_ecology)
func actual_contact()->Dictionary:
 var p:=Vector3.ZERO;var v:=Vector3.ZERO;var j:=0.
 var eco:RegionalGroundEcology=g.world.regional_upland_landscape.ground_ecology
 for m in g.tire.surface_manifolds:
  if not is_instance_valid(m.collider) or m.collider!=g.world.surface or float(m.impulse)<=.00001:continue
  if not g.world.surface_kind(m.point.x,m.point.z) in ["GRASS","DIRT"] or g.world.in_lake(m.point.x,m.point.z):continue
  var q:=Vector2(m.point.x,m.point.z)
  if not eco._is_clear(q) or not Rect2(eco.profile.minimum,eco.profile.dimensions()).has_point(q):continue
  if eco.profile is IrishMappedTerrain and not eco.profile.class_at(q) in [1,2,3,4,6,7,8,9,10,11,17,18,19,23]:continue
  var h:float=g.world.surface_fx_height(q.x,q.y);var n:Vector3=eco.profile.normal_at(q.x,q.y)
  var cover:Color
  if is_instance_valid(eco.geo.landcover):cover=eco.geo.landcover.weights(q,h,n)
  else:cover=eco.geo._habitat(q,h,n).cover
  var wet:=clampf(cover.r+cover.g*.72 if stage==0 else cover.r+cover.b*.35,0.,1.)
  var density:=clampf(.20+.82*wet-1.10*cover.a,0.,.98)*smoothstep(.72,.91,n.y)*(.68 if stage==1 else 1.)
  if density<=.045:continue
  p+=Vector3(m.point)*float(m.impulse);v+=Vector3(m.velocity)*float(m.impulse);j+=float(m.impulse)
 if j<=.00001:return {}
 return {"point":p/j,"velocity":v/j,"impulse":j}
func physical_row(tick:int)->Dictionary:
 return {"i":tick,"tire":LabTrace.vec(g.tire.global_position),"velocity":LabTrace.vec(g.tire.linear_velocity),"spin":LabTrace.vec(g.tire.angular_velocity),"score":g.stage_score,"state":g.state,"distance":g.distance,"time":g.time,"hits":g.career_hits.hits.size()}
func near_roots(eco:RegionalGroundEcology,eye:Vector3)->Dictionary:
 var result:Dictionary={}
 for layer in 3:
  for key in eco.stable_layers[layer]:
   if eco._stable_cell_center(key,layer).distance_to(Vector2(eye.x,eye.z))>12.+eco._stable_size(layer)*.707107:continue
   for node:MultiMeshInstance3D in eco.stable_layers[layer][key].nodes:
    var mm:MultiMesh=node.multimesh
    var single:bool=mm.mesh.surface_get_material(0) is ShaderMaterial and mm.mesh.surface_get_material(0).shader.resource_path.ends_with("regional_open_grass.gdshader")
    if not single:continue
    for i in mm.instance_count:
     var p:Vector3=node.global_transform*mm.get_instance_transform(i).origin
     if Vector2(p.x-eye.x,p.z-eye.z).length()>12.:continue
     var id:="%d:%d:%d:%d"%[layer,roundi(p.x*1000.),roundi(p.y*1000.),roundi(p.z*1000.)]
     result[id]={"p":p,"node":str(node.name)}
     if roots_checked<300 and i%13==0:
      support_error=maxf(support_error,absf(p.y+.008-g.world.surface_fx_height(p.x,p.z)));roots_checked+=1
 return result
func measure(eco:RegionalGroundEcology,tick:int)->void:
 var eye:Vector3=g.camera.global_position
 var row:Dictionary={"tick":tick,"camera":LabTrace.vec(eye),"ecology":eco.snapshot(),"actual_skate":g.camera.skate.active}
 if candidate and not output.is_empty():
  var cur:=near_roots(eco,eye)
  if prior_eye.is_finite() and Vector2(eye.x-prior_eye.x,eye.z-prior_eye.z).length()<6.:
   for id in cur:
    var p:Vector3=cur[id].p
    if Vector2(p.x-prior_eye.x,p.z-prior_eye.z).length()>10.5:continue
    if not prior.has(id):root_added+=1
    elif prior[id].node!=cur[id].node:root_changed+=1
   for id in prior:
    var p:Vector3=prior[id].p
    if Vector2(p.x-eye.x,p.z-eye.z).length()>10.5:continue
    if not cur.has(id):root_removed+=1
  prior=cur;prior_eye=eye;row["actual_near_single_roots"]=cur.size()
 samples.append(row)
 print("OPEN GRASS SAMPLE "+JSON.stringify(row))
func snap(label:String)->void:
 if output.is_empty():return
 paused=true;RenderingServer.render_loop_enabled=true
 for i in 8:await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(output.path_join(label+".png"))==OK,"actual native "+label)
 RenderingServer.render_loop_enabled=false;paused=false
func diagnostic(label:String,p:Vector3,v:Vector3,first:bool)->void:
 if output.is_empty():return
 var cam:=Camera3D.new();cam.fov=65.;cam.near=.04;cam.far=350.;g.add_child(cam);cam.attributes=g.camera.attributes
 if first:
  var dir:=Vector3(v.x,0,v.z).normalized();if dir.length_squared()<.1:dir=Vector3.RIGHT
  var w:float=g.effective_spec().width
  cam.global_position=p-dir*maxf(1.0,w*1.1)+Vector3(-dir.z,0,dir.x)*maxf(.40,w*.65)+Vector3.UP*maxf(.48,w*.52)
  cam.look_at(p+dir*.25);diag_pose=cam.global_transform
 else:cam.global_transform=diag_pose
 cam.current=true
 var layers:Dictionary={}
 for c in g.find_children("*","CanvasLayer",true,false):layers[c]=c.visible;c.visible=false
 # Legitimate visual-only camera prewarm at its fixed actual measured
 # contact location. No tire/score/terrain geometry mutation.
 g.world.regional_upland_landscape.ground_ecology.sync(cam.global_position,true)
 await snap(label)
 g.camera.current=true;cam.queue_free();for c in layers:c.visible=layers[c]
func run()->void:
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
  if arg.begins_with("--grass-stage="):stage=int(arg.trim_prefix("--grass-stage="))
 candidate="--open-grass-tread" in OS.get_cmdline_user_args()
 if not output.is_empty():
  if DisplayServer.get_name()=="headless":quit(2);return
  DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
 if not await setup():printerr("actual legal stage/tire setup failed");quit(2);return
 var eco:RegionalGroundEcology=g.world.regional_upland_landscape.ground_ecology
 check(eco.stable_stream and eco.open_grass_enabled==candidate,"existing stable V3 stream or optional source single blades actually active")
 var spec:Dictionary=g.effective_spec()
 if candidate:
  check(eco.models.size()==13 and eco.open_grass.trails.texture!=null,"all three actual OpenGrass mesh profiles, sparse contact texture bound")
  for i in 3:check(eco.models[10+i].near.get_faces().size()/3==[3,5,7][i],"actual single-blade source ring geometry tier "+str(i))
  check(eco.open_grass.trails.texture.get_size()==Vector2(eco.open_grass.trails.columns*256,1024),"actual bounded source tread atlas dimensions")
 await snap("01-ready")
 g.launch();await ticks(2)
 check(g.state=="RUNNING","actual ordinary legal launch initiated")
 for i in 240:
  await physics_frame
  var contact:=actual_contact()
  var matched_contact:=prior_contact
  prior_contact=contact
  if contact.is_empty():no_contact_ticks+=1
  else:contact_ticks+=1
  if i%10==0:trace.append(physical_row(i))
  if candidate:
   var sc:int=eco.open_grass.trails.stats.stamps
   if sc>last_stamp_count and contact.is_empty() and not previous_positive:unexpected_stamps+=sc-last_stamp_count
   last_stamp_count=sc
  previous_positive=not contact.is_empty()
  if i in [35,95,170]:
   measure(eco,i);await snap("02-skate-"+str(i))
  if mark.is_empty() and i>=80 and not matched_contact.is_empty():
   # Actual weighted terrain contact shared by both arms; same fixed
   # capture location if solver trace is exact. No synthetic stamps.
   var p:Vector3=matched_contact.point;var v:Vector3=matched_contact.velocity
   mark={"point":LabTrace.vec(p),"velocity":LabTrace.vec(v),"tick":i,"impulse":matched_contact.impulse}
   if candidate:
    var atlas:OpenGrassTreadAtlas=eco.open_grass.trails
    mark["stored"]=atlas.amount_at(Vector2(p.x,p.z));mark["time"]=atlas.now;mark["last"]=atlas.stats.last.duplicate(true)
    check(mark.stored>.08,"actual earlier positive contact root has stored visual compression")
   await diagnostic("03-actual-contact-diagnostic",p,v,true)
 if candidate:
  check(eco.open_grass.trails.stats.contacts>0 and eco.open_grass.trails.stats.stamps>0 and not mark.is_empty(),"actual positive grounded tire compression and visible measured tread sample")
  check(unexpected_stamps==0 and eco.open_grass.trails.stats.airborne_writes==0,"no independent stamp without actual positive ground manifold, no airborne writes")
  var limits:=eco._stable_global_limit();var shot:=eco.snapshot()
  check(shot.peak_total_instances<=limits.x and shot.peak_total_triangles<=limits.y,"bounded actual stable stream instance and triangle budgets")
  if not output.is_empty():
   check(roots_checked>30 and support_error<.002,"actual native individual blade roots exact to existing physical ground")
   check(root_removed==0 and root_changed==0,"actual common near roots neither removed nor changed LOD")
  # Observe recovery from actual stamped point while ordinary physical
  # simulation continues; no body move/stop/force. Report if later crossed.
  if not mark.is_empty():
   var atlas:OpenGrassTreadAtlas=eco.open_grass.trails
   var point:=Vector2(mark.point[0],mark.point[2]);var previous:float=atlas.amount_at(point)
   var start_time:float=mark.time
   for recovery_tick in 1800:
    if atlas.now-start_time>=OpenGrassTreadAtlas.RECOVERY*.78:break
    await physics_frame
   mark["mid_age_s"]=atlas.now-start_time;mark["mid_amount"]=atlas.amount_at(point);mark["page_present"]=atlas.pages.has(atlas._key(point));mark["before_recovery_amount"]=previous
   check(mark.mid_age_s>=OpenGrassTreadAtlas.RECOVERY*.77 and mark.page_present and mark.mid_amount<float(mark.stored),"actual sampled contacted grass recovers inside resident source page")
   if not output.is_empty():await diagnostic("04-actual-recovery-diagnostic",Vector3(mark.point[0],mark.point[1],mark.point[2]),Vector3(mark.velocity[0],mark.velocity[1],mark.velocity[2]),false)
 var final:Dictionary={"stage":stage,"candidate":candidate,"tire_id":g.career.selected_id,"spec_width_m":spec.width,"mass_kg":spec.mass,"trace":trace,"samples":samples,"mark":mark,"contact_ticks":contact_ticks,"no_contact_ticks":no_contact_ticks,"unexpected_stamps":unexpected_stamps,"roots_checked":roots_checked,"support_error_m":support_error,"common_near_added":root_added,"common_near_removed":root_removed,"common_near_lod_changed":root_changed,"checks":checks,"fails":fails}
 if candidate:final["source"]=eco.open_grass.snapshot()
 print("OPEN GRASS RESULT "+JSON.stringify(final))
 g.queue_free();for i in 3:await process_frame
 if not output.is_empty():RenderingServer.render_loop_enabled=true;await RenderingServer.frame_post_draw
 quit(1 if fails>0 else 0)
