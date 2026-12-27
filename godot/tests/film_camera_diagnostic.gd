extends SceneTree
# Diagnostic only; actual rendered moving striped mesh and real moving
# camera, independently controlled. No gameplay or fake framebuffer.
var out:=""
var cam:Camera3D
var actor:MeshInstance3D
var effect:FilmVelocityBlur
var fx:CinematicLensFX
var samples:Dictionary={}
func _initialize()->void:call_deferred("run")
func draw()->void:
	await process_frame
	await RenderingServer.frame_post_draw
func snap(name:String)->void:
	var im:=root.get_texture().get_image()
	if im==null or im.get_size()!=Vector2i(1280,720) or im.save_png(out.path_join(name+".png"))!=OK:
		printerr("FAIL actual framebuffer ",name);quit(3)
	samples[name]={"sha256":FileAccess.get_sha256(out.path_join(name+".png")),"actor":LabTrace.vec(actor.position),"camera":LabTrace.vec(cam.position),"motion":effect.snapshot()}
func item(p:Vector3,s:Vector3,color:Color)->MeshInstance3D:
	var mesh:=BoxMesh.new();mesh.size=s
	var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=color
	var n:=MeshInstance3D.new();n.mesh=mesh;n.material_override=mat;n.position=p;root.add_child(n);return n
func setup()->void:
	root.use_taa=false
	root.msaa_3d=Viewport.MSAA_DISABLED
	var environment:=WorldEnvironment.new()
	var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color("#354254")
	env.tonemap_mode=Environment.TONE_MAPPER_LINEAR
	environment.environment=env;root.add_child(environment)
	# Real depth-separated background plane with an authored diagnostic
	# striped material. Same-depth stripes test camera-only motion without
	# the intentional silhouette/depth rejection of disconnected bars.
	var back:=item(Vector3(0,0,-7),Vector3(24,7,.04),Color.WHITE)
	var image:=Image.create(1024,16,false,Image.FORMAT_RGBA8)
	for x in 1024:
		var col:=Color("#75879a") if (x/12)%2==0 else Color("#203049")
		for y in 16:image.set_pixel(x,y,col)
	var material:=back.material_override as StandardMaterial3D
	material.albedo_texture=ImageTexture.create_from_image(image)
	material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST
	actor=item(Vector3(-.25,0.0,-3.0),Vector3(1.6,1.25,.25),Color("#efc374"))
	for x in 18:
		var stripe:=item(Vector3.ZERO,Vector3(.033,1.0,.018),Color("#271f22") if x%2==0 else Color("#f6e1ab"))
		stripe.reparent(actor,false);stripe.position=Vector3(-.65+x*.078,0.0,.135)
	cam=Camera3D.new();cam.position=Vector3.ZERO;cam.fov=52.0;root.add_child(cam);cam.current=true
	effect=FilmVelocityBlur.new()
	var comp:=Compositor.new();comp.compositor_effects=[effect];cam.compositor=comp
	var hud:=CanvasLayer.new();hud.layer=1;root.add_child(hud)
	var block:=ColorRect.new();block.position=Vector2(20,20);block.size=Vector2(140,72);block.color=Color("#13d1a2");hud.add_child(block)
	var label:=Label.new();label.text="HUD • SHARP";label.position=Vector2(26,42);label.add_theme_color_override("font_color",Color("#12272a"));hud.add_child(label)
	fx=CinematicLensFX.new();root.add_child(fx);fx.allowed=true;fx.clear()
func prepare(a:Vector3,c:Vector3,value:float)->void:
	effect.configure(value,14.0);actor.position=a;cam.position=c
	for i in 4:await draw()
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
	if out.is_empty() or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus":quit(2);return
	DirAccess.make_dir_recursive_absolute(out)
	setup()
	await prepare(Vector3(-.25,0,-3),Vector3.ZERO,0.0);await snap("01-static-off")
	await prepare(Vector3(-.25,0,-3),Vector3.ZERO,.6);await snap("02-static-motion-enabled")
	for enabled in [false,true]:
		await prepare(Vector3(-.25,0,-3),Vector3.ZERO,.6 if enabled else 0.0)
		actor.position.x+=.22
		await draw();await snap("04-object-motion-on" if enabled else "03-object-motion-off")
	for enabled in [false,true]:
		await prepare(Vector3(-.25,0,-3),Vector3.ZERO,.6 if enabled else 0.0)
		cam.position.x+=.22
		await draw();await snap("06-camera-motion-on" if enabled else "05-camera-motion-off")
	await prepare(Vector3(-.25,0,-3),Vector3.ZERO,0.0);await snap("07-film-grade-off")
	fx.rect.show();fx.material.set_shader_parameter("film_grade_strength",1.0)
	for i in 3:await draw()
	await snap("08-film-grade-on")
	var state:=effect.snapshot()
	for key in samples.keys():
		if not samples[key].motion.failure.is_empty():printerr("FAIL real velocity render ",samples[key]);quit(4);return
	if state.actual_velocity_dispatches<=3:printerr("FAIL no real motion-vector dispatch ",state);quit(5);return
	var f:=FileAccess.open(out.path_join("diagnostic.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"diagnostic_not_gameplay":true,"renderer":RenderingServer.get_current_rendering_method(),"device":RenderingServer.get_rendering_device().get_device_name(),"samples":samples,"final_motion":state}, "  "))
	print("FILM DIAGNOSTIC ",JSON.stringify(state))
	quit(0)
