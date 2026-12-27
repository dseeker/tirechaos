extends SceneTree
# Actual Free Explore scene and authoritative legal placement routine,
# same public source route tested in exported Web. No body movement or
# event injection. Fixed native renderer throughout both arms.
var game:Node3D
var output:=""
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func snap(name:String)->void:
	await process_frame
	await RenderingServer.frame_post_draw
	var rc:=root.get_texture().get_image().save_png(output.path_join(name+".png"))
	if rc!=OK:quit(3)
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
	if output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	game=load("res://scenes/descent_explore.tscn").instantiate();root.add_child(game);await ticks(6)
	game.explore_switch_stage(1);await ticks(6)
	var target:DescentTarget=game.world.targets.get_node_or_null("B1-SITE-00")
	if not is_instance_valid(target) or not is_instance_valid(target.light_body):quit(4);return
	var result:Dictionary=await game.explore_place(Vector2(-2.,-5.),"suv")
	if not result.get("ok",false):print("FAIL actual legal placement ",result);quit(5);return
	if is_instance_valid(game.exploration_panel):game.exploration_panel.hide()
	game.slow_enabled=false;game.aim_slider.value=0.;game.power_slider.value=game.power_slider.max_value
	await ticks(6)
	var proof:Dictionary={"before":inspect_carton(target.light_body),"body_position":str(target.light_body.global_position)}
	await snap("01-approach")
	game.launch()
	for i in 150:
		await physics_frame
		if target.broken:break
	if not target.broken:quit(6);return
	proof["impact"]=game.last_career_prop_impact.duplicate(true)
	print("CARTON VIEW CONTACT ",JSON.stringify(proof.impact))
	await snap("02-actual-impact-burst")
	await ticks(18);await snap("03-ejecta-and-tire")
	await ticks(36);await snap("04-continuation")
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
