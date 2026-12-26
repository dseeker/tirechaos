extends SceneTree
## Actual game scene at fixed repeatable inspection cameras in all five yards.
## Run twice with same renderer/resolution and --industrial-reference-art only
## on candidate. No movement, score or geometry edits; HUD hidden for framing.
var lab:Node3D
var output:=""
func _initialize()->void:call_deferred("run")
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
	if output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
	lab=load("res://scenes/tire_lab.tscn").instantiate();root.add_child(lab)
	for i in 30:await physics_frame
	for layer in lab.find_children("*","CanvasLayer",true,false):layer.visible=false
	paused=true
	var sites:=[
		["01-launch-gantry",Vector2(-13,-7),2.0,Vector2(12,1),3.7,64.],
		["02-container-terraces",Vector2(44,-12),2.0,Vector2(55,-19.5),1.5,60.],
		["03-salvage-warehouse",Vector2(94,16),2.6,Vector2(111,28),2.6,62.],
		["04-quarry-transfer",Vector2(168,-9),3.5,Vector2(194,-22),3.1,62.],
		["05-lower-dockyard",Vector2(247,-13),3.2,Vector2(270,-26),2.4,60.],
	]
	for site in sites:
		var p:Vector2=site[1];var l:Vector2=site[3]
		await capture(str(site[0]),Vector3(p.x,lab.arena.surface_height(p.x,p.y)+site[2],p.y),Vector3(l.x,lab.arena.surface_height(l.x,l.y)+site[4],l.y),site[5])
	for target in lab.arena.targets:
		if target.target_kind=="timber pallet":
			var p:Vector3=target.global_position;await capture("06-pallet-close",p+Vector3(-1.7,.95,1.9),p,46.);break
	paused=false;RenderingServer.render_loop_enabled=true;quit()
func capture(label:String,eye:Vector3,look:Vector3,fov:float)->void:
	lab.camera.global_position=eye;lab.camera.look_at(look);lab.camera.fov=fov
	RenderingServer.render_loop_enabled=true;await process_frame;await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image();print("INDUSTRIAL REFERENCE VIEW ",label," art=",lab.arena.reference_art_enabled," eye=",eye," target=",look," save=",image.save_png(output.path_join(label+".png")))
	RenderingServer.render_loop_enabled=false
