extends SceneTree
# Real native renderer capture of actual staged hazard contact. Camera is
# deliberately framed near the existing river to expose VFX for inspection.
var game:Node3D
var out:=""
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func snap(name:String,at:Vector3)->void:
	game.paused=true
	game.camera.position=at+Vector3(-3.3,1.9,-3.0)
	game.camera.look_at(at+Vector3(1,.30,0))
	game.camera.fov=52.0
	for i in 3:await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	print("CALDERA CAPTURE ",name," heat=",game.heat," char=",game.world.caldera_vfx.char_damage," particles=",game.world.caldera_vfx.particles.size())
	img.save_png(out.path_join(name+".png"))
	game.paused=false
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if out.is_empty():quit(2);return
	DirAccess.make_dir_recursive_absolute(out)
	game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	game.practice_mode=true
	await ticks(3)
	if game.biome!=3:game.load_stage(3,true)
	await ticks(4)
	game.launch()
	await ticks(2)
	var x:=42.0
	var z:=8.0+2.0*sin(x*.14)
	game.tire.position=Vector3(x,game.world.height(x,z)+.42,z)
	game.tire.linear_velocity=Vector3.ZERO
	game.tire.angular_velocity=Vector3.ZERO
	await ticks(3)
	await snap("01-live-lava",game.tire.position)
	await ticks(38)
	await snap("02-thermal-contact",game.tire.position)
	for i in 200:
		if game.state=="RESULTS":break
		await physics_frame
	await snap("03-overheated",game.tire.position)
	quit()
