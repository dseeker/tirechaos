extends SceneTree
## Actual rendered adult-bicycle contact; staged eligibility and approach only.
## Regular game camera, true solver collision, original scene/HUD.
const Runtime=preload("res://scripts/career_runtime.gd")
var game:Node3D
var output:=""
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func snap(name:String)->void:
	RenderingServer.render_loop_enabled=true
	await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	print("CARTON VIEW ",name," size=",image.get_size()," err=",image.save_png(output.path_join(name+".png")))

func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
	if output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	game=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game);await ticks(6)
	game.career.read_only=true
	for i in 6:
		game.career.progress.clean_stars[i]=3
		game.career.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	if not game._career_set_stage(1,Runtime.Progress.Mode.CAREER):quit(3);return
	game._select_tire(6)
	await ticks(6)
	game.slow_enabled=false;game.aim_slider.value=0.0;game.power_slider.value=game.power_slider.max_value
	game.launch();await ticks(2)
	var rows:Array=[]
	var samples:Dictionary={}
	for i in 120:
		await process_frame
		var body:RigidBody3D=game.tire
		rows.append({"pos":str(body.global_position),"vel":str(body.linear_velocity),"spin":str(body.angular_velocity),"cam":str(game.camera.global_transform),"score":game.stage_score,"state":game.state})
		if i in [35,89]:
			var id:String="B1-SITE-00" if i==35 else "B1-SITE-06"
			var t:DescentTarget=game.world.targets.get_node_or_null(id)
			if not is_instance_valid(t) or not is_instance_valid(t.light_body):quit(4);return
			samples[id]={"material":inspect_carton(t.light_body),"body_position":str(t.light_body.global_position),"projected":str(game.camera.unproject_position(t.light_body.global_position))}
			await snap("cruise-%02d"%i)
	var file:=FileAccess.open(output.path_join("cruise.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"rows":rows,"targets":samples}));file.close()
	quit()
func inspect_carton(body:CareerLightCarton)->Dictionary:
	var meshes:Array=[]
	for m in body.find_children("*","MeshInstance3D",true,false):
		var mat:Material=m.material_override
		var shader:bool=mat is ShaderMaterial
		var entry:Dictionary={"name":str(m.name),"size":str(m.mesh.get_aabb().size),"position":str(m.position),"kind":m.mesh.get_class(),"shader":shader}
		if shader:
			entry["maps"]=[mat.get_shader_parameter("paper_color")!=null,mat.get_shader_parameter("paper_normal")!=null,mat.get_shader_parameter("paper_roughness")!=null,mat.get_shader_parameter("print_ink")!=null]
		meshes.append(entry)
	return {"mass":body.mass,"inertia":str(body.inertia),"collision_size":str((body.get_child(0).shape as BoxShape3D).size),"meshes":meshes}
