extends SceneTree
## Actual imported Poly Haven scan previews; neutral studio, not stage scenery.
var out:=""
var stage:Node3D
var cam:Camera3D
var active:Node3D
var rows:Array[Dictionary]=[]
var total_ok:=true
func _initialize()->void:call_deferred("_run")
func v(p:Vector3)->Array:return [p.x,p.y,p.z]
func _model_stats(root_node:Node3D)->Dictionary:
	var bounds:=AABB();var first:=true;var tris:=0;var materials:=[];var valid:=true
	var nodes:=root_node.find_children("*","MeshInstance3D",true,false)
	if root_node is MeshInstance3D:nodes.push_front(root_node)
	for item in nodes:
		var mi:=item as MeshInstance3D
		if mi.mesh==null:valid=false;continue
		var b:=mi.global_transform*mi.mesh.get_aabb()
		bounds=b if first else bounds.merge(b);first=false
		tris+=int(mi.mesh.get_faces().size()/3)
		for s in mi.mesh.get_surface_count():
			var m:=mi.mesh.surface_get_material(s) as StandardMaterial3D
			if m==null:valid=false;continue
			var albedo:=m.albedo_texture!=null
			var normal:=m.normal_enabled and m.normal_texture!=null
			var rough:=m.roughness_texture!=null
			var alpha:=m.transparency
			materials.append({"name":m.resource_name,"albedo":albedo,"normal":normal,"roughness":rough,"alpha_mode":alpha})
			valid=valid and albedo and normal and rough
	return {"aabb_min":v(bounds.position),"aabb_size":v(bounds.size),"triangles":tris,"materials":materials,"valid":valid and not first,"bounds":bounds}
func _run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
	if out.is_empty() or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus":
		printerr("Actual native Forward+ display required");quit(2);return
	DirAccess.make_dir_recursive_absolute(out)
	stage=Node3D.new();root.add_child(stage)
	var we:=WorldEnvironment.new();var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR;env.background_color=Color("#b8c5cc");env.background_energy_multiplier=1.
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#e2e8ff");env.ambient_light_energy=.7
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	we.environment=env;stage.add_child(we)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-38.,-42.,0.);sun.light_color=Color("#fff6e8");sun.light_energy=1.8;sun.light_intensity_lux=78000.
	sun.shadow_enabled=true;stage.add_child(sun)
	var fill:=DirectionalLight3D.new();fill.rotation_degrees=Vector3(-28.,134.,0.);fill.light_energy=.45;fill.light_intensity_lux=13000.;fill.light_color=Color("#cfdfff");stage.add_child(fill)
	cam=Camera3D.new();cam.fov=38.;cam.near=.03;cam.far=200.;stage.add_child(cam);cam.current=true
	var attrs:=CameraAttributesPractical.new();attrs.exposure_multiplier=1.;attrs.auto_exposure_enabled=false;cam.attributes=attrs
	const ASSET="res://assets/swiss_last_light/"
	var cases:=[
		["01-fir-full",ASSET+"fir_tree_01/fir_tree_01_c_full.gltf",505494,505494],
		["02-fir-near",ASSET+"fir_tree_01/fir_tree_01_c_near.gltf",40000,125000],
		["03-fir-mid",ASSET+"fir_tree_01/fir_tree_01_c_mid.gltf",9000,55000],
		["04-pine-small-full",ASSET+"pine_sapling_small/pine_sapling_small_b_full.gltf",122235,122235],
		["05-pine-small-near",ASSET+"pine_sapling_small/pine_sapling_small_b_near.gltf",14000,50000],
		["06-pine-small-mid",ASSET+"pine_sapling_small/pine_sapling_small_b_mid.gltf",3500,20000],
		["07-rock-face",ASSET+"rock_face_02/rock_face_02_2k.gltf",29566,29566],
		["08-rock-moss-set",ASSET+"rock_moss_set_01/rock_moss_set_01_2k.gltf",63127,63127],
	]
	for c in cases:
		if is_instance_valid(active):
			active.queue_free();await process_frame
		var p:=load(c[1]) as PackedScene
		if p==null:printerr("Missing actual source asset ",c[1]);quit(3);return
		active=p.instantiate() as Node3D;stage.add_child(active)
		await process_frame
		var stats:=_model_stats(active);var bounds:AABB=stats.bounds;stats.erase("bounds")
		stats["label"]=c[0];stats["path"]=c[1]
		var ext:=maxf(bounds.size.x,maxf(bounds.size.y,bounds.size.z))
		var center:=bounds.get_center()
		var floor:=MeshInstance3D.new();var plane:=PlaneMesh.new();plane.size=Vector2.ONE*ext*4.;floor.mesh=plane
		var floor_mat:=StandardMaterial3D.new();floor_mat.albedo_color=Color("#78827f");floor_mat.roughness=.95;floor.material_override=floor_mat
		active.add_child(floor);floor.global_position=Vector3(center.x,bounds.position.y-.035*ext,center.z)
		var is_tree:=str(c[1]).contains("fir_tree") or str(c[1]).contains("pine_sapling")
		var angle:=Vector3(.68,.24,1.).normalized() if is_tree else Vector3(.74,.58,1.).normalized()
		cam.global_position=center+angle*ext*1.72;cam.look_at(center)
		for i in 4:await RenderingServer.frame_post_draw
		var img:=root.get_texture().get_image();var ok:=img.save_png(out.path_join(str(c[0])+".png"))==OK
		stats["pixels"]=[img.get_width(),img.get_height()]
		stats["valid"]=stats.valid and stats.triangles>=int(c[2]) and stats.triangles<=int(c[3]) and ok
		if is_tree:
			var leaf_alpha:=false
			for info in stats.materials:
				if str(info.name).contains("twig"):leaf_alpha=leaf_alpha or int(info.alpha_mode)!=0
			stats["actual_alpha"]=leaf_alpha;stats["valid"]=stats.valid and leaf_alpha
		rows.append(stats);total_ok=total_ok and stats.valid
		print("SWISS SOURCE IMPORT ",JSON.stringify(stats))
	var report:={"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"display":DisplayServer.get_name(),"actual_source_models":rows,"note":"Neutral isolated actual Godot asset preview, not stage/gameplay"}
	var f:=FileAccess.open(out.path_join("source-import.json"),FileAccess.WRITE)
	if f==null:quit(4);return
	f.store_string(JSON.stringify(report,"  "))
	print("SWISS SOURCE ASSET IMPORT ",rows.size(),"/",rows.size()," valid=",total_ok)
	quit(0 if total_ok else 5)
