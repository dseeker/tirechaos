extends SceneTree
# Original matched actual scene environment diagnostics. Camera pose is
# predeclared from actual paired profile grid, same absolute pose in both arms.
# No tire relocation, score mutation, gameplay or synthetic screenshot.
const VIEWS=[
	["west_flank_340",340.,-350.,Vector3(318.249,109.563,-360.143),Vector3(398.91,91.885,-322.53)],
	["east_flank_340",340.,350.,Vector3(318.249,124.824,360.143),Vector3(398.91,96.358,322.53)],
	["west_flank_620",620.,-350.,Vector3(598.249,76.364,-360.143),Vector3(678.91,44.071,-322.53)],
	["east_flank_620",620.,350.,Vector3(598.249,81.672,360.143),Vector3(678.91,43.158,322.53)],
	["lower_west",940.,-350.,Vector3(918.249,43.352,-360.143),Vector3(998.91,24.624,-322.53)],
	["lower_center",940.,0.,Vector3(916.,29.186,0.),Vector3(1005.,10.995,0.)],
	["lower_east",940.,350.,Vector3(918.249,34.320,360.143),Vector3(998.91,18.184,322.53)],
	["far_west",1130.,-350.,Vector3(1151.751,49.374,-360.143),Vector3(1071.09,22.745,-322.53)],
	["far_center",1130.,0.,Vector3(1154.,35.149,0.),Vector3(1065.,15.646,0.)],
	["far_east",1130.,350.,Vector3(1151.751,45.710,360.143),Vector3(1071.09,20.754,322.53)]
]
var game:Variant
var world:MountainWorld
var cam:Camera3D
var output:String
var rows:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func arg(key:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key+"="):return a.trim_prefix(key+"=")
	return ""
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func frames(n:int)->void:
	for i in n:
		await physics_frame
		await process_frame
func take(name:String,inspection:bool,anchor:Vector3,focus:Vector3)->bool:
	RenderingServer.render_loop_enabled=true
	for i in 3:
		await process_frame
		await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	if img==null or img.get_width()!=1280 or img.get_height()!=720:return false
	var path:=output.path_join(name+".png")
	if img.save_png(path)!=OK:return false
	var habitat:Dictionary={}
	if is_instance_valid(world.regional_upland_landscape) and is_instance_valid(world.regional_upland_landscape.living_meadow):habitat=world.regional_upland_landscape.living_meadow.snapshot()
	rows.append({"name":name,"inspection_only":inspection,"path":path.get_file(),"sha256":FileAccess.get_sha256(path),"width":img.get_width(),"height":img.get_height(),"anchor":vec(anchor),"camera_eye":vec(cam.global_position),"camera_focus":vec(focus),"camera_rotation":vec(cam.rotation_degrees),"fov":cam.fov,"ground_height_m":world.height(cam.global_position.x,cam.global_position.z),"camera_clearance_m":cam.global_position.y-world.height(cam.global_position.x,cam.global_position.z),"normal":vec(world.normal_at(anchor.x,anchor.z)),"tire_position":vec(game.tire.global_position),"score":game.stage_score,"hits":game.career_hits.hits.size(),"habitat":habitat})
	RenderingServer.render_loop_enabled=false
	return true
func run()->void:
	output=arg("--far-view-dir")
	var arm:=arg("--far-arm")
	if output.is_empty() or DisplayServer.get_name()=="headless" or arm not in ["positive","negative"] or arg("--source-sha").length()!=40:quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game);current_scene=game
	await frames(12)
	world=game.world;cam=game.camera
	if not is_instance_valid(world) or not world.regional_profile is IrishRegionalTerrain or game.biome!=0 or game.state!="READY" or not game.tire.freeze or game.stage_score!=0:quit(3);return
	var profile:=world.regional_profile as IrishRegionalTerrain
	if not profile.rolling_meadows_active or not profile.natural_banks_active or profile.far_geomorph_active!=(arm=="positive"):quit(3);return
	var before:Vector3=game.tire.global_position
	if not await take("00-actual-ready",false,before,Vector3.ZERO):quit(4);return
	game.set_process(false);game.set_physics_process(false)
	cam.set_process(false);cam.set_physics_process(false);cam.make_current()
	for layer in game.find_children("*","CanvasLayer",true,false):layer.visible=false
	for i in VIEWS.size():
		var v:Array=VIEWS[i]
		var anchor:=Vector3(float(v[1]),world.height(float(v[1]),float(v[2])),float(v[2]))
		var eye:Vector3=v[3];var focus:Vector3=v[4]
		if world.outside_map(anchor) or not eye.is_finite() or not focus.is_finite() or eye.y-world.height(eye.x,eye.z)<10.:quit(5);return
		cam.global_position=eye;cam.look_at(focus);cam.fov=65.
		world.sync_region(anchor)
		if is_instance_valid(world.regional_upland_landscape):
			world.regional_upland_landscape.sync(anchor,Vector3.ZERO,true)
			if is_instance_valid(world.regional_upland_landscape.ground_ecology):world.regional_upland_landscape.ground_ecology.sync(anchor,true)
			if is_instance_valid(world.regional_upland_landscape.living_meadow):world.regional_upland_landscape.living_meadow._sync(Vector2(eye.x,eye.z),true)
		await frames(8)
		if not await take("%02d-%s"%[i+1,str(v[0])],true,anchor,focus):quit(6);return
	if not before.is_equal_approx(game.tire.global_position) or game.stage_score!=0 or not game.career_hits.hits.is_empty():quit(7);return
	var lod:Dictionary=world.regional_stream.snapshot().get("irish_visual_lod",{})
	var out:Dictionary={"source_sha":arg("--source-sha"),"arm":arm,"far_active":profile.far_geomorph_active,"source_cache_posts":profile.far_geomorph_field.field.size(),"actual_lod":lod,"renderer":RenderingServer.get_current_rendering_method(),"display_driver":DisplayServer.get_name(),"source_label":"Actual native matched diagnostics; only 00 ordinary game READY, other views reposition camera only","rows":rows}
	var file:=FileAccess.open(output.path_join("far-views.json"),FileAccess.WRITE)
	if file==null:quit(2);return
	file.store_string(JSON.stringify(out));file.close();game.trace.close();quit(0)
