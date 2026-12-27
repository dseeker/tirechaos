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
  var actual_shader:Shader=bridge.terrain.material.shader_override
  check(snap.pinned_invalid_region_guard and actual_shader.code.contains("tc_terrain_safe_height") and actual_shader.code.contains("tc_terrain_safe_control") and actual_shader.code.count("int map_val = 0; if (bounds > 0)")==2,"actual pinned generated invalid-region shader guard present")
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
  check(coverage>100,"actual measured-eligible distant visual coverage")
  check(snap.eligible_source_tiles==69 and snap.retained_source_tiers=={2:58,4:55,8:14} and snap.native_max_lod_spacing_m<=8.0,"all 127 detailed/high-error original tiles retained; only 69 measured coarse eligible")
  check(snap.eligible_source_max_p95_4m<=.5 and snap.eligible_source_max_error_4m<=2.0,"actual retained ownership source error bounds")
  var parity:=0.0;var raw_gap:=0.0;var edges:=0
  var profile:HighlandSurveyTerrain=w.regional_profile
  for key:Vector2i in bridge.eligible_tiles:
   for side in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
    if bridge.eligible_tiles.has(key+side):continue
    edges+=1
    var o:=profile.minimum+Vector2(key)*160.0
    var along:=Vector2(0,1) if side.x!=0 else Vector2(1,0)
    if side.x>0:o.x+=160.0
    if side.y>0:o.y+=160.0
    for d in range(0,161,4):
     var q:=o+along*float(d)
     var plugin:=bridge.plugin_height(q)
     var original:=RegionalLodSeam.edge_height(profile,o,along,float(d),8)
     if d%8==0:parity=maxf(parity,absf(plugin-original))
     raw_gap=maxf(raw_gap,absf(plugin-original))
  check(edges>0 and parity<=.025,"actual official plugin measured coarse boundary posts align before shader edge plateau")
  print("HIGHLAND TERRAIN3D ADAPTIVE EDGE ",JSON.stringify({"eligible_to_retained_edges":edges,"source_coarse_post_parity_m":parity,"raw_4m_vs_8m_midpoint_gap_m":raw_gap,"shader_plateau_m":12.0,"actual_gpu_edge_visual_review_required":true}))
  var params:=PhysicsRayQueryParameters3D.create(tire+Vector3.UP*5.,tire-Vector3.UP*12.,1,[g.tire.get_rid()])
  var hit:=w.get_world_3d().direct_space_state.intersect_ray(params)
  check(not hit.is_empty() and hit.collider==w.surface,"actual original Jolt physical support body, no plugin collision")
  print("HIGHLAND TERRAIN3D QA ",JSON.stringify({"snapshot":snap,"actual_coverage_probe_points":coverage,"tire_xz":[tire.x,tire.z],"original_jolt_support":not hit.is_empty() and hit.collider==w.surface,"source":w.regional_profile.highland_survey_snapshot()}))
 elif is_instance_valid(bridge):
  check(not bridge.enabled and not bool(w.ground_material.get_shader_parameter("highland_clip_enabled")),"fallback preserves original visible material")
 print("HIGHLAND TERRAIN3D TEST ",checks," checks, ",failures," failures")
 quit(int(failures>0))
