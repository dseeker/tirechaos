extends SceneTree
## Local-only actual native measured/observed Highland source. No source
## assets acquired, no career unlock, no post-release body mutation.
var checks:=0
var fails:=0
var candidate:=false
var g:Node3D
var w:MountainWorld
var p:HighlandSurveyTerrain
var e:HighlandSurveyEcology
var a:HighlandSurveyArt
var route:Dictionary={}
var trace:Array=[]
var contact_classes:Dictionary={}
const EXCLUDED=[-1,0,1,21,22,25,26,27,28,29]
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 checks+=1;if not ok:fails+=1
 print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
 for i in n:await physics_frame
func source_density(q:Vector2)->float:
 if not Rect2(p.minimum,p.dimensions()).has_point(q) or a.class_at(q) in EXCLUDED:return 0.
 var n:=p.normal_at(q.x,q.y)
 var plant:=a.sample("plant_likelihood",q);var cover:=a.sample("habitat_weights",q);var exposure:=a.sample("geom_exposure",q)
 var grass:=plant.g*.95*smoothstep(.61,.92,n.y)
 return clampf(grass*smoothstep(.05,.45,clampf(cover.r+.35*cover.b,0.,1.))*(1.-smoothstep(.40,.85,maxf(exposure.r,exposure.g*cover.a))),0.,.98)
func choose_route()->bool:
 var spec:Dictionary=CareerTireArt.lookup("ultra_mining_truck")
 var opts:Array[Dictionary]=[]
 for iz in range(1,12):
  for ix in range(1,12):
   var q:=p.minimum+p.dimensions()*Vector2(float(ix)/12.,float(iz)/12.)
   var n:=p.normal_at(q.x,q.y)
   if n.y<.85 or n.y>.998 or source_density(q)<.15 or not e._is_clear(q) or w.in_lake(q.x,q.y) or not w.surface_kind(q.x,q.y) in ["GRASS","DIRT"]:continue
   if not FreeExplorePlacement.unsafe(w,q,spec).is_empty():continue
   var heading:=atan2(n.z,n.x)
   for off in [0.,20.,-20.]:
    var angle:=heading+deg_to_rad(off);var dir:=Vector2(cos(angle),sin(angle))
    var score:=0.;var valid:=true
    for d in [0.,2.,4.,8.,12.,16.]:
     var s:=q+dir*float(d);var density:=source_density(s)
     if density<.10 or p.normal_at(s.x,s.y).y<.83 or not e._is_clear(s) or w.in_lake(s.x,s.y):valid=false;break
     score+=density
    if valid:opts.append({"q":q,"angle":angle,"score":score})
 opts.sort_custom(func(x,y):return x.score>y.score)
 for o in opts.slice(0,16):
  g.aim_slider.value=fposmod(rad_to_deg(float(o.angle))+90.,360.)
  var placed:Dictionary=await g.explore_place(o.q,"ultra_mining_truck")
  if not placed.get("ok",false):continue
  var q:Vector2=o.q
  route={"mode":"actual_public_free_explore","point":[q.x,q.y],"source_class":a.class_at(q),"source_density":source_density(q),"heading_slider":g.aim_slider.value,"actual_world_heading":rad_to_deg(g.aim),"seat":LabTrace.vec(placed.position),"ground_y":placed.ground_y,"normal_y":placed.normal_y}
  g.exploration_panel.close();return true
 return false
