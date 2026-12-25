extends SceneTree
# Opt-in material comparison on same actual terrain, geometry, optics and
# camera. No game state, score or collision shape changed.
var world:MountainWorld
var ground:MeshInstance3D
var backdrop:Array[MeshInstance3D]=[]
var before:Array[ShaderMaterial]=[]
var after:Array[ShaderMaterial]=[]
var camera:Camera3D
var shadow_prop:Node3D
var after_caster:int
var after_fog:Vector3
var after_fog_color:Color
var output:=""
var failures:=0
var checks:=0
var capture:=false
var small_forward:=false
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func ray(x:float,z:float)->float:
	var query:=PhysicsRayQueryParameters3D.create(Vector3(x,150,z),Vector3(x,-150,z),1)
	var hit:=root.world_3d.direct_space_state.intersect_ray(query)
	return NAN if hit.is_empty() else hit.position.y
func position_view(close:bool)->void:
	if close:
		camera.position=Vector3(-3.2,world.height(-3.2,-4.8)+.82,-4.8)
		camera.fov=55
		camera.look_at(Vector3(6.5,world.height(6.5,1.3)+.12,1.3))
	else:
		camera.position=Vector3(-3.,world.height(-3.,-7.)+3.1,-7.)
		camera.fov=65
		camera.look_at(Vector3(38.,world.height(38.,2.)+.4,2.))
func apply_mats(list:Array[ShaderMaterial])->void:
	ground.material_override=list[0]
	for i in backdrop.size():backdrop[i].material_override=list[i+1]
func snap(name:String)->void:
	for i in (4 if small_forward else 12):await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	var err:=img.save_png(output+"/"+name+".png")
	check(err==OK and img.get_size()==(Vector2i(720,405) if small_forward else Vector2i(1280,720)),"actual fixed-camera frame "+name)
	print("FRAME ",name," ",JSON.stringify({"draw_calls":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),"primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),"texture_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)}))
func make_baseline(new:ShaderMaterial,shader:Shader)->ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=shader
	for u in shader.get_shader_uniform_list():
		mat.set_shader_parameter(u.name,new.get_shader_parameter(u.name))
	return mat
