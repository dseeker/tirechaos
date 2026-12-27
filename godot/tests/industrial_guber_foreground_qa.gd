extends "res://tests/industrial_guber_source_qa.gd"
## Real original tutorial A/B with measured Guber exterior in both arms.
## Baseline and treatment use identical public entry and unforced routes.
func source_proof(yard:IndustrialCourse)->void:
 super.source_proof(yard)
 var requested:bool="--industrial-guber-foreground" in OS.get_cmdline_user_args()
 var fg:RefCounted=yard.guber_foreground
 var expected:bool=requested and not "--expect-foreground-fallback" in OS.get_cmdline_user_args()
 check(is_instance_valid(fg)==expected,"optional verified foreground material actually activated, or missing-pack original fallback")
 if expected:
  var panels:=yard.find_children("GuberScannedContainerSide*","MeshInstance3D",true,false)
  check(panels.size()==22 and fg.stats.panels==22 and yard.reference_art.counts.container==11 and yard.reference_art.counts.warehouse==4,"actual 22 source-painted side surfaces and existing visual-only eleven containers/four warehouses")
  check(yard.road.get_child(1).material_override==yard.ground_shader and yard.ground_shader.shader.resource_path.ends_with("industrial_guber_foreground_ground.gdshader"),"actual physical-identical ground visual uses independent photographic PBR shader")
  check(fg.textures.size()==12 and fg.stats.source_materials==4,"all twelve official exact source maps decoded")
  for panel in panels:
   check(panel.get_parent() is StaticBody3D and panel.get_child_count()==0 and panel.mesh is QuadMesh,"source panel visual-only on original collider")
  if not output.is_empty():
   for name in ["asphalt_color","asphalt_normal","asphalt_arm","aggregate_color","aggregate_normal","aggregate_arm"]:
    var texture:Texture2D=yard.ground_shader.get_shader_parameter(name)
    check(texture!=null and texture.get_size()==Vector2(2048,2048),"actual native bound 2K map "+name)
  print("INDUSTRIAL GUBER FOREGROUND "+JSON.stringify({"active":true,"panels":panels.size(),"counts":yard.reference_art.counts,"textures":fg.textures.size()}))
 else:print("INDUSTRIAL GUBER FOREGROUND "+JSON.stringify({"active":false,"panels":0}))
 if not output.is_empty():
  # Explicitly labeled fixed views, actual scene, no manipulated objects.
  for view in [["04-diagnostic-concrete",Vector2(12.,-5.),Vector2(23.,0.)],["05-diagnostic-asphalt-containers",Vector2(49.,-12.),Vector2(41.,-19.5)],["06-diagnostic-warehouse",Vector2(92.,35.),Vector2(104.,28.)],["07-diagnostic-aggregate",Vector2(176.,-7.),Vector2(191.,-15.)],["08-diagnostic-lower-apron",Vector2(262.,-17.),Vector2(263.,-26.)]]:
   await foreground_view(yard,view[0],view[1],view[2])
func foreground_view(yard:IndustrialCourse,label:String,a:Vector2,b:Vector2)->void:
 var tire:Transform3D=lab.tire.global_transform;var camera:Transform3D=lab.camera.global_transform;var score:int=lab.score
 paused=true;RenderingServer.render_loop_enabled=true
 var cam:=Camera3D.new();cam.fov=65.;cam.near=.12;cam.far=1400.;cam.attributes=lab.camera.attributes;lab.add_child(cam)
 cam.global_position=Vector3(a.x,yard.surface_height(a.x,a.y)+1.55,a.y);cam.look_at(Vector3(b.x,yard.surface_height(b.x,b.y)+.65,b.y));cam.current=true
 var layers:Dictionary={}
 for layer in lab.find_children("*","CanvasLayer",true,false):layers[layer]=layer.visible;layer.visible=false
 for i in 16:await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(output.path_join(label+".png"))==OK,"actual fixed source material diagnostic "+label)
 print("INDUSTRIAL GUBER FOREGROUND FRAME "+JSON.stringify({"name":label,"camera":str(cam.global_transform),"tire":str(tire),"score":score}))
 lab.camera.current=true;cam.queue_free();for layer in layers:layer.visible=layers[layer]
 check(lab.tire.global_transform==tire and lab.camera.global_transform==camera and lab.score==score,"fixed diagnostic changes no physical camera/tire or scoring")
 RenderingServer.render_loop_enabled=false;paused=false
