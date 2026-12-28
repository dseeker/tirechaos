extends SceneTree
## Actual ordinary named mapped Irish default child run. No score, stage,
## direction, tire or source mutation. Genuine solver/CPU residency evidence.
var g:Node3D
var eco:RegionalGroundEcology
var profile:IrishMappedTerrain
var checks:=0
var fails:=0
var expected:=false
var trace:Array=[]
var samples:Array=[]
var source_classes:Dictionary={}
var common_added:=0
var common_removed:=0
var prev_roots:Dictionary={}
var prev_center:=Vector2.INF
var raw_contact:=0
var no_write_ticks:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 checks+=1;if not ok:fails+=1
 print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
 for i in n:await physics_frame
func digest(bytes:PackedByteArray)->String:
 var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(bytes);return h.finish().hex_encode()
func source_cell()->Dictionary:
 var q:=Vector2(g.tire.global_position.x,g.tire.global_position.z)
 var key:=eco._key(q,eco._stable_size(2))
 var ids:Array[String]=[];var support:=0.;var valid:=true
 for d in eco.open_grass.records(key,2,eco._stable_size(2)):
  var p:Vector3=d.pose.origin
  ids.append("%d:%d:%d"%[roundi(p.x*1000.),roundi(p.y*1000.),roundi(p.z*1000.)])
  support=maxf(support,absf(p.y+.008-g.world.surface_fx_height(p.x,p.z)))
  valid=valid and profile.class_at(d.p) in [1,2,3,4,6,7,8,9,10,11,17,18,19,23] and eco._is_clear(d.p)
 ids.sort()
 check(ids.size()>100 and support<.002 and valid,"actual deterministic source cell roots sit on exact source and original allowed classification")
 return {"key":[key.x,key.y],"ids":ids,"support_error":support,"hash":digest(JSON.stringify(ids).to_utf8_buffer())}
func residency(i:int)->void:
 var center:=Vector2(g.tire.global_position.x,g.tire.global_position.z)
 var roots:Dictionary={};var support:=0.;var counts:Array[int]=[0,0,0]
 for layer in 3:
  for key in eco.stable_layers[layer]:
   if eco._stable_cell_center(key,layer).distance_to(center)>8.+eco._stable_size(layer)*.707107:continue
   for d in eco.stable_layers[layer][key].records:
    if int(d.role)<10 or Vector2(d.p).distance_to(center)>8.:continue
    var p:Vector3=d.pose.origin
    var id:="%d:%d:%d:%d"%[layer,roundi(p.x*1000.),roundi(p.y*1000.),roundi(p.z*1000.)]
    roots[id]=d.p;counts[layer]+=1
    support=maxf(support,absf(p.y+.008-g.world.surface_fx_height(p.x,p.z)))
 if prev_center.is_finite() and center.distance_to(prev_center)<8.:
  for id in roots:
   if Vector2(roots[id]).distance_to(prev_center)<6.5 and not prev_roots.has(id):common_added+=1
  for id in prev_roots:
   if Vector2(prev_roots[id]).distance_to(center)<6.5 and not roots.has(id):common_removed+=1
 var ids:=roots.keys();ids.sort()
 var current:=eco.snapshot()
 var row={"i":i,"active_tick":g.tick,"count":roots.size(),"counts":counts,"root_hash":digest(JSON.stringify(ids).to_utf8_buffer()),"support_error":support,"common_added":common_added,"common_removed":common_removed,"ecology":current}
 samples.append(row);print("MAPPED POPULATION ACTUAL RESIDENCY "+JSON.stringify(row))
 check(roots.size()>100 and support<.002,"actual committed CPU roots within8m physical tire, exact terrain support "+str(i))
 check(current.blocked_near==0,"actual camera near stream has zero denied cells "+str(i))
 prev_roots=roots;prev_center=center
