extends SceneTree
## Tiny actual native renderer causal probe. Synthetic static geometry only,
## no game scene, physics, foliage art, or runtime setting change.
var drawn:=0
var rows:Array[Dictionary]=[]
var out:=""
var failures:=0
var mat:ShaderMaterial
var cam:Camera3D
func _initialize()->void:call_deferred("run")
func on_draw()->void:drawn+=1
func check(ok:bool,label:String)->void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func arg(key:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key+"="):return a.trim_prefix(key+"=")
	return ""
func quality()->bool:
	return root.use_taa and root.msaa_3d==Viewport.MSAA_2X and is_equal_approx(root.scaling_3d_scale,1.0) and DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus" and RenderingServer.get_current_rendering_driver_name()=="vulkan"
func draw()->void:
	var before:=drawn
	check(quality() and not RenderingServer.render_loop_enabled,"actual native quality before manually forced draw")
	RenderingServer.force_draw(true,1.0/60.0);RenderingServer.force_sync()
	if drawn==before:await process_frame
	check(drawn==before+1 and quality(),"one actual frame_post_draw and quality unchanged")
func snapshot(label:String,bend:float,phase_matched:bool)->void:
	if phase_matched:
		while drawn%16!=0 and failures==0:await draw()
		var before:=drawn
		# Official4.8 viewport_set_use_taa calls reconfigure; RD configure
		# cleans old buffers. No rendered disabled-TAA frame.
		root.use_taa=false;root.use_taa=true
		RenderingServer.force_sync()
		check(drawn==before and quality(),"same actual enabled TAA quality after undrawn history reset")
	var start:=drawn
	mat.set_shader_parameter("bend",bend)
	for i in 3:await draw()
	var img:=root.get_texture().get_image()
	check(img!=null and not img.is_empty() and img.get_size()==Vector2i(1280,720),"actual native full-size frame")
	if failures>0:return
	var file:=out.path_join(label+".png")
	check(img.save_png(file)==OK,"native raw PNG")
	rows.append({"label":label,"bend":bend,"phase_matched":phase_matched,"start_drawn":start,"end_drawn":drawn,"phase":drawn%16,"png":label+".png","sha256":FileAccess.get_sha256(file),"quality":{"taa":root.use_taa,"msaa":int(root.msaa_3d),"scale":root.scaling_3d_scale,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name()},"camera":str(cam.global_transform),"fov":cam.fov})
func run()->void:
	out=arg("--capture-dir")
	if out.is_empty():quit(2);return
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled=false
	RenderingServer.frame_post_draw.connect(on_draw)
	root.use_taa=true;root.msaa_3d=Viewport.MSAA_2X;root.scaling_3d_scale=1.
	root.size=Vector2i(1280,720)
	check(quality(),"actual native Forward+ TAA2xMSAA scale1")
	if failures>0:quit(1);return
	var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color(.4,.55,.72);env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color.WHITE;env.environment.ambient_light_energy=.8;root.add_child(env)
	var sun:=DirectionalLight3D.new();root.add_child(sun);sun.rotation_degrees=Vector3(-50.,-28.,0.);sun.light_energy=.8
	var terrain:=MeshInstance3D.new();var plane:=PlaneMesh.new();plane.size=Vector2(4,4);terrain.mesh=plane;var soil:=StandardMaterial3D.new();soil.albedo_color=Color(.12,.19,.075);soil.roughness=.85;terrain.material_override=soil;root.add_child(terrain)
	var m:=ArrayMesh.new();var data:Array=[];data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3(-.007,0,0),Vector3(.007,0,0),Vector3(-.008,.12,0),Vector3(.008,.12,0),Vector3(-.004,.21,0),Vector3(.004,.21,0),Vector3(0,.27,0)])
	data[Mesh.ARRAY_NORMAL]=PackedVector3Array([Vector3.UP,Vector3.UP,Vector3.UP,Vector3.UP,Vector3.UP,Vector3.UP,Vector3.UP])
	data[Mesh.ARRAY_INDEX]=PackedInt32Array([0,2,1,1,2,3,2,4,3,3,4,5,4,6,5])
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	var shader:=Shader.new()
	shader.code="shader_type spatial;render_mode cull_disabled;uniform float bend=0.;void vertex(){float w=clamp(VERTEX.y/.27,0.,1.);VERTEX.x+=bend*.22*w*w;VERTEX.y*=1.-bend*.65*w;}void fragment(){ALBEDO=vec3(.11,.38,.04);ROUGHNESS=.82;}"
	mat=ShaderMaterial.new();mat.shader=shader;m.surface_set_material(0,mat)
	var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=m;mm.instance_count=225
	var rng:=RandomNumberGenerator.new();rng.seed=91735
	for i in mm.instance_count:
		var x:float=float(i%15)*.15-1.05+rng.randf_range(-.035,.035);var z:float=float(i/15)*.15-1.05+rng.randf_range(-.035,.035)
		mm.set_instance_transform(i,Transform3D(Basis(Vector3.UP,rng.randf()*TAU),Vector3(x,0,z)))
	mm.custom_aabb=AABB(Vector3(-2,-.1,-2),Vector3(4,1,4))
	var leaves:=MultiMeshInstance3D.new();leaves.multimesh=mm;root.add_child(leaves)
	cam=Camera3D.new();root.add_child(cam);cam.global_position=Vector3(1.7,.8,1.8);cam.look_at(Vector3(0,.08,0));cam.fov=52.;cam.make_current()
	await process_frame
	for i in 3:await draw()
	await snapshot("legacy-on",.85,false);await snapshot("legacy-off",0.,false);await snapshot("legacy-restored",.85,false)
	await snapshot("phase-on",.85,true);await snapshot("phase-control",.85,true);await snapshot("phase-off",0.,true);await snapshot("phase-restored",.85,true)
	var f:=FileAccess.open(out.path_join("evidence.json"),FileAccess.WRITE)
	if f==null:quit(3);return
	f.store_string(JSON.stringify({"scope":"tiny synthetic static geometry, actual native raster; no gameplay or grass art", "checks_failed":failures,"all_drawn":drawn,"rows":rows}, "\t"));f.close()
	quit(1 if failures>0 else 0)
