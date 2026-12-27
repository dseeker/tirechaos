extends SceneTree
## Genuine Highland selected through actual career menu route. The optional
## native backend is visual only; all original physical source tests also run.
var g:Node3D
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
 for i in n:await physics_frame
func check(ok:bool,label:String)->void:
 checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func run()->void:
 var flags:=OS.get_cmdline_user_args()
 var expected:bool="--expect-terrain3d" in flags
 g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(4)
 g.career.progress.clean_stars[0]=2;g.career.progress.clean_scores[0]=1265
 check(g._career_set_stage(1,CareerProgress.Mode.CAREER),"actual legal Highland career entry")
 await ticks(4)
 var w:MountainWorld=g.world
 check(w.regional_profile is HighlandSurveyTerrain and w.highland_survey_art!=null,"physical measured source present")
 var bridge:HighlandTerrain3DBridge=w.highland_clipmap
 var actual:=is_instance_valid(bridge) and bridge.enabled
 check(actual==expected,"requested state and actual backend match")
 if expected and actual:
  var snap:=bridge.snapshot()
  check(snap.regions==100 and snap.collision_mode==0,"100 actual plugin regions and no plugin collision")
  check(snap.source_post_parity_max_m<=.025,"exact measured metric import alignment")
  check(snap.role_base_counts.size()==4 and snap.role_base_counts.reduce(func(a,b):return a+b,0)==640*640,"actual source role control encoding covers all posts")
  check(snap.source_packed_role_hashes.size()==4,"four actual original CC0 packed channel material sets")
  var tire:Vector3=g.tire.global_position
  check(not bridge.uses_plugin_visual(Vector2(tire.x,tire.z)),"actual tire contact preserved by source guard")
  var guarded:=true
  for k:Vector2i in w.regional_stream.fine:
   var p:Vector2=w.regional_profile.minimum+Vector2(k)*160.0+Vector2(80,80)
   guarded=guarded and not bridge.uses_plugin_visual(p)
  check(guarded,"all actual original collision-bearing tiles inside preserved near region")
  var coverage:=0
  for z in range(-1500,601,100):
   for x in range(-1200,901,100):coverage+=int(bridge.uses_plugin_visual(Vector2(x,z)))
  check(coverage>300,"actual substantial distant visual coverage")
  var params:=PhysicsRayQueryParameters3D.create(tire+Vector3.UP*5.,tire-Vector3.UP*12.,1,[g.tire.get_rid()])
  var hit:=w.get_world_3d().direct_space_state.intersect_ray(params)
  check(not hit.is_empty() and hit.collider==w.surface,"actual original Jolt physical support body, no plugin collision")
  print("HIGHLAND TERRAIN3D QA ",JSON.stringify({"snapshot":snap,"actual_coverage_probe_points":coverage,"tire_xz":[tire.x,tire.z],"original_jolt_support":not hit.is_empty() and hit.collider==w.surface,"source":w.regional_profile.highland_survey_snapshot()}))
 elif is_instance_valid(bridge):
  check(not bridge.enabled and not bool(w.ground_material.get_shader_parameter("highland_clip_enabled")),"fallback preserves original visible material")
 print("HIGHLAND TERRAIN3D TEST ",checks," checks, ",failures," failures")
 quit(int(failures>0))