func check_source_roots()->void:
 var positive:=0;var excluded:=0;var source_match:=true
 for iz in range(1,12):
  for ix in range(1,12):
   var q:=p.minimum+p.dimensions()*Vector2(float(ix)/12.,float(iz)/12.)
   var cls:=a.class_at(q);var density:=source_density(q)
   if density>.085:positive+=1
   if cls in EXCLUDED:excluded+=1;source_match=source_match and density==0.
   if candidate:source_match=source_match and is_equal_approx((e as HighlandSurveyOpenGrassEcology).source_blade_site(q).r,density)
 check(positive>0 and excluded>0 and source_match,"actual source observed likelihood/habitat/exposure intersection excludes observed nonvegetative classes")
 if not candidate:return
 var roots:=0;var root_error:=0.;var correct:=true;var role_seen:Dictionary={}
 # Headless dummy RenderingServer cannot read back MultiMesh transforms.
 # Use actual committed stable stream CPU instance records, not fake GPU proof.
 for layer in 3:
  var layer_count:=0
  for key in e.stable_layers[layer]:
   var part:Dictionary=e.stable_layers[layer][key]
   for d in part.records:
    var role:int=d.role
    if not e.open_grass.is_blade_role(role):continue
    role_seen[role]=true
    if layer_count>=100:continue
    var v:Vector3=d.pose.origin
    var q:=Vector2(v.x,v.z);roots+=1;layer_count+=1
    root_error=maxf(root_error,absf(v.y+.008-w.surface_fx_height(v.x,v.z)))
    correct=correct and source_density(q)>.045 and not a.class_at(q) in EXCLUDED and e._is_clear(q)
 check(roots>=100 and root_error<.002 and correct and role_seen.size()==3,"actual stable CPU instance records all3 dynamic roles, exact measured support, original source habitat and clearance (headless)")
 var key:=e._key(Vector2(g.tire.position.x,g.tire.position.z))
 var expected:Dictionary={};var observed:Dictionary={}
 for d in e.records(key,2):
  if d.role in [5,6]:expected[d.p]=d.pose
 for tier in [0,1]:
  for d in e._stable_records(key,tier):
   if d.role in [5,6]:observed[d.p]=d.pose
   else:correct=correct and e.open_grass.is_blade_role(d.role)
 check(expected==observed and correct,"actual original deterministic heather/microclast root and pose cohort exact, no grouped grass duplicate")
 print("SURVEY ROOT WITNESS ",JSON.stringify({"roots":roots,"root_error_m":root_error,"roles":role_seen.keys(),"original_non_grass_roots_at_contact_cell":expected.size(),"source_positive_grid":positive,"source_excluded_grid":excluded}))
