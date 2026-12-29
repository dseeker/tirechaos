extends SceneTree
## Actual bounded ordinary earned Swiss route, source/geometry only.
## Headless cannot enable a native GPU shader; explicit request must fall
## back unchanged. Actual positive-renderer physical parity stays separate.
const Local=preload("res://scripts/swiss/swiss_local_residual.gd")
const MAX_TICKS:=600
var n:=0
var failed:=0
var arm:=""
var out:=""
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 n+=1;failed+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func frames(k:int)->void:
 for i in k:await physics_frame
func sha(value:Variant)->String:
 var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(var_to_bytes(value));return h.finish().hex_encode()
func fixture()->CareerProgress:
 var p:=CareerProgress.new()
 for i in 4:p.clean_stars[i]=2;p.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
 p.selected_tire="suv";return p
func physical_world(w:SwissTerrain)->Dictionary:
 var coarse_rows:Array=[];var fine_rows:Array=[];var collision_rows:Array=[];var ct:=0;var ft:=0;var pt:=0
 for z in SwissTerrain.CHUNKS:
  for x in SwissTerrain.CHUNKS:
   var k:=Vector2i(x,z);var m:MeshInstance3D=w.coarse[k];var a:Array=m.mesh.surface_get_arrays(0);ct+=int(a[Mesh.ARRAY_INDEX].size()/3);coarse_rows.append(sha([k,m.position,a]))
 for key:Vector2i in w.detail_patch_nodes:
  var patch:Node3D=w.detail_patch_nodes[key]
  for child in patch.get_children():
   if child is MeshInstance3D:
    var a:Array=child.mesh.surface_get_arrays(0);ft+=int(a[Mesh.ARRAY_INDEX].size()/3);fine_rows.append(sha([key,patch.position,a]))
   elif child is StaticBody3D:
    var c:=child.get_child(0) as CollisionShape3D
    var f:PackedVector3Array=(c.shape as ConcavePolygonShape3D).get_faces();pt+=int(f.size()/3)
    collision_rows.append(sha([key,patch.position,String(child.name),child.collision_layer,child.collision_mask,child.physics_material_override.friction,child.physics_material_override.bounce,c.transform,c.disabled,f]))
 fine_rows.sort();collision_rows.sort()
 return {"coarse_triangles":ct,"coarse_all_mesh_arrays_sha256":sha(coarse_rows),"fine_triangles":ft,"fine_actual_mesh_arrays_sha256":sha(fine_rows),"actual_collision_triangles":pt,"actual_partitioned_jolt_shape_sha256":sha(collision_rows),"resident_patches":w.detail_patch_nodes.size()}
func target_source(g:Node3D)->Dictionary:
 var rows:Array=[]
 for q in g.targets.placements:
  for spec in g.targets.placements[q]:rows.append([spec.id,spec.position,spec.radius,spec.category,spec.mass,spec.get("recipe","")])
 rows.sort_custom(func(a,b):return String(a[0])<String(b[0]))
 return {"count":rows.size(),"sha256":sha(rows)}
func source_support(w:SwissTerrain)->Dictionary:
 var rows:Array=[]
 for q in [Vector2(-427.75,448.25),Vector2(-400,460),Vector2(-499.75,460),Vector2(-227.75,448.25),Vector2(-400,660)]:
  var h:=w.height(q.x,q.y);var survey:=w.survey_height_at(q.x,q.y);var normal:=w.normal_at(q.x,q.y)
  var ray:=PhysicsRayQueryParameters3D.create(Vector3(q.x,h+10,q.y),Vector3(q.x,h-10,q.y),1)
  var r:=w.get_world_3d().direct_space_state.intersect_ray(ray)
  var b:Node=r.get("collider")
  check(not r.is_empty() and is_instance_valid(b) and b.is_in_group(SwissTerrain.COLLISION_GROUP) and absf(r.position.y-h)<.003,"actual Jolt support matches exact source triangle at %s"%q)
  rows.append({"xz":[q.x,q.y],"source_height":h,"stable_survey_height":survey,"actual_world_normal":[normal.x,normal.y,normal.z],"kind":w.surface_kind(q.x,q.y),"actual_jolt_position":LabTrace.vec(r.get("position",Vector3.INF)),"actual_jolt_normal":LabTrace.vec(r.get("normal",Vector3.INF)),"actual_group":b.get_meta("surface_kind","") if is_instance_valid(b) else ""})
 return {"rows":rows,"sha256":sha(rows)}
