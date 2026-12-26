extends SceneTree
# Actual Swiss gameplay scene, same source and camera. Keep the physical
# subject/streaming ring fixed near summit so reviewed distant chunks remain
# visible coarse meshes, rather than accidentally comparing two fine meshes.
const Policy=preload("res://scripts/swiss/swiss_crag_lod_policy.gd")
const SITES:=[
	{"id":"01-northeast-crag","key":Vector2i(9,5),"point":Vector2(1240,-1860),"offset":Vector3(300,90,-120)},
	{"id":"02-west-ridge","key":Vector2i(1,9),"point":Vector2(-4000,860),"offset":Vector3(-220,90,-290)},
	{"id":"03-south-sharp-slope","key":Vector2i(7,12),"point":Vector2(0,2940),"offset":Vector3(140,90,-330)},
	{"id":"04-southwestern-talus","key":Vector2i(3,14),"point":Vector2(-2960,4020),"offset":Vector3(-290,90,-115)},
	{"id":"05-southern-steep-cut","key":Vector2i(3,15),"point":Vector2(-2960,4500),"offset":Vector3(-50,90,-350)}
]
var game:Node3D
var out:=""
func _initialize()->void:call_deferred("_run")
func _set_crags(enabled:bool)->void:
	var old:bool=game.world.crag_lod_enabled
	var base:int=game.world.visual_coarse_stride()
	game.world.crag_lod_enabled=enabled
	var count:=0
	for k:Vector2i in game.world.coarse:
		var step:=Policy.stride(k,base,enabled)
		if step==Policy.stride(k,base,old):continue
		game.world.coarse[k].mesh=game.world._coarse_mesh_at_stride(k,step);count+=1
	print("CRAG ACTUAL MESH SWITCH ",enabled," replaced=",count," base_stride=",base," physical_tiles=",game.world.fine.keys())
func _pose(shot:Dictionary,label:String)->void:
	var key:Vector2i=shot.key
	if game.world.fine.has(key) or not game.world.coarse[key].visible:
		printerr("Capture target is not an actual distant coarse tile ",key);quit(2);return
	var p:Vector2=shot.point
	var target:=Vector3(p.x,game.world.height(p.x,p.y),p.y)
	var eye:Vector3=target+shot.offset
	eye.y=maxf(eye.y,game.world.height(eye.x,eye.z)+30.)
	game.director.position=eye;game.director.look_at(target);game.director.fov=52.
	RenderingServer.render_loop_enabled=true
	for i in 3:await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	var m:ArrayMesh=game.world.coarse[key].mesh
	var triangles:int=m.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()/3
	var err:=im.save_png(out.path_join(shot.id+"-"+label+".png"))
	print("CRAG ACTUAL VIEW ",shot.id,"-",label," save=",err," camera=",game.director.position," fov=",game.director.fov," target=",target," tile=",key," stride=",game.world.visual_coarse_stride_for_chunk(key)," tris=",triangles)
	if err!=OK:quit(3)
	RenderingServer.render_loop_enabled=false
func _run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if out.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled=false
	var runtime:=CareerRuntime.new();runtime.read_only=true
	for i in 4:runtime.progress.clean_stars[i]=2;runtime.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	runtime.progress.selected_tire="suv";runtime.selected_id="suv";set_meta("swiss_stage_runtime",runtime)
	game=load("res://scenes/swiss_nextgen_stage.tscn").instantiate();root.add_child(game)
	game.select_release(3)
	for i in 3:await physics_frame
	game.set_process(false);game.set_physics_process(false)
	game.director.set_process(false);game.director.set_physics_process(false)
	for c in game.get_children():
		if c is CanvasLayer:c.visible=false
	print("CRAG NATIVE method=",RenderingServer.get_current_rendering_method()," adapter=",RenderingServer.get_video_adapter_name()," photo=",game.world.visual_material.get_shader_parameter("swiss_photo_macro_enabled"))
	_set_crags(false)
	for shot in SITES:await _pose(shot,"before")
	_set_crags(true)
	for shot in SITES:await _pose(shot,"after")
	quit()