func run()->void:
 var args:=OS.get_cmdline_user_args()
 candidate="--highland-survey-open-grass" in args and not "--no-highland-survey-open-grass" in args
 set_meta(FreeExplorePlacement.STAGE_META,1)
 g=load("res://scenes/descent_explore.tscn").instantiate();root.add_child(g);await ticks(8)
 w=g.world;p=w.regional_profile as HighlandSurveyTerrain;e=w.highland_survey_ecology as HighlandSurveyEcology;a=w.highland_survey_art as HighlandSurveyArt
 if p==null or e==null or a==null:check(false,"actual observed named Highland stage available");quit(2);return
 check(p.loaded and p.field.snapshot().original_float32_hash=="42af5e89998f09d538021396cadc52ff845115ad983128f13aae57e392a0c97c","actual exact measured Highland LiDAR source loaded")
 check(a.observed and a.status=="verified NatureScot observed-classification habitat" and a.images.size()==4 and a.observed_images.size()==3,"actual already verified NatureScot HLCM24 source images loaded")
 check(w.ground_material.shader.resource_path=="res://shaders/highland_observed_habitat.gdshader" and (not is_instance_valid(w.highland_clipmap) or not w.highland_clipmap.enabled),"actual original native observed material owner, no active Terrain3D")
 check(g.career.exploring() and g.career.read_only and g.state=="READY","actual Free Exploration read-only native legal stage entry")
 check(e.native_full_grass_count==5 and e.models.size()==(10 if candidate else 7),"actual original native full botanical roles retained, dynamic additional roles only on opt-in")
 check((e is HighlandSurveyOpenGrassEcology)==candidate and w.highland_survey_open_grass_status.active==candidate,"actual surveyed blades feature/negative resolves correct live original or subclass")
 check(e.find_children("*","CollisionObject3D",true,false).is_empty(),"actual visual source adds no collision bodies")
 if candidate:
  check(e.open_grass.role_base==7 and e.open_grass.is_blade_role(7) and e.open_grass.is_blade_role(8) and e.open_grass.is_blade_role(9) and not e.open_grass.is_blade_role(6),"actual dynamic survey role base7, original role6 not blade")
  check(e.open_grass.contact_ground==null and not e.open_grass.snapshot().ground_contact_active and e.open_grass.snapshot().ground_contact_requested,"ground contact material intentionally held despite request; original source shader unmodified")
 if not await choose_route():check(false,"actual legal source grass placement found");quit(3);return
 await ticks(8)
 check(g.career.selected_id=="ultra_mining_truck" and is_equal_approx(g.tire.mass,4700.) and g.state=="READY","actual legal user-accessible mining tire placement")
 check_source_roots()
 var launch_snapshot:Dictionary=e.snapshot()
 print("SURVEY START STREAM ",JSON.stringify({"camera":LabTrace.vec(g.camera.global_position),"center":e.center,"counts":launch_snapshot.stable_counts,"pending":launch_snapshot.pending,"close_pending":launch_snapshot.close_pending,"blocked_near":launch_snapshot.blocked_near}))
 g.slow_enabled=false;g.power_slider.value=g.power_slider.max_value;g.launch();await ticks(2)
 check(g.state=="RUNNING","actual legal source mining launch")
 for i in 360:
  await physics_frame
  if i%10==0:trace.append({"i":i,"tire":LabTrace.vec(g.tire.global_position),"velocity":LabTrace.vec(g.tire.linear_velocity),"spin":LabTrace.vec(g.tire.angular_velocity),"time":g.time,"distance":g.distance,"score":g.stage_score,"hits":g.career_hits.hits.size(),"track_counter":w.trail.run_count,"state":g.state})
  for m in g.tire.surface_manifolds:
   if not is_instance_valid(m.collider) or m.collider!=w.surface or float(m.impulse)<=.00001:continue
   var q:=Vector2(m.point.x,m.point.z);var cls:=a.class_at(q)
   if source_density(q)>.045 and e._is_clear(q):contact_classes[cls]=int(contact_classes.get(cls,0))+1
 check(not contact_classes.is_empty() and contact_classes.keys().all(func(k):return k not in EXCLUDED),"actual solver positive ground manifolds in verified source allowed habitat")
 var source:Dictionary={}
 if candidate:
  var atlas:OpenGrassTreadAtlas=e.open_grass.trails;source=e.open_grass.snapshot()
  check(atlas.stats.stamps>0 and atlas.stats.contacts>0 and atlas.stats.airborne_writes==0 and atlas.stats.page_denials==0 and atlas.stats.last.width_m>.9,"actual solver source measured wide tread, no airborne or page denial")
  var latest:Array=atlas.stats.last.point;var q:=Vector2(latest[0],latest[2]);var amount:=atlas.amount_at(q);var cls:=a.class_at(q)
  check(amount>.075 and cls not in EXCLUDED,"actual positive-contact atlas stored amount on verified observed source class")
  var shot:=e.snapshot();var cap:=e._stable_global_limit()
  check(shot.peak_total_instances<=cap.x and shot.peak_total_triangles<=cap.y and shot.near_stream_added==launch_snapshot.near_stream_added and shot.near_stream_removed==launch_snapshot.near_stream_removed,"bounded stable individual source roots, no near add/remove")
  print("SURVEY STREAM WITNESS ",JSON.stringify({"launch_added":launch_snapshot.near_stream_added,"launch_removed":launch_snapshot.near_stream_removed,"final_added":shot.near_stream_added,"final_removed":shot.near_stream_removed,"peak_instances":shot.peak_total_instances,"peak_triangles":shot.peak_total_triangles,"cap":cap}))
 source["observed_contact_classes"]=contact_classes
 print("HIGHLAND SURVEY OPEN GRASS RESULT ",JSON.stringify({"candidate":candidate,"route":route,"trace":trace,"source":source,"source_field":p.field.snapshot(),"ground_shader":w.ground_material.shader.resource_path,"native_full_grass_count":e.native_full_grass_count,"checks":checks,"fails":fails}))
 g.queue_free();await process_frame;await process_frame;quit(1 if fails>0 else 0)
