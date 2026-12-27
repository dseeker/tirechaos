extends SceneTree
# Explicit native Dingle source pilot. Existing public career scene, fresh
# capture profile, ordinary aim/power inputs, no granted progress/score/force.
var checks:=0
var failures:=0
var visual_poses:Array=[]
var wall_requested:bool=true
var cap_requested:bool=true
var infill_requested:bool=true
var relief_requested:bool=true
var macro_requested:bool=true
var boundary_requested:bool="--irish-dingle-measured-boundary-complete" in OS.get_cmdline_user_args()
var contact_only:bool="--dingle-wall-contact-only" in OS.get_cmdline_user_args()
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
 var requested:bool=true
 check(bool(detail.enabled)==requested and (not requested or (int(detail.extra_near_tufts)>5000 and bool(detail.source_mips.original_level_zero_preserved) and int(detail.source_mips.source_mip_levels)>=8)),"actual requested detail material and active true source geometry "+label)
 check(radius_px>70. and eye.distance_to(p)<3.5 and row.physical_eye_clearance_m>.17,"actual low legal camera visible tire and physical ground clearance "+label)
func scored_evidence(g)->bool:
 if g.stage_score<=0 or g.career_hits.hits.is_empty():return false
 for e in g.career_hits.hits.values():
  if float(e.get("evidence_ns",0.))<=0. or float(e.get("speed_mps",0.))<1.2:return false
 return true
# Actual public scene additional paused wall inspection, after real scored
# gameplay framebuffer and solver witness have already been captured.
func wall_inspection(g,profile:IrishDingleSourcePilot)->void:
 var line:Array=profile.source_info.interpreted_stone_path_local_xz
 var a:=Vector2(line[3][0],line[3][1])
 var b:=Vector2(line[4][0],line[4][1])
 var n:=ceili(a.distance_to(b)/.58)
 var center:=a.lerp(b,35.5/n)
 var along:Vector2=(b-a).normalized()
 var side:=Vector2(-along.y,along.x)
 var eye_q:=center-side*1.72
 var eye:=Vector3(eye_q.x,profile.height(eye_q.x,eye_q.y)+.65,eye_q.y)
 var focus:=Vector3(center.x,profile.height(center.x,center.y)+.23,center.y)
 paused=true
 var camera:=Camera3D.new()
 g.add_child(camera)
 camera.global_position=eye
 camera.look_at(focus,Vector3.UP)
 camera.near=.04
 camera.far=40000.
 var lens:=g.world.exposure.duplicate(true) as CameraAttributesPhysical
 lens.frustum_focal_length=36.
 lens.frustum_focus_distance=eye.distance_to(focus)
 lens.exposure_aperture=8.
 lens.exposure_shutter_speed=250.
 lens.exposure_sensitivity=100.
 lens.auto_exposure_enabled=false
 lens.frustum_near=.04
 lens.frustum_far=40000.
 camera.attributes=lens
 camera.make_current()
 g.world.dingle_pilot_art.sync(g.tire.global_position)
 print("DINGLE WALL ACTUAL INSPECTION ",JSON.stringify({"eye":[eye.x,eye.y,eye.z],"focus":[focus.x,focus.y,focus.z],"camera_basis_x":var_to_str(camera.global_basis.x),"camera_basis_y":var_to_str(camera.global_basis.y),"camera_basis_z":var_to_str(camera.global_basis.z),"lens_mm":36.,"ev100":13.9657842846621,"scope":"actual paused public scene inspection after normal real scored hit; no tire/physics state changed"}))
 await snap("03-actual-wall-inspection")
