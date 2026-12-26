extends SceneTree
## Actual IGN source-example geometry. No procedural terrain, no game integration.
const ROOT="res://assets/caldera_piton_source/"
var out:=""
var stage:Node3D
var cam:Camera3D
var current:MeshInstance3D
var rows:Array[Dictionary]=[]
func _initialize()->void:call_deferred("_run")
func v(p:Vector3)->Array:return [p.x,p.y,p.z]
func _sha(data:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(data);return h.finish().hex_encode()
func _actual_grid(height:PackedFloat32Array,n:int,step:float,datum:float)->ArrayMesh:
	# Pixel centres from the official native-source GeoTIFF. X east, +Z south,
	# Y measured orthometric elevation minus a constant. No vertical exaggeration.
	var extent:=float(n)*step
	var vertices:=PackedVector3Array();vertices.resize(n*n)
	var normals:=PackedVector3Array();normals.resize(n*n)
	var uv:=PackedVector2Array();uv.resize(n*n)
	for j in n:
		var jm:=maxi(0,j-1);var jp:=mini(n-1,j+1)
		for i in n:
			var idx:=j*n+i;var im:=maxi(0,i-1);var ip:=mini(n-1,i+1)
			vertices[idx]=Vector3((float(i)+.5)*step-extent*.5,height[idx]-datum,(float(j)+.5)*step-extent*.5)
			uv[idx]=Vector2((float(i)+.5)/float(n),(float(j)+.5)/float(n))
			var dx:=(height[j*n+ip]-height[j*n+im])/(float(ip-im)*step)
			var dz:=(height[jp*n+i]-height[jm*n+i])/(float(jp-jm)*step)
			normals[idx]=Vector3(-dx,1.,-dz).normalized()
	var idxs:=PackedInt32Array();idxs.resize((n-1)*(n-1)*6)
	var k:=0
	for j in n-1:
		for i in n-1:
			var a:=j*n+i;var b:=a+1;var c:=a+n+1;var d:=a+n
			idxs[k]=a;idxs[k+1]=b;idxs[k+2]=c;idxs[k+3]=a;idxs[k+4]=c;idxs[k+5]=d;k+=6
	var arr:=[];arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=vertices;arr[Mesh.ARRAY_NORMAL]=normals;arr[Mesh.ARRAY_TEX_UV]=uv;arr[Mesh.ARRAY_INDEX]=idxs
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	return mesh
func _measure(mesh:ArrayMesh,h:PackedFloat32Array,n:int,step:float,datum:float)->Dictionary:
	var arr:=mesh.surface_get_arrays(0);var vs:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
	var uv:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV];var norm:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
	var extent:=float(n)*step;var vertex_error:=0.;var uv_error:=0.;var normal_error:=0.;var checked:=0
	for a in 9:
		for b in 9:
			var i:=roundi((n-1)*float(a)/8.);var j:=roundi((n-1)*float(b)/8.);var idx:=j*n+i
			var target:=Vector3((i+.5)*step-extent*.5,h[idx]-datum,(j+.5)*step-extent*.5)
			var target_uv:=Vector2((i+.5)/float(n),(j+.5)/float(n))
			var im:=maxi(0,i-1);var ip:=mini(n-1,i+1);var jm:=maxi(0,j-1);var jp:=mini(n-1,j+1)
			var q:=Vector3(-(h[j*n+ip]-h[j*n+im])/(float(ip-im)*step),1.,-(h[jp*n+i]-h[jm*n+i])/(float(jp-jm)*step)).normalized()
			vertex_error=maxf(vertex_error,vs[idx].distance_to(target));uv_error=maxf(uv_error,uv[idx].distance_to(target_uv));normal_error=maxf(normal_error,norm[idx].distance_to(q));checked+=1
	return {"vertices":vs.size(),"triangles":int(arr[Mesh.ARRAY_INDEX].size()/3),"checked_posts":checked,"max_vertex_error_m":vertex_error,"max_uv_error":uv_error,"max_normal_error":normal_error}
func _shot(name:String)->bool:
	for i in 4:await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image();return im.save_png(out.path_join(name+".png"))==OK
