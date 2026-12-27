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
	RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game)
	await ticks(6)
	game.career.read_only=true
	game.career.progress.clean_stars[0]=1
	game.career.progress.clean_scores[0]=1100
	game._career_set_stage(0,Runtime.Progress.Mode.CAREER)
	game._select_tire(1)
	await ticks(5)
	var target:DescentTarget=game.world.targets.get_node_or_null("B0-LIGHT-01")
	if not is_instance_valid(target) or not is_instance_valid(target.light_body):
		for obj in game.world.targets.get_children():
			if is_instance_valid(obj.light_body):target=obj;break
	if not is_instance_valid(target) or not is_instance_valid(target.light_body):quit(3);return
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
	var proof:Dictionary={"before":inspect_carton(target.light_body),"body_position":str(target.light_body.global_position)}
	for i in 200:
		await physics_frame
		if target.broken:break
	if not target.broken:quit(4);return
	proof["impact"]=game.last_career_prop_impact.duplicate(true)
	print("CARTON VIEW CONTACT ",JSON.stringify(game.last_career_prop_impact))
	for i in 12:await process_frame
	await snap("02-actual-impact-burst")
	for i in 28:await process_frame
	await snap("03-ejecta-and-tire")
	for i in 50:await process_frame
	await snap("04-continuation")
	proof["score"]=game.stage_score
	var file:=FileAccess.open(output.path_join("contact.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(proof));file.close()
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