func wide_inspection(g,profile:IrishDingleSourcePilot)->void:
 var p:Vector3=g.tire.global_position
 var eye:=p+Vector3(10.,10.,-7.)
 var q:=Vector2(p.x-155.,p.z+68.)
 var target:=Vector3(q.x,profile.height(q.x,q.y),q.y)
 paused=true
 var camera:=Camera3D.new();g.add_child(camera);camera.global_position=eye;camera.look_at(target,Vector3.UP)
 var lens:=g.world.exposure.duplicate(true) as CameraAttributesPhysical
 lens.frustum_focal_length=28.;lens.frustum_focus_distance=eye.distance_to(target)
 lens.exposure_aperture=8.;lens.exposure_shutter_speed=250.;lens.exposure_sensitivity=100.;lens.auto_exposure_enabled=false
 lens.frustum_near=.05;lens.frustum_far=40000.;camera.attributes=lens
 camera.near=.05;camera.far=40000.;camera.make_current()
 g.world.dingle_pilot_art.sync(p)
 print("DINGLE WIDE ACTUAL INSPECTION ",JSON.stringify({"body":[p.x,p.y,p.z],"eye":[eye.x,eye.y,eye.z],"target":[target.x,target.y,target.z],"camera_basis_z":var_to_str(camera.global_basis.z),"lens_mm":28.,"actual_score":g.stage_score,"scope":"actual paused public source scene after real scored contact, independent wide camera, unchanged tire pose"}))
 await snap("04-actual-wide-source-context")
func scenic_dsm_inspection(g)->void:
 # Independent real camera after legal scored contact; remote scenery never
 # changes tire or populates a false playable domain. Identical geodetic views.
 var p:Vector3=g.tire.global_position
 for view in [[Vector3(-275.,10.,212.),Vector3(-308.,.8,218.),50.,"05-actual-survey-field-close"],[Vector3(-285.,38.,170.),Vector3(-325.,-2.,220.),36.,"06-actual-survey-field-context"]]:
  var camera:=Camera3D.new();g.add_child(camera);camera.global_position=view[0];camera.look_at(view[1],Vector3.UP)
  var lens:=g.world.exposure.duplicate(true) as CameraAttributesPhysical
  lens.frustum_focal_length=view[2];lens.frustum_focus_distance=camera.global_position.distance_to(view[1]);lens.exposure_aperture=8.;lens.exposure_shutter_speed=250.;lens.exposure_sensitivity=100.;lens.auto_exposure_enabled=false
  lens.frustum_near=.05;lens.frustum_far=40000.;camera.attributes=lens;camera.near=.05;camera.far=40000.;camera.make_current()
  print("DINGLE DSM ACTUAL INSPECTION ",JSON.stringify({"body":str(p),"eye":str(camera.global_position),"target":str(view[1]),"lens_mm":view[2],"score":g.stage_score,"label":view[3],"scope":"actual remote scenery inspection only after scored public gameplay; no body move"}))
  await snap(view[3])
func measured_boundary_inspection(g)->void:
 # Actual paused post-contact scene cameras anchored at surveyed geographic
 # positions beside genuine elevated linear source features; same camera in
 # both arms, no gameplay state, pose, velocity, score or material injection.
 var p:Vector3=g.tire.global_position
 var views:Array=[[Vector3(291.755,63.399,-337.493),Vector3(302.672,62.894,-329.380),35.,"07-actual-north-boundary"],[Vector3(115.396,5.218,330.345),Vector3(115.582,-.266,343.946),35.,"08-actual-east-boundary"],[Vector3(421.355,14.627,493.664),Vector3(423.044,9.942,507.160),35.,"09-actual-south-boundary"],[Vector3(80.,38.,165.),Vector3(220.,12.,440.),28.,"10-actual-east-wide-context"]]
 for view in views:
  var camera:=Camera3D.new();g.add_child(camera);camera.global_position=view[0];camera.look_at(view[1],Vector3.UP)
  var lens:=g.world.exposure.duplicate(true) as CameraAttributesPhysical
  lens.frustum_focal_length=view[2];lens.frustum_focus_distance=camera.global_position.distance_to(view[1]);lens.exposure_aperture=8.;lens.exposure_shutter_speed=250.;lens.exposure_sensitivity=100.;lens.auto_exposure_enabled=false
  lens.frustum_near=.05;lens.frustum_far=40000.;camera.attributes=lens;camera.near=.05;camera.far=40000.;camera.make_current()
  print("DINGLE MEASURED BOUNDARY ACTUAL INSPECTION ",JSON.stringify({"body":str(p),"eye":str(camera.global_position),"target":str(view[1]),"lens_mm":view[2],"score":g.stage_score,"label":view[3],"scope":"actual remote scenic geometry after real normal scored tire contact, no pose change"}))
  await snap(view[3])
