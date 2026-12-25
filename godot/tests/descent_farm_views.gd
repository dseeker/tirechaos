extends SceneTree
# Native Forward+ detail photography of actual farm geometry and two
# explicitly staged local physical tire contacts. No score injection.
var game:Node3D
var path:=""
func _initialize()->void:call_deferred("run")
func snap(label:String,at:Vector3,focus:Vector3,fov:float)->void:
	game.camera.global_position=at
	game.camera.look_at(focus)
	game.camera.fov=fov
	RenderingServer.render_loop_enabled=true
	for i in 3:
		await process_frame
		await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	print("CAPTURE ",label," ",im.save_png(path.path_join(label+".png")))
	RenderingServer.render_loop_enabled=false
func ticks(n:int)->void:
	for i in n:await physics_frame
func launch_local(id:String,heading:Vector3)->void:
	game.power_slider.value=12
	game.aim_slider.value=rad_to_deg(atan2(heading.z,heading.x))
	game.launch()
	await ticks(3)
	var rec:Dictionary=game.world.farm_props.sections[id]
	var body:StaticBody3D=rec.base if rec.kind=="dry_stone" else rec.breakable
	var p:Vector3=body.global_position-heading*2.6
	p.y=game.world.height(p.x,p.z)+game.effective_spec().radius+0.12
	game.tire.global_position=p
	game.last_position=p
	game.last_x=p.x
	game.tire.linear_velocity=heading*12.0
	game.tire.angular_velocity=Vector3.UP.cross(heading)*12.0/game.effective_spec().radius
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):path=arg.trim_prefix("--capture-dir=")
	if DisplayServer.get_name()=="headless" or path.is_empty():quit(2);return
	DirAccess.make_dir_recursive_absolute(path)
	RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	await ticks(5)
	game.set_process(false)
	var props:IrishFarmProps=game.world.farm_props
	var shelter:Node3D=props.get_node("FarmShelter_00")
	var p:=shelter.global_position
	await snap("01-Irish-weathered-farm-shelter",p+Vector3(-4.8,1.8,5.7),p+Vector3(0,1.4,0),58)
	var rec:Dictionary=props.sections["Wall_32_01"]
	p=rec.base.global_position
	await snap("02-scanned-dry-stone-wall",p+Vector3(-3.3,1.4,-3.0),p+Vector3(0,0.42,0.7),53)
	await launch_local("Wall_32_01",Vector3.RIGHT)
	for i in 650:
		await physics_frame
		if rec.released:break
	if not rec.released:
		print("FAIL wall not hit")
		quit(1)
		return
	await ticks(170)
	game._update_hud()
	await snap("03-real-dry-stone-release",p+Vector3(-2.2,1.6,3.0),p+Vector3(0.35,0.44,0),47)
	# Reset Ireland and inspect an actual local fence impact.
	game.load_stage(0,true)
	await ticks(5)
	props=game.world.farm_props
	rec=props.sections["Fence_00_01"]
	p=rec.breakable.global_position
	await launch_local("Fence_00_01",Vector3.BACK)
	for i in 650:
		await physics_frame
		if rec.released:break
	if not rec.released:
		print("FAIL rail not hit")
		quit(1)
		return
	await ticks(90)
	game._update_hud()
	await snap("04-real-weathered-timber-break",p+Vector3(-2.4,1.5,-2.5),p+Vector3(0,0.75,0.5),48)
	print("NATIVE FARM CONTACTS PASSED")
	quit()
