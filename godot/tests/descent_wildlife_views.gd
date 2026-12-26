extends SceneTree
# Native staged approach. We position the tire once, then the actual collision
# and ragdoll solver generate the depicted reaction.
var game: Node3D
var capture_dir: String
var ragdoll_only:=false
func _initialize() -> void: call_deferred("run")
func ticks(n: int) -> void:
	for i in n: await physics_frame
func snap(label: String,position:Vector3,focus:Vector3) -> void:
	game.camera.global_position=position
	game.camera.look_at(focus)
	game.camera.fov=47
	RenderingServer.render_loop_enabled=true
	for i in 2:
		await process_frame
		await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	print("CAPTURE ",label," ",im.save_png(capture_dir.path_join(label+".png")))
	RenderingServer.render_loop_enabled=false
func run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="): capture_dir=a.trim_prefix("--capture-dir=")
		if a=="--ragdoll-only": ragdoll_only=true
	if capture_dir.is_empty() or DisplayServer.get_name()=="headless": quit(2);return
	DirAccess.make_dir_recursive_absolute(capture_dir)
	RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	await ticks(6)
	game.set_process(false)
	var cow: DescentTarget
	for target in game.world.wildlife:
		if target.kind==3:
			cow=target
			break
	if not is_instance_valid(cow): quit(1);return
	var p:Vector3=cow.global_position
	if not ragdoll_only: await snap("01-grounded-dairy-cow",p+cow.global_basis.z*2.7+cow.global_basis.x*3.2+Vector3.UP*0.9,p+Vector3.UP*0.21)
	game.power_slider.value=8
	game.launch()
	await ticks(3)
	var dir:=Vector3(1,0,0)
	var pos:Vector3=cow.global_position-dir*2.7
	pos.y=game.world.height(pos.x,pos.z)+0.49
	game.tire.global_position=pos
	game.tire.linear_velocity=dir*14.0
	game.tire.angular_velocity=Vector3(0,0,-28)
	for i in 60:
		await ticks(1)
		if cow.broken: break
	if not cow.broken or not is_instance_valid(cow.ragdoll): quit(1);return
	# Physics advances 0.4 s, then freeze for an exact frame.
	await ticks(48)
	p=cow.ragdoll.center_world()
	game._update_hud()
	game._toggle_pause()
	await snap("02-physical-knockdown",p+Vector3(-2.2,1.9,3.8),p)
	if ragdoll_only: quit();return
	game._toggle_pause()
	for i in 1000:
		if is_instance_valid(cow.inert_body):break
		await ticks(1)
	if not cow.knocked_down or not is_instance_valid(cow.inert_body):quit(1);return
	p=cow.global_position
	await snap("03-persistent-fallen-cow",p+cow.global_basis.z*2.7+cow.global_basis.x*3.2+Vector3.UP*0.9,p+Vector3.UP*0.21)
	quit()
