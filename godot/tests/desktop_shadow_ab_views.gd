extends SceneTree
## Controlled native Forward+ capture of the real Irish Meadows world. No art
## mockups: former shadow-cell/cascade settings versus stable settings on the same live scene.
## On the integrated scanned-art build both captures use the same scanned plants,
## not the previously shipped mesh/texture set.
## Deliberately reduced 3D viewport/atlas for software renderers; not FPS QA.
var world:MountainWorld
var sun:DirectionalLight3D
var output:="/tmp/desktop-shadow-ab"
var camera:Camera3D
var terrain_only:=false
var new_only:=false
var no_taa:=false
func _initialize()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): output=arg.trim_prefix("--capture-dir=")
		if arg=="--terrain-only": terrain_only=true
		if arg=="--new-only": new_only=true
		if arg=="--no-taa": no_taa=true
	call_deferred("run")
func snapshot(name:String,settle:int)->void:
	RenderingServer.render_loop_enabled=true
	for i in settle:
		await process_frame
		await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	var err:=image.save_png(output.path_join(name+".png")) if image!=null else FAILED
	print("NATIVE SHADOW A/B ",name," framebuffer ",image.get_size() if image!=null else Vector2i.ZERO," result=",err)
	RenderingServer.render_loop_enabled=false
	if err!=OK: quit(1)
func _grass_cells()->Array:
	return world.irish_meadow.cells if is_instance_valid(world.irish_meadow) else world.meadow_cells
func old_shadow_cells(p:Vector3)->void:
	# Exact formerly shipped 14m cutoff on 12m cell centers.
	for cell in _grass_cells():
		var center:=cell.position+Vector3(6,0,6)
		cell.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if Vector2(center.x-p.x,center.z-p.z).length()<14.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
func capture_settings(desktop:bool)->void:
	root.use_taa=desktop and not no_taa
	root.msaa_3d=Viewport.MSAA_DISABLED
	root.scaling_3d_scale=1.0
	RenderingServer.directional_shadow_atlas_set_size(2048,true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH if desktop else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	if desktop:
		DesktopVisualQuality.apply_sun(sun,2,false)
		if is_instance_valid(world.meadow_material):
			world.meadow_material.shader=load("res://shaders/meadow_desktop.gdshader")
			world.meadow_material.set_shader_parameter("blade_albedo",load("res://assets/terrain/grass_desktop_albedo.png"))
			world.meadow_material.set_shader_parameter("blade_normal",load("res://assets/terrain/grass_desktop_normal.png"))
		for cell in _grass_cells():
			cell.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cell.visibility_range_end=52.0
			cell.visibility_range_end_margin=0.0
			cell.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	else:
		sun.directional_shadow_max_distance=145.0
		sun.directional_shadow_split_1=0.043
		sun.directional_shadow_split_2=0.15
		sun.directional_shadow_split_3=0.39
		sun.shadow_bias=0.043
		sun.shadow_normal_bias=.42
		sun.shadow_contact_shadows_allow=not terrain_only
		sun.shadow_contact_shadows_blur=.8
		if is_instance_valid(world.meadow_material):
			world.meadow_material.shader=load("res://shaders/meadow_wind.gdshader")
			world.meadow_material.set_shader_parameter("blade_albedo",load("res://assets/terrain/grass_atlas_albedo.jpg"))
			world.meadow_material.set_shader_parameter("blade_normal",load("res://assets/terrain/grass_atlas_normal.jpg"))
			world.meadow_material.set_shader_parameter("blade_alpha",load("res://assets/terrain/grass_atlas_alpha.png"))
		for cell in _grass_cells():
			cell.visibility_range_end=30.0
			cell.visibility_range_end_margin=8.0
			cell.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	_freeze_wind()
func _freeze_wind()->void:
	if is_instance_valid(world.meadow_material):
		world.meadow_material.set_shader_parameter("wind_clock",1.0)
		world.meadow_material.set_shader_parameter("tire_motion",0.0)
	if is_instance_valid(world.irish_meadow):
		for mat in world.irish_meadow.materials:
			mat.set_shader_parameter("wind_clock",1.0)
			mat.set_shader_parameter("tire_motion",0.0)
func run()->void:
	if DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus":
		push_error("Forward+ graphical display required; no fabricated capture")
		quit(1);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	root.msaa_3d=Viewport.MSAA_DISABLED
	root.use_taa=new_only and not no_taa
	root.scaling_3d_scale=1.0
	RenderingServer.directional_shadow_atlas_set_size(2048,true)
	world=MountainWorld.new()
	root.add_child(world)
	if terrain_only:
		# Real production terrain and deterministic dense vegetation methods,
		# but omit expensive optional actors and backdrop for CPU-only A/B.
		world.biome=0
		world.finish_x=float(MountainWorld.BIOMES[0].finish)
		world.theme=int(MountainWorld.BIOMES[0].theme)
		world.rng.seed=1234
		world.add_child(world.targets)
		world.add_child(world.debris)
		world._lighting(false)
		world._terrain()
		world.scenery=SceneryPhysics.new()
		world.add_child(world.scenery)
		world.scenery.setup(world)
		world._scatter(true)
	else: world.build(0,true)
	current_scene=world
	sun=get_nodes_in_group(DesktopVisualQuality.SUN_GROUP)[0]
	# Keep the actual terrain, dense grass, structures, animal models and trees.
	# Turn off expensive optional volumetric/SSIL passes equally for A/B.
	world.env.volumetric_fog_enabled=false
	world.env.ssil_enabled=false
	world.env.ssr_enabled=false
	world.env.glow_enabled=false
	camera=Camera3D.new()
	root.add_child(camera)
	camera.position=Vector3(-15.5,world.height(-15.5,-4.5)+1.35,-4.5)
	camera.look_at(Vector3(8.5,world.height(8.5,0.0)+0.7,0.0))
	camera.fov=65.0
	camera.current=true
	# Prune only distant decorative cells for both captures to fit CPU Vulkan.
	for cell in _grass_cells():
		if Vector2(cell.position.x+6.0-camera.position.x,cell.position.z+6.0-camera.position.z).length()>47.0: cell.hide()
	print("NATIVE SHADOW A/B: actual Irish terrain, terrain-only subset=",terrain_only,", CPU-budget 2K atlas/no MSAA, ",_grass_cells().size()," meadow cells, device ",RenderingServer.get_video_adapter_name())
	var a:=Vector3(-12.0,world.height(-12,0),0)
	var b:=Vector3(6.0,world.height(6,0),0)
	if not new_only:
		capture_settings(false)
		old_shadow_cells(a)
		await snapshot("01-old-shadow-cells-a",1 if terrain_only else 2)
		old_shadow_cells(b)
		await snapshot("02-old-shadow-cells-b",1 if terrain_only else 2)
	capture_settings(true)
	await snapshot("03-stable-desktop-a",1 if no_taa else (3 if terrain_only else 5))
	world.step_life(.45,b,0.0)
	_freeze_wind()
	await snapshot("04-stable-desktop-b",1 if no_taa else (3 if terrain_only else 5))
	camera.queue_free()
	world.queue_free()
	await process_frame
	quit()
