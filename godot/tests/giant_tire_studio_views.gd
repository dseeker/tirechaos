extends "res://tests/career_tire_native_views.gd"
const SourceStudio=preload("res://scripts/career_tire_studio_lighting.gd")
# Actual game mesh/material, same physical camera/light for both arms. Every
# model is native-size; per-class camera size normalizes comparison framing.
# The separate lineup preserves real relative sizes and a one-metre ruler.
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):path=a.trim_prefix("--capture-dir=")
	if path.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(path)
	DirAccess.make_dir_recursive_absolute(path.path_join("detail"))
	DirAccess.make_dir_recursive_absolute(path.path_join("macro"))
	DirAccess.make_dir_recursive_absolute(path.path_join("crown"))
	RenderingServer.render_loop_enabled=false
	root.msaa_3d=Viewport.MSAA_4X
	root.use_taa=false
	var env:=WorldEnvironment.new()
	var e:=Environment.new()
	e.background_mode=Environment.BG_COLOR
	e.background_color=Color("#415364")
	e.background_intensity=14500.
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color=Color("#eaf0f4")
	e.ambient_light_energy=.55
	e.tonemap_mode=Environment.TONE_MAPPER_AGX
	e.tonemap_exposure=1.
	env.environment=e
	var expo:=CameraAttributesPhysical.new()
	expo.exposure_aperture=8.;expo.exposure_shutter_speed=250.;expo.exposure_sensitivity=125.
	env.camera_attributes=expo
	var observed_studio:=SourceStudio.enabled()
	if observed_studio:SourceStudio.apply(e,env,true)
	root.add_child(env)
	var lights:=SourceStudio.lamps() if observed_studio else [[Vector3(-42,-40,0),Color("#fff6e9"),1.,58000.],[Vector3(-20,143,0),Color("#ebf5ff"),1.,28000.],[Vector3(-50,65,0),Color("#eef5ff"),1.,16000.]]
	for lamp in lights:
		var light:=DirectionalLight3D.new()
		light.rotation_degrees=lamp[0];light.light_color=lamp[1];light.light_intensity_lux=lamp[3]
		light.light_energy=1.
		root.add_child(light)
	var cam:=Camera3D.new()
	root.add_child(cam)
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.current=true
	var viewport:=root.get_visible_rect().size
	var canvas:=CanvasLayer.new();root.add_child(canvas)
	var title:=label(canvas,"",Vector2(0,8),Vector2(viewport.x,48),27,Color("#ffe6b4"))
	var subtitle:=label(canvas,"",Vector2(0,51),Vector2(viewport.x,40),17,Color.WHITE)
	var labels:=[label(canvas,"SIDE / BEAD",Vector2(0,viewport.y-66),Vector2(viewport.x/3.,35),19,Color.WHITE),label(canvas,"THREE-QUARTER / LINER",Vector2(viewport.x/3.,viewport.y-66),Vector2(viewport.x/3.,35),19,Color.WHITE),label(canvas,"TREAD / WIDTH",Vector2(2.*viewport.x/3.,viewport.y-66),Vector2(viewport.x/3.,35),19,Color.WHITE)]
	var foot:=label(canvas,"NATIVE GAME MESH AT TRUE SIZE • PER-CLASS CAMERA FRAMING • STOCK / NO FITTINGS",Vector2(0,viewport.y-29),Vector2(viewport.x,26),13,Color.WHITE)
	# Warm actual source HDR reflection processing; no screenshot is graded.
	RenderingServer.render_loop_enabled=true
	for n in 4:
		await process_frame
		await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled=false
	for i in Art.LOOK_IDS.size():
		for j in 3:labels[j].visible=true
		labels[1].text="THREE-QUARTER / LINER"
		foot.text="NATIVE GAME MESH AT TRUE SIZE • PER-CLASS CAMERA FRAMING • STOCK / NO FITTINGS"
		var id:String=Art.LOOK_IDS[i]
		var spec:=Art.lookup(id)
		var radius:float=spec.radius
		var stage:=Node3D.new();root.add_child(stage)
		var model_mesh:=Art.build(spec,640)
		var material:=Art.material(spec,0)
		var pitch:=2.55*radius
		for j in 3:
			var model:=MeshInstance3D.new()
			model.mesh=model_mesh;model.material_override=material
			model.position=Vector3((j-1)*pitch,0,0)
			model.rotation_degrees=Vector3(0,[0.,43.,90.][j],0)
			stage.add_child(model)
		cam.size=pitch*3./(viewport.x/viewport.y)
		cam.position=Vector3(0,0,10.*radius+1.)
		cam.look_at(Vector3.ZERO)
		title.text="%02d / 15   %s"%[i+1,str(spec.name).to_upper()]
		subtitle.text="%s   •   Ø %.3f m   •   %.3f m wide   •   %.2f kg   •   %.1f mm tread"%[spec.size,radius*2.,float(spec.width),float(spec.mass),float(spec.tread_depth)*1000.]
		await capture("%02d-%s"%[i+1,id])
		print("SOURCE ART STUDIO ",JSON.stringify({"id":id,"radius":radius,"width":spec.width,"mass":spec.mass,"bead":spec.bead_radius,"triangles":model_mesh.surface_get_array_index_len(0)/3,"native_mesh_size":str(model_mesh.get_aabb().size),"source_art":material.get_shader_parameter("source_art_v1"),"source_art_v2":material.get_shader_parameter("source_art_v2"),"observed_studio":observed_studio,"profile":str(material.get_shader_parameter("source_art_profile")),"renderer":RenderingServer.get_current_rendering_method(),"camera":str(cam.global_transform),"camera_size":cam.size,"viewport":str(viewport)}))
		# Separate genuine full-size closer view of the same original game
		# mesh, not a rescaled prop or digitally cropped screenshot.
		var hero:=stage.get_child(1) as MeshInstance3D
		stage.get_child(0).visible=false
		stage.get_child(2).visible=false
		labels[0].visible=false;labels[2].visible=false;labels[1].text="ACTUAL CARCASS / TRUE SIZE"
		cam.size=2.65*radius
		await capture("detail/%02d-%s"%[i+1,id])
		print("SOURCE ART DETAIL ",JSON.stringify({"id":id,"camera":str(cam.global_transform),"camera_size":cam.size,"rotation":str(hero.rotation_degrees),"observed_studio":observed_studio}))
		# Real optical close observation of molded lettering near the upper
		# sidewall (same camera framing in all comparison arms).
		hero.rotation_degrees=Vector3.ZERO
		var target:=Vector3(0,float(spec.bead_radius)+.61*(radius-float(spec.bead_radius)),0)
		cam.position=target+Vector3(0,0,10.*radius+1.)
		cam.look_at(target)
		cam.size=minf(radius*.88,(radius-float(spec.bead_radius))*2.7)
		labels[1].text="MOLDED SIDEWALL / ACTUAL CLOSE VIEW"
		foot.text="SAME ACTUAL GAME MESH • OPTICAL MACRO • ORIGINAL SIZE / NO FITTINGS"
		await capture("macro/%02d-%s"%[i+1,id])
		print("SOURCE ART MACRO ",JSON.stringify({"id":id,"camera":str(cam.global_transform),"camera_size":cam.size,"observed_studio":observed_studio}))
		# Actual crown macro: fixed camera, no postprocessing. Only the
		# three target classes require this extra close crop for this pass.
		if id in CareerGiantTireSource.IDS:
			hero.rotation_degrees=Vector3(0,90.,0)
			cam.position=Vector3(0,radius*.62,10.*radius+1.)
			cam.look_at(Vector3(0,radius*.62,0))
			cam.size=radius*.90
			labels[1].text="CROWN / ACTUAL CLOSE VIEW"
			await capture("crown/%02d-%s"%[i+1,id])
			var tex:Texture2D=material.get_shader_parameter("giant_observed_rubber")
			print("GIANT ACTUAL SOURCE VIEW ",JSON.stringify({"id":id,"active":material.get_shader_parameter("giant_observed_enabled"),"texture":tex.resource_path if tex!=null else "","settings":str(material.get_shader_parameter("giant_observed_settings")),"camera":str(cam.global_transform),"camera_size":cam.size,"real_mesh_aabb":str(model_mesh.get_aabb().size)}))
		stage.queue_free()
		await process_frame
	quit()
