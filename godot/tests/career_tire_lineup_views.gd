extends "res://tests/career_tire_native_views.gd"
# All fifteen true-relative-size meshes in three studio rows. Row-specific
# orthographic framing, scale 1.0 on every source mesh. No normalized assets.
const GROUPS=[["child_bike","adult_bike","wheelbarrow","motorcycle","mini_car","luxury_car"],
	["suv","forklift","skid_steer","heavy_truck","tractor","monster_truck"],
	["quarry_loader","mining_truck","ultra_mining_truck"]]
const TITLES=["01–06  /  EARLY CAREER","07–12  /  HEAVY CAREER","13–15  /  LEGENDARY MASTERY"]
const LABELS=[["Child bike","Adult bike","Wheelbarrow","Motorcycle","Mini car","Performance car"],["SUV","Forklift","Skid steer","Heavy truck","Tractor","Monster truck"],["Quarry loader","Mining truck","Ultra mining truck"]]
func run()->void:
	var only:=-1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):path=a.trim_prefix("--capture-dir=")
		if a.begins_with("--only-row="):only=a.trim_prefix("--only-row=").to_int()-1
	if path.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(path)
	RenderingServer.render_loop_enabled=false
	root.msaa_3d=Viewport.MSAA_DISABLED
	var env:=WorldEnvironment.new()
	var e:=Environment.new()
	e.background_mode=Environment.BG_COLOR
	e.background_color=Color("#75899b")
	e.background_intensity=14500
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
	sun.shadow_enabled=true
	root.add_child(sun)
	var fill:=DirectionalLight3D.new()
	fill.rotation_degrees=Vector3(-25,150,0)
	fill.light_intensity_lux=18000.0
	root.add_child(fill)
	var floor:=MeshInstance3D.new()
	var plane:=PlaneMesh.new()
	plane.size=Vector2(80,40)
	floor.mesh=plane
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color("#3c4650")
	mat.roughness=.91
	floor.material_override=mat
	root.add_child(floor)
	var cam:=Camera3D.new()
	root.add_child(cam)
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.current=true
	var viewport:=root.get_visible_rect().size
	var aspect:=viewport.x/viewport.y
	for row in GROUPS.size():
		if only>=0 and only!=row:continue
		var ids:Array=GROUPS[row]
		var specs:Array[Dictionary]=[]
		var height:=0.0
		for id in ids:
			var s:=Art.lookup(id)
			specs.append(s)
			height=maxf(height,2.0*float(s.radius))
		var widths:Array[float]=[]
		var total:=0.0
		for s in specs:
			var extent:=2.*float(s.radius)*cos(deg_to_rad(20))+float(s.width)*sin(deg_to_rad(20))
			var span:=maxf(extent+.13*height,.66*height)
			widths.append(span)
			total+=span
		var stage:=Node3D.new()
		root.add_child(stage)
		var canvas:=CanvasLayer.new()
		root.add_child(canvas)
		var cursor:=-total*.5
		var models:Array[MeshInstance3D]=[]
		for i in ids.size():
			var s:=specs[i]
			var model:=MeshInstance3D.new()
			model.mesh=Art.build(s,320)
			model.material_override=Art.material(s)
			model.rotation.y=deg_to_rad(20)
			model.position=Vector3(cursor+widths[i]*.5,float(s.radius),0)
			cursor+=widths[i]
			stage.add_child(model)
			models.append(model)
		cam.size=maxf(total*1.06/aspect,height*(1.72 if row==2 else 1.60))
		cam.position=Vector3(0,height*.85,10*height+4)
		cam.look_at(Vector3(0,height*(.40 if row==2 else .49),0))
		label(canvas,TITLES[row],Vector2(0,18),Vector2(viewport.x,65),42,Color("#ffd089"))
		for i in models.size():
			var m:=models[i]
			var s:=specs[i]
			var baseline:=cam.unproject_position(Vector3(m.position.x,0,0))
			var name_text:String=LABELS[row][i]
			var mass_text:="%.2f"%float(s.mass) if float(s.mass)<100.0 else "%.1f"%float(s.mass)
			var span_px:=widths[i]/cam.size*viewport.y
			label(canvas,name_text+"\nØ %.3f m\n%s kg"%[float(s.radius)*2.0,mass_text],Vector2(baseline.x-span_px*.5,baseline.y+12),Vector2(span_px,112),25 if row<2 else 28,Color.WHITE)
		# The ruler is actual projection of one metre for each row.
		var one_m:=viewport.y/cam.size
		var bar:=ColorRect.new()
		bar.color=Color("#ffcb73")
		bar.position=Vector2(28,viewport.y-52)
		bar.size=Vector2(one_m,6)
		canvas.add_child(bar)
		label(canvas,"1 m",Vector2(28,viewport.y-47),Vector2(one_m,40),23,Color.WHITE)
		label(canvas,"TRUE SIZE WITHIN THIS ROW   /   SAME SCALE  •  ROW-SPECIFIC FRAMING",Vector2(0,viewport.y-38),Vector2(viewport.x,38),22,Color.WHITE)
		await capture("lineup-%02d-real-relative-scale"%(row+1))
		stage.queue_free()
		canvas.queue_free()
		await process_frame
	quit()
