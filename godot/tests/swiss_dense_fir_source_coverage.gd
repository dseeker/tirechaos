extends SceneTree
## Same-camera actual CC0 full-source needle coverage; no generated vegetation.
const DIR="res://assets/swiss_last_light/fir_tree_01/"
const RESOURCE=DIR+"fir_tree_01_b_full_hash_mesh.res"
var output:=""
var stage:Node3D
var cam:Camera3D
var current:Node3D
var rows:Array[Dictionary]=[]
func _initialize()->void:call_deferred("_run")
func v(p:Vector3)->Array:return [p.x,p.y,p.z]
func _mesh(n:Node3D)->MeshInstance3D:
	if n is MeshInstance3D:return n as MeshInstance3D
	var children:=n.find_children("*","MeshInstance3D",true,false)
	if children.size()!=1:return null
	return children[0] as MeshInstance3D
func _tris(m:ArrayMesh)->int:
	var count:=0
	for i in m.get_surface_count():
		var n:=m.surface_get_array_index_len(i)
		count+=int((n if n>0 else m.surface_get_array_len(i))/3)
	return count
func _set_materials(m:ArrayMesh,hash_mode:bool)->Array:
	var rows:Array=[]
	for i in m.get_surface_count():
		var original:=m.surface_get_material(i) as StandardMaterial3D
		if original==null:return []
		var mat:=original.duplicate() as StandardMaterial3D
		if mat.resource_name.contains("twig"):
			mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_HASH if hash_mode else BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			mat.alpha_scissor_threshold=.45
			mat.alpha_hash_scale=1.
		m.surface_set_material(i,mat)
		var paths:=[mat.albedo_texture.resource_path if mat.albedo_texture else "",mat.normal_texture.resource_path if mat.normal_texture else "",mat.roughness_texture.resource_path if mat.roughness_texture else ""]
		if paths.any(func(x):return str(x).is_empty() or not str(x).begins_with(DIR+"textures/")):return []
		rows.append({"name":mat.resource_name,"transparency":mat.transparency,"alpha_hash_scale":mat.alpha_hash_scale,"texture_paths":paths})
	return rows
func _run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
	if output.is_empty() or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus":quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	stage=Node3D.new();root.add_child(stage)
	root.use_taa=true
	var we:=WorldEnvironment.new();var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR;env.background_color=Color("#b8c5cc");env.background_energy_multiplier=1.
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#e2e8ff");env.ambient_light_energy=.7
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	we.environment=env;stage.add_child(we)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-38.,-42.,0.);sun.light_color=Color("#fff6e8");sun.light_energy=1.8;sun.light_intensity_lux=78000.
	sun.shadow_enabled=true;stage.add_child(sun)
	var fill:=DirectionalLight3D.new();fill.rotation_degrees=Vector3(-28.,134.,0.);fill.light_energy=.45;fill.light_intensity_lux=13000.;fill.light_color=Color("#cfdfff");stage.add_child(fill)
	var floor:=MeshInstance3D.new();var plane:=PlaneMesh.new();plane.size=Vector2(60.,60.);floor.mesh=plane
	var floor_mat:=StandardMaterial3D.new();floor_mat.albedo_color=Color("#78827f");floor_mat.roughness=.95;floor.material_override=floor_mat
	stage.add_child(floor);floor.position.y=-.12
	cam=Camera3D.new();cam.fov=38.;cam.near=.03;cam.far=200.;stage.add_child(cam);cam.current=true
	var attrs:=CameraAttributesPractical.new();attrs.exposure_multiplier=1.;attrs.auto_exposure_enabled=false;cam.attributes=attrs
	var cases:=[["C-original-mask","fir_tree_01_c_full.gltf",505494,false],["C-source-hash","fir_tree_01_c_full.gltf",505494,true],["B-original-mask","fir_tree_01_b_source_full.gltf",2300624,false],["B-source-hash","fir_tree_01_b_source_full.gltf",2300624,true]]
	var views:=[["whole",Vector3(14.,12.2,21.),Vector3(0.,7.1,0.),38.],["crown",Vector3(5.5,11.1,9.3),Vector3(0.,10.4,0.),48.]]
	var saved_size:=0
	for c in cases:
		if is_instance_valid(current):current.queue_free();await process_frame
		var packed:=load(DIR+c[1]) as PackedScene
		if packed==null:quit(3);return
		current=packed.instantiate() as Node3D;stage.add_child(current)
		var mi:=_mesh(current)
		if mi==null or not mi.mesh is ArrayMesh:quit(4);return
		var m:=mi.mesh.duplicate() as ArrayMesh
		mi.mesh=m
		var stats:=_set_materials(m,c[3])
		if stats.size()!=4 or _tris(m)!=int(c[2]):printerr("wrong actual material/triangle count ",stats);quit(5);return
		var b:=m.get_aabb()
		var row:Dictionary={"label":c[0],"mesh_tris":_tris(m),"bounds":[v(b.position),v(b.size)],"materials":stats,"views":[]}
		for view in views:
			cam.global_position=view[1];cam.look_at(view[2]);cam.fov=view[3]
			for i in 12:await RenderingServer.frame_post_draw
			var img:=root.get_texture().get_image()
			var name:=str(c[0])+"-"+str(view[0])+".png"
			var ok:=img.save_png(output.path_join(name))==OK
			if not ok:quit(6);return
			row.views.append({"name":view[0],"eye":v(cam.global_position),"basis":[v(cam.global_basis.x),v(cam.global_basis.y),v(cam.global_basis.z)],"fov":cam.fov,"pixels":[img.get_width(),img.get_height()],"file":name})
		rows.append(row)
		print("DENSE FIR ACTUAL ",JSON.stringify(row))
		if c[0]=="B-source-hash":
			var err:=ResourceSaver.save(m,RESOURCE,ResourceSaver.FLAG_COMPRESS)
			if err!=OK:printerr("compressed source resource save failed ",err);quit(7);return
			var file:=FileAccess.open(RESOURCE,FileAccess.READ)
			if file==null:quit(8);return
			saved_size=file.get_length()
			if saved_size<=0 or saved_size>95000000:printerr("actual compressed source too large ",saved_size);quit(9);return
			var reread:=ResourceLoader.load(RESOURCE,"ArrayMesh",ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
			if reread==null or _tris(reread)!=2300624:quit(10);return
			var again:=_set_materials(reread,true)
			if again.size()!=4 or reread.get_aabb()!=m.get_aabb():quit(11);return
			print("DENSE FIR NATIVE RESOURCE EXACT bytes=",saved_size," tris=",_tris(reread))
	var report:={"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"display":DisplayServer.get_name(),"taa":root.use_taa,"source_full_geometry":true,"compressed_native_mesh":RESOURCE,"compressed_native_bytes":saved_size,"rows":rows}
	var file:=FileAccess.open(output.path_join("dense-fir-native.json"),FileAccess.WRITE)
	if file==null:quit(12);return
	file.store_string(JSON.stringify(report,"  "))
	print("DENSE FIR SOURCE COVERAGE REVIEW 8/8")
	quit(0)
