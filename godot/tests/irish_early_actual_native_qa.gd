extends SceneTree
## Actual game native Forward+ production camera (including fixed proxy),
## actual four production apron meshes, and fixed same-pose geography views.
## READY is actual gameplay screen; later static inspections are not gameplay.
const A=preload("res://scripts/scenic_terrain_apron.gd")
const U=preload("res://scripts/irish_dingle_layered_uplands.gd")
const VIEWS=[
	["01-launch-center",Vector2(-22.,0.),3.8,0.,-3.,72.],
	["02-launch-left",Vector2(-22.,0.),3.8,-42.,-3.,70.],
	["03-launch-right",Vector2(-22.,0.),3.8,42.,-3.,70.],
	["04-approach-west-crest",Vector2(45.,-65.),7.5,-28.,-5.,70.],
	["05-approach-east-hollow",Vector2(55.,145.),7.5,24.,-5.,70.],
	["06-central-field",Vector2(65.,0.),7.5,5.,-5.,68.],
	["07-overview",Vector2(45.,0.),45.,0.,-20.,74.]
]
var game:Variant
var world:MountainWorld
var cam:Camera3D
var profile:IrishRegionalTerrain
var base_profile:IrishRegionalTerrain
var out:String
var rows:Array=[]
func arg(key:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key+"="):return a.trim_prefix(key+"=")
	return ""
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func sha(b:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(b);return h.finish().hex_encode()
func _initialize()->void:call_deferred("run")
func source_receipt()->Array:
	var result:Array=[]
	for q:Vector2 in [Vector2(104.,-108.),Vector2(96.,165.),Vector2(126.,225.),Vector2(116.,-4.),Vector2(44.,0.),Vector2(160.,0.)]:
		var expected:=profile.collision_height(q.x,q.y)
		var rq:=PhysicsRayQueryParameters3D.create(Vector3(q.x,expected+20.,q.y),Vector3(q.x,expected-20.,q.y),1,[game.tire.get_rid()])
		var ray:=world.get_world_3d().direct_space_state.intersect_ray(rq)
		if ray.is_empty() or ray.collider!=world.surface or absf(float(ray.position.y)-expected)>.003:return []
		result.append({"q":[q.x,q.y],"physical_ground":ray.position.y,"expected":expected,"old_ground":base_profile.collision_height(q.x,q.y),"source_delta":expected-base_profile.collision_height(q.x,q.y),"physical_normal":vec(ray.normal)})
	return result
func take(name:String,inspection:bool,target:Vector3,anchor:Vector3)->bool:
	RenderingServer.render_loop_enabled=true
	for i in 3:await process_frame;await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	if im==null or im.get_size()!=Vector2i(1280,720) or root.get_camera_3d()!=cam:return false
	var path:=out.path_join(name+".png")
	if im.save_png(path)!=OK:return false
	var row={"name":name,"inspection_only":inspection,"path":path.get_file(),"sha256":FileAccess.get_sha256(path),"width":im.get_width(),"height":im.get_height(),"camera_position":vec(cam.global_position),"camera_basis":[vec(cam.global_basis.x),vec(cam.global_basis.y),vec(cam.global_basis.z)],"target":vec(target),"anchor":vec(anchor),"fov":cam.fov,"far_m":cam.far,"ground_clearance":cam.global_position.y-world.height(cam.global_position.x,cam.global_position.z),"score":game.stage_score,"hits":game.career_hits.hits.size(),"state":game.state,"actual_tire":vec(game.tire.global_position)}
	rows.append(row);var f:=FileAccess.open(out.path_join("views.partial.jsonl"),FileAccess.READ_WRITE if FileAccess.file_exists(out.path_join("views.partial.jsonl")) else FileAccess.WRITE)
	if f==null:return false
	f.seek_end();f.store_line(JSON.stringify(row));f.close();RenderingServer.render_loop_enabled=false
	return true
func run()->void:
	var arm:=arg("--early-arm");var source:=arg("--source-sha");out=arg("--capture-dir")
	if arm not in ["positive","negative"] or source.length()!=40 or out.is_empty() or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus":quit(2);return
	if DirAccess.make_dir_recursive_absolute(out)!=OK or FileAccess.file_exists(out.path_join("views.partial.jsonl")):quit(2);return
	RenderingServer.render_loop_enabled=false;game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);current_scene=game
	for i in 12:
		await physics_frame
		await process_frame
	world=game.world;cam=root.get_camera_3d();profile=world.regional_profile as IrishRegionalTerrain
	if profile==null or not is_instance_valid(cam) or profile.early_district_active!=(arm=="positive") or not profile.dingle_apron_active or profile.near_landforms_active or game.state!="READY" or not game.tire.freeze or game.career.selected_id!="child_bike" or game.stage_score!=0:quit(3);return
	if ExperimentalFeatures.runtime_requested(&"irish_fixed_camera_presentation_review") and (not game._fixed_camera_presentation_enabled() or game.fixed_camera_presentation.proxy!=cam or not cam.current or game.camera.current):quit(3);return
	var expected_far:float=IrishRegionalHorizon.far_plane(profile)
	if absf(game.camera.far-expected_far)>.001 or absf(cam.far-expected_far)>.001:quit(4);return
	base_profile=IrishRegionalTerrain.new();base_profile.configure();base_profile.early_district_active=false
	var source_rows:=source_receipt()
	if source_rows.size()!=6:quit(5);return
	var initial:Vector3=game.tire.global_position;var focus:=cam.global_position-cam.global_basis.z
	if not await take("00-actual-ready",false,focus,initial):quit(6);return
	game.set_process(false);game.set_physics_process(false);game.camera.set_process(false);game.camera.set_physics_process(false);cam.set_process(false);cam.set_physics_process(false);cam.make_current()
	for layer in game.find_children("*","CanvasLayer",true,false):layer.visible=false
	var nav:=root.get_node_or_null("ModeNavigation") as CanvasLayer
	if is_instance_valid(nav):nav.visible=false
	for spec in VIEWS:
		var q:Vector2=spec[1];var ground:float=base_profile.height(q.x,q.y);var anchor:=Vector3(q.x,ground,q.y);var eye:=anchor+Vector3.UP*float(spec[2]);var heading:=deg_to_rad(float(spec[3]));var pitch:=deg_to_rad(float(spec[4]));var target:=eye+Vector3(cos(heading)*cos(pitch),sin(pitch),sin(heading)*cos(pitch))*1000.
		world.sync_region(anchor)
		if is_instance_valid(world.regional_upland_landscape):
			world.regional_upland_landscape.sync(anchor,Vector3.ZERO,true)
			if is_instance_valid(world.regional_upland_landscape.ground_ecology):world.regional_upland_landscape.ground_ecology.sync(anchor,true)
		for i in 3:
			await physics_frame
			await process_frame
		cam.global_position=eye;cam.look_at(target);cam.fov=float(spec[5])
		if not await take(String(spec[0]),true,target,anchor):quit(7);return
	var receipt:Dictionary={"source_sha":source,"arm":arm,"renderer":RenderingServer.get_current_rendering_method(),"display_driver":DisplayServer.get_name(),"early_active":profile.early_district_active,"broad_active":profile.broad_landforms_active,"near_active":profile.near_landforms_active,"raw_source_sha256":profile.dingle_layered_apron_field.source_sha if profile.dingle_layered_apron_active else "","source_posts":profile.dingle_layered_apron_field.values.size(),"views":rows,"physical_source_rays":source_rows,"expected_camera_far_m":expected_far,"initial_tire":vec(initial),"final_tire":vec(game.tire.global_position),"score":game.stage_score,"hits":game.career_hits.hits.size(),"save_absent":not FileAccess.file_exists("user://descent_career_v2.cfg")}
	var f:=FileAccess.open(out.path_join("views.json"),FileAccess.WRITE)
	if f==null:quit(8);return
	f.store_string(JSON.stringify(receipt));f.close();print("IRISH_EARLY_ACTUAL_NATIVE_VIEWS ",JSON.stringify(receipt));game.trace.close();quit(0)

