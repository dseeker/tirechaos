extends SceneTree
## Actual native Forward+ inspection. READY uses the real production camera;
## later paired static geography views are not gameplay, no pose injection
## after launch (no launch), no altered product terrain or screenshot pixels.
const B=preload("res://scripts/irish_broad_meadow_landforms.gd")
# Fixed world camera target heights (same in both arms). A negative eye-Y
# means exact protected source ground plus offset, not arm-specific lift.
# Distant viewpoints selected from actual source geography before rendering.
const VIEWS=[
	["01-opening-wide",Vector2(-22.,0.),-1.,8.,Vector2(300.,-15.),110.,Vector2(210.,0.),78.],
	["02-west-first-hill",Vector2(145.,-180.),-1.,4.,Vector2(278.,-190.),109.,Vector2(278.,-190.),65.],
	["03-east-first-hill",Vector2(145.,215.),-1.,4.,Vector2(320.,230.),108.,Vector2(320.,230.),65.],
	["04-central-meadow-hollow",Vector2(360.,35.),-1.,5.,Vector2(448.,-78.),73.,Vector2(448.,-78.),65.],
	["05-lower-west-shoulder",Vector2(500.,-260.),80.,0.,Vector2(650.,-210.),50.,Vector2(650.,-210.),65.],
	["06-lower-east-basin",Vector2(620.,300.),72.,0.,Vector2(750.,270.),30.,Vector2(750.,270.),65.],
	["07-wide-rolling-catchment",Vector2(210.,0.),160.,0.,Vector2(550.,0.),70.,Vector2(430.,-78.),75.]
]
var game:Variant
var world:MountainWorld
var cam:Camera3D
var profile:IrishRegionalTerrain
var out:String
var rows:Array=[]
func arg(key:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key+"="):return a.trim_prefix(key+"=")
	return ""
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func _initialize()->void:call_deferred("run")
func frame_capture(name:String,inspection:bool,target:Vector3,anchor:Vector3,ray_rows:Array)->bool:
	RenderingServer.render_loop_enabled=true
	for i in 3:
		await process_frame;await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	if im==null or im.get_size()!=Vector2i(1280,720) or root.get_camera_3d()!=cam:return false
	var path:=out.path_join(name+".png")
	if im.save_png(path)!=OK:return false
	var row:Dictionary={"name":name,"inspection_only":inspection,"path":path.get_file(),"sha256":FileAccess.get_sha256(path),"width":im.get_width(),"height":im.get_height(),"camera_position":vec(cam.global_position),"camera_basis":[vec(cam.global_basis.x),vec(cam.global_basis.y),vec(cam.global_basis.z)],"target":vec(target),"anchor":vec(anchor),"fov":cam.fov,"eye_clearance":cam.global_position.y-world.height(cam.global_position.x,cam.global_position.z),"source_active":profile.broad_landforms_active,"anchor_source_delta":profile.broad_landforms_field.correction(anchor.x,anchor.z,profile.lower_brook_active,profile.tributary_active) if profile.broad_landforms_active else 0.,"anchor_actual_ground":profile.collision_height(anchor.x,anchor.z),"actual_ground_rays":ray_rows,"score":game.stage_score,"hits":game.career_hits.hits.size(),"state":game.state,"actual_tire":vec(game.tire.global_position)}
	rows.append(row)
	var f:=FileAccess.open(out.path_join("views.partial.jsonl"),FileAccess.READ_WRITE if FileAccess.file_exists(out.path_join("views.partial.jsonl")) else FileAccess.WRITE)
	if f==null:return false
	f.seek_end();f.store_line(JSON.stringify(row));f.close();RenderingServer.render_loop_enabled=false
	return true