func run()->void:
 for a in OS.get_cmdline_user_args():
  if a.begins_with("--route-arm="):arm=a.trim_prefix("--route-arm=")
  if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
 if arm not in ["stock","positive","negative"] or out.is_empty() or DisplayServer.get_name()!="headless":quit(2);return
 check(ExperimentalFeatures.runtime_requested(&"swiss_local_residual")== (arm=="positive"),"typed source requested arm and negative precedence")
 check(Local.validated_image()!=null,"actual immutable source texture CPU resource")
 var save_before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
 var g:Node3D=load("res://scenes/swiss_nextgen_stage.tscn").instantiate();root.add_child(g)
 g.use_profile(fixture(),CareerProgress.Mode.CAREER,true);await frames(3)
 check(g.select_release(4),"actual earned optional southwest shoulder regular release selected");await frames(3)
 var w:SwissTerrain=g.world;var original_material:String=w.visual_material.shader.resource_path
 check(w.survey_detail!=null and w.release_m==SwissTerrain.SOUTHWEST_RIDGE_M and g.state=="READY" and g.tire.freeze,"real ready state; actual surveyed source shoulder")
 check(original_material==Local.BASELINE and RenderingServer.get_rendering_device()==null,"actual native-only capability fails closed in headless; no visual acceptance")
 var support:=source_support(w);var geometry:=physical_world(w);var target:=target_source(g)
 check(target.count==8977 and geometry.coarse_triangles>0 and geometry.actual_collision_triangles==geometry.fine_triangles,"whole source placements and exact triangle partition geometry")
 check(g.launch(14.0,120.0),"ordinary unlocked SUV launch 14m/s world bearing120");var start:Vector3=g.tire.position
 var rows:Array=[];var in_source_count:=0;var contacts:=0
 for tick in MAX_TICKS:
  await physics_frame
  var p:Vector3=g.tire.position;var vel:Vector3=g.tire.linear_velocity;var spin:Vector3=g.tire.angular_velocity
  if p.x>=-500 and p.x<=-300 and p.z>=360 and p.z<=560:in_source_count+=1
  for m in g.tire.surface_manifolds:
   if is_instance_valid(m.collider) and m.collider.is_in_group(SwissTerrain.COLLISION_GROUP) and m.impulse>0:contacts+=1
  rows.append([tick+1,LabTrace.vec(p),LabTrace.vec(vel),LabTrace.vec(spin),g.path_length,g.stage_score,g.hit_ids.size(),w.surface_kind(p.x,p.z),g.state])
  if g.state!="RUNNING":break
 var geometry_after:=physical_world(w);var save_after:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
 check(rows.size()==MAX_TICKS and g.state=="RUNNING" and in_source_count>=60 and contacts>0 and start.distance_to(g.tire.position)>5.,"actual moving bounded checkpoint with substantial local source traversal and genuine terrain contact; no natural-terminal claim")
 check(save_before==save_after,"read-only actual ordinary career fixture does not write profile")
 var report:={"arm":arm,"actual_native_positive_claim":false,"actual_shader":original_material,"source_support":support,"initial_geometry":geometry,"final_geometry":geometry_after,"source_target_placements":target,"initial_position":LabTrace.vec(start),"actual_rows":rows,"actual_row_sha256":sha(rows),"events":g.events,"score_events":g.score_events,"actual_local_source_ticks":in_source_count,"actual_positive_terrain_manifolds":contacts,"actual_profile_unchanged":save_before==save_after,"checks":n,"failures":failed,"natural_terminal_claim":false}
 var f:=FileAccess.open(out.path_join("report.json"),FileAccess.WRITE);f.store_string(JSON.stringify(report));f.close();print("SWISS LOCAL RESIDUAL ACTUAL FALLBACK ROUTE QA %d assertions, %d failures"%[n,failed]);quit(failed)
