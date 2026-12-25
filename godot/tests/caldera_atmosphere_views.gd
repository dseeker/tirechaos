extends SceneTree
## Matched actual radial level, identical camera transforms/tire. Separate
## baseline/new processes; no fake topology, screenshots qualify renderer.
var g:Node3D
var output:=""
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func snap(label:String,at:Vector3,focus:Vector3,fov:float)->void:
	g.set_process(false);g.set_physics_process(false)
	at.y=maxf(at.y,g.world.height(at.x,at.z)+1.2)
	g.camera.position=at;g.camera.look_at(focus);g.camera.fov=fov
	if is_instance_valid(g.world.caldera_atmosphere):g.world.caldera_atmosphere.set_process(false)
	RenderingServer.render_loop_enabled=true
	var wall:Array[float]=[]
	for i in 3:
		var start:=Time.get_ticks_usec()
		await process_frame;await RenderingServer.frame_post_draw
		wall.append((Time.get_ticks_usec()-start)/1000.)
	var image:=root.get_texture().get_image()
	print("CALDERA ATMOSPHERE VIEW ",label," save=",image.save_png(output.path_join(label+".png"))," renderer=",RenderingServer.get_current_rendering_method()," eye=",LabTrace.vec(at)," focus=",LabTrace.vec(focus)," fov=",fov," wall_ms=",wall)
	RenderingServer.render_loop_enabled=false
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
	if output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(4)
	for i in 6:g.career.progress.clean_stars[i]=2 if i<3 else 0
	if not g._career_set_stage(3,CareerProgress.Mode.CAREER):quit(3);return
	await ticks(4);g._select_tire(5);await ticks(4)
	for child in g.get_children():
		if child is CanvasLayer:child.hide()
	var start:Vector3=g.tire.position
	var p:Vector3=Vector3(50.0,start.y+5.0,0.0)
	await snap("02-after-crater-wide",start+Vector3(-65,75,95),p,58.0)
	await snap("04-after-tire-rim-close",start+Vector3(-2.8,2.1,2.8),start+Vector3(12,-1.0,0),58.0)
	if "--horizon-diagnostic" in OS.get_cmdline_user_args():
		var env:Environment=g.world.env
		var base:float=env.fog_light_energy
		print("FOG STATE density=",env.fog_density," color=",env.fog_light_color," energy=",base," tonemap=",env.tonemap_mode)
		env.fog_light_energy=.36
		await snap("05-dimmed-fog-wide",start+Vector3(-65,75,95),p,58.0)
		var base_color:=env.fog_light_color
		env.fog_light_energy=.55;env.fog_light_color=Color("#576173")
		await snap("07-horizon-match-wide",start+Vector3(-65,75,95),p,58.0)
		env.fog_light_energy=base;env.fog_light_color=base_color;env.fog_enabled=false
		await snap("06-no-fog-wide",start+Vector3(-65,75,95),p,58.0)
		env.fog_enabled=true
	if "--matched-baseline" in OS.get_cmdline_user_args():
		_restore_old_visuals()
		await snap("01-before-crater-wide",start+Vector3(-65,75,95),p,58.0)
		await snap("03-before-tire-rim-close",start+Vector3(-2.8,2.1,2.8),start+Vector3(12,-1.0,0),58.0)
	quit()
func _restore_old_visuals()->void:
	# Capture fixture only: restore exact original visual lighting and old
	# raw outside-map scenic calculation, without modifying any collision
	# or physical terrain. Same actual camera and target positions.
	var w:MountainWorld=g.world
	if is_instance_valid(w.caldera_atmosphere):w.caldera_atmosphere.hide()
	var env:Environment=w.env
	var sun:DirectionalLight3D
	for c in w.get_children():
		if c is DirectionalLight3D:sun=c;break
	var compat:=RenderingServer.get_current_rendering_method()=="gl_compatibility"
	var old_photo:Texture2D=load("res://assets/skies/table_mountain_1_puresky.hdr")
	if compat:
		var pano:=PanoramaSkyMaterial.new();pano.panorama=old_photo;env.sky.sky_material=pano
		env.background_intensity=1.0;env.background_energy_multiplier=.82;env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#cc7850").lerp(Color.WHITE,.45);env.ambient_light_energy=.53;env.ambient_light_sky_contribution=.15;env.tonemap_mode=Environment.TONE_MAPPER_FILMIC;env.tonemap_exposure=1.05
		sun.light_color=Color("#ffd2ad");sun.light_energy=1.45
	else:
		var mat:=ShaderMaterial.new();mat.shader=preload("res://shaders/outdoor_sky.gdshader");mat.set_shader_parameter("panorama",old_photo);env.sky.sky_material=mat
		env.background_intensity=8500.0;env.background_energy_multiplier=1.;env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY;env.ambient_light_sky_contribution=1.;env.ambient_light_energy=.82;env.tonemap_mode=Environment.TONE_MAPPER_AGX;env.tonemap_exposure=1.05
		w.exposure.exposure_aperture=5.6;w.exposure.exposure_shutter_speed=400;w.exposure.exposure_sensitivity=160
		env.volumetric_fog_enabled=true;env.volumetric_fog_density=.00210;env.volumetric_fog_length=110.;env.volumetric_fog_albedo=Color("#9c7461");env.glow_enabled=true;env.glow_intensity=.34;env.glow_bloom=.055
	sun.global_basis=Basis.looking_at(-OutdoorAtmospherePilot.direction(deg_to_rad(229.2),13.0),Vector3.UP);sun.light_intensity_lux=19000.;sun.light_temperature=3500.;sun.light_angular_distance=1.35
	env.fog_density=.00020;env.fog_light_color=Color("#9c7461");env.fog_light_energy=1.;env.fog_sky_affect=.17;env.fog_sun_scatter=.12;env.fog_aerial_perspective=0.
	var stream:RegionalTerrainStream=w.regional_stream
	for child in stream.get_children():
		if str(child.name).begins_with("ScenicApron_"):stream.remove_child(child);child.queue_free()
	var lo:Vector2=stream.profile.minimum;var hi:Vector2=stream.profile.maximum
	const EXTRA:=1280.0
	var old_mat:=stream.material.duplicate() as ShaderMaterial;old_mat.set_shader_parameter("distant_backdrop",true)
	for area in [Vector4(lo.x-EXTRA,lo.y-EXTRA,lo.x,hi.y+EXTRA),Vector4(hi.x,lo.y-EXTRA,hi.x+EXTRA,hi.y+EXTRA),Vector4(lo.x,lo.y-EXTRA,hi.x,lo.y),Vector4(lo.x,hi.y,hi.x,hi.y+EXTRA)]:
		var nx:=ceili((area.z-area.x)/80.0);var nz:=ceili((area.w-area.y)/80.0)
		var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for ix in nx+1:
			for iz in nz+1:
				var x:=lerpf(area.x,area.z,float(ix)/nx);var z:=lerpf(area.y,area.w,float(iz)/nz)
				st.set_normal(stream.profile.normal_at(x,z));st.set_uv(Vector2(x,z)/3.2);st.add_vertex(Vector3(x,stream.profile.height(x,z),z))
		for ix in nx:
			for iz in nz:
				var a:=ix*(nz+1)+iz;var b:=a+nz+1
				for i in [a,b,a+1,b,b+1,a+1]:st.add_index(i)
		st.generate_tangents();var m:=MeshInstance3D.new();m.mesh=st.commit();m.material_override=old_mat;m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;stream.add_child(m)
