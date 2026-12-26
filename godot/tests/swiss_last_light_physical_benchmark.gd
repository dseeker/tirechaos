extends SceneTree
# Diagnostic only: material calibration cards and ring; NOT a game level or art.
const LL=preload("res://scripts/swiss/swiss_last_light_environment.gd")
var env:WorldEnvironment
var sun:DirectionalLight3D
var cam:Camera3D
var base:CameraAttributesPhysical
var fixture:Node3D
var out:=""
func _initialize()->void:call_deferred("run")
func fail(msg:String)->void:
	printerr("SWISS PHYSICAL BENCHMARK FAILED ",msg);quit(1)
func mat(color:Color,rough:float,metal:float=0.)->StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.albedo_color=color;m.roughness=rough;m.metallic=metal;return m
func add(mesh:Mesh,p:Vector3,m:Material)->MeshInstance3D:
	var n:=MeshInstance3D.new();n.mesh=mesh;n.position=p;n.material_override=m;fixture.add_child(n);return n
func setup()->void:
	fixture=Node3D.new();root.add_child(fixture)
	var floor_mesh:=PlaneMesh.new();floor_mesh.size=Vector2(70,70);add(floor_mesh,Vector3.ZERO,mat(Color("#7f806e"),.75))
	var torus:=TorusMesh.new();torus.inner_radius=.25;torus.outer_radius=.56;torus.rings=96;torus.ring_segments=48
	var ring:=add(torus,Vector3(0,.56,0),mat(Color("#202124"),.43));ring.rotation.z=PI*.5
	var ball:=SphereMesh.new();ball.radius=.30;ball.height=.60;ball.radial_segments=64;ball.rings=32
	add(ball,Vector3(0,.31,-.85),mat(Color("#586d87"),.22,.85))
	add(ball,Vector3(0,.31,.85),mat(Color("#77736a"),.85))
	var box:=BoxMesh.new();box.size=Vector3(.32,.54,.32)
	for i in 4:add(box,Vector3(1,.27,(i-1.5)*.50),mat(Color([ "#1e1e1e","#5c5c5c","#a3a3a3","#e6e6e6"][i]),.70))
	# Matched distance cards only, to test metric haze, not simulated mountain scenery.
	var card:=BoxMesh.new();card.size=Vector3(1,280,280)
	add(card,Vector3(900,140,130),mat(Color("#65646a"),.9))
	var farcard:=BoxMesh.new();farcard.size=Vector3(1,1000,1000)
	add(farcard,Vector3(4000,500,1300),mat(Color("#65646a"),.9))
	env=WorldEnvironment.new();env.environment=Environment.new();root.add_child(env)
	sun=DirectionalLight3D.new();sun.shadow_enabled=true;sun.directional_shadow_max_distance=80.0
	sun.shadow_bias=.045;sun.shadow_normal_bias=.39;root.add_child(sun)
	base=CameraAttributesPhysical.new();env.camera_attributes=base
	cam=Camera3D.new();root.add_child(cam);cam.make_current();cam.fov=52.0;cam.near=.04;cam.far=8000
	cam.position=Vector3(-3.2,1.30,-.45);cam.look_at(Vector3(0,.72,0))
func sig()->String:
	var c:=HashingContext.new();c.start(HashingContext.HASH_SHA256)
	for n in fixture.get_children():
		var m:=n as MeshInstance3D;c.update(var_to_bytes([m.get_instance_id(),m.mesh.get_instance_id(),m.material_override.get_instance_id(),m.global_transform]))
	return c.finish().hex_encode()
func snap(name:String)->bool:
	for i in 10:await process_frame;await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	if im==null or im.is_empty():return false
	return im.save_png(out.path_join(name+".png"))==OK
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
	if out.is_empty() or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan":fail("strict Forward+ Vulkan");return
	if not bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)):fail("physical lights");return
	DirAccess.make_dir_recursive_absolute(out);setup()
	var layout:=sig();var pose:=cam.global_transform;var fov:=cam.fov
	# Previous Swiss stage's real daylight HDR, optical exposure and physical key.
	var pano:=load("res://assets/skies/kloofendal_43d_clear_puresky.hdr") as Texture2D
	if pano==null:fail("old actual sky resource absent");return
	var pm:=PanoramaSkyMaterial.new();pm.panorama=pano
	var day:=Sky.new();day.sky_material=pm;day.radiance_size=Sky.RADIANCE_SIZE_128;day.process_mode=Sky.PROCESS_MODE_INCREMENTAL
	var e:=env.environment;e.sky=day;e.background_mode=Environment.BG_SKY;e.background_intensity=13000.0
	e.ambient_light_source=Environment.AMBIENT_SOURCE_SKY;e.ambient_light_energy=.90;e.tonemap_mode=Environment.TONE_MAPPER_AGX
	base.exposure_aperture=8.0;base.exposure_shutter_speed=640.0;base.exposure_sensitivity=100.0
	sun.basis=Basis.looking_at(-Vector3(-.43,.68,.59).normalized(),Vector3.UP)
	sun.light_intensity_lux=82500.0;sun.light_temperature=6500.;sun.light_angular_distance=.53
	if not await snap("01-existing-daylight-calibration"):fail("baseline framebuffer");return
	if not LL.apply(env,sun,base,120.0):fail("apply exact native photo resource");return
	if not await snap("02-photo-late-light-calibration"):fail("candidate framebuffer");return
	if layout!=sig() or not cam.global_transform.is_equal_approx(pose) or cam.fov!=fov:fail("same geometry/camera");return
	# Independent actual sky orientation exposure: source disc should lie near center.
	cam.position=Vector3(0,2000,0);cam.look_at(cam.position+LL.direction(120.0));cam.fov=40.0
	if not await snap("03-original-photo-disc-direction"):fail("actual source disc framebuffer");return
	var img:=root.get_texture().get_image();var c:=img.get_pixel(img.get_width()/2,img.get_height()/2)
	var report:=LL.metadata();report["same_geometry_sha"]=layout;report["same_first_two_pose"]=true
	report["source_disc_center_rgb"]=c;report["renderer"]=RenderingServer.get_current_rendering_method();report["driver"]=RenderingServer.get_current_rendering_driver_name();report["adapter"]=RenderingServer.get_video_adapter_name();report["fixture_only_not_game"]=true
	var f:=FileAccess.open(out.path_join("benchmark-metadata.json"),FileAccess.WRITE);f.store_string(JSON.stringify(report,"  ")+"\n");f.close()
	print("SWISS LAST LIGHT ACTUAL BENCHMARK ",JSON.stringify(report));quit()
