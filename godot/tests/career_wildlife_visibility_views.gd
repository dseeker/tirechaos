extends SceneTree
## Actual game launch camera, no custom camera pose, no staged targets/score.
## Render-loop throttled between screenshots for software renderer memory.
var g:Node3D
var output:=""
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func snap(name:String)->void:
	RenderingServer.render_loop_enabled=true
	await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	print("WILDLIFE VIEW ",name," size=",image.get_size()," err=",image.save_png(output.path_join(name+".png")))
	RenderingServer.render_loop_enabled=false
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
	if output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	await ticks(50)
	await snap("01-actual-irish-default-wildlife")
	g.aim_slider.value=-32.0
	await ticks(75)
	await snap("02-actual-left-heading-livestock")
	g.aim_slider.value=32.0
	await ticks(75)
	await snap("03-actual-right-heading-woodland-and-sheep")
	quit()
