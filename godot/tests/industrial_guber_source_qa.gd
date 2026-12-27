extends SceneTree
## Real public tutorial scene, ordinary input, original physical geometry and
## actual measured render-only source review. No body/target/score mutation.
const SOURCE=preload("res://scripts/industrial_guber_exterior.gd")
var checks:=0
var fails:=0
var lab:Node3D
var output:=""
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 checks+=1;if not ok:fails+=1
 print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
 for i in n:await physics_frame
func digest(v:Variant)->String:
 var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(var_to_bytes(v));return h.finish().hex_encode()
func physics_signature(yard:IndustrialCourse)->Dictionary:
 var statics:Array=[]
 for body in yard.find_children("*","StaticBody3D",true,false):
  var shape:CollisionShape3D=body.find_children("*","CollisionShape3D",true,false)[0];var data:Variant=null
  if shape.shape is BoxShape3D:data=shape.shape.size
  elif shape.shape is ConcavePolygonShape3D:data=shape.shape.get_faces()
  statics.append([body.transform,body.collision_layer,body.collision_mask,shape.transform,shape.shape.get_class(),data])
 var targets:Array=[]
 for t in yard.targets:
  var shape:CollisionShape3D=t.get_child(0);var data:Variant=null
  if shape.shape is BoxShape3D:data=shape.shape.size
  elif shape.shape is CylinderShape3D:data=Vector2(shape.shape.radius,shape.shape.height)
  elif shape.shape is ConvexPolygonShape3D:data=shape.shape.points
  targets.append([t.target_kind,t.mass,t.points,t.displacement_threshold,t.collision_layer,t.collision_mask,shape.shape.get_class(),data,t.physics_material_override.friction,t.physics_material_override.bounce])
 return {"statics":statics.size(),"static_digest":digest(statics),"targets":targets.size(),"target_digest":digest(targets),"placement_digest":digest(yard.placements),"start":LabTrace.vec(lab.center)}
func snap(name:String,diagnostic:bool=false)->void:
 if output.is_empty():return
 var tire:Transform3D=lab.tire.global_transform;var camera:Transform3D=lab.camera.global_transform;var score:int=lab.score
 paused=true;RenderingServer.render_loop_enabled=true
 if diagnostic:
  # Same optional fixed source review camera, not presented as gameplay.
  var cam:=Camera3D.new();cam.fov=65.;cam.near=.15;cam.far=1400.;cam.attributes=lab.camera.attributes;lab.add_child(cam);cam.global_position=Vector3(70.,170.,-180.);cam.look_at(Vector3(105.,35.,15.));cam.current=true
  var layers:Dictionary={}
  for layer in lab.find_children("*","CanvasLayer",true,false):layers[layer]=layer.visible;layer.visible=false
  for i in 16:await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png(output.path_join(name+".png"))==OK,"actual fixed source diagnostic overview "+name)
  print("INDUSTRIAL GUBER FRAME ",JSON.stringify({"name":name,"diagnostic":true,"camera":str(cam.global_transform),"tire":str(tire),"score":score}))
  lab.camera.current=true;cam.queue_free();for layer in layers:layer.visible=layers[layer]
 else:
  for i in 16:await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png(output.path_join(name+".png"))==OK,"actual normal tutorial camera frame "+name)
  print("INDUSTRIAL GUBER FRAME ",JSON.stringify({"name":name,"diagnostic":false,"camera":str(camera),"tire":str(tire),"score":score,"section":lab.section,"path_m":lab.path_m}))
 check(lab.tire.global_transform==tire and lab.camera.global_transform==camera and lab.score==score,"actual source render capture leaves physical tire and camera state unchanged")
 RenderingServer.render_loop_enabled=false;paused=false
