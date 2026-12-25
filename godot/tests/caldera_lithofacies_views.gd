extends SceneTree
## Actual native same-camera environment inspection. This is not a played
## tire trajectory; it samples geographic regions in the live READY scene.
var g:Node3D
var output:=""
var mats:Array[ShaderMaterial]=[]
var sky:Sky
var old_sky:Material
var new_sky:Material
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func set_candidate(enable:bool)->void:
	for m in mats:m.set_shader_parameter("caldera_lithofacies",enable)
	sky.sky_material=new_sky if enable else old_sky
func snap(name:String,at:Vector3,target:Vector3,candidate:bool)->void:
	set_candidate(candidate)
	g.camera.global_position=at;g.camera.look_at(target);g.camera.fov=65.
	RenderingServer.render_loop_enabled=true
	for i in 4:await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	var label:=name+("-after" if candidate else "-before")
	var rc:=image.save_png(output.path_join(label+".png"))
	print("LITHOFACIES_NATIVE ",label," save=",rc," camera=",at," target=",target," actual READY tire=",g.tire.global_position," size=",image.get_size()," draw_calls=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	RenderingServer.render_loop_enabled=false
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
	if output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(4)
	for i in 3:g.career.progress.clean_stars[i]=2
	if not g._career_set_stage(3,CareerProgress.Mode.CAREER):quit(3);return
	await ticks(4);g._select_tire(5);g.set_process(false);g.set_physics_process(false)
	g.camera.set_process(false);g.camera.set_physics_process(false);g.camera.make_current()
	for canvas in g.find_children("*","CanvasLayer",true,false):canvas.visible=false
	var world:MountainWorld=g.world;var profile:=world.regional_profile as CalderaErodedRegion
	if profile==null or not CalderaLithofacies.active(profile) or not world.ground_material.get_shader_parameter("caldera_lithofacies"):quit(3);return
	var unique:Dictionary={world.ground_material.get_instance_id():world.ground_material}
	for mesh in world.find_children("*","MeshInstance3D",true,false):
		var m:Material=mesh.material_override
		if m is ShaderMaterial and m.shader==world.ground_material.shader:unique[m.get_instance_id()]=m
	for m:ShaderMaterial in unique.values():mats.append(m)
	sky=world.env.sky;new_sky=sky.sky_material
	var pano:=PanoramaSkyMaterial.new();pano.panorama=load(CalderaAtmosphere.SOURCE_SKY);old_sky=pano
	print("NATIVE_ART_SOURCE renderer=",RenderingServer.get_current_rendering_method()," materials=",mats.size()," corrected_sky=",new_sky," original_physical_units=",ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units")," state=",g.state)
	var sites:Array[Vector2]=[CalderaRadialRegion.START_RIM]
	# One preselected probe in each geographic catchment, increasing altitude range.
	for spec in [Vector2i(250,0),Vector2i(500,1),Vector2i(720,2),Vector2i(940,3),Vector2i(1160,4),Vector2i(1380,5),Vector2i(1600,6),Vector2i(1820,7)]:sites.append(profile.route_point(spec.x,spec.y,28.0))
	for i in sites.size():
		var p:=sites[i];var target:=Vector3(p.x,profile.collision_height(p.x,p.y),p.y)
		world.sync_region(target)
		var radial:Vector2=(p-CalderaRadialRegion.CRATER).normalized()
		var side:=Vector2(-.83,.56) if i==0 else radial.orthogonal()
		var eye:=target+Vector3(side.x*20,24,side.y*20)
		eye.y=maxf(eye.y,profile.height(eye.x,eye.z)+14.)
		var look_p:=p+radial*78.
		if i==0:look_p=Vector2(45,0) # existing lava crater, actual vent and geological units
		var look:=Vector3(look_p.x,profile.height(look_p.x,look_p.y)+7.,look_p.y)
		await snap("%02d-band-sector"%i,eye,look,false)
		await snap("%02d-band-sector"%i,eye,look,true)
	set_candidate(true);quit()
