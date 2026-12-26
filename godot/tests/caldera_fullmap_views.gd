extends SceneTree
## Native art survey: exact same site/camera and actual world in both modes.
## Player stays at legal READY launch. Camera survey deliberately activates
## normal streamed detail at the selected site; never claims a gameplay route.
var g:Node3D
var output:=""
var old_source:=""
var materials:Array[Dictionary]=[]
var reference_shader:Shader
var current_shader:Shader
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func set_reference(enabled:bool)->void:
	for row in materials:
		var mat:ShaderMaterial=row.material
		mat.shader=reference_shader if enabled else current_shader
		for u in mat.shader.get_shader_uniform_list():
			if row.parameters.has(u.name):mat.set_shader_parameter(u.name,row.parameters[u.name])
func snap(name:String,at:Vector3,target:Vector3,reference:bool)->void:
	set_reference(reference)
	g.camera.global_position=at;g.camera.look_at(target);g.camera.fov=65.
	RenderingServer.render_loop_enabled=true
	for i in 2:await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image();var label:=name+("-before" if reference else "-after")
	var rc:=im.save_png(output.path_join(label+".png"))
	print("FULLMAP NATIVE ",label," save=",rc," camera=",at," target=",target," actual READY tire=",g.tire.global_position," size=",im.get_size()," draw_calls=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	RenderingServer.render_loop_enabled=false
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--baseline-shader="):old_source=arg.trim_prefix("--baseline-shader=")
	if output.is_empty() or old_source.is_empty() or not FileAccess.file_exists(old_source) or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(4)
	for i in 3:g.career.progress.clean_stars[i]=2
	if not g._career_set_stage(3,CareerProgress.Mode.CAREER):quit(3);return
	await ticks(4);g._select_tire(5);g.set_process(false);g.set_physics_process(false)
	g.camera.set_process(false);g.camera.set_physics_process(false);g.camera.make_current()
	for layer in g.find_children("*","CanvasLayer",true,false):layer.visible=false
	var world:MountainWorld=g.world;var profile:=world.regional_profile as CalderaRadialRegion
	if profile==null or not profile.rugged_geology:quit(3);return
	current_shader=world.ground_material.shader;reference_shader=Shader.new();reference_shader.code=FileAccess.get_file_as_string(old_source)
	var unique:Dictionary={world.ground_material.get_instance_id():world.ground_material}
	for mesh in world.find_children("*","MeshInstance3D",true,false):
		var m:Material=mesh.material_override
		if m is ShaderMaterial and m.shader==current_shader:unique[m.get_instance_id()]=m
	for m:ShaderMaterial in unique.values():
		var params:Dictionary={}
		for u in current_shader.get_shader_uniform_list():params[u.name]=m.get_shader_parameter(u.name)
		materials.append({"material":m,"parameters":params})
	var sites:Array[Vector2]=[Vector2(-12,0)]
	# Fixed, disjoint map survey sectors, selected before seeing their rendered
	# appearance. No tuning to a picturesque frame or tire route outcome.
	for spec in [Vector2i(250,0),Vector2i(500,1),Vector2i(720,2),Vector2i(940,3),Vector2i(1160,4),Vector2i(1380,5),Vector2i(1600,6),Vector2i(1820,7)]:
		sites.append(profile.route_point(spec.x,spec.y,28.0))
	for i in sites.size():
		var p:=sites[i];var target:=Vector3(p.x,profile.collision_height(p.x,p.y),p.y)
		world.sync_region(target)
		if is_instance_valid(world.caldera_biome_scatter):
			for k in 45:
				world.caldera_biome_scatter.sync_at(target)
				if world.caldera_biome_scatter.pending<=0:break
		var side:=Vector2(-.83,.56) if i==0 else (p-CalderaRadialRegion.CRATER).normalized().orthogonal()
		var eye:=target+Vector3(side.x*20,12,side.y*20)
		eye.y=maxf(eye.y,profile.height(eye.x,eye.z)+6.)
		var down:=(p-CalderaRadialRegion.CRATER).normalized()
		var look_p:=p+down*75.
		var look:=Vector3(look_p.x,profile.height(look_p.x,look_p.y)+4.,look_p.y)
		await snap("%02d-band-sector"%i,eye,look,true)
		await snap("%02d-band-sector"%i,eye,look,false)
	set_reference(false);quit()
