extends SceneTree
## Engine capture. Two genuine READY camera shots plus a deliberately
## staged fixed-world scale illustration next to an actual licensed cow.
## No object scaling, artificial score, nor simulated contact in this fixture.
const R=preload("res://scripts/career_runtime.gd")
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
	print("TIRE SCALE VIEW ",name," size=",image.get_size()," err=",image.save_png(output.path_join(name+".png")))
	RenderingServer.render_loop_enabled=false
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
	if output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	await ticks(5)
	var p:R.Progress=g.career.progress
	p.clean_stars=[3,3,3,3,3,3];p.mastery_stars=[3,3,3,3,3,3]
	p.records["mastery:irish_meadows:quarry_loader"]={"clears":1,"best_stars":2}
	p.records["mastery:irish_meadows:mining_truck"]={"clears":1,"best_stars":3}
	if not g._career_set_stage(0,R.Progress.Mode.MASTERY):quit(3);return
	var cow:DescentTarget
	for animal in g.world.wildlife:
		if animal.kind==3 and animal.has_meta("career_wildlife_foreground"):cow=animal;break
	if not is_instance_valid(cow):quit(4);return
	var delta:Vector3=cow.global_position-g.tire.global_position
	var angle:=rad_to_deg(atan2(delta.z,delta.x))
	g.aim_slider.value=angle
	g._select_tire(0);await ticks(90);await snap("01-child-bike-normal-ready")
	g._select_tire(14);await ticks(90);await snap("02-giant-normal-ready")
	# Capture only: set still subjects beside one another at their original
	# physical dimensions, with equal depth and the identical camera transform.
	# This avoids perspective misleading the comparison of the two tire IDs.
	g.set_process(false);g.set_physics_process(false)
	g.world.process_mode=Node.PROCESS_MODE_DISABLED
	# Separate manually mounted scale camera, not the player chase director.
	for child in g.get_children():
		if child is CanvasLayer:child.hide()
	var anchor:Vector3=cow.global_position
	var x:=anchor.x-3.1
	var z:=anchor.z
	var y:float=g.world.height(x,z)
	var cam:=Camera3D.new();g.add_child(cam)
	cam.fov=43;cam.near=.04;cam.current=true
	var center:=Vector3((x+anchor.x)*.5,maxf(y,anchor.y)+.65,z)
	cam.global_position=center+Vector3(0,2.4,10.5);cam.look_at(center)
	var canvas:=CanvasLayer.new();g.add_child(canvas)
	var caption:=Label.new();canvas.add_child(caption)
	caption.position=Vector2(12,12)
	caption.add_theme_color_override("font_color",Color.WHITE)
	caption.add_theme_color_override("font_outline_color",Color("#202932"))
	caption.add_theme_constant_override("outline_size",4)
	caption.add_theme_font_size_override("font_size",18)
	for i in [0,14]:
		g._select_tire(i)
		var s:Dictionary=g.effective_spec()
		g.tire.global_position=Vector3(x,y+float(s.radius)+.04,z)
		g.tire.rotation=Vector3(0,deg_to_rad(20),0)
		cam.current=true
		caption.text="FIXED WORLD SCALE STUDY · %.3f m / %.2f kg\nAdult cow ≈1.5 m high · same lens and dimensions"%[2.0*float(s.radius),float(s.mass)]
		await ticks(3)
		await snap("03-child-bike-cow-fixed-world" if i==0 else "04-giant-cow-fixed-world")
	quit()
