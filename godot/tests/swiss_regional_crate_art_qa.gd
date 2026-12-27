extends SceneTree
const ID="SWISS-TARGET-4292"
const ART=preload("res://scripts/swiss/swiss_source_crate_art.gd")
var failures:=0
var out:=""
var candidate:=false
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("PASS " if ok else "FAIL ")+label);if not ok:failures+=1
func v3(v:Vector3)->Array:return [v.x,v.y,v.z]
func pose(b:RigidBody3D)->Dictionary:return {"position":v3(b.global_position),"rotation":str(b.global_basis),"v":v3(b.linear_velocity),"w":v3(b.angular_velocity)}
func capture(game:Node3D,body:RigidBody3D,name:String)->void:
 if out.is_empty():return
 var before:Transform3D=game.tire.global_transform;var target:=body.global_transform;var cam:Transform3D=game.director.global_transform
 paused=true;RenderingServer.render_loop_enabled=true
 for i in 24:await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(out.path_join(name+".png"))==OK,"actual native normal gameplay frame "+name)
 check(game.tire.global_transform==before and body.global_transform==target and game.director.global_transform==cam,"actual tire, target and actual camera unchanged during native capture")
 print("SWISS CRATE FRAME ",JSON.stringify({"name":name,"actual_camera":str(cam),"camera_fov":game.director.fov,"body":pose(body),"tire":pose(game.tire)}))
 if name=="02-actual-positive-target-impact" or name=="03-actual-post-impact-030":
  # Fixed supplemental comparison camera uses the exact previous tested
  # ordinary target-hit view. Never move or claim it as the game camera.
  var matched:=Camera3D.new();var lens:CameraAttributesPhysical=game.director.attributes.duplicate();lens.frustum_focal_length=28.;lens.frustum_focus_distance=4.5;lens.exposure_aperture=9.;lens.exposure_shutter_speed=158.02469;lens.exposure_sensitivity=100.
  matched.attributes=lens;matched.environment=game.director.environment;matched.fov=CinematicLens.fov_for_mm(28.);matched.near=game.director.near;matched.far=game.director.far;game.add_child(matched)
  matched.global_transform=Transform3D(Basis(Vector3(.718846,0.,.695169),Vector3(.187557,.962916,-.193945),Vector3(-.66939,.2698,.692189)),Vector3(3532.,590.0438,346.8223));matched.current=true
  for i in 24:await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png(out.path_join(name+"-matched-diagnostic.png"))==OK,"matched actual scene supplemental diagnostic camera "+name)
  print("SWISS CRATE MATCHED CAMERA ",JSON.stringify({"name":name,"pose":str(matched.global_transform),"fov":matched.fov,"focal_mm":lens.frustum_focal_length,"focus_m":lens.frustum_focus_distance,"shutter":lens.exposure_shutter_speed,"aperture":lens.exposure_aperture,"tire":pose(game.tire),"body":pose(body),"diagnostic_only":true}))
  game.director.current=true;matched.queue_free()
 check(game.tire.global_transform==before and body.global_transform==target and game.director.global_transform==cam,"supplemental matched camera never moves underlying physical state or actual camera")
 RenderingServer.render_loop_enabled=false;paused=false