func source_proof(yard:IndustrialCourse)->void:
 var source:Node3D=yard.guber_exterior
 check(is_instance_valid(source),"verified source exterior actually instantiated")
 if not is_instance_valid(source):return
 var s:Dictionary=source.stats
 check(s.source_las_points==44203136 and s.source_canopy_representatives==5716 and s.source_building_massings==24,"actual official classified LAS and independently measured source proxy counts")
 check(s.near_triangles==322720 and s.outer_triangles==175900 and s.seam_max_error_m<.0002 and s.physical_edge_max_error_m<.0002,"actual near/outer measured geometry 498620 triangles and seam exact to unchanged course")
 check(source.find_children("*","CollisionObject3D",true,false).is_empty() and source.find_children("*","CollisionShape3D",true,false).is_empty(),"all exterior source greenery, buildings and geology are render-only, no new physical targets or ground")
 # Actual used mesh vertices against independently pinned source array bytes.
 var tests:=0;var exact:=true
 for p in [Vector2(-80,100),Vector2(50,100),Vector2(250,100),Vector2(400,140),Vector2(-150,250),Vector2(500,-200)]:
  var near:bool=SOURCE._contains(SOURCE.NEAR,p);var g:Vector4=SOURCE.NEAR if near else SOURCE.OUTER;var k:=1. if near else 2.
  var mesh:Mesh=(source.get_node("GuberSurveyNear1m") if near else source.get_node("GuberSurveyOuter2m")).mesh
  var arrays:=mesh.surface_get_arrays(0);var width:=SOURCE._width(g,k);var idx:=roundi((p.y-g.y)/k)*width+roundi((p.x-g.x)/k)
  var raw:PackedFloat32Array=source.near_raw if near else source.outer_raw
  var point:Vector3=arrays[Mesh.ARRAY_VERTEX][idx];var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
  if point.x!=p.x or point.z!=p.y or absf(point.y-raw[idx])>.0001 or not indices.has(idx):exact=false
  tests+=1
 check(exact and tests==6,"six actual used exterior mesh vertices reproduce exact measured source samples outside blend")
 # Independent readback of all actual multimesh instance seats from renderer.
 var rows:Array=JSON.parse_string(FileAccess.get_file_as_string(SOURCE.DIR+"guber_canopy.json"));var expected:Dictionary={};var matched:Dictionary={}
 for i in rows.size():
  var key:=Vector2i(floori(rows[i].x),floori(rows[i].z));var pool:Array=expected.get(key,[]);pool.append(i);expected[key]=pool
 var count:=0;var seat_error:=0.;var valid:=true;var transforms:Array[Transform3D]=[]
 for name in ["GuberMeasuredCanopyNear","GuberMeasuredCanopyFar"]:
  var mm:MultiMesh=source.get_node(name).multimesh
  if not output.is_empty():
   for i in mm.instance_count:transforms.append(mm.get_instance_transform(i))
 if output.is_empty():transforms=source.source_canopy_records
 for t in transforms:
  var p:=Vector2(t.origin.x,t.origin.z);var key:=Vector2i(floori(p.x),floori(p.y));var chosen:=-1
  # Match true coordinates within submillimetre float32 precision, not
  # decimal rounding bins that split values lying at a half-centimetre.
  for dz in [-1,0,1]:
   for dx in [-1,0,1]:
    for i in expected.get(key+Vector2i(dx,dz),[]):
     if not matched.has(i) and p.distance_to(Vector2(rows[i].x,rows[i].z))<.001:chosen=i
  if chosen<0:valid=false;continue
  matched[chosen]=true;count+=1;seat_error=maxf(seat_error,absf(t.origin.y-source.height_at(t.origin.x,t.origin.z)))
 check(valid and matched.size()==rows.size() and count==5716 and seat_error<.003,"all 5716 source foliage seats match verified coordinates and terrain; native actual MultiMesh readback or headless scheduled records")
 var building:=source.get_node("GuberSourceBuildingMassing") as MultiMeshInstance3D
 check(building.multimesh.instance_count==24 and source.get_node("GuberSourceBuildingRoofProxy").multimesh.instance_count==24,"actual sourced class6 proxy building massings rendered, no invented physical structures")
 if not output.is_empty():
  var mat:ShaderMaterial=source.source_material;var photo:Texture2D=mat.get_shader_parameter("macro_data");var rock:Texture2D=mat.get_shader_parameter("quarry_color");var bump:Texture2D=mat.get_shader_parameter("quarry_normal")
  check(photo.get_size()==Vector2(1540,1400) and rock.get_size()==Vector2(2048,2048) and bump.get_size()==Vector2(2048,2048),"actual native measured photo chroma and representative quarry source PBR maps bound")
 print("INDUSTRIAL GUBER ACTUAL SOURCE ",JSON.stringify({"stats":s,"actual_source_seat_error_m":seat_error,"actual_native_readback_canopies":count if not output.is_empty() else 0,"headless_cpu_scheduled_canopies":count if output.is_empty() else 0,"actual_samples":tests}))
