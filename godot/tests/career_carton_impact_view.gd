extends SceneTree
## Actual rendered adult-bicycle or motorcycle contact; staged eligibility and approach only.
## Regular game camera, true solver collision, original scene/HUD.
const Runtime=preload("res://scripts/career_runtime.gd")
var game:Node3D
var output:=""
var index:=1
var headless_fixture:=false
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func snap(name:String)->void:
	if headless_fixture:return
	RenderingServer.render_loop_enabled=true
	await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	print("CARTON VIEW ",name," size=",image.get_size()," err=",image.save_png(output.path_join(name+".png")))
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
		if arg=="--motorcycle":index=3
		if arg=="--headless-fixture":headless_fixture=true
	if DisplayServer.get_name()=="headless" and not headless_fixture:quit(2);return
	if not headless_fixture:
		if output.is_empty():quit(2);return
		DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game)
	await ticks(6)
	if index==3:
		var progress:Runtime.Progress=game.career.progress
		progress.clean_stars=[3,3,3,3,3,3]
		progress.mastery_stars=[3,3,3,3,3,3]
		game._career_set_stage(0,Runtime.Progress.Mode.MASTERY)
	else:
		game.career.progress.clean_stars[0]=1
		game.career.progress.clean_scores[0]=1100
		game._career_set_stage(0,Runtime.Progress.Mode.CAREER)
	game._select_tire(index)
	if game.career.selected_id!=Runtime.Progress.TIRE_IDS[index]:quit(5);return
	await ticks(5)
	var target:DescentTarget=game.world.targets.get_node_or_null("B0-LIGHT-01")
	if not is_instance_valid(target):quit(3);return
	var pos:=target.light_body.global_position
	var heading:=deg_to_rad(15)
	var forward:=Vector3(cos(heading),0,sin(heading))
	game.aim_slider.value=15
	game.power_slider.value=11
	game.launch()
	await ticks(2)
	var spec:Dictionary=game.effective_spec()
	var p:=pos-forward*1.35
	p.y=CareerLaunchProfile.seated_y(game.world,p.x,p.z,spec,heading)
	game.tire.global_position=p
	game.tire.rotation=Vector3(0,-heading,0)
	game.tire.linear_velocity=forward.slide(game.world.normal_at(p.x,p.z)).normalized()*11
	game.tire.angular_velocity=game.tire.global_basis.z*(-CareerLaunchProfile.launch_spin(11,spec.radius))
	game.pre_contact_speed=11
	game.pre_contact_dir=game.tire.linear_velocity.normalized()
	await snap("01-approach")
	for i in 200:
		await physics_frame
		if target.broken:break
	if not target.broken:quit(4);return
	print("CARTON VIEW CONTACT ",JSON.stringify(game.last_career_prop_impact))
	for i in 12:await process_frame
	await snap("02-actual-impact-burst")
	for i in 28:await process_frame
	await snap("03-ejecta-and-tire")
	for i in 50:await process_frame
	await snap("04-continuation")
	quit()
