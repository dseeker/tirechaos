extends SceneTree
# Original matched actual world diagnostics at six distinct stream reaches.
# Fixed absolute poses derive from unchanged actual centerline/level;
# no tire relocation, force/score mutation, or fabricated gameplay.
const REACHES=[["north_pool",213.],["narrow_riffle",350.],["central_bend",440.],["broad_reach",516.],["south_riffle",620.],["lower_pool",704.]]
const M=preload("res://scripts/irish_rolling_meadows.gd")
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
func take(name:String,inspection:bool,anchor:Vector3,focus:Vector3,reach:Dictionary)->bool:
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
	rows.append({"name":name,"inspection_only":inspection,"path":path.get_file(),"sha256":FileAccess.get_sha256(path),"width":img.get_width(),"height":img.get_height(),"anchor":vec(anchor),"camera_eye":vec(cam.global_position),"camera_focus":vec(focus),"camera_rotation":vec(cam.rotation_degrees),"fov":cam.fov,"camera_clearance_m":cam.global_position.y-world.height(cam.global_position.x,cam.global_position.z),"reach":reach,"tire_position":vec(game.tire.global_position),"score":game.stage_score,"hits":game.career_hits.hits.size(),"habitat":habitat})
	RenderingServer.render_loop_enabled=false
	return true
func run()->void:
	output=arg("--pool-view-dir")
	var arm:=arg("--pool-arm")
	if output.is_empty() or DisplayServer.get_name()=="headless" or arm not in ["positive","negative"] or arg("--source-sha").length()!=40:quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game);current_scene=game
	await frames(12)
	world=game.world;cam=game.camera
	if not is_instance_valid(world) or not world.regional_profile is IrishRegionalTerrain or game.biome!=0 or game.state!="READY" or not game.tire.freeze or game.stage_score!=0:quit(3);return
	var profile:=world.regional_profile as IrishRegionalTerrain
	if not profile.rolling_meadows_active or not profile.natural_banks_active or profile.pool_riffle_active!=(arm=="positive"):quit(3);return
	var before:Vector3=game.tire.global_position
	if not await take("00-actual-ready",false,before,Vector3.ZERO,{}):quit(4);return
	game.set_process(false);game.set_physics_process(false)
	cam.set_process(false);cam.set_physics_process(false);cam.make_current()
	for layer in game.find_children("*","CanvasLayer",true,false):layer.visible=false
	for i in REACHES.size():
		var v:Array=REACHES[i];var x:=float(v[1])
		var z:=M.river_center(x);var level:=M.river_level(x)
		var anchor:=Vector3(x,world.height(x,z),z)
		var eye:=Vector3(x-18.,level+26.,z+12.)
		var focus:=Vector3(x+10.,M.river_level(x+10.),M.river_center(x+10.))
		if world.outside_map(anchor) or not eye.is_finite() or not focus.is_finite() or eye.y-world.height(eye.x,eye.z)<10.:quit(5);return
		var left:=M.river_water_width(x,-1.,true,profile.pool_riffle_active)
		var right:=M.river_water_width(x,1.,true,profile.pool_riffle_active)
		var wet_left:=0.;var wet_right:=0.
		for j in range(1,49):
			var dist:=float(j)*.25
			if world.water_site_at(x,z-dist)==3:wet_left=dist
			if world.water_site_at(x,z+dist)==3:wet_right=dist
		if world.water_site_at(x,z)!=3 or wet_left<.5 or wet_right<.5:quit(5);return
		var reach:Dictionary={"center":[x,z],"level":level,"curvature":M.river_curvature(x),"actual_source_halfwidths":[left,right],"actual_collision_wet_halfwidths":[wet_left,wet_right],"actual_center_depth":level-world.surface_fx_height(x,z)}
		cam.global_position=eye;cam.look_at(focus);cam.fov=52.
		world.sync_region(anchor)
		if is_instance_valid(world.regional_upland_landscape):
			world.regional_upland_landscape.sync(anchor,Vector3.ZERO,true)
			if is_instance_valid(world.regional_upland_landscape.ground_ecology):world.regional_upland_landscape.ground_ecology.sync(anchor,true)
			if is_instance_valid(world.regional_upland_landscape.living_meadow):world.regional_upland_landscape.living_meadow._sync(Vector2(eye.x,eye.z),true)
		await frames(8)
		if not await take("%02d-%s"%[i+1,str(v[0])],true,anchor,focus,reach):quit(6);return
	if not before.is_equal_approx(game.tire.global_position) or game.stage_score!=0 or not game.career_hits.hits.is_empty():quit(7);return
	var lod:Dictionary=world.regional_stream.snapshot().get("irish_visual_lod",{})
	var out:Dictionary={"source_sha":arg("--source-sha"),"arm":arm,"pool_active":profile.pool_riffle_active,"natural_banks_active":profile.natural_banks_active,"actual_lod":lod,"renderer":RenderingServer.get_current_rendering_method(),"display_driver":DisplayServer.get_name(),"source_label":"Actual original CPU-native matched diagnostics; only 00 ordinary game READY, other views reposition camera only","rows":rows}
	var file:=FileAccess.open(output.path_join("pool-views.json"),FileAccess.WRITE);file.store_string(JSON.stringify(out));file.close();game.trace.close();quit(0)
