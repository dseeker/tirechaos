extends SceneTree
# Genuine native capture of actual CareerTireArt meshes and selected material.
# Normalize DISPLAY size only, not physical geometry or mass; no score fixture.
const Catalog=preload("res://scripts/tire_livery_catalog.gd")
const Art=preload("res://scripts/career_tire_art.gd")
const Runtime=preload("res://scripts/career_runtime.gd")
const SourceStudio=preload("res://scripts/career_tire_studio_lighting.gd")
var output:=""
var first:=0
var last:=14
var design_filter:=-1
var source_sha:=""
var frames:=0
var errors:=0
func _initialize()->void:call_deferred("run")
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
		if a.begins_with("--start="):first=clampi(int(a.trim_prefix("--start=")),0,14)
		if a.begins_with("--end="):last=clampi(int(a.trim_prefix("--end=")),0,14)
		if a.begins_with("--design="):design_filter=clampi(int(a.trim_prefix("--design=")),0,2)
		if a.begins_with("--thumbnail-source="):source_sha=a.trim_prefix("--thumbnail-source=")
	if output.is_empty() or source_sha.length()!=40 or DisplayServer.get_name()=="headless" or last<first:quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	var view:=SubViewport.new();view.size=Vector2i(294,294);view.own_world_3d=true;view.transparent_bg=true;view.msaa_3d=Viewport.MSAA_4X
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED;root.add_child(view)
	var scene:=Node3D.new();view.add_child(scene)
	var world:=WorldEnvironment.new();var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR;env.background_color=Color("#151e27")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#dce3e8")
	env.ambient_light_energy=.72;env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	world.environment=env
	var physical:bool=ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)
	if physical:
		var exposure:=CameraAttributesPhysical.new();exposure.exposure_aperture=8.;exposure.exposure_shutter_speed=250.;exposure.exposure_sensitivity=125.;world.camera_attributes=exposure
	var observed_studio:=SourceStudio.enabled()
	if observed_studio:SourceStudio.apply(env,world,physical)
	scene.add_child(world)
	var lights:=SourceStudio.lamps() if observed_studio else [[Vector3(-36,-44,0),Color("#f4f6f7"),2.45,52000.0],[Vector3(-22,138,0),Color("#d3e2ed"),1.65,65000.0],[Vector3(-54,70,0),Color("#f5f8fa"),.9,25000.0]]
	for lamp in lights:
		var light:=DirectionalLight3D.new();light.rotation_degrees=lamp[0];light.light_color=lamp[1];light.light_energy=1.0 if physical else lamp[2];light.light_intensity_lux=lamp[3];scene.add_child(light)
	var camera:=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=2.55;camera.position=Vector3(0,.35,5.25);scene.add_child(camera);camera.look_at(Vector3.ZERO);camera.current=true
	var model:=MeshInstance3D.new();scene.add_child(model);model.rotation.y=deg_to_rad(20.0);model.rotation.x=deg_to_rad(-5.0)
	var report:Array[Dictionary]=[]
	for index in range(first,last+1):
		var id:String=Catalog.IDS[index];var spec:=Art.lookup(id)
		model.mesh=Art.build(spec,192);model.scale=Vector3.ONE/float(spec.radius)
		for design in 3:
			if design_filter>=0 and design_filter!=design:continue
			model.material_override=Runtime.livery_material(spec,design)
			RenderingServer.render_loop_enabled=true
			view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
			for i in 3:await process_frame;await RenderingServer.frame_post_draw
			var file:="%s-%d.png"%[id,design]
			var status:=view.get_texture().get_image().save_png(output.path_join(file))
			frames+=int(status==OK);errors+=int(status!=OK)
			var p:=Catalog.preset(id,design)
			var result:Dictionary={"id":id,"design":design,"name":p.name,"radius_m":spec.radius,"width_m":spec.width,"capture":file,"size":[294,294],"normalization":"display radius one; exact source physical mesh","actual_status":status,"sha256":FileAccess.get_sha256(output.path_join(file)) if status==OK else ""}
			report.append(result);print("TIRE LIVERY NATIVE ",JSON.stringify(result))
			view.render_target_update_mode=SubViewport.UPDATE_DISABLED
			RenderingServer.render_loop_enabled=false
	var expected:=(last-first+1)*(1 if design_filter>=0 else 3)
	var f:=FileAccess.open(output.path_join("native-capture-manifest.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"source_sha":source_sha,"engine":Engine.get_version_info(),"runtime_args":OS.get_cmdline_user_args(),"actual_renderer":RenderingServer.get_current_rendering_method(),"physical_light_units":physical,"observed_studio":observed_studio,"camera":"fixed normalized orthographic face/shoulder view","frames":frames,"expected":expected,"errors":errors,"captures":report},"  "));f.close()
	print("TIRE LIVERY NATIVE captures=",frames," expected=",expected," errors=",errors)
	view.queue_free();await process_frame;RenderingServer.render_loop_enabled=true;await RenderingServer.frame_post_draw
	quit(int(frames!=expected or errors>0))
