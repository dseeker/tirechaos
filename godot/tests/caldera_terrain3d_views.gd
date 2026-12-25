extends SceneTree
# Real instantiated game before/after same camera transform. Actual rugged
# terrain, collision, lava animation, props, lighting; only renderer toggles.
var g:Node3D
var out:=""
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func snap(name:String,at:Vector3,target:Vector3,fov:float)->void:
	g.set_process(false);g.set_physics_process(false)
	g.camera.position=at;g.camera.look_at(target);g.camera.fov=fov
	if is_instance_valid(g.world.caldera_clipmap):g.world.caldera_clipmap.set_camera(g.camera)
	RenderingServer.render_loop_enabled=true
	for i in 3:await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	print("CALDERA CLIPMAP CAPTURE ",name," save=",im.save_png(out.path_join(name+".png"))," subject=",g.tire.position," camera=",at)
	RenderingServer.render_loop_enabled=false
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if out.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(4)
	for i in 6:g.career.progress.clean_stars[i]=2 if i<3 else 0
	if not g._career_set_stage(3,CareerProgress.Mode.CAREER):quit(2);return
	await ticks(4);g._select_tire(5);g.slow_enabled=false
	# Scenic comparison isolates terrain; it is an actual game camera view,
	# not an artist rendering. Same UI/lens visibility in both images.
	for child in g.get_children():
		if child is CanvasLayer:child.visible=false
	print("AUDIT actual physical light units=",ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units")," atmosphere=",is_instance_valid(g.world.get("caldera_atmosphere")))
	var center:Vector3=g.tire.position
	var at:=center+Vector3(-65,75,95)
	var target:=Vector3(50.0,center.y-55.0,0)
	var vista:=center+Vector3(-45,145,55)
	var distal:=Vector3(1100,g.world.height(1100,-820)+65,-820)
	await snap("01-existing-rugged-crater",at,target,58.)
	await snap("02-existing-rugged-downhill",vista,distal,65.)
	var bridge:=CalderaTerrain3DBridge.new();g.world.add_child(bridge)
	if not bridge.configure(g.world.regional_profile,g.world.ground_material):
		print("CLIPMAP FAILED ",bridge.status);quit(2);return
	g.world.caldera_clipmap=bridge
	print("ACTUAL CLIPMAP ",bridge.snapshot())
	await snap("03-clipmap-rugged-crater",at,target,58.)
	await snap("04-clipmap-rugged-downhill",vista,distal,65.)
	quit()
