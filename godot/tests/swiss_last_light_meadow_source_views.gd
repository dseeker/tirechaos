extends SceneTree
## Actual full official Poly Haven CC0 source palette, no procedural plant geometry.
const ROOT="res://assets/swiss_last_light_meadow/"
var out:=""
var stage:Node3D
var cam:Camera3D
var current:Node3D
var rows:Array[Dictionary]=[]
var source_meshes:Dictionary={}
var patch_row:Dictionary={}
func _initialize()->void:call_deferred("_run")
func v(p:Vector3)->Array:return [p.x,p.y,p.z]
func _tris(mesh:Mesh)->int:
	var count:=0
	for i in mesh.get_surface_count():
		var a:=mesh.surface_get_arrays(i)
		count+=int((a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX]!=null else a[Mesh.ARRAY_VERTEX].size())/3)
	return count
func _nodes(n:Node3D)->Array[Node]:
	var parts:=n.find_children("*","MeshInstance3D",true,false)
	if n is MeshInstance3D:parts.push_front(n)
	return parts
func _read_model(obj:Node3D,asset:String)->Dictionary:
	var b:=AABB();var first:=true;var total:=0;var variants:Array=[];var valid:=true
	var meshes:Dictionary={}
	for n in _nodes(obj):
		var mi:=n as MeshInstance3D
		if mi.mesh==null:valid=false;continue
		var bounds:=mi.global_transform*mi.mesh.get_aabb()
		b=bounds if first else b.merge(bounds);first=false
		var local:=mi.mesh.get_aabb()
		var count:=_tris(mi.mesh);total+=count
		var mats:Array=[]
		for i in mi.mesh.get_surface_count():
			var m:=mi.mesh.surface_get_material(i) as StandardMaterial3D
			if m==null:valid=false;continue
			var mat:Dictionary={"name":m.resource_name,"albedo":m.albedo_texture!=null,"normal":m.normal_enabled and m.normal_texture!=null,"roughness":m.roughness_texture!=null,"alpha_mode":m.transparency}
			valid=valid and mat.albedo and mat.normal and mat.roughness
			mats.append(mat)
		var key:=str(mi.name)
		meshes[key]=mi.mesh
		variants.append({"node":key,"tris":count,"local_bounds":[v(local.position),v(local.size)],"source_display_transform":[v(mi.global_position),v(mi.global_basis.x),v(mi.global_basis.y),v(mi.global_basis.z)],"materials":mats})
	source_meshes[asset]=meshes
	return {"asset":asset,"triangles":total,"variants":variants,"valid":valid and not first,"bounds":b}
func _ground(size:float,source_texture:bool)->MeshInstance3D:
	var node:=MeshInstance3D.new();var plane:=PlaneMesh.new();plane.size=Vector2.ONE*size;node.mesh=plane
	var mat:=StandardMaterial3D.new();mat.albedo_color=Color("#78827f");mat.roughness=.95
	if source_texture:
		mat.albedo_color=Color.WHITE
		mat.albedo_texture=load("res://assets/terrain/leafy_grass_albedo.jpg")
		mat.normal_texture=load("res://assets/terrain/leafy_grass_normal.jpg");mat.normal_enabled=true
		mat.uv1_scale=Vector3.ONE*size/2.
	node.material_override=mat
	return node
func _render(name:String,eye:Vector3,focus:Vector3,fov:float)->bool:
	cam.global_position=eye;cam.look_at(focus);cam.fov=fov
	for i in 8:await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	return im.save_png(out.path_join(name+".png"))==OK
func _make_patch()->Dictionary:
	var rng:=RandomNumberGenerator.new();rng.seed=726625
	var patch:=Node3D.new();patch.name="ActualSourceMeadowPatch";stage.add_child(patch)
	var g1:Dictionary=source_meshes["grass_medium_01"];var g2:Dictionary=source_meshes["grass_medium_02"]
	var low:Array=[];var dense:Array=[];var tall:Array=[];var g2a:Array=g2.values()
	for key in g1:
		if "small" in key or "mid" in key:low.append(g1[key])
		elif "large" in key:dense.append(g1[key])
		elif "tall" in key:tall.append(g1[key])
	if low.is_empty() or dense.is_empty() or tall.is_empty() or g2a.size()!=5:return {}
	var groups:Dictionary={}
	var nx:=14;var step:=.145
	for z in nx:
		for x in nx:
			var p:=Vector2((float(x)-(nx-1)*.5)*step,(float(z)-(nx-1)*.5)*step)+Vector2(rng.randf_range(-.035,.035),rng.randf_range(-.035,.035))
			var r:=rng.randf();var pool:Array=low if r<.52 else dense if r<.66 else g2a if r<.88 else tall
			var mesh:Mesh=pool[rng.randi_range(0,pool.size()-1)]
			if not groups.has(mesh):groups[mesh]=[]
			var aabb:=mesh.get_aabb()
			groups[mesh].append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU),Vector3(p.x,-aabb.position.y,p.y)))
	var weeds:Array=source_meshes["weed_plant_02"].values()
	var ferns:Array=source_meshes["fern_02"].values()
	for i in 22:
		var angle:=rng.randf()*TAU;var r:=rng.randf_range(.8,1.3);var p:=Vector2(cos(angle),sin(angle))*r
		var mesh:Mesh=weeds[rng.randi_range(0,weeds.size()-1)]
		if not groups.has(mesh):groups[mesh]=[]
		groups[mesh].append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU),Vector3(p.x,-mesh.get_aabb().position.y,p.y)))
	for i in 4:
		var angle:=.2+float(i)*.67;var p:=Vector2(cos(angle),sin(angle))*1.16
		var mesh:Mesh=ferns[i%ferns.size()]
		if not groups.has(mesh):groups[mesh]=[]
		groups[mesh].append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU),Vector3(p.x,-mesh.get_aabb().position.y,p.y)))
	var count:=0;var tris:=0;var max_root_error:=0.
	for mesh:Mesh in groups:
		var poses:Array=groups[mesh]
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=mesh;mm.instance_count=poses.size()
		for i in poses.size():mm.set_instance_transform(i,poses[i])
		var node:=MultiMeshInstance3D.new();node.multimesh=mm;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON;patch.add_child(node)
		count+=mm.instance_count;tris+=_tris(mm.mesh)*mm.instance_count
		for i in mm.instance_count:
			max_root_error=maxf(max_root_error,absf(mm.get_instance_transform(i).origin.y+mm.mesh.get_aabb().position.y))
	patch.add_child(_ground(3.5,true))
	return {"source_actual_instances":count,"actual_source_triangles":tris,"batches":groups.size(),"max_root_error_m":max_root_error,"geometry":"All complete official source mesh variants, no source thinning, no generated plant vertices, actual native source metres.","patch":patch}
