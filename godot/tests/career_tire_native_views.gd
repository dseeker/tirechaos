extends SceneTree
# Native material comparison fixture. Geometry is real CareerTireArt output;
# mounted as equally large DISPLAY specimens to compare surface details, not
# representing equal physical mass/diameter or substituting for gameplay.
const Art=preload("res://scripts/career_tire_art.gd")
var path:String
func _initialize()->void:call_deferred("run")
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):path=a.trim_prefix("--capture-dir=")
	if path.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(path)
	RenderingServer.render_loop_enabled=false
	root.msaa_3d=Viewport.MSAA_DISABLED
	var env:=WorldEnvironment.new()
	var e:=Environment.new()
	e.background_mode=Environment.BG_COLOR
	e.background_color=Color("#75899b")
	e.background_intensity=14500.0
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color=Color("#d7e5ef")
	e.ambient_light_energy=.85
	e.tonemap_mode=Environment.TONE_MAPPER_AGX
	e.tonemap_exposure=1.1
	env.environment=e
	var exposure:=CameraAttributesPhysical.new()
	exposure.exposure_aperture=8.0
	exposure.exposure_shutter_speed=250.0
	exposure.exposure_sensitivity=125.0
	env.camera_attributes=exposure
	root.add_child(env)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-43,-40,0)
	sun.light_intensity_lux=72000.0
	sun.light_energy=1.0
	sun.shadow_enabled=true
	root.add_child(sun)
	var fill:=DirectionalLight3D.new()
	fill.rotation_degrees=Vector3(-25,150,0)
	fill.light_intensity_lux=18000.0
	fill.light_energy=1.0
	root.add_child(fill)
	var floor:=MeshInstance3D.new()
	var plane:=PlaneMesh.new()
	plane.size=Vector2(24,16)
	floor.mesh=plane
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color("#3c4650")
	mat.roughness=.91
	floor.material_override=mat
	root.add_child(floor)
	var cam:=Camera3D.new()
	root.add_child(cam)
	cam.fov=34
	cam.current=true
	cam.position=Vector3(.0,2.7,7.7)
	cam.look_at(Vector3(0,.70,0))
	var ids:=["child_bike","luxury_car","tractor","ultra_mining_truck"]
	var instances:Array[MeshInstance3D]=[]
	for i in ids.size():
		var s:=Art.lookup(ids[i])
		var mesh:=MeshInstance3D.new()
		mesh.mesh=Art.build(s,400)
		mesh.material_override=Art.material(s)
		mesh.scale=Vector3.ONE*(.8/float(s.radius))
		mesh.rotation.y=deg_to_rad(38)
		mesh.position=Vector3((i-1.5)*1.95,.80,0)
		root.add_child(mesh)
		instances.append(mesh)
	var canvas:=CanvasLayer.new()
	root.add_child(canvas)
	var size:=root.get_visible_rect().size
	var title:=label(canvas,"TIRE CHAOS  /  CAREER CARCASS STUDY",Vector2(0,8),Vector2(size.x,38),22,Color("#ffb565"))
	var foot:=label(canvas,"4 OF 15  •  NORMALIZED DISPLAY SCALE  •  ENGINE RENDER",Vector2(0,size.y-29),Vector2(size.x,28),12,Color.WHITE)
	var labels:Array[Label]=[]
	for i in ids.size():
		var s:=Art.lookup(ids[i])
		var point:=cam.unproject_position(instances[i].position+Vector3.DOWN*.86)
		var caption:=label(canvas,"%s\nØ %.2f m  ·  %.2f kg"%[s.name,float(s.radius)*2,float(s.mass)],Vector2(point.x-80,point.y+9),Vector2(160,50),13,Color.WHITE)
		labels.append(caption)
	await capture("01-career-four-distinct-patterns")
	# Tight actual texture/edge detail on a single unbranded performance car.
	for i in instances.size():instances[i].visible=i==1
	for caption in labels:caption.hide()
	var hero:=instances[1]
	hero.position=Vector3(0,.8,0)
	hero.rotation.y=deg_to_rad(46)
	cam.position=Vector3(1.05,1.30,2.95)
	cam.look_at(Vector3(0,.80,0))
	title.text="CAREER  /  PERFORMANCE CAR DETAIL"
	foot.text="225/45R17  ·  HOLLOW BEAD  ·  MODELED TREAD  ·  ORIGINAL EMBOSS"
	await capture("02-career-performance-car-detail")
	quit()
func label(parent:Node,t:String,pos:Vector2,s:Vector2,pts:int,c:Color)->Label:
	var l:=Label.new()
	l.text=t
	l.position=pos
	l.size=s
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size",pts)
	l.add_theme_color_override("font_color",c)
	l.add_theme_color_override("font_outline_color",Color("#111820"))
	l.add_theme_constant_override("outline_size",3)
	parent.add_child(l)
	return l
func capture(name:String)->void:
	RenderingServer.render_loop_enabled=true
	for i in 2:
		await process_frame
		await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	print("CAPTURE ",name," ",image.save_png(path.path_join(name+".png")))
	RenderingServer.render_loop_enabled=false
