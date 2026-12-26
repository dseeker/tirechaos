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
const ContactFixture=preload("res://tests/farm_contact_fixture.gd")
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
	var approach:Dictionary=ContactFixture.choose_section(game,"Wall_32_01",Vector3.BACK)
	if approach.is_empty():quit(1);return
	var wall_id:String=approach.section
	var rec:Dictionary=props.sections[wall_id]
	p=rec.base.global_position
	await snap("02-scanned-dry-stone-wall",p+Vector3(-3.3,1.4,-3.0),p+Vector3(0,0.42,0.7),53)
	if (await ContactFixture.launch_local(game,wall_id,Vector3.BACK,approach)).is_empty():quit(1);return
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
	if (await ContactFixture.launch_local(game,"Fence_00_01",Vector3.BACK)).is_empty():quit(1);return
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