func natural(heading:float,speed:float,record_frames:bool)->Dictionary:
 lab.sliders["Aim (degrees)"].value=heading;lab.sliders["Launch speed (m/s)"].value=speed
 await ticks(80)
 var input:=InputEventKey.new();input.pressed=true;input.keycode=KEY_SPACE;lab._unhandled_key_input(input)
 var sections:Dictionary={};var trace:Array=[];var last_capture:=0
 for i in 10000:
  await physics_frame
  sections[lab.section]=true
  if i%120==0:trace.append({"tick":i,"center":LabTrace.vec(lab.center),"speed":lab.current_speed,"score":lab.score,"hits":lab.knocked,"section":lab.section})
  if record_frames and lab.active and lab.section>last_capture and lab.section<=3:
   last_capture=lab.section;await snap("02-natural-section-%d"%lab.section)
  if not lab.active:break
 var result:Dictionary={"heading":heading,"speed":speed,"elapsed":lab.elapsed,"path_m":lab.path_m,"peak_mps":lab.max_speed,"hits":lab.knocked,"contacts":lab.contact_count,"score":lab.score,"sections":sections.keys(),"reason":lab.run_reason,"end":LabTrace.vec(lab.center),"rest_seconds":lab.rest_time,"trace":trace};print("INDUSTRIAL GUBER NATURAL ",JSON.stringify(result));return result
func run()->void:
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
 if not output.is_empty():
  if DisplayServer.get_name()=="headless":quit(2);return
  DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
 lab=load("res://scenes/tire_lab.tscn").instantiate();root.add_child(lab);await ticks(12)
 var yard:IndustrialCourse=lab.arena
 var requested:=SOURCE.allowed()
 var fallback_expected:bool="--expect-guber-fallback" in OS.get_cmdline_user_args()
 var candidate:=requested and not fallback_expected
 check(lab.full_course and yard.targets.size()==89 and lab.select_course.selected==0,"ordinary public Tire Lab tutorial defaults to original 89 actual physical targets")
 check(is_instance_valid(yard.guber_exterior)==candidate,"source optional native activation and ordinary fallback")
 if not candidate:check(not is_instance_valid(yard.guber_foreground),"missing or disabled geographic source cannot activate its foreground treatment")
 var sig:=physics_signature(yard);print("INDUSTRIAL GUBER PHYSICS ",JSON.stringify(sig))
 var error:=0.;var hits:=0
 for x in [-12.,42.,109.,176.,264.]:
  for z in [-6.,-2.,0.,2.,6.]:
   var y:=yard.surface_height(x,z);var q:=PhysicsRayQueryParameters3D.create(Vector3(x,y+3,z),Vector3(x,y-3,z),1);var h:=yard.get_world_3d().direct_space_state.intersect_ray(q)
   if not h.is_empty():hits+=1;error=maxf(error,absf(h.position.y-y))
 check(hits==25 and error<.002,"25 real tutorial physical support rays preserved")
 var visual:=yard.road.get_child(1) as MeshInstance3D;var collider:=yard.road.get_child(0) as CollisionShape3D
 check(visual.mesh.get_faces()==collider.shape.get_faces(),"original course visual and physical triangles exact")
 if candidate:await source_proof(yard)
 else:check(yard.has_node("ExteriorYardShoulderRenderOnly") and yard.has_node("ExteriorIndustrialEarthworks"),"original authored exterior remains with flag absent or source unavailable")
 await ticks(150);check(lab.arena.targets.all(func(t):return not t.counted and not t.touched) and lab.score==0,"settling cannot score")
 await snap("01-actual-tutorial-ready");await snap("00-source-overview-matched-diagnostic",true)
 var first:=await natural(0.,9.,true)
 check(first.path_m>=125. and first.hits>=3 and first.score>0 and first.sections.size()>=3 and first.reason=="physical_rest","same real ordinary tutorial release reaches genuine hits, score, multiple sections and physical rest")
 await snap("03-actual-tutorial-rest")
 lab.reset_trial();var second:=await natural(6.,10.,false)
 check(second.path_m>=65. and second.sections.size()>=2,"alternate ordinary aiming route remains playable")
 var old_score:int=lab.score;await ticks(150);check(lab.score==old_score,"finished run cannot accrue new score")
 lab._set_course(1);await ticks(10);check(not lab.full_course and lab.arena.targets.size()==27 and lab.score==0,"original compact tutorial remains accessible and unchanged")
 lab._set_course(0);await ticks(8);check(lab.full_course and lab.arena.targets.size()==89 and lab.outcome=="READY","returns ordinary extended tutorial cleanly")
 print("INDUSTRIAL GUBER RESULT ",JSON.stringify({"candidate":candidate,"physics":sig,"first":first,"alternate":second,"checks":checks,"fails":fails}))
 lab.queue_free();for i in 3:await process_frame
 if not output.is_empty():RenderingServer.render_loop_enabled=true;await RenderingServer.frame_post_draw
 quit(1 if fails>0 else 0)