func run()->void:
	var args:=OS.get_cmdline_user_args()
	small_forward=args.has("--small-forward")
	if small_forward:
		root.msaa_3d=Viewport.MSAA_DISABLED;root.use_taa=false
	capture=DisplayServer.get_name()!="headless"
	var web:=(WebProfile.compatibility() or args.has("--web-budget")) and not args.has("--native-material")
	output="/tmp/irish-turf-v03-capture"
	for arg in args:
		if arg.begins_with("--out="):output=arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(output)
	var base_path:="/tmp/irish-turf-web-before.gdshader" if web else "/tmp/irish-turf-before.gdshader"
	check(FileAccess.file_exists(base_path),"exact published baseline shader source available")
	if failures:quit(failures);return
	var base_shader:=Shader.new();base_shader.code=FileAccess.get_file_as_string(base_path)
	world=MountainWorld.new()
	root.add_child(world)
	world.add_child(world.targets);world.add_child(world.debris)
	world.biome=0;world.finish_x=110.;world.theme=0
	world._lighting(false);world._terrain();world._distant_landscape()
	after_fog=Vector3(world.env.fog_density,world.env.fog_sun_scatter,world.env.fog_sky_affect)
	after_fog_color=world.env.fog_light_color
	for child in world.get_children():
		if child is MeshInstance3D:
			if str(child.name).begins_with("DistantLandscape"):backdrop.append(child)
			else:ground=child
	after_caster=ground.cast_shadow
	check(after_caster==(GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if WebProfile.compatibility() else GeometryInstance3D.SHADOW_CASTING_SETTING_ON),"only Irish Compatibility terrain casting disabled; native retained")
	var sun_node:=world.get_children().filter(func(n):return n is DirectionalLight3D)[0] as DirectionalLight3D
	check(sun_node.shadow_enabled,"actual sun and prop-shadow rendering remain enabled")
	var turf:=IrishMeadowArt.turf_material(web)
	after.append(turf)
	before.append(make_baseline(turf,base_shader))
	for item in backdrop:
		var mat:=turf.duplicate() as ShaderMaterial;mat.set_shader_parameter("distant_backdrop",true)
		after.append(mat);before.append(make_baseline(mat,base_shader))
	check(ground!=null and backdrop.size()==4,"authored production terrain and four exact backdrop meshes")
	var count:=0
	for u in turf.shader.get_shader_uniform_list():
		if u.type==TYPE_OBJECT and turf.get_shader_parameter(u.name) is Texture2D:count+=1
	check((count==5 if web else count==12),"actual terrain texture sampler resource count="+str(count))
	var vegetation:=IrishMeadowArt.new()
	world.add_child(vegetation)
	vegetation.build(world,false,web,Rect2(Vector2(-20,-20),Vector2(70,40)) if capture else Rect2())
	camera=Camera3D.new();root.add_child(camera);camera.current=true;camera.far=1500
	if not WebProfile.compatibility():camera.attributes=world.exposure
	position_view(false)
	if capture and (args.has("--shadow-probe") or args.has("--with-prop")):
		shadow_prop=load("res://assets/models/boulder.glb").instantiate()
		world.add_child(shadow_prop)
		# Authentic scan mesh, with a fixed test seat; diagnostic only.
		shadow_prop.position=Vector3(3.0,world.height(3.0,-5.7),-5.7)
		shadow_prop.scale=Vector3.ONE*.85
	for i in 4:await physics_frame
	var coordinates:Array[Vector2]=[]
	var old_heights:Array[float]=[]
	var rng:=RandomNumberGenerator.new();rng.seed=1964
	for i in 100:
		var p:=Vector2(rng.randf_range(-50,295),rng.randf_range(-112,112));coordinates.append(p);old_heights.append(ray(p.x,p.y))
	check(old_heights.all(func(h):return is_finite(h)),"all 100 real baseline ground raycasts resolve")
	apply_mats(before)
	ground.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if WebProfile.compatibility():
		world.env.fog_density=.0008;world.env.fog_sun_scatter=.12
		world.env.fog_light_color=Color("#a4bbc8")
	if capture:
		vegetation.visible=false;await snap("01-existing-wide-bare")
		if not small_forward:vegetation.visible=true;position_view(true);await snap("02-existing-close-meadow")
		vegetation.visible=false
	apply_mats(after)
	ground.cast_shadow=after_caster
	world.env.fog_density=after_fog.x;world.env.fog_sun_scatter=after_fog.y;world.env.fog_sky_affect=after_fog.z
	world.env.fog_light_color=after_fog_color
	if capture:
		position_view(false);await snap("03-refined-wide-bare")
		if args.has("--shadow-probe"):
			var sun:=world.get_children().filter(func(n):return n is DirectionalLight3D)[0] as DirectionalLight3D
			ground.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			sun.shadow_enabled=false
			await snap("probe-no-sun-shadow")
			sun.shadow_enabled=true
			sun.shadow_normal_bias=.85
			sun.shadow_bias=.09
			await snap("probe-adjusted-bias")
			sun.shadow_normal_bias=.42;sun.shadow_bias=.043
			ground.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			await snap("probe-ground-no-caster")
			for item in shadow_prop.find_children("*","MeshInstance3D",true,false):item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			await snap("probe-ground-no-caster-prop-no-caster")
			for item in shadow_prop.find_children("*","MeshInstance3D",true,false):item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			ground.cast_shadow=after_caster
		if not small_forward:vegetation.visible=true;position_view(true);await snap("04-refined-close-meadow")
	var max_delta:=0.0
	for i in coordinates.size():
		var p:=coordinates[i];var h:=ray(p.x,p.y)
		if not is_finite(h):max_delta=INF;break
		max_delta=maxf(max_delta,absf(h-old_heights[i]))
	check(max_delta<.000001,"all actual terrain physical collision rays unchanged; max delta="+str(max_delta))
	check(vegetation.instances>100 and vegetation.counts.size()>=10,"authentic vegetation geometry budget remains")
	print("IRISH_TURF_RESULT ",JSON.stringify({"web":web,"checks":checks,"failures":failures,"texture_budget":count,"collision_delta_m":max_delta,"vegetation_instances":vegetation.instances,"vegetation_batches":vegetation.cells.size(),"geometry_submission_triangles":vegetation.source_triangles}))
	world.queue_free();camera.queue_free()
	for i in 3:await process_frame
	quit(failures)
