extends SceneTree
# Original stock real Caldera fixed-rock regression approach staged once
# before the contact. No direct rock_hit() or event injection, no post-seat
# transforms/forces/scores. Actual manual Skate camera and genuine solver.
const N:=36
var game:Node3D
var rock:StaticBody3D
var output:=""
var rows:Array[Dictionary]=[]
var contact:Dictionary={}
var initial:Dictionary={}
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("PASS " if ok else "FAIL ")+label)
 if not ok:failures+=1
func v3(v:Vector3)->Array:return [v.x,v.y,v.z]
func ticks(n:int)->void:
 for i in n:await physics_frame
func monitor()->void:
 if not contact.is_empty() or not is_instance_valid(game) or not is_instance_valid(rock):return
 for m in game.tire.surface_manifolds:
  if m.collider==rock and float(m.impulse)>0.:
   contact={"point":v3(m.point),"impulse":m.impulse,"incoming":v3(m.incoming),"velocity":v3(m.velocity),"time":game.time}
   break
func run()->void:
 for a in OS.get_cmdline_user_args():
  if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
 if output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
 DirAccess.make_dir_recursive_absolute(output)
 RenderingServer.render_loop_enabled=false
 var settings:=root.get_node("PlayerSettings")
 settings.set_value("quality",2,false);settings.set_value("reduce_motion",false,false);settings.set_value("contact_shadows",false,false)
 game=load("res://scenes/descent.tscn").instantiate();root.add_child(game)
 await ticks(5);game.load_stage(3,true);await ticks(4)
 var rocks:=get_nodes_in_group("terrain_obstacle")
 if rocks.is_empty():quit(3);return
 rock=rocks[0] as StaticBody3D
 if rock==null:quit(3);return
 game.slow_enabled=false
 var e:=InputEventKey.new();e.keycode=KEY_C;e.pressed=true
 for i in 8:game._unhandled_input(e)
 game.power_slider.value=8.;game.launch();await ticks(2)
 var p:=rock.position+Vector3(-1.5,3.8,0.)
 var vel:=Vector3(4.5,-10.,0.)
 game.tire.freeze=true;game.tire.position=p;game.last_position=p
 game.tire.freeze=false;game.tire.linear_velocity=vel;game.tire.angular_velocity=Vector3(0,0,-25.)
 initial={"position":v3(p),"velocity":v3(vel),"mass":game.tire.mass,"rock":v3(rock.position),"staged_once":true}
 physics_frame.connect(monitor)
 RenderingServer.render_loop_enabled=true
 for frame in N:
  await process_frame;await RenderingServer.frame_post_draw
  var cam:Camera3D=root.get_camera_3d()
  var meshes:Array[Dictionary]=[]
  for fx in get_nodes_in_group(TireTerrainFX.ROCK_GROUP):
   if fx is CPUParticles3D and fx.mesh!=null:
    var mat:Material=fx.mesh.surface_get_material(0)
    meshes.append({"type":fx.mesh.get_class(),"amount":fx.amount,"scale_max":fx.scale_amount_max,"max_extent_m":fx.mesh.get_aabb().size.length()*fx.scale_amount_max,"shadow":fx.cast_shadow,"shader":mat.shader.resource_path if mat is ShaderMaterial else "","source_atlas":ImpactContactAtlas.SOURCE if mat is ShaderMaterial else ""})
  var im:=root.get_texture().get_image();var name:="frame_%04d.png"%frame;var path:=output.path_join(name)
  check(im!=null and im.get_size()==Vector2i(1280,720) and im.save_png(path)==OK,"actual native hard contact framebuffer "+name)
  var actual_shards:Array=[]
  for fx in get_nodes_in_group(MaterialShardFX.GROUP):
   if fx is MaterialShardFX:actual_shards.append(fx.snapshot())
  rows.append({"actual_medium_shards":actual_shards,"frame":frame,"tire":v3(game.tire.position),"velocity":v3(game.tire.linear_velocity),"spin":v3(game.tire.angular_velocity),"score":game.stage_score,"time":game.time,"camera":v3(cam.global_position),"shot":DescentCamera.LABELS[game.camera.shot],"fixed_hits":game.fixed_hit_count,"actual_meshes":meshes,"sha256":FileAccess.get_sha256(path)})
 physics_frame.disconnect(monitor)
 check(game.fixed_hit_count>0 and game.terrain_fx.last_rock_time>=0. and not contact.is_empty(),"actual positive solver hard contact and normal rubber event")
 var f:=FileAccess.open(output.path_join("take.json"),FileAccess.WRITE);f.store_string(JSON.stringify({"initial":initial,"actual_contact":contact,"texture_only":ImpactContactAtlas.enabled(),"material_shards":MaterialShardFX.enabled(),"renderer":RenderingServer.get_current_rendering_method(),"rows":rows},"\t"));f.close()
 quit(failures)
