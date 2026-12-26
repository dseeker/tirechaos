extends SceneTree
# Actual clean career entry, exact survey geometry, real imported plant source LODs.
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
 checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func run()->void:
 var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
 for i in 4:await physics_frame
 g.career.progress.clean_stars[0]=2;g.career.progress.clean_scores[0]=1265
 if not g._career_set_stage(1,CareerProgress.Mode.CAREER):quit(2);return
 for i in 4:await physics_frame
 var w:MountainWorld=g.world;var p:RegionalTerrainScale=w.regional_profile
 check(p!=null and p.has_method("highland_survey_snapshot") and p.radial_launch and g.state=="READY","actual measured Highland career stage ready")
 var e:HighlandSurveyEcology=w.highland_survey_ecology
 check(w.highland_survey_art!=null and is_instance_valid(e) and e.models.size()==7,"actual source-ground material and seven botanical/microclast models loaded")
 if e==null:quit(3);return
 g.set_process(false);g.set_physics_process(false);g.camera.set_process(false);g.camera.set_physics_process(false)
 var target_poses:Dictionary={};var launch:Vector3=g.tire.global_position
 for t in w.targets.get_children():target_poses[t.target_id]=t.position
 var all_clear:=true;var stable:=true;var root_error:=0.;var sample_count:=0;var coverage:Dictionary={};var sampled_cells:=0;var live_role:Dictionary={}
 for sector in 8:
  var angle:=TAU*sector/8.;var limit:float=p.call("radial_limit",angle,35.)
  for fraction in [.18,.47,.77]:
   var q:Vector2=p.call("radial_site",angle,limit*float(fraction))
   var k:=e._key(q);var near:=e.records(k,2);var far:=e.records(k,1);var lookup:Dictionary={}
   for d in near:
    lookup[d.p]=d.pose
    sample_count+=1;coverage[d.role]=int(coverage.get(d.role,0))+1
    all_clear=all_clear and e._is_clear(d.p)
    var y:float=w.surface_fx_height(d.p.x,d.p.y)-(d.height*.37 if d.role==6 else .025)
    root_error=maxf(root_error,absf(d.pose.origin.y-y))
    if d.role==6:all_clear=all_clear and d.height<=.0951
   for d in far:stable=stable and lookup.has(d.p) and lookup[d.p]==d.pose
   sampled_cells+=1
  var q:Vector2=p.call("radial_site",angle,limit*.42)
  var eye:=Vector3(q.x,w.surface_fx_height(q.x,q.y)+3.,q.y)
  w.sync_region(eye,Vector3.ZERO);await physics_frame
  e.sync(eye,true)
  for role in e.role_counts:live_role[role]=int(live_role.get(role,0))+int(e.role_counts[role])
 check(sample_count>30 and sampled_cells==24 and coverage.has(5) and coverage.has(6) and live_role.get("grass",0)>0 and live_role.get("heather",0)>0 and live_role.get("microclast",0)>0,"actual independent compass and height sites contain varied source plants and embedded microclasts")
 check(all_clear and stable and root_error<.001,"actual deterministic LOD subsets, physical terrain grounding, launch and prop clearance")
 check(e.peak_total_triangles<=(380000 if e.low else 640000) and e.peak_total_instances<=(2500 if e.low else 4200) and e.find_children("*","CollisionObject3D",true,false).is_empty(),"bounded runtime visual MultiMesh budget and no new collision shapes")
 var targets_same:=target_poses.size()==w.targets.get_child_count()
 for t in w.targets.get_children():targets_same=targets_same and target_poses.has(t.target_id) and target_poses[t.target_id]==t.position
 check(targets_same and launch.is_equal_approx(g.tire.global_position) and g.stage_score==0 and g.career_hits.hits.is_empty(),"original genuine targets, tire and score preserved during streaming")
 var exterior:Node3D=w.highland_survey_exterior
 if "--highland-survey-exterior" in OS.get_cmdline_user_args() and not OS.has_feature("web"):
  var expect_halo:bool="--highland-survey-halo" in OS.get_cmdline_user_args()
  var expected_triangles:int=364528 if expect_halo else 230648
  check(exterior!=null and exterior.find_children("*","CollisionObject3D",true,false).is_empty() and exterior.snapshot().visual_triangles==expected_triangles and exterior.snapshot().halo_enabled==expect_halo and g.camera.far==15000.,"native-only actual measured exterior, expected halo state, no collider")
 print("HIGHLAND SURVEY HABITAT ACTUAL STAGE ",JSON.stringify({"sampled_cells":sampled_cells,"sample_count":sample_count,"coverage":coverage,"actual_stream_roles":live_role,"max_root_error_m":root_error,"ecology":e.snapshot(),"physical_bounds":w.physical_bounds(),"targets":target_poses.size()}))
 print("HIGHLAND SURVEY HABITAT STAGE QA ",checks-bad,"/",checks)
 quit(bad)