func actual_rays(anchor:Vector2)->Array:
	var result:Array=[]
	for delta:Vector2 in [Vector2.ZERO,Vector2(2,0),Vector2(-2,0),Vector2(0,2),Vector2(0,-2),Vector2(2,2),Vector2(-2,-2)]:
		var q:=anchor+delta;var h:float=profile.collision_height(q.x,q.y)
		var query:=PhysicsRayQueryParameters3D.create(Vector3(q.x,h+8.,q.y),Vector3(q.x,h-4.,q.y),1,[game.tire.get_rid()])
		var hit:=world.get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty() and hit.collider==world.surface:
			result.append({"xz":[q.x,q.y],"actual":[hit.position.x,hit.position.y,hit.position.z],"expected_y":h,"error_m":absf(float(hit.position.y)-h),"normal":[hit.normal.x,hit.normal.y,hit.normal.z]})
	return result
func run()->void:
	var arm:=arg("--broad-arm");var source:=arg("--source-sha");out=arg("--capture-dir")
	if arm not in ["positive","negative"] or source.length()!=40 or out.is_empty() or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus":quit(2);return
	if DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	if FileAccess.file_exists(out.path_join("views.partial.jsonl")):quit(2);return
	RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game)
	for i in 10:await physics_frame
	world=game.world;cam=game.camera;profile=world.regional_profile as IrishRegionalTerrain
	if profile==null or profile.broad_landforms_active!=(arm=="positive") or profile.near_landforms_active or not profile.tributary_active or not profile.bank_landforms_active or not profile.opw_field_relief_active or game.state!="READY" or game.career.selected_id!="child_bike" or game.stage_score!=0:quit(3);return
	var initial:Vector3=game.tire.global_position
	var initial_rays:=actual_rays(Vector2(initial.x,initial.z))
	if initial_rays.is_empty() or not await frame_capture("00-actual-ready",false,initial,initial,initial_rays):quit(4);return
	game.set_process(false);game.set_physics_process(false)
	for layer in game.find_children("*","CanvasLayer",true,false):layer.visible=false
	for spec in VIEWS:
		var eye:Vector2=spec[1];var absolute_y:float=spec[2];var eye_y:float=absolute_y
		if absolute_y<0.:
			if B.guard(eye.x,eye.y,profile.lower_brook_active,profile.tributary_active)!=0.:quit(5);return
			eye_y=world.height(eye.x,eye.y)+float(spec[3])
		var target_xz:Vector2=spec[4];var target:=Vector3(target_xz.x,float(spec[5]),target_xz.y)
		var anchor_xz:Vector2=spec[6];var anchor:=Vector3(anchor_xz.x,world.height(anchor_xz.x,anchor_xz.y),anchor_xz.y)
		world.sync_region(anchor)
		if is_instance_valid(world.regional_upland_landscape):
			world.regional_upland_landscape.sync(anchor,Vector3.ZERO,true)
			if is_instance_valid(world.regional_upland_landscape.ground_ecology):world.regional_upland_landscape.ground_ecology.sync(anchor,true)
		for i in 3:await physics_frame
		cam.global_position=Vector3(eye.x,eye_y,eye.y);cam.look_at(target);cam.fov=float(spec[7])
		if cam.global_position.y-world.height(eye.x,eye.y)<1.5:quit(6);return
		var rays:=actual_rays(anchor_xz)
		if rays.is_empty():quit(7);return
		for ray in rays:
			if float(ray.error_m)>.003:quit(8);return
		if not await frame_capture(String(spec[0]),true,target,anchor,rays):quit(9);return
	var record:Dictionary={"source_sha":source,"arm":arm,"renderer":RenderingServer.get_current_rendering_method(),"display_driver":DisplayServer.get_name(),"broad_active":profile.broad_landforms_active,"near_active":profile.near_landforms_active,"views":rows,"source_receipt":profile.broad_landforms_field.diagnostics() if profile.broad_landforms_active else {},"initial_tire":vec(initial),"final_tire":vec(game.tire.global_position),"score":game.stage_score,"hits":game.career_hits.hits.size()}
	var f:=FileAccess.open(out.path_join("views.json"),FileAccess.WRITE)
	if f==null:quit(2);return
	f.store_string(JSON.stringify(record));f.close();print("IRISH_BROAD_NATIVE_VIEWS ",JSON.stringify(record));quit(0)