func ordinary_wall_contact(g,profile:IrishDingleSourcePilot)->void:
 var wall=g.world.dingle_pilot_art.source_wall
 if wall==null or wall.baked.is_empty():check(false,"actual source wall contact requires source collider");quit(2);return
 var midpoint:Vector2=(wall.a+wall.b)*.5
 var plans:=[0.,-8.,8.]
 for turn in plans:
  if g.state=="RESULTS":g.advance();await ticks(5)
  if g.state!="READY":break
  var p:Vector3=g.tire.position
  var delta:=midpoint-Vector2(p.x,p.z)
  var heading:=fposmod(rad_to_deg(atan2(delta.y,delta.x))+90.+turn,360.)
  g.aim_slider.value=heading
  g.power_slider.value=clampf(7.,g.power_slider.min_value,g.power_slider.max_value)
  await physics_frame
  var before:int=g.shots
  g.launch()
  check(g.state=="RUNNING" and g.shots==before-1,"actual normal player launch toward wall; no force/body injection")
  print("DINGLE WALL ORDINARY AIM ",heading," power=",g.power_slider.value)
  var observed:=0
  while g.state=="RUNNING" and observed<36000:
   await physics_frame
   observed+=1
   for c in g.tire.surface_manifolds:
    if c.collider!=wall.body or not wall.is_source_shape(int(c.get("collider_shape",-1))) or float(c.impulse)<=.00001:continue
    var point:Vector3=c.point
    var source_q:=Vector2(point.x,point.z)
    var longitudinal:=0.
    var lateral:=INF
    var source_span:Dictionary={}
    for sp in wall.spans:
     var va:Vector2=sp.start
     var vb:Vector2=sp.end
     var along:Vector2=(vb-va).normalized()
     var cross:=Vector2(-along.y,along.x)
     var l:=along.dot(source_q-va)
     var w:=cross.dot(source_q-va)
     if l>=-.15 and l<=float(sp.length)+.15 and absf(w)<absf(lateral):
      source_span=sp;longitudinal=l;lateral=w
    var row:Dictionary={"actual_contact_shape_index":c.collider_shape,"actual_wall_source_shape":true,"actual_solver_normal_impulse_ns":c.impulse,"actual_tire_mass_kg":g.tire.mass,"actual_incoming_mps":[c.incoming.x,c.incoming.y,c.incoming.z],"actual_solver_after_mps":[c.velocity.x,c.velocity.y,c.velocity.z],"actual_contact_xyz":[point.x,point.y,point.z],"actual_contact_wall_segment":source_span.get("segment",-1),"actual_contact_wall_longitudinal_m":longitudinal,"actual_contact_wall_lateral_m":lateral,"actual_legal_heading_deg":g.aim_slider.value,"actual_legal_power_mps":g.power_slider.value,"actual_time_s":g.time,"actual_path_m":g.total_path,"scope":"ordinary public player tire hitting exact visual source mesh; diagnostic stops after real contact, not a career clear"}
    print("DINGLE WALL ACTUAL ORDINARY CONTACT ",JSON.stringify(row))
    check(not source_span.is_empty() and longitudinal>=-.15 and longitudinal<=float(source_span.length)+.15 and absf(lateral)<=.30 and g.time>0. and g.total_path>1.,"actual positive Jolt contact lies inside exact source wall mesh footprint")
    if visual:
     camera_witness(g,"actual_source_wall_contact")
     paused=true
     # Capture the actual ordinary contact state using the existing gameplay
     # camera after the physical solver event, without changing body pose.
     await snap("04-real-source-wall-contact")
     var camera_pos:Vector3=g.camera.global_position
     print("DINGLE WALL NATIVE CONTACT POSE ",JSON.stringify({"body":[g.tire.global_position.x,g.tire.global_position.y,g.tire.global_position.z],"camera":[camera_pos.x,camera_pos.y,camera_pos.z],"score":g.stage_score,"contact":row,"actual_dust":g.terrain_fx.rolling_dust_snapshot(),"scope":"actual ordinary legal source contact, paused only after real manifold witness"}))
    quit(0 if failures==0 else 3);return
  print("DINGLE WALL CONTACT SHOT NATURAL END ",heading," state=",g.state," path=",g.total_path," time=",g.time)
 check(false,"actual legal tire source wall contact witnessed")
 quit(4)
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
 var macro:Dictionary=art.get("actual_source_macro",{})
 check(bool(macro.get("requested",false))==macro_requested and bool(macro.get("bound",false))==macro_requested,"actual measured native source macro selector; off leaves prior PBR intact")
 if macro_requested:
  check(macro.get("source_size_px",[])==[1000,1500] and int(macro.actual_mip_levels)>=11 and bool(macro.actual_source_luminance_not_applied) and int(macro.actual_supported_1m_source_area_m2)==1574673,"actual 2m native source chroma data and independent mips; no source luminance as diffuse")
 print("DINGLE ACTUAL MACRO SOURCE ",JSON.stringify(macro))
 var pbr_requested:bool=true
 var pbr:Dictionary=art.get("actual_scenic_pbr",{})
 check(bool(pbr.get("requested",false))==pbr_requested and bool(pbr.get("bound",false))==pbr_requested,"actual original authentic PBR maps native scenic selector")
 if pbr_requested:
  check(int(pbr.actual_shared_authentic_maps)==5 and bool(pbr.actual_auto_footprint_mip) and float(pbr.actual_near_full_detail_m)==80. and float(pbr.actual_far_end_m)==300.,"original exact PBR material maps restored with native footprint mips and actual near-far fade")
 print("DINGLE ACTUAL SCENIC PBR ",JSON.stringify(pbr))
 var appearance_requested:bool=true
 var appearance:Dictionary=art.get("actual_source_appearance",{})
 check(bool(appearance.get("requested",false))==appearance_requested and bool(appearance.get("bound",false))==appearance_requested,"actual whole-region and 20cm source appearance selector, exact matching DSM gate")
 if appearance_requested:
  check(appearance.actual_native_texture_sizes==[[2000,3000],[1600,1600],[600,1600]] and int(appearance.actual_full_appearance_eligible_area_m2)==(1486562 if boundary_requested else 1486028) and int(appearance.actual_removed_unmatched_surface_area_m2)==(88111 if boundary_requested else 88645) and bool(appearance.actual_matched_boundary_source)==boundary_requested and int(appearance.actual_additional_eligible_area_m2)==(534 if boundary_requested else 0) and int(appearance.actual_changed_pixels_outside_matching_DSM)==0 and bool(appearance.actual_matching_DSM_verified) and bool(appearance.actual_raw_absolute_rgb_not_albedo),"actual measured source confidence/coverage and matched raised surface only; no absolute source albedo")
 print("DINGLE ACTUAL SOURCE APPEARANCE ",JSON.stringify(appearance))
 var relief:Dictionary=art.offshore.get("actual_scenic_source_relief",{})
 check(bool(relief.get("requested",false))==relief_requested and bool(relief.get("actual_source_ready",false))==relief_requested,"verified actual distant 2m source selector; off leaves original coarse visual geometry")
 if relief_requested:
  var finer_requested:bool=true
  var expected_2m:=(384800 if finer_requested else 394400)-(44800 if boundary_requested else 0)
  check(int(relief.actual_selected_old_cells)==493 and int(relief.actual_old_cells_cut)==493 and int(relief.actual_old_triangles_cut)==986 and int(relief.actual_new_2m_triangles)==expected_2m and int(relief.actual_collision_bodies)==0 and float(relief.actual_min_distance_to_physical_bound_m)>=40.,"actual old exact ownership cut and real 2m distant terrain only outside physical domain")
  check(int(relief.actual_shared_edge_posts)==17094 and float(relief.actual_shared_height_error_m)==0. and float(relief.actual_shared_normal_error)==0. and float(relief.actual_old_outer_height_error_m)<.00003,"actual decoded shared and outer old DTM boundary heights, normals and no overlap")
  var n:Array[Node]=g.world.find_children("ActualDingleScenicSurvey2m_*","MeshInstance3D",true,false)
  var actual_triangles:=0
  for mi in n:actual_triangles+=mi.mesh.surface_get_array_index_len(0)/3
  check(n.size()==int(relief.actual_batched_meshes) and actual_triangles==expected_2m,"actual bound native scene meshes carry exact authentic relief faces")
  var finer:Dictionary=relief.get("actual_fine_dsm",{})
  check(bool(finer.get("actual_ready",false))==finer_requested,"explicit actual DSM source selector")
  if finer_requested:
   var fine_nodes:Array[Node]=g.world.find_children("ActualDingleScenicSurveyHalfMDSM","MeshInstance3D",true,false)
   check(fine_nodes.size()==1 and int(finer.actual_true_half_m_triangles)==153600 and fine_nodes[0].mesh.surface_get_array_index_len(0)/3==153600 and int(finer.actual_retired_2m_triangles)==9600 and float(finer.actual_height_edge_error_m)<.00003 and float(finer.actual_min_physical_clearance_m)>=40. and int(finer.actual_collision_bodies)==0,"actual half-meter source DSM replaces exact existing 2m faces, no physical reach")
  var boundary:Dictionary=relief.get("actual_boundary_relief",{})
  check(bool(boundary.get("requested",false))==boundary_requested and bool(boundary.get("actual_ready",false))==boundary_requested,"actual additional measured boundary selector, off preserves accepted prior 12 fine cells")
  var boundary_nodes:Array=g.world.find_children("ActualDingleMeasuredBoundaryHalfM_*","MeshInstance3D",true,false)
  if boundary_requested:
   var bt:=0
   for node in boundary_nodes:bt+=node.mesh.surface_get_array_index_len(0)/3
   check(boundary_nodes.size()==int(boundary.actual_spatial_batches) and bt==716800 and int(boundary.actual_retired_parent_2m_triangles)==44800 and int(boundary.actual_net_new_triangles)==672000 and int(boundary.actual_collision_bodies)==0 and float(boundary.actual_min_physical_clearance_m)>=40.,"actual new 56 same-owner half-m source cells physically unreachable, exact native triangle counts and spatial batches")
   check(float(boundary.actual_height_edge_error_m)<.00003 and float(boundary.actual_shared_normal_error)<.00003 and float(boundary.actual_existing_old_fine_height_error_m)<.00003 and float(boundary.actual_existing_old_fine_normal_error)<.00003 and int(boundary.actual_pure_source_posts)==306120 and int(boundary.actual_pure_DSM_core_posts)==7750 and int(boundary.actual_pure_DTM_posts)==292285 and int(boundary.actual_bounded_feature_shoulder_posts)==6085 and int(boundary.actual_unclassified_elevated_posts_excluded)==8326 and int(boundary.actual_complete_source_classification.actual_tall_connected_or_near_rejected)==125 and int(boundary.actual_complete_source_classification.actual_accepted_complete_narrow_components)==274 and int(boundary.actual_real_raised_posts_ge_0_4m)==4939,"actual decoded source exact parent seams and original old fine cells unchanged")
  else:check(boundary_nodes.is_empty(),"baseline has no new boundary meshes")
  print("DINGLE ACTUAL MEASURED BOUNDARY ",JSON.stringify(boundary))
 print("DINGLE ACTUAL SCENIC RELIEF ",JSON.stringify(relief))
 check(int(art.real_near_triangles)==819200 and int(art.visual_collar_triangles)==460800 and int(art.actual_physical_stone_colliders)==(20 if wall_requested else 260),"actual unchanged physical terrain/collar and expected old/new wall collider topology")
 if wall_requested:
  var ws:Dictionary=art.actual_source_wall
  check(int(ws.get("actual_legacy_wall_removed",0))==260 and int(ws.get("actual_new_colliders",0))==20 and int(ws.get("actual_stone_instances",0))==(745 if cap_requested else (752 if infill_requested else 738)) and bool(ws.get("exact_render_collision_vertex_array",false)) and int(ws.get("actual_render_faces",0))==(893928 if cap_requested else (902328 if infill_requested else 885530)) and int(ws.get("actual_collision_faces",0))==(893928 if cap_requested else (902328 if infill_requested else 885530)) and int(ws.get("actual_source_variants",0))==10,"exact real source course render/collision triangles across both old continuous paths")
  var ao:Dictionary=ws.get("actual_source_ao_witness",{})
  var expected_ao:bool=true
  check(bool(ao.get("actual_override_requested",false))==expected_ao and bool(ao.get("actual_original_source_ao_enabled",false)) and bool(ao.get("actual_current_source_ao_enabled",false))!=expected_ao and bool(ao.get("actual_same_original_diffuse",false)) and bool(ao.get("actual_same_original_normal",false)) and bool(ao.get("actual_same_original_roughness",false)) and bool(ao.get("actual_same_original_metallic",false)),"actual source-specific baked AO change only; original diffuse/normal/roughness and geometry unchanged")
  print("DINGLE COURSE ACTUAL SOURCE AO ",JSON.stringify(ao))
  var cap:Dictionary=ws.get("actual_source_cap_seating",{})
  check(bool(cap.get("requested",false))==cap_requested,"actual measured native cap support variant explicitly selected")
  if cap_requested:
   check(int(cap.actual_lowered_caps)==157 and int(cap.actual_angular_cap_replacements)==69 and float(cap.actual_max_lowered_m)<=.07501,"actual lower course support and native source underside correction, only authentic upper source shapes")
  var infill:Dictionary=ws.get("actual_source_infill",{})
  check(bool(infill.get("requested",false))==infill_requested,"actual measured source aperture variant explicitly selected")
  if infill_requested:
   var parts:Array=infill.get("actual_spans",[])
   check(parts.size()==2 and int(parts[0].actual_added_stones)==1 and int(parts[1].actual_added_stones)==(6 if cap_requested else 13) and int(parts[0].actual_added_triangles)+int(parts[1].actual_added_triangles)==(8398 if cap_requested else 16798),"exact selected authentic source wedges, not continuous blocking facade")
  var side_report:Dictionary=g.world.dingle_pilot_art.source_wall.actual_side_apertures(profile,g.world.get_world_3d())
  print("DINGLE ACTUAL SIDE APERTURES ",JSON.stringify(side_report))
  check(int(side_report.actual_side_rays)==14952 and float(side_report.actual_max_body_gap_m)<=(.0801 if infill_requested else .2001),"independent native Jolt verifies true body aperture limit and original uneven crest")
  if failures>0:quit(2);return
  var rays:Dictionary=g.world.dingle_pilot_art.source_wall.actual_ray_witness(profile,g.world.get_world_3d())
  print("DINGLE SOURCE WALL RAY PARITY ",JSON.stringify(rays))
  check(int(rays.actual_matches)==12 and float(rays.actual_max_error_m)<.001 and int(rays.actual_coverage_top_ray_hits)==623 and int(rays.actual_coverage_top_ray_total)==623,"twelve actual source wall bilateral rays and complete 623 point center coverage match exact visible geometry across both spans")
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
 check(bool(g.terrain_fx.physical_rolling_style)==("--legacy-rolling-dust" not in OS.get_cmdline_user_args()),"actual independently selected dimensioned rolling dust visual style")
 g.slow_enabled=false
 if contact_only:
  await ordinary_wall_contact(g,profile)
  return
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
    var native_report:Dictionary={"actual_source":profile.source_snapshot(),"art":g.world.dingle_pilot_art.snapshot(),"actual_career_hit_evidence":g.career_hits.hits.duplicate(true),"actual_score":g.stage_score,"actual_path_m":g.total_path,"actual_duration_s":g.time,"actual_tire":g.career.selected_id,"actual_visual_poses":visual_poses,"actual_dust":g.terrain_fx.rolling_dust_snapshot(),"scope":"actual native legal contact/UI capture; unchanged parent headless companion proves natural terminal"}
    print("DINGLE ACTUAL NATIVE PLAY ",JSON.stringify(native_report))
    await wall_inspection(g,profile)
    await wide_inspection(g,profile)
    await scenic_dsm_inspection(g)
    await measured_boundary_inspection(g)
    quit(0 if failures==0 else 3);return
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
