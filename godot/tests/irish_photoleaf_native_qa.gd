extends SceneTree
## Actual real native grass source material inspection. Same geometry source,
## physical terrain and tire; camera-only views, no synthetic pixels or contacts.
var checks:=0
var failures:=0
var output:=""
var game:Node3D
var world:MountainWorld
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func _save(name:String)->Dictionary:
	RenderingServer.render_loop_enabled=true
	for i in 2:await process_frame;await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image();var filename:=output+"/"+name+".png"
	var ok:=image!=null and not image.is_empty() and image.save_png(filename)==OK
	ck(ok,"actual native "+name)
	RenderingServer.render_loop_enabled=false
	return {"name":name,"hash":FileAccess.get_sha256(filename) if ok else "","resolution":[image.get_width(),image.get_height()] if ok else []}
func _view(cam:Camera3D,name:String,p:Vector2,q:Vector2,height:float,target_height:float)->Dictionary:
	cam.global_position=Vector3(p.x,world.surface_fx_height(p.x,p.y)+height,p.y)
	cam.look_at(Vector3(q.x,world.surface_fx_height(q.x,q.y)+target_height,q.y));cam.fov=65.0
	world.sync_region(Vector3(p.x,world.surface_fx_height(p.x,p.y),p.y))
	var landscape:=world.regional_upland_landscape
	landscape.sync(cam.global_position,Vector3.ZERO,true)
	if is_instance_valid(landscape.ground_ecology):landscape.ground_ecology.sync(cam.global_position,true)
	if is_instance_valid(landscape.living_meadow):landscape.living_meadow._sync(p,true)
	for i in 3:await process_frame
	return await _save(name)
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--photoleaf-dir="):output=arg.trim_prefix("--photoleaf-dir=")
	ck(DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus","actual native Forward+ display")
	if failures>0:quit(1);return
	DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);current_scene=game
	for i in 12:await physics_frame
	world=game.world;var meadow:IrishLivingMeadow=world.regional_upland_landscape.living_meadow;var renderer:IrishOpenGrassAdapter=meadow.grass_renderer
	var expected:=ExperimentalFeatures.runtime_requested(&"irish_opengrass_photoleaf_review")
	var before:Vector3=game.tire.global_position
	ck(game.state=="READY" and game.stage_score==0 and game.career_hits.hits.is_empty() and is_instance_valid(renderer) and renderer.calibrated_art and renderer.photoleaf_review==expected,"actual ordinary calibrated OpenGrass READY and independent photoleaf state")
	var grass:Node3D=renderer.grass
	var actual:Dictionary=renderer.snapshot()
	var material:ShaderMaterial=grass._material
	var active:Variant=material.get_shader_parameter("photoleaf_review")
	ck((active==true) if expected else (active==false or active==null),"actual native shader photoleaf flag")
	var exact_source:="res://assets/irish_surface/grass_medium_01_color.png"
	if expected:
		var leaf:=material.get_shader_parameter("photoleaf_atlas") as Texture2D
		ck(is_instance_valid(leaf) and leaf.get_width()==1024 and leaf.get_height()==1024 and leaf.resource_path==exact_source,"actual native imported real source leaf texture bound")
		ck(FileAccess.get_sha256(exact_source)=="0b15017104fee94babe56cc29e7f6d3f19f41aa7517303fb12fb8a2fe870d8d5","exact existing source atlas original bytes")
	ck(actual.submitted_blades>200000 and actual.submitted_triangles>1000000 and actual.actual_height_sample_error_m<.002 and actual.physics_or_score_writes==0,"actual same fixed source grass geometry and physical seat")
	var bodies:=PackedStringArray()
	for child in world.find_children("*","CollisionObject3D",true,false):bodies.append(str(world.get_path_to(child)))
	bodies.sort()
	var frames:Array=[];frames.append(await _save("00-actual-ready"))
	game.set_process(false);game.set_physics_process(false);var cam:=game.camera as Camera3D;cam.set_process(false);cam.set_physics_process(false);cam.make_current()
	for layer in game.find_children("*","CanvasLayer",true,false):layer.visible=false
	frames.append(await _view(cam,"01-close-source-leaves",Vector2(-1.0,-5.0),Vector2(7.0,-4.0),.55,.18))
	frames.append(await _view(cam,"02-side-soft-turf",Vector2(5.5,4.0),Vector2(13.5,1.0),1.2,.25))
	frames.append(await _view(cam,"03-field-slope",Vector2(22,-12),Vector2(68,-10),2.4,.60))
	frames.append(await _view(cam,"04-dry-bank-leaves",Vector2(130,-60),Vector2(138,-54),.85,.30))
	ck(game.tire.global_position==before and game.stage_score==0 and game.career_hits.hits.is_empty(),"actual camera-only inspections never alter tire, score or ledger")
	print("IRISH_PHOTOLEAF_NATIVE_QA "+JSON.stringify({"expected":expected,"actual":actual,"source":exact_source if expected else "","body_names_sha256":JSON.stringify(Array(bodies)).sha256_text(),"frames":frames,"checks":checks,"failures":failures}))
	game.trace.close();quit(1 if failures>0 else 0)