func _run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
	if out.is_empty() or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus":quit(2);return
	DirAccess.make_dir_recursive_absolute(out)
	stage=Node3D.new();root.add_child(stage);root.use_taa=true
	var we:=WorldEnvironment.new();var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR;env.background_color=Color("#b8c5cc");env.background_energy_multiplier=1.
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#e2e8ff");env.ambient_light_energy=.7
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	we.environment=env;stage.add_child(we)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-38.,-42.,0.);sun.light_color=Color("#fff6e8");sun.light_energy=1.8;sun.light_intensity_lux=78000.;sun.shadow_enabled=true;stage.add_child(sun)
	var fill:=DirectionalLight3D.new();fill.rotation_degrees=Vector3(-28.,134.,0.);fill.light_energy=.45;fill.light_intensity_lux=13000.;fill.light_color=Color("#cfdfff");stage.add_child(fill)
	cam=Camera3D.new();cam.fov=38.;cam.near=.025;cam.far=100.;stage.add_child(cam);cam.current=true
	var attrs:=CameraAttributesPractical.new();attrs.exposure_multiplier=1.;attrs.auto_exposure_enabled=false;cam.attributes=attrs
	var cases:=[["grass_medium_01",17,24730],["grass_medium_02",5,7842],["fern_02",4,6232],["weed_plant_02",5,11116],["fir_sapling_medium",1,427645]]
	for c in cases:
		if is_instance_valid(current):current.queue_free();await process_frame
		var path:String=ROOT+str(c[0])+"/"+(str(c[0])+"_full.gltf" if c[0]!="fir_sapling_medium" else "fir_sapling_medium_c_full.gltf")
		var packed:=load(path) as PackedScene
		if packed==null:printerr("Missing actual source ",path);quit(3);return
		current=packed.instantiate() as Node3D;stage.add_child(current);await process_frame
		var row:=_read_model(current,c[0]);var b:AABB=row.bounds;row.erase("bounds")
		if not row.valid or row.triangles!=int(c[2]) or row.variants.size()!=int(c[1]):printerr("Source import wrong ",row);quit(4);return
		var alpha_ok:=true
		for variant in row.variants:
			var has_alpha:=false
			for mat in variant.materials:
				has_alpha=has_alpha or int(mat.alpha_mode)!=0
			alpha_ok=alpha_ok and has_alpha
		if not alpha_ok:printerr("Missing actual source alpha");quit(5);return
		row["alpha_valid"]=alpha_ok;row["path"]=path
		var ext:=maxf(b.size.x,maxf(b.size.y,b.size.z));var center:=b.get_center()
		var floor:=_ground(ext*3.,false);current.add_child(floor);floor.global_position=Vector3(center.x,b.position.y-.002*ext,center.z)
		var angle:=Vector3(.34,.88,1.).normalized() if c[0]!="fir_sapling_medium" else Vector3(.65,.24,1.).normalized()
		if not await _render(c[0],center+angle*ext*1.6,center,40.):quit(6);return
		rows.append(row);print("MEADOW SOURCE MODEL ",JSON.stringify(row))
	if is_instance_valid(current):current.queue_free();await process_frame
	patch_row=_make_patch()
	if patch_row.is_empty():quit(7);return
	patch_row.erase("patch")
	if patch_row.source_actual_instances!=222 or patch_row.actual_source_triangles>850000 or patch_row.max_root_error_m>.001:printerr("Source patch budget ",patch_row);quit(8);return
	if not await _render("actual-source-patch-low",Vector3(1.65,.67,2.1),Vector3(0,.13,0),43.):quit(9);return
	if not await _render("actual-source-patch-overhead",Vector3(1.4,2.65,1.9),Vector3(0,.08,0),42.):quit(10);return
	var f:=FileAccess.open(out.path_join("meadow-source-native.json"),FileAccess.WRITE)
	if f==null:quit(11);return
	f.store_string(JSON.stringify({"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"source_models":rows,"actual_source_patch":patch_row,"note":"Neutral imported source art demonstration only, not game screenshot"}, "  "))
	print("MEADOW SOURCE PATCH ",JSON.stringify(patch_row))
	print("MEADOW SOURCE IMPORT 5/5 actual-source patch 2/2")
	quit(0)