func run()->void:
 var args:=OS.get_cmdline_user_args()
 expected="--open-grass-mapped-population" in args and not "--no-open-grass-mapped-population" in args
 g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(8)
 g.career.read_only=true
 profile=g.world.regional_profile as IrishMappedTerrain
 if profile==null or not profile.loaded:check(false,"actual named mapped Irish available");quit(2);return
 eco=g.world.regional_upland_landscape.ground_ecology
 check(profile.manifest.dem_spacing_m==30 and profile.manifest.class_spacing_m==2,"actual original 30m GLO30 DSM and 2m mapped 2018 class loaded")
 check(g.career.selected_id=="child_bike" and is_equal_approx(g.tire.mass,.36) and g.state=="READY" and g.stage_score==0 and g.career_hits.hits.is_empty(),"actual ordinary default child tire, no score or unlock injection")
 check(absf(g.aim-IrishMappedTerrain.LAUNCH_AIM)<.001 and g.aim_slider.max_value==360,"actual source default downhill compass heading unchanged")
 check(g.world.regional_upland_landscape is IrishMappedHabitat and g.world.regional_landcover_art is IrishMappedLandcoverArt and g.world.ground_material.shader.resource_path=="res://shaders/irish_mapped_landcover.gdshader","actual original mapped source profile/habitat/shader")
 check(eco.open_grass.mapped_population_active==expected and is_equal_approx(float(eco.open_grass.snapshot().mapped_population_scale),.50 if expected else 1.),"actual independent mapped population flag and explicit negative")
 check(eco.models.size()==13 and eco.open_grass.trails.texture!=null and is_instance_valid(eco.open_grass.contact_ground),"actual original single blade roles and unchanged true pressure bridge")
 var root_source:=source_cell()
 g.slow_enabled=false;g.camera.manual=DescentCamera.Shot.SKATE;g.power_slider.value=g.power_slider.max_value
 await ticks(8);var start:=eco.snapshot()
 residency(-1)
 g.launch();await ticks(2);check(g.state=="RUNNING","actual ordinary legal child launch")
 var atlas:OpenGrassTreadAtlas=eco.open_grass.trails
 var previous_stamps:=0;var prior_positive:=false
 var mark:Dictionary={}
 for i in 240:
  var target:=i+2
  while g.tick<target:await physics_frame
  if g.tick!=target:check(false,"actual active solver tick missed");quit(4);return
  var positive:=false
  for m in g.tire.surface_manifolds:
   if not is_instance_valid(m.collider) or m.collider!=g.world.surface or float(m.impulse)<=.00001:continue
   var q:=Vector2(m.point.x,m.point.z)
   if not eco.open_grass.contact_habitat(q):continue
   var cls:=profile.class_at(q);source_classes[cls]=int(source_classes.get(cls,0))+1
   positive=true;raw_contact+=1
  if atlas.stats.stamps>previous_stamps and not positive and not prior_positive:no_write_ticks+=1
  previous_stamps=atlas.stats.stamps;prior_positive=positive
  if i%10==0:trace.append({"i":i,"solver_tick":g.tick,"tire":LabTrace.vec(g.tire.global_position),"velocity":LabTrace.vec(g.tire.linear_velocity),"spin":LabTrace.vec(g.tire.angular_velocity),"score":g.stage_score,"state":g.state,"distance":g.distance,"time":g.time,"hits":g.career_hits.hits.size(),"track":g.world.trail.run_count})
  if i in [35,95,170]:residency(i)
  if i==95 and "--grass-clock-pause" in args:
   var p:Transform3D=g.tire.global_transform;var t:float=g.time;var now:float=atlas.now;var stamps:int=atlas.stats.stamps;var contacts:int=atlas.stats.contacts;var frame:=Engine.get_physics_frames()
   paused=true;await ticks(65);paused=false
   check(Engine.get_physics_frames()-frame>=64 and p==g.tire.global_transform and t==g.time and now==atlas.now and stamps==atlas.stats.stamps and contacts==atlas.stats.contacts,"actual pause global frames without solver/atlas observation or time")
 var final:=eco.snapshot()
 check(not source_classes.is_empty() and source_classes.keys().all(func(k):return k in [1,2,3,4,6,7,8,9,10,11,17,18,19,23]),"actual genuine positive source terrain contact in original mapped class masks")
 check(atlas.stats.contacts>0 and atlas.stats.stamps>0 and atlas.stats.airborne_writes==0 and no_write_ticks==0 and atlas.stats.page_denials==0,"actual positive ground manifold compression, no unsupported/airborne writes or page denial")
 check(float(atlas.stats.last.width_m)>.02 and float(atlas.stats.last.width_m)<.08,"actual loaded small child tread width, not artificially oversized")
 var cap:=eco._stable_global_limit()
 check(final.peak_total_instances<=cap.x and final.peak_total_triangles<=cap.y,"actual original global instance/triangle caps unchanged")
 check(final.near_stream_added==start.near_stream_added and final.near_stream_removed==start.near_stream_removed,"actual active run no near committed additions/removals")
 check(common_added==0 and common_removed==0,"actual shared close root cohorts neither appear/disappear")
 print("MAPPED POPULATION RESULT "+JSON.stringify({"expected":expected,"checks":checks,"fails":fails,"scope":"actual 240 active solver ticks only; no recovery/rendered proof","route":{"heading_deg":rad_to_deg(g.aim),"source_default_class":profile.class_at(Vector2(trace[0].tire[0],trace[0].tire[2]))},"trace":trace,"samples":samples,"source_cell":root_source,"source_classes":source_classes,"raw_contact":raw_contact,"common_added":common_added,"common_removed":common_removed,"near_add_delta":final.near_stream_added-start.near_stream_added,"near_remove_delta":final.near_stream_removed-start.near_stream_removed,"final_ecology":final,"source":eco.open_grass.snapshot(),"rgba_atlas_sha256":digest(atlas.image.get_data()),"page_index_sha256":digest(atlas.page_index.get_data())}))
 g.queue_free();await process_frame;await process_frame;quit(1 if fails>0 else 0)