func run()->void:
 Engine.max_fps=100
 candidate=ART.enabled()
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
 if not out.is_empty():
  if DisplayServer.get_name()=="headless":quit(2);return
  DirAccess.make_dir_recursive_absolute(out);RenderingServer.render_loop_enabled=false
 var runtime:=CareerRuntime.new();runtime.setup_exploration();set_meta("swiss_stage_runtime",runtime)
 var game:Node3D=load("res://scenes/swiss_nextgen_stage.tscn").instantiate();root.add_child(game)
 for i in 12:await physics_frame
 var registry:=game.targets.placements as Dictionary;var spec:Dictionary={}
 for key in registry:
  for row in registry[key]:
   if row.id==ID:spec=row;break
 check(not spec.is_empty() and spec.get("category","")=="chalet_crate" and game.targets.source_count==8977,"original authored crate identity, category and target registry unchanged")
 if spec.is_empty():quit(1);return
 print("SWISS CRATE SPEC ",JSON.stringify({"candidate":candidate,"id":ID,"category":spec.category,"seat":str(spec.position),"radius":spec.radius,"mass":spec.mass,"registry_count":game.targets.source_count}))
 game.heading=57.;var placed:Dictionary=await game.explore_place(Vector2(3380,430),"suv")
 check(placed.get("ok",false) and not placed.has("regional_source"),"same ordinary legal non-road clearing placement")
 if not placed.get("ok",false):quit(1);return
 if is_instance_valid(game.exploration_panel):game.exploration_panel.close()
 for i in 12:await physics_frame
 check(game.launch(CareerLaunchProfile.speed_range(game.spec).y,57.),"same ordinary capped SUV clearing release")
 var first_body:RigidBody3D
 var pre_frame:=false;var hit_tick:=-1;var trace:Array=[];var hit_body_pose:Dictionary={};var initial:Dictionary={};var visual_verified:=false;var actual_contact_tick:=-1;var solver:Dictionary={}
 for tick in 18000:
  await physics_frame
  if game.targets.live.has(ID) and is_instance_valid(game.targets.live[ID]):
   var b:RigidBody3D=game.targets.live[ID]
   if first_body==null:
    first_body=b
    var shape:=b.get_child(0) as CollisionShape3D
    check(shape!=null and shape.shape is BoxShape3D,"original physical box hull remains")
    if shape==null or not shape.shape is BoxShape3D:quit(1);return
    var want:=Vector3(spec.radius*1.6,spec.radius*1.25,spec.radius*1.4)
    check(shape.shape.size.is_equal_approx(want) and is_equal_approx(b.mass,float(spec.mass)) and is_equal_approx(b.physics_material_override.friction,.92) and is_equal_approx(b.physics_material_override.bounce,.08) and b.collision_layer==2 and b.collision_mask==5 and b.continuous_cd and b.get_meta("base_points")==440,"unchanged exact source box dimensions, mass, material, collision layer and score")
    initial={"pose":pose(b),"size":v3(shape.shape.size),"mass":b.mass,"friction":b.physics_material_override.friction,"bounce":b.physics_material_override.bounce,"layer":b.collision_layer,"mask":b.collision_mask,"base_points":b.get_meta("base_points")}
    if not out.is_empty():
     var m:=b.get_child(1) as MeshInstance3D
     var bounds:=m.transform*m.mesh.get_aabb()
     check(bounds.position.is_equal_approx(-want*.5) and bounds.size.is_equal_approx(want),"actual rendered crate mesh fits exact unchanged physical hull")
     if candidate:
      var mat:=m.mesh.surface_get_material(0) as StandardMaterial3D
      visual_verified=b.get_meta("swiss_crate_source_visual",false) and m.mesh.get_faces().size()/3==5176 and mat!=null and mat.albedo_texture!=null and mat.normal_texture!=null and mat.roughness_texture!=null
      check(visual_verified,"actual source CC0 imported crate and embedded PBR maps bound; no substitute primitive")
      check(FileAccess.get_sha256(ART.CRATE)=="2d6d10b10edb49cd39afe558ea67cf563727686d4a836eb8e59067578cbc7028","existing actual CC0 crate source GLB digest verified")
     else:check(m.mesh is BoxMesh and not b.has_meta("swiss_crate_source_visual"),"actual old untextured primitive baseline")
    print("SWISS CRATE INITIAL ",JSON.stringify(initial))
   if not pre_frame and game.tire.global_position.distance_to(b.global_position)<3.15:
    await capture(game,b,"01-actual-ordinary-approach");pre_frame=true
   # A moving rigid target uses the actual tire solver sink and scored
   # physical-target event (surface_manifolds only contains StaticBody3D).
   if actual_contact_tick<0:
    for event in game.score_events:
     if event.event!="physical_target_hit" or event.data.get("id","")!=ID:continue
     var data:Dictionary=event.data
     if float(data.normal_impulse_ns)<=.00001:continue
     actual_contact_tick=tick;solver={"tick":tick,"point":data.point,"impulse_ns":data.normal_impulse_ns,"incoming_speed_mps":data.speed_mps,"outgoing":v3(game.tire.linear_velocity)};break
   if hit_tick<0 and game.hit_ids.has(ID):
    hit_tick=tick;hit_body_pose=pose(b)
    check(actual_contact_tick>=0 and game.stage_score==590,"actual positive tire solver crate contact scores known original590")
    if candidate:
     var e:Dictionary=game.targets.crate_art_witness
     check(not e.is_empty() and e.id==ID and e.original_impulse_ns>0. and e.presentation_debris and not e.structural_fracture and e.pieces.size()==8,"actual observed contact creates bounded presentation debris, not structural fracture")
     check(e.pieces.all(func(c):return c.collision_layer==0 and c.collision_mask==1 and not c.has_meta("target_id")),"actual presentation fragments collide only with terrain; no new target or tire collisions")
     if not out.is_empty():check(b.has_node("ObservedContactWoodScuff"),"localized contact damage is attached to original displaced crate body")
    else:check(game.targets.crate_art_witness.is_empty(),"baseline contains no candidate presentation debris")
    await capture(game,b,"02-actual-positive-target-impact")
   if hit_tick>=0:
    var dt:=tick-hit_tick
    if dt%15==0:trace.append({"dt":dt,"tire":pose(game.tire),"body":pose(b),"score":game.stage_score,"target_count":game.hit_ids.size()})
    if dt==30 or dt==90:await capture(game,b,"03-actual-post-impact-%03d"%dt)
    if dt>=180:break
  if game.state!="RUNNING" and hit_tick<0:break
 check(is_instance_valid(first_body) and pre_frame and hit_tick>=0 and not solver.is_empty() and game.hit_ids.has(ID) and game.stage_score==590,"ordinary actual known target route and score preserved")
 if not is_instance_valid(first_body) or hit_tick<0:quit(1);return
 var end:=pose(first_body);var displacement:=first_body.global_position.distance_to(Vector3(hit_body_pose.position[0],hit_body_pose.position[1],hit_body_pose.position[2]))
 check(displacement>.005,"original finite-mass crate physically displaces after actual contact")
 var chips:=0;var ground_pieces:=0;var impulses:=0.;var piece_positions:Array=[]
 if candidate:
  for piece in game.targets.crate_art_witness.get("pieces",[]):
   if not is_instance_valid(piece):continue
   chips+=1
   if piece.ground_contacts>0:ground_pieces+=1;impulses+=piece.ground_impulse_ns
   piece_positions.append({"ground_contacts":piece.ground_contacts,"ground_impulse_ns":piece.ground_impulse_ns,"position":v3(piece.global_position),"mass":piece.mass})
  check(chips==8 and ground_pieces>0 and impulses>0.,"actual independently solver-driven presentation chips receive nonzero terrain contact without contacting tire or targets")
 print("SWISS CRATE RESULT ",JSON.stringify({"candidate":candidate,"spec":initial,"hit_tick":hit_tick,"solver":solver,"body_hit":hit_body_pose,"body_final":end,"body_displacement_m":displacement,"score":game.stage_score,"path_m":game.path_length,"target_hits":game.hit_ids.keys(),"source_visual":visual_verified,"debris_count":chips,"debris_ground_pieces":ground_pieces,"debris_ground_impulse_ns":impulses,"debris":piece_positions,"trace":trace}))
 first_body=null;registry={};runtime=null
 # Normal departure and render flush, preserving strict source material cleanup.
 game.prepare_navigation_departure(false);game.queue_free();for i in 3:await process_frame
 if not out.is_empty():RenderingServer.render_loop_enabled=true;await RenderingServer.frame_post_draw
 quit(0 if failures==0 else 1)
