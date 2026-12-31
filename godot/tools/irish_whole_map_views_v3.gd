extends SceneTree
## Actual scene fixed-camera inspection. No tire teleport, score mutation or
## synthetic gameplay. The first image is real READY with the game's camera;
## the remainder are labeled inspection views with ordinary terrain streaming.
const DEFAULT_VIEWS := [
	["opening-wide",-7.0,12.0,16.0,115.0,0.0],
	["early-left",75.0,-52.0,2.4,110.0,-88.0],
	["near-pond",109.0,-29.0,8.0,130.0,-50.0],
	["brook",275.0,102.0,6.0,330.0,65.0],
	["middle-pond",233.0,-47.0,8.5,260.0,-70.0],
	["early-right",125.0,65.0,2.4,175.0,110.0],
	["middle-valley",300.0,-110.0,16.0,430.0,-160.0],
	["middle-meadow",440.0,102.0,2.4,520.0,78.0],
	["upland-pond",619.0,143.0,9.0,642.0,165.0],
	["far-hills",680.0,175.0,22.0,830.0,90.0],
	["lower-pasture",940.0,-118.0,3.8,1070.0,-130.0],
	["far-valley",1130.0,35.0,18.0,1230.0,15.0],
]
var game: Node3D
var world: MountainWorld
var output: String
var cam: Camera3D
var rows: Array[Dictionary] = []
var views: Array = []
func _initialize() -> void: call_deferred("run")
func frames(n:int)->void:
	for i in n:
		await physics_frame
		await process_frame
func take(name:String, inspection:bool, anchor:Vector3)->bool:
	RenderingServer.render_loop_enabled=true
	for i in 3:
		await process_frame
		await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	if image==null or image.get_width()<1000 or image.get_height()<600:return false
	var habitat:Dictionary={}
	if is_instance_valid(world.regional_upland_landscape) and is_instance_valid(world.regional_upland_landscape.living_meadow):habitat=world.regional_upland_landscape.living_meadow.snapshot()
	var path:=output.path_join(name+".png")
	if image.save_png(path)!=OK:return false
	rows.append({"name":name,"inspection_only":inspection,"path":path.get_file(),"sha256":FileAccess.get_sha256(path),"width":image.get_width(),"height":image.get_height(),"anchor":LabTrace.vec(anchor),"eye":LabTrace.vec(cam.global_position),"rotation":LabTrace.vec(cam.rotation_degrees),"fov":cam.fov,"ground_height_m":world.height(cam.global_position.x,cam.global_position.z),"normal":LabTrace.vec(world.normal_at(anchor.x,anchor.z)),"tire_position":LabTrace.vec(game.tire.global_position),"score":game.stage_score,"hits":game.career_hits.hits.size(),"habitat":habitat})
	RenderingServer.render_loop_enabled=false
	return true
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--meadow-view-dir="):output=arg.trim_prefix("--meadow-view-dir=")
		if arg.begins_with("--meadow-view="):
			var parts:=arg.trim_prefix("--meadow-view=").split(",",false)
			if parts.size()!=6:quit(2);return
			views.append([parts[0],parts[1].to_float(),parts[2].to_float(),parts[3].to_float(),parts[4].to_float(),parts[5].to_float()])
	if output.is_empty() or DisplayServer.get_name()=="headless" or OS.get_environment("IRISH_MEADOW_VIEWS_ISOLATED")!="1":quit(2);return
	if views.is_empty():views=DEFAULT_VIEWS.duplicate(true)
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game);current_scene=game
	await frames(12)
	world=game.world;cam=game.camera
	if not is_instance_valid(world) or not world.regional_profile is IrishRegionalTerrain or world.regional_profile is IrishMappedTerrain or game.biome!=0 or game.state!="READY" or not game.tire.freeze or game.stage_score!=0:quit(3);return
	var before:Vector3=game.tire.global_position
	if not await take("00-actual-ready",false,before):quit(4);return
	game.set_process(false);game.set_physics_process(false)
	cam.set_process(false);cam.set_physics_process(false);cam.make_current()
	for layer in game.find_children("*","CanvasLayer",true,false):layer.visible=false
	for i in views.size():
		var v:Array=views[i]
		var anchor:=Vector3(float(v[1]),world.height(float(v[1]),float(v[2])),float(v[2]))
		var eye:=anchor+Vector3.UP*float(v[3]);var focus:=Vector3(float(v[4]),world.height(float(v[4]),float(v[5]))+.7,float(v[5]))
		if world.outside_map(anchor) or world.outside_map(focus) or not eye.is_finite() or not focus.is_finite():quit(5);return
		cam.global_position=eye;cam.look_at(focus);cam.fov=65.0
		world.sync_region(anchor)
		if is_instance_valid(world.regional_upland_landscape):
			world.regional_upland_landscape.sync(anchor,Vector3.ZERO,true)
			if is_instance_valid(world.regional_upland_landscape.ground_ecology):world.regional_upland_landscape.ground_ecology.sync(anchor,true)
			# Fixed inspection pauses gameplay/ordinary camera, so prime the
			# exact existing camera-relative micro-habitat for this view.
			if is_instance_valid(world.regional_upland_landscape.living_meadow):world.regional_upland_landscape.living_meadow._sync(Vector2(eye.x,eye.z),true)
		await frames(8)
		if not await take("%02d-%s"%[i+1,str(v[0])],true,anchor):quit(6);return
	if not before.is_equal_approx(game.tire.global_position) or game.stage_score!=0 or not game.career_hits.hits.is_empty():quit(7);return
	var water_art:Array=[]
	for mat in world.lake_materials:water_art.append(mat.get_shader_parameter("meadow_water_art"))
	var lod:Dictionary=world.regional_stream.snapshot().get("irish_visual_lod",{}) if is_instance_valid(world.regional_stream) else {}
	var out:={"water_art":water_art,"irish_visual_lod":lod,"renderer":RenderingServer.get_current_rendering_method(),"engine":Engine.get_version_info(),"profile":world.regional_profile.get_script().resource_path,"source_label":"Actual native inspection; only 00 is ordinary game view, other views reposition camera only","rows":rows}
	var file:=FileAccess.open(output.path_join("views.json"),FileAccess.WRITE);file.store_string(JSON.stringify(out,"  "));file.close();quit(0)
