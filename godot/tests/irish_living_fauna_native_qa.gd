extends SceneTree
## Actual real native screenshots of the living source fauna. Inspection
## repositions only the camera near existing actors; no actor pose mutation.
var checks:=0
var failures:=0
var game:Node3D
var world:MountainWorld
var output:=""
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func _frame(name:String)->Dictionary:
	RenderingServer.render_loop_enabled=true
	for i in 2:await process_frame;await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image();var filename:=output+"/"+name+".png"
	var ok:=image!=null and not image.is_empty() and image.save_png(filename)==OK
	ck(ok,"actual native "+name)
	RenderingServer.render_loop_enabled=false
	return {"name":name,"hash":FileAccess.get_sha256(filename) if ok else ""}
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--fauna-dir="):output=arg.trim_prefix("--fauna-dir=")
	ck(DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus","actual native Forward+ inspection")
	if failures>0:quit(1);return
	DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);current_scene=game
	for i in 12:await physics_frame
	world=game.world;var meadow:IrishLivingMeadow=world.regional_upland_landscape.living_meadow
	var expected:=ExperimentalFeatures.runtime_requested(&"irish_meadow_living_fauna_review")
	var before:Vector3=game.tire.global_position
	ck(game.state=="READY" and game.stage_score==0 and game.career_hits.hits.is_empty() and meadow.richer_fauna==expected,"actual ordinary READY and source fauna choice")
	var frames:Array=[];frames.append(await _frame("00-actual-ready"))
	# Inspect existing live source actors only, while original timer/pose is
	# frozen for exactly matched camera view. Do not manufacture animal sites.
	game.set_process(false);game.set_physics_process(false);var cam:=game.camera as Camera3D;cam.set_process(false);cam.set_physics_process(false);cam.make_current()
	for layer in game.find_children("*","CanvasLayer",true,false):layer.visible=false
	var insects:Array[IrishMeadowButterfly]=[]
	for row in meadow.live.values():insects.append_array(row.insects)
	insects.sort_custom(func(a,b):return a.position.distance_squared_to(before)<b.position.distance_squared_to(before))
	ck(not insects.is_empty() and not meadow.birds.is_empty(),"actual source insects and corvids exist")
	if not insects.is_empty():
		var insect:=insects[0];var actual:Vector3=insect.global_position;var p:=actual+Vector3(.34,.14,.28)
		cam.global_position=p;cam.near=.025;cam.fov=52.0;cam.look_at(actual)
		ck(cam.is_position_in_frustum(actual) and not world.in_lake(actual.x,actual.z),"actual real-size butterfly inside inspection frustum above dry source")
		var frame:Dictionary=await _frame("01-actual-pollinator-close");frame["source_actor"]=String(insect.name);frame["source_anchor"]=[insect.anchor.x,insect.anchor.y];frame["source_position"]=[actual.x,actual.y,actual.z];frame["physical_actor"]=false;frames.append(frame)
	if not meadow.birds.is_empty():
		var bird:LivingBird=meadow.birds[0];var actual:Vector3=bird.global_position;var dir:=Vector3(1,.08,.42).normalized()
		cam.global_position=actual+dir*6.5;cam.near=.05;cam.fov=64.0;cam.look_at(actual)
		ck(cam.is_position_in_frustum(actual) and not world.birds.has(bird) and actual.y>world.height(actual.x,actual.z)+4.0,"actual scenic corvid distinct from original physical birds in inspection frustum")
		var frame:Dictionary=await _frame("02-actual-scenic-corvid");frame["source_actor"]=bird.bird_id;frame["source_position"]=[actual.x,actual.y,actual.z];frame["physical_actor"]=false;frame["actual_imported_skeleton"]=is_instance_valid(bird.bird_skeleton);frames.append(frame)
	ck(game.tire.global_position==before and game.stage_score==0 and game.career_hits.hits.is_empty(),"actual camera-only source fauna inspections leave gameplay unchanged")
	print("IRISH_LIVING_FAUNA_NATIVE_QA "+JSON.stringify({"expected":expected,"actual_insects":insects.size(),"actual_scenic_birds":meadow.birds.size(),"actual_physical_birds":world.birds.size(),"actual_ground_wildlife":world.wildlife.size(),"frames":frames,"checks":checks,"failures":failures}))
	game.trace.close();quit(1 if failures>0 else 0)
