extends SceneTree
## Actual native same-camera environment inspection of every compass sector.
## Sites are selected from existing physical SDF before seeing any imagery.
## The actual tire remains at READY; these are not claimed as gameplay routes.
var g:Node3D
var output:=""
var mats:Array[ShaderMaterial]=[]
var refinement_ab:=false
var ropy_ab:=false
var radiance_ab:=false
var geometry_ab:=false
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func set_art(enable:bool,t:float)->void:
	if geometry_ab:
		var geo:CalderaLavaGeometry=g.world.caldera_lava_geometry;geo.visible=enable;geo.clock=t;geo.material.set_shader_parameter("lava_clock",t)
		geo.bubble_timer=0.;geo.step(0.)
	for m in mats:
		m.set_shader_parameter("caldera_lava_art",true if refinement_ab or ropy_ab or radiance_ab or geometry_ab else enable)
		m.set_shader_parameter("caldera_lava_refined",true if ropy_ab or radiance_ab or geometry_ab else (enable if refinement_ab else false))
		m.set_shader_parameter("caldera_lava_ropy",true if radiance_ab or geometry_ab else (enable if ropy_ab else false))
		m.set_shader_parameter("caldera_lava_radiance",true if geometry_ab else (enable if radiance_ab else false))
		m.set_shader_parameter("wind_clock",t)
func snap(name:String,at:Vector3,target:Vector3,candidate:bool,t:=8.0)->void:
	set_art(candidate,t)
	g.camera.global_position=at;g.camera.look_at(target);g.camera.fov=65.
	RenderingServer.render_loop_enabled=true
	for i in 3:await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	var rc:=image.save_png(output.path_join(name+".png"))
	print("LAVA_ART_NATIVE ",name," save=",rc," camera=",at," target=",target," clock=",t," actual READY tire=",g.tire.global_position," size=",image.get_size()," draw_calls=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	RenderingServer.render_loop_enabled=false
func ring_site(profile:CalderaErodedRegion,sector:int)->Vector2:
	var center:=TAU*sector/8.;var best:=Vector2.INF;var error:=INF
	for offset in range(-20,21):
		var a:=center+deg_to_rad(float(offset));
		for j in 3:
			var radius:float=CalderaRadialRegion.FISSURE_R[j]+27.*sin(a*3.+j*1.2)+12.*sin(a*7.+j*.4)
			var p:=CalderaRadialRegion.CRATER+Vector2.from_angle(a)*radius
			if profile.lava_signed_distance(p.x,p.y)>=0.:continue
			var e:=absf(float(offset))+(0.0 if j==sector%3 else .20)
			if e<error:best=p;error=e
	return best
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg=="--refinement-ab":refinement_ab=true
		if arg=="--ropy-ab":ropy_ab=true
		if arg=="--radiance-ab":radiance_ab=true
		if arg=="--geometry-ab":geometry_ab=true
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
	if profile==null or not CalderaLavaArt.active(profile) or not world.ground_material.get_shader_parameter("caldera_lava_art"):quit(3);return
	var unique:Dictionary={world.ground_material.get_instance_id():world.ground_material}
	for mesh in world.find_children("*","MeshInstance3D",true,false):
		var m:Material=mesh.material_override
		if m is ShaderMaterial and m.shader==world.ground_material.shader:unique[m.get_instance_id()]=m
	for m:ShaderMaterial in unique.values():mats.append(m)
	print("NATIVE_LAVA_SOURCE renderer=",RenderingServer.get_current_rendering_method()," materials=",mats.size()," physical_units=",ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units")," state=",g.state)
	var sites:Array[Vector2]=[Vector2(50,0)]
	for sector in 8:
		var p:=ring_site(profile,sector)
		if not p.is_finite():quit(4);return
		sites.append(p)
	if geometry_ab:sites.append(Vector2(-680,350))
	for i in sites.size():
		if (refinement_ab or ((ropy_ab or radiance_ab or geometry_ab) and "--ropy-compact" in OS.get_cmdline_user_args())) and i not in ([0,1,4,8,9] if geometry_ab else [0,1,4,8]):continue
		var p:=sites[i];var target:=Vector3(p.x,profile.collision_height(p.x,p.y),p.y)
		world.sync_region(target)
		if geometry_ab:
			world.caldera_lava_geometry.drain_pending()
			world.caldera_lava_geometry.set_subject(g.tire.global_position, float(g.effective_spec().radius), float(g.effective_spec().width))
		await ticks(2)
		var dir:=CalderaLavaArt.direction(p);var side:=dir.orthogonal()
		var eye:=target+Vector3(side.x*(12.0 if i==0 else 4.7),10.0 if i==0 else 5.2,side.y*(12.0 if i==0 else 4.7))
		eye.y=maxf(eye.y,profile.collision_height(eye.x,eye.z)+4.2)
		var look_p:=p+dir*(9.0 if i==0 else 3.8)
		var look:=Vector3(look_p.x,profile.collision_height(look_p.x,look_p.y)+.4,look_p.y)
		print("LAVA_SURVEY_SITE ",i," p=",p," sdf=",profile.lava_signed_distance(p.x,p.y))
		await snap("%02d-before"%i,eye,look,false)
		await snap("%02d-after"%i,eye,look,true)
		if i==0:await snap("%02d-after-motion"%i,eye,look,true,14.0)
		if (radiance_ab or geometry_ab) and i in [0,4]:
			var far_eye:=target+Vector3(side.x*32.,28.,side.y*32.)
			far_eye.y=maxf(far_eye.y,profile.collision_height(far_eye.x,far_eye.z)+8.)
			await snap("%02d-far-before"%i,far_eye,look,false)
			await snap("%02d-far-after"%i,far_eye,look,true)

	if geometry_ab:
		# Additional actual low grazing crater view: reveal real centimetre
		# relief and rounded crust geometry, not a synthetic isolated fixture.
		var p:=CalderaRadialRegion.CRATER+Vector2(-7,1)
		var focus:=Vector3(p.x,profile.collision_height(p.x,p.y)+.11,p.y)
		world.sync_region(focus);world.caldera_lava_geometry.drain_pending();await ticks(2)
		var eye:=focus+Vector3(-3.3,1.4,-3.1)
		eye.y=maxf(eye.y,profile.collision_height(eye.x,eye.z)+1.4)
		await snap("grazing-before",eye,focus,false)
		await snap("grazing-after",eye,focus,true)
		var geo:CalderaLavaGeometry=world.caldera_lava_geometry
		var mm:=geo.bubble_node.multimesh;var good:=true
		for i in mm.visible_instance_count:good=good and mm.get_instance_transform(i).origin.distance_to(geo.bubble_positions[i])<.001
		print("NATIVE_LAVA_GEOMETRY_BUBBLES count=",mm.visible_instance_count," actual_gpu_transform_parity=",good)
	set_art(true,8.0);quit()
