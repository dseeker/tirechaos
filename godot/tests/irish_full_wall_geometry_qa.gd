extends SceneTree
var failures:=0
var checks:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func course_distance(p:Vector2,sp:Dictionary)->float:
 var a:Vector2=sp.start;var b:Vector2=sp.end;var d:=b-a;return p.distance_to(a+d*clampf((p-a).dot(d)/d.length_squared(),0.,1.))
func run()->void:
 var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
 for i in 7:await physics_frame
 if not g.world.regional_profile is IrishDingleSourcePilot:quit(1);return
 var profile:IrishDingleSourcePilot=g.world.regional_profile;var old=g.world.dingle_pilot_art.source_wall;var ext=g.world.dingle_pilot_art.source_wall_extension
 check(old!=null and int(old.report.actual_render_faces)==893928 and old.shapes.size()==20 and bool(old.report.exact_render_collision_vertex_array),"existing accepted 74.74m old course and exact actual body unchanged")
 check(ext!=null and int(ext.report.actual_render_faces)==1937876 and int(ext.report.actual_potential_collision_faces)==1937876 and ext.shapes.is_empty() and not is_instance_valid(ext.body),"full source visual geometry, no added Jolt shape before actual proximity")
 if ext!=null:
  var all_ok:=true
  for sp in ext.spans:
   for bucket in ceili(float(sp.length)/ext.CHUNK_M):all_ok=ext.activate_chunk(int(sp.segment),bucket) and all_ok
  check(all_ok and int(ext.report.actual_collision_faces)==int(ext.report.actual_render_faces) and ext.shapes.size()==int(ext.report.actual_potential_collision_shapes),"independent exact full-source collision witness activates all 108 chunks")
 for i in 7:await physics_frame
 check(ext!=null and int(ext.report.actual_collision_faces)==1937876 and ext.shapes.size()==108 and bool(ext.report.exact_render_collision_vertex_array),"new actual 159.30m source extension exact render and actual Jolt triangles")
 if failures>0:quit(2);return
 check(old.body!=ext.body and int(ext.report.actual_spatial_chunks)==11 and int(ext.report.actual_max_batch_faces)<=45600 and int(ext.report.actual_stone_instances)==1615,"distinct stable actual body, exact source palette geometry budget and local spatial batches")
 check(ext.spans[0].end==ext.spans[1].start and ext.spans[1].end==old.spans[0].start and old.spans[0].end==old.spans[1].start,"all four exact photo-interpreted georeferenced source lines meet")
 var rows:Dictionary=ext.actual_ray_witness(profile,g.world.get_world_3d())
 check(int(rows.actual_coverage_top_ray_hits)==1328 and int(rows.actual_coverage_top_ray_total)==1328 and int(rows.actual_matches)==12 and float(rows.actual_max_error_m)<.001,"actual native extension top and bilateral real render/collision ray coverage")
 var sides:Dictionary=ext.actual_side_apertures(profile,g.world.get_world_3d())
 check(int(sides.actual_side_rays)==31864 and float(sides.actual_max_body_gap_m)<.1201,"actual native side aperture grid allows only bounded natural material gaps")
 var closest_target:=INF;var closest_gate:=INF;var closest_ramp:=INF
 for child in g.world.targets.get_children():
  var t:=child as DescentTarget
  if t==null:continue
  var p:=Vector2(t.graze_origin.x,t.graze_origin.z)
  for sp in ext.spans:closest_target=minf(closest_target,course_distance(p,sp))
 for p in g.challenges.ground_centers+g.challenges.air_centers:
  for sp in ext.spans:closest_gate=minf(closest_gate,course_distance(Vector2(p.x,p.z),sp))
 if is_instance_valid(g.challenges.ramp):
  var p:Vector3=g.challenges.ramp.global_position
  for sp in ext.spans:closest_ramp=minf(closest_ramp,course_distance(Vector2(p.x,p.z),sp))
 var half_width:float=ext.report.actual_max_half_width_m
 check(closest_target-half_width-1.7>.9 and closest_gate-half_width-2.05>8. and closest_ramp-half_width-4.>4.,"actual target/gate/ramp conservative physical footprint clearance, no reposition")
 print("FULL SOURCE WALL ACTUAL GEOMETRY ",JSON.stringify({"extension":ext.report,"actual_top_rays":rows,"actual_side_rays":sides,"closest_actual_target_center_m":closest_target,"closest_actual_gate_center_m":closest_gate,"closest_actual_ramp_center_m":closest_ramp,"actual_target_clearance_m":closest_target-half_width-1.7,"actual_gate_clearance_m":closest_gate-half_width-2.05,"actual_ramp_clearance_m":closest_ramp-half_width-4.,"scope":"actual native resource/collision and actual authored gameplay footprints; independent no release"}));quit(0 if failures==0 else 3)