func _run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
	if out.is_empty() or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus":quit(2);return
	DirAccess.make_dir_recursive_absolute(out)
	var manifest:Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"SOURCES.json"))
	if not manifest is Dictionary or manifest.areas.size()!=4:quit(3);return
	stage=Node3D.new();root.add_child(stage);root.use_taa=false
	var we:=WorldEnvironment.new();var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR;env.background_color=Color("#b2bec6");env.background_energy_multiplier=1.
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#e2e8ff");env.ambient_light_energy=.55
	env.tonemap_mode=Environment.TONE_MAPPER_LINEAR
	we.environment=env;stage.add_child(we)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-32.,-44.,0.);sun.light_color=Color("#fff6e8");sun.light_energy=1.1;sun.light_intensity_lux=60000.;sun.shadow_enabled=true;stage.add_child(sun)
	cam=Camera3D.new();cam.near=.3;cam.far=30000.;stage.add_child(cam);cam.current=true
	var attrs:=CameraAttributesPractical.new();attrs.exposure_multiplier=1.;attrs.auto_exposure_enabled=false;cam.attributes=attrs
	for area:Dictionary in manifest.areas:
		if is_instance_valid(current):current.queue_free();await process_frame
		var folder:=ROOT+str(area.id)+"/";var raw:=FileAccess.get_file_as_bytes(folder+"height.f32");var photo:=FileAccess.get_file_as_bytes(folder+"orthophoto.png")
		if _sha(raw)!=area.height_raw_sha256 or _sha(photo)!=area.photo_png_sha256:printerr("Source hash mismatch ",area.id);quit(4);return
		var h:=raw.to_float32_array();var n:=int(area.dem_n);var step:=float(area.dem.source_step_m);var datum:=float(area.datum_m);var extent:=float(area.extent_m)
		if h.size()!=n*n or not is_equal_approx(extent,n*step):quit(5);return
		var mesh:=_actual_grid(h,n,step,datum);var stats:=_measure(mesh,h,n,step,datum)
		if stats.vertices!=area.source_posts or stats.triangles!=area.actual_mesh_tris or stats.max_vertex_error_m>.002 or stats.max_uv_error>.00002 or stats.max_normal_error>.01:printerr("Native source grid mismatch ",stats);quit(6);return
		var src:=Image.new()
		if src.load_png_from_buffer(photo)!=OK or src.get_width()!=int(area.photo_n) or src.get_height()!=int(area.photo_n):quit(7);return
		src.generate_mipmaps()
		var tex:=ImageTexture.create_from_image(src)
		var photo_mat:=StandardMaterial3D.new();photo_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;photo_mat.albedo_texture=tex;photo_mat.albedo_color=Color.WHITE;photo_mat.cull_mode=BaseMaterial3D.CULL_DISABLED;photo_mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		var grey:=StandardMaterial3D.new();grey.albedo_color=Color(.42,.42,.42);grey.roughness=.94;grey.cull_mode=BaseMaterial3D.CULL_DISABLED
		current=MeshInstance3D.new();current.mesh=mesh;current.material_override=photo_mat;stage.add_child(current)
		var top:=float(area.actual_height_max_m)-datum;var rel:=float(area.actual_relief_m)
		# Exactly oriented map/photo registration view.
		cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.keep_aspect=Camera3D.KEEP_HEIGHT;cam.size=extent*1.04
		cam.global_position=Vector3(0.,top+extent,0.);cam.look_at(Vector3.ZERO,Vector3(0.,0.,-1.))
		var top_pose:=v(cam.global_position);var top_basis:=[v(cam.global_basis.x),v(cam.global_basis.y),v(cam.global_basis.z)]
		if not await _shot(str(area.id)+"-top-aligned"):quit(8);return
		# From the actual measured lower sector toward the measured upper
		# sector, using exact source-space metre dimensions.
		var low:Vector2=Vector2(area.min_local[0],area.min_local[2]);var high:Vector2=Vector2(area.max_local[0],area.max_local[2])
		var direction:Vector2=(low-high).normalized()
		if direction.length()<.1:direction=Vector2(-1.,1.).normalized()
		var eye:=Vector3(direction.x*extent*.88,top+extent*.36,direction.y*extent*.88);var focus:=Vector3(0.,rel*.46,0.)
		cam.projection=Camera3D.PROJECTION_PERSPECTIVE;cam.fov=52.;cam.global_position=eye;cam.look_at(focus)
		var oblique_basis:=[v(cam.global_basis.x),v(cam.global_basis.y),v(cam.global_basis.z)]
		if not await _shot(str(area.id)+"-actual-photocolor"):quit(9);return
		current.material_override=grey
		if not await _shot(str(area.id)+"-actual-relief"):quit(10);return
		rows.append({"id":area.id,"stats":stats,"source_height_sha256":area.height_raw_sha256,"source_photo_sha256":area.photo_png_sha256,"extent_m":extent,"source_vertical_relief_m":rel,"source_grid_m":step,"top_eye":top_pose,"top_basis":top_basis,"top_size":extent*1.04,"oblique_eye":v(eye),"oblique_focus":v(focus),"oblique_basis":oblique_basis,"oblique_fov":cam.fov,"pixels":[root.size.x,root.size.y],"note":"Same exact measured geometry; photo-color unshaded to avoid double-lighting source aerial shadow, neutral matte geometry shows genuine relief. No measured micro PBR or fictional lava."})
		print("PITON NATIVE SOURCE GRID ",JSON.stringify(rows.back()))
	var file:=FileAccess.open(out.path_join("native-piton-source.json"),FileAccess.WRITE)
	if file==null:quit(11);return
	file.store_string(JSON.stringify({"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"display":DisplayServer.get_name(),"areas":rows,"not_gameplay":true,"same_source_coordinate_orientation":"x east, z south, y absolute elevation minus datum, north up for exact top-view alignment"},"  "))
	print("PITON NATIVE SOURCE 4/4 grids, 12/12 actual views")
	quit(0)
