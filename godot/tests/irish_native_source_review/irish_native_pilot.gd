extends SceneTree
## Isolated artifact-only native source and real rigid-body tire fixture.
## No live game or career UI modified. No synthetic terrain elevation.
const SOURCE="res://source/"
const NX=641
const STEP=.5
const O=Vector2(-230.,-70.)
var near_data:PackedFloat32Array
var far_data:PackedFloat32Array
var info:Dictionary
var scene:Node3D
var ground:StaticBody3D
var tire:TireDeformableBody
var hero:ShaderMaterial
var finish:TireFinish
var cam:Camera3D
var lens:CameraAttributesPhysical
var spec:Dictionary=TireSpec.SPECS[0]
var heading:=Vector3(-200,0,-25).normalized()
var area_mask:Image
var grass_count:=0;var stone_count:=0;var near_triangles:=0;var far_triangles:=0
var source_contacts:=0;var peak_speed:=0.;var min_clearance:=1e6
var output: String
var pose_reports:Array=[]
var flags:=OS.get_cmdline_user_args()
var arm:="baseline"
var compact:=false
var active_env:WorldEnvironment
var active_sun:DirectionalLight3D
var meters:Array=[]
var source_texture_witness:Dictionary={}
var near_mat:ShaderMaterial
var far_mat:ShaderMaterial
func _initialize()->void:call_deferred("run")
func fail(s:String)->void:
	printerr("IRISH_PILOT_FAIL ",s);quit(2)
func height(q:Vector2)->float:
	var uv:Vector2=(q-O)/STEP
	var i:=clampi(floori(uv.x),0,NX-2);var j:=clampi(floori(uv.y),0,NX-2)
	var f:=Vector2(clampf(uv.x-i,0,1),clampf(uv.y-j,0,1))
	# Actual triangulated grid interpolator: triangles a,b,c / b,d,c.
	var a:=near_data[j*NX+i];var b:=near_data[j*NX+i+1];var c:=near_data[(j+1)*NX+i];var d:=near_data[(j+1)*NX+i+1]
	if f.x+f.y<=1.:return a+(b-a)*f.x+(c-a)*f.y
	return d+(c-d)*(1.-f.x)+(b-d)*(1.-f.y)
func normal(q:Vector2)->Vector3:
	return Vector3(-(height(q+Vector2(.5,0))-height(q-Vector2(.5,0))),1.,-(height(q+Vector2(0,.5))-height(q-Vector2(0,.5)))).normalized()
func valid(q:Vector2)->bool:return q.x>O.x+.5 and q.x<O.x+319.5 and q.y>O.y+.5 and q.y<O.y+319.5
func texture_param(m:ShaderMaterial,key:String,path:String)->void:m.set_shader_parameter(key,load(path))
func prepare_materials()->void:
	near_mat=ShaderMaterial.new();near_mat.shader=preload("res://shaders/irish_native_green_source.gdshader") if arm=="source" else preload("res://shaders/irish_native_meadow.gdshader")
	texture_param(near_mat,"roles",SOURCE+"roles.png")
	for a in [["leafy_color","terrain/leafy_grass_albedo.jpg"],["leafy_normal","terrain/leafy_grass_normal.jpg"],["leafy_orm","irish_surface/leafy_grass_orm.jpg"],["sparse_color","irish_surface/sparse_grass_albedo.jpg"],["sparse_normal","irish_surface/sparse_grass_normal.jpg"],["sparse_orm","irish_surface/sparse_grass_orm.jpg"],["path_color","irish_surface/grass_path_3_albedo.jpg"],["path_normal","irish_surface/grass_path_3_normal.jpg"],["path_orm","irish_surface/grass_path_3_orm.jpg"]]:
		if arm=="source" and str(a[0]).begins_with("sparse_"):continue
		texture_param(near_mat,a[0],"res://assets/"+a[1])
	if arm=="source":
		for a in [["green_color","short_grass_albedo.jpg"],["green_normal","short_grass_normal.jpg"],["green_ao","short_grass_ao.jpg"],["green_rough","short_grass_roughness.jpg"]]:texture_param(near_mat,a[0],"res://assets/terrain/"+a[1])
	far_mat=ShaderMaterial.new();far_mat.shader=preload("res://shaders/irish_native_context.gdshader");texture_param(far_mat,"grass_color","res://assets/terrain/short_grass_albedo.jpg" if arm=="source" else "res://assets/terrain/leafy_grass_albedo.jpg")
	for p in ["res://assets/terrain/leafy_grass_albedo.jpg","res://assets/irish_surface/sparse_grass_albedo.jpg","res://assets/terrain/short_grass_albedo.jpg"]:
		var texture:=load(p) as Texture2D;var im:=texture.get_image()
		if im.is_compressed():im.decompress()
		var red:Array[float]=[];var green:Array[float]=[];var blue:Array[float]=[]
		for y in range(0,im.get_height(),16):
			for x in range(0,im.get_width(),16):
				var c:=im.get_pixel(x,y);red.append(c.r);green.append(c.g);blue.append(c.b)
		red.sort();green.sort();blue.sort();source_texture_witness[p]={"sha256":FileAccess.get_sha256(p),"dimensions":[im.get_width(),im.get_height()],"sampled_source_rgb_median_0_1":[red[red.size()/2],green[green.size()/2],blue[blue.size()/2]],"note":"decoded source texture, shader source_color for physical conversion; not display frame"}
func mesh_grid(data:PackedFloat32Array,nx:int,nz:int,x0:int,z0:int,w:int,h:int,offset:Vector2,step:float,outer:bool)->ArrayMesh:
	var v:=PackedVector3Array();var n:=PackedVector3Array();var tangent:=PackedFloat32Array();var idx:=PackedInt32Array();var uv:=PackedVector2Array()
	v.resize(w*h);n.resize(w*h);tangent.resize(w*h*4);uv.resize(w*h)
	for j in h:
		for i in w:
			var xi:=i+x0;var zi:=j+z0;var p:=j*w+i;var k:=zi*nx+xi
			var x:=offset.x+xi*step;var z:=offset.y+zi*step;v[p]=Vector3(x,data[k],z);uv[p]=Vector2(x,z)
			var dx:float=(data[zi*nx+mini(nx-1,xi+1)]-data[zi*nx+maxi(0,xi-1)])/(step*2.)
			var dz:float=(data[mini(nz-1,zi+1)*nx+xi]-data[maxi(0,zi-1)*nx+xi])/(step*2.)
			n[p]=Vector3(-dx,1.,-dz).normalized();var t:=Vector3(1.,dx,0.).normalized();tangent[p*4]=t.x;tangent[p*4+1]=t.y;tangent[p*4+2]=t.z;tangent[p*4+3]=1.
	for j in h-1:
		for i in w-1:
			if outer:
				var q:=offset+Vector2(i+x0,j+z0)*step
				if q.x>=O.x and q.x<O.x+320. and q.y>=O.y and q.y<O.y+320.:continue
			var a:=j*w+i;var b:=a+1;var c:=a+w;var d:=c+1
			idx.append_array(PackedInt32Array([a,b,c,b,d,c]))
	var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX);arrays[Mesh.ARRAY_VERTEX]=v;arrays[Mesh.ARRAY_NORMAL]=n;arrays[Mesh.ARRAY_TANGENT]=tangent;arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_INDEX]=idx
	var m:=ArrayMesh.new();m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	if outer:far_triangles+=idx.size()/3
	else:near_triangles+=idx.size()/3
	return m
func build_terrain()->void:
	ground=StaticBody3D.new();ground.name="OPW_ActualBareEarthCollision";var pm:=PhysicsMaterial.new();pm.friction=.91;pm.bounce=.06;ground.physics_material_override=pm;scene.add_child(ground)
	for j in 2:
		for i in 2:
			var mesh:=mesh_grid(near_data,NX,NX,i*320,j*320,321,321,O,STEP,false)
			var mi:=MeshInstance3D.new();mi.mesh=mesh;mi.material_override=near_mat;ground.add_child(mi)
			var col:=CollisionShape3D.new();col.shape=mesh.create_trimesh_shape();ground.add_child(col)
	var dims:Array=info.far_dims;var o:=Vector2(info.far_origin_xz[0],info.far_origin_xz[1]);var far:=MeshInstance3D.new()
	far.mesh=mesh_grid(far_data,int(dims[1]),int(dims[0]),0,0,int(dims[1]),int(dims[0]),o,float(info.far_step_m),true);far.material_override=far_mat;far.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;scene.add_child(far)
func role(q:Vector2)->Color:
	var uv:Vector2=(q-O)/320.;return area_mask.get_pixel(clampi(int(uv.x*640),0,639),clampi(int(uv.y*640),0,639))
func variants(id:String)->Array[Mesh]:
	var path:="res://assets/swiss_last_light_meadow/"+id+"/"+id+"_full.gltf";var out:Array[Mesh]=[]
	var packed:=load(path) as PackedScene
	if packed==null:return out
	var node:=packed.instantiate()
	for child in node.find_children("*","MeshInstance3D",true,false):
		var m:Mesh=child.mesh
		if m==null:continue
		var box:=m.get_aabb();var faces:=0
		for i in m.get_surface_count():faces+=m.surface_get_array_index_len(i)/3
		if faces>=120 and box.size.y>=.025 and box.size.y<=.65 and faces<=3800:out.append(m)
	node.free();return out
func plants()->bool:
	var grass:=variants("grass_medium_01");grass.append_array(variants("grass_medium_02"));var weeds:=variants("weed_plant_02")
	if grass.size()<4 or weeds.size()<2:return false
	var all:Array[Mesh]=grass.duplicate();all.append_array(weeds);var points:Array=[]
	for m in all:points.append([])
	var rng:=RandomNumberGenerator.new();rng.seed=726441
	# Full native plant geometry in the surveyed near corridor; the very distant
	# genuine PBR ground remains below this bounded prototype plant budget.
	for row in 125:
		for col in 63:
			var q:=Vector2(12.-row*.63+rng.randf_range(-.24,.24),-22.+col*.63+rng.randf_range(-.24,.24))
			if not valid(q):continue
			var r:=role(q)
			if r.g>.25 or r.b>.32:continue
			if rng.randf()<.14:continue
			var id:=rng.randi_range(0,grass.size()-1)
			if rng.randf()<.025:id=rng.randi_range(grass.size(),all.size()-1)
			var m:=all[id];var box:=m.get_aabb();var s:=rng.randf_range(.65,1.06)
			var anchor:=Vector3(box.get_center().x,box.position.y,box.get_center().z);var b:=Basis(Vector3.UP,rng.randf_range(0.,TAU)).scaled(Vector3.ONE*s)
			var p:=Vector3(q.x,height(q)-.025,q.y)-b*anchor
			points[id].append(Transform3D(b,p));grass_count+=1
	for id in all.size():
		if points[id].is_empty():continue
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=all[id];mm.instance_count=points[id].size()
		for i in points[id].size():mm.set_instance_transform(i,points[id][i])
		var inst:=MultiMeshInstance3D.new();inst.multimesh=mm;scene.add_child(inst)
	return grass_count>1000
func stones()->bool:
	var packed:=load("res://assets/models/farm_wall_stones.glb") as PackedScene
	if packed==null:return false
	var node:=packed.instantiate();var meshes:Array[Mesh]=[]
	for child in node.find_children("*","MeshInstance3D",true,false):
		if child.mesh!=null:meshes.append(child.mesh)
	node.free()
	if meshes.is_empty():return false
	var line:Array=info.interpreted_stone_path_local_xz;var rng:=RandomNumberGenerator.new();rng.seed=1223
	# Actual visible mapped wall segment, with deliberately small varied physical
	# scan pieces, not a blocking artificial wall across the launch field.
	var wall:=StaticBody3D.new();wall.name="InterpretedPhotoBoundaryScannedStones";scene.add_child(wall)
	for k in range(2,line.size()-1):
		var a:=Vector2(line[k][0],line[k][1]);var b:=Vector2(line[k+1][0],line[k+1][1]);var v:=b-a;var count:=ceili(v.length()/.58)
		for i in count:
			var q:=a.lerp(b,(i+.5)/count)
			if not valid(q):continue
			for row in 2:
				var m:=meshes[rng.randi_range(0,meshes.size()-1)];var box:=m.get_aabb();var scale:=Vector3(.58,.24,.46) / box.size;var basis:=Basis(Vector3.UP,-atan2(v.y,v.x)+rng.randf_range(-.1,.1)).scaled(scale)
				var center:=Vector3(q.x,height(q)+.12+row*.21,q.y);var pos:=center-basis*box.get_center()
				var mi:=MeshInstance3D.new();mi.mesh=m;mi.transform=Transform3D(basis,pos);wall.add_child(mi)
				var hull:=m.create_convex_shape(true,true);var pts:=PackedVector3Array()
				for p in hull.points:pts.append(basis*p+pos)
				var shape:=ConvexPolygonShape3D.new();shape.points=pts;var cs:=CollisionShape3D.new();cs.shape=shape;wall.add_child(cs);stone_count+=1
	return stone_count>30
func light()->bool:
	var env_node:=WorldEnvironment.new();var e:=Environment.new();env_node.environment=e;scene.add_child(env_node);active_env=env_node
	var sky:=Sky.new();var sm:=ShaderMaterial.new();sm.shader=preload("res://shaders/swiss_last_light_photographic_sky.gdshader")
	var photo:=load(SOURCE+"kloppenheim_03_puresky_1k.hdr") as Texture2D
	if photo==null or photo.get_width()!=1024:return false
	# Actual 58.64-degree source sun. Rotate both photographed sky and physical
	# direct solar source coherently for side-light, no false fill light.
	var az:=120.;var a:=deg_to_rad(az);var elev:=deg_to_rad(58.6386356593);var sun_dir:=Vector3(sin(a)*cos(elev),sin(elev),-cos(a)*cos(elev))
	sm.set_shader_parameter("panorama",photo);sm.set_shader_parameter("source_rotation_turns",(216.0559047818-az)/360.);sm.set_shader_parameter("source_sun_direction",sun_dir);sm.set_shader_parameter("disk_adjacent_reference",Vector3(15.8125,14.40625,13.171875));sky.sky_material=sm;sky.radiance_size=Sky.RADIANCE_SIZE_256;sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL
	e.sky=sky;e.background_mode=Environment.BG_SKY;e.background_intensity=18000.;e.ambient_light_source=Environment.AMBIENT_SOURCE_SKY;e.ambient_light_sky_contribution=1.;e.reflected_light_source=Environment.REFLECTION_SOURCE_SKY;e.tonemap_mode=Environment.TONE_MAPPER_AGX;e.tonemap_exposure=1.;e.adjustment_enabled=false
	e.fog_enabled=true;e.fog_mode=Environment.FOG_MODE_EXPONENTIAL;e.fog_density=.00011;e.fog_aerial_perspective=.68;e.fog_light_color=Color("#aebac7");e.fog_light_energy=.42;e.fog_sky_affect=0.;e.fog_sun_scatter=.13
	var sun:=DirectionalLight3D.new();sun.basis=Basis.looking_at(-sun_dir,Vector3.UP);sun.light_intensity_lux=18000.*2.366510879;sun.light_temperature=6377.;sun.light_color=Color.WHITE;sun.light_angular_distance=.53;sun.shadow_enabled=true;sun.directional_shadow_max_distance=110.;scene.add_child(sun);active_sun=sun
	lens=CameraAttributesPhysical.new();lens.exposure_aperture=8.;lens.exposure_shutter_speed=100. if arm=="baseline" else 500.;lens.exposure_sensitivity=100.;lens.exposure_multiplier=1.;lens.auto_exposure_enabled=false;lens.frustum_near=.05;lens.frustum_far=18000.;lens.frustum_focal_length=36.;lens.frustum_focus_distance=3.;env_node.camera_attributes=lens
	cam=Camera3D.new();cam.attributes=lens;cam.current=true;scene.add_child(cam);cam.make_current();return true
func verified_meter(label:String)->bool:
	var active_camera:=root.get_camera_3d();var c:=cam.attributes as CameraAttributesPhysical;var w:=active_env.camera_attributes as CameraAttributesPhysical
	if active_camera!=cam or c==null or w==null or c!=lens or w!=lens:return false
	var expected:=100. if arm=="baseline" else 500.
	var ev:=log(c.exposure_aperture*c.exposure_aperture*c.exposure_shutter_speed*100./c.exposure_sensitivity)/log(2.)
	meters.append({"label":label,"arm":arm,"actual_camera_is_current":active_camera==cam,"actual_camera_and_world_same_physical_resource":c==w,"physical_light_units":ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units"),"aperture":c.exposure_aperture,"shutter_reciprocal_s":c.exposure_shutter_speed,"sensitivity_iso":c.exposure_sensitivity,"ev100":ev,"auto_exposure":c.auto_exposure_enabled,"sky_intensity_nits_scene_scale":active_env.environment.background_intensity,"sun_intensity_lux":active_sun.light_intensity_lux,"tonemap":active_env.environment.tonemap_mode,"exposure_multiplier":c.exposure_multiplier,"source_modeled_open_horizontal_lux":18000.*(1.9622056946085782+2.3665108789905513*sin(deg_to_rad(58.6386356593)))})
	print("IRISH_ACTUAL_PHYSICAL_METER ",JSON.stringify(meters.back()))
	return absf(c.exposure_shutter_speed-expected)<.01 and c.exposure_aperture==8. and c.exposure_sensitivity==100. and not c.auto_exposure_enabled
func build_tire()->void:
	tire=TireDeformableBody.new();tire.name="ActualGameTireBody";tire.deformation.configure(spec,0);tire.mass=spec.mass;tire.linear_damp=spec.linear_damp;tire.angular_damp=spec.angular_damp;tire.can_sleep=false;tire.contact_monitor=true;tire.max_contacts_reported=24;tire.continuous_cd=true;tire.freeze=true
	var pm:=PhysicsMaterial.new();pm.friction=spec.friction;pm.bounce=spec.bounce;tire.physics_material_override=pm
	var col:=CollisionShape3D.new();var cylinder:=CylinderShape3D.new();cylinder.radius=spec.radius;cylinder.height=spec.width;col.shape=cylinder;col.rotation.x=PI*.5;tire.add_child(col)
	var mesh:=MeshInstance3D.new();mesh.mesh=TireMesh.build_hero_carcass(spec.radius,spec.width,spec.tread);hero=ShaderMaterial.new();hero.shader=preload("res://shaders/rubber.gdshader");hero.set_shader_parameter("radius",spec.radius);hero.set_shader_parameter("width",spec.width);hero.set_shader_parameter("tread",spec.tread);hero.set_shader_parameter("carcass",true);hero.set_shader_parameter("contact_deformation",true);finish=TireFinish.new();finish.configure(hero,spec);mesh.material_override=hero;mesh.extra_cull_margin=.2;tire.add_child(mesh);scene.add_child(tire)
	var axle:=Vector3.UP.cross(heading);tire.basis=Basis(Vector3.UP,atan2(axle.x,axle.z));tire.position=Vector3(0.,height(Vector2(0.,-5.))+float(spec.radius)+.05,-5.)
func camera_follow()->void:
	var q:=tire.position;var side:=Vector3.UP.cross(heading);var eye:=q-heading*2.7+side*1.83;eye.y=maxf(q.y+.12,height(Vector2(eye.x,eye.z))+.29);cam.position=eye
	var focus:=q+heading*.35+Vector3.UP*.13;cam.look_at(focus);lens.frustum_focus_distance=eye.distance_to(focus);min_clearance=minf(min_clearance,eye.y-height(Vector2(eye.x,eye.z)))
func draw_frames(n:int)->void:
	for i in n:await process_frame
func capture(name:String)->void:
	await RenderingServer.frame_post_draw;var image:=root.get_texture().get_image();var ok:=image.save_png(output+"/"+name+".png");if ok!=OK:fail("capture not saved")
	pose_reports.append({"file":name,"position":str(tire.position),"velocity":str(tire.linear_velocity),"speed_mps":tire.linear_velocity.length(),"eye":str(cam.position),"source_contacts":source_contacts,"rendered_size":[image.get_width(),image.get_height()]})
func run()->void:
	for arg in flags:
		if arg.begins_with("--irish-review="):arm=arg.trim_prefix("--irish-review=")
	compact=flags.has("--compact-review")
	if arm not in ["baseline","exposure","source"]:fail("bad review arm");return
	output=OS.get_environment("IRISH_OUTPUT");if output.is_empty():output="user://irish_native"
	DirAccess.make_dir_recursive_absolute(output)
	if RenderingServer.get_current_rendering_method()!="forward_plus":fail("strict native Forward+ required");return
	info=JSON.parse_string(FileAccess.get_file_as_string(SOURCE+"manifest.json"));near_data=FileAccess.get_file_as_bytes(SOURCE+"near.bin").to_float32_array();far_data=FileAccess.get_file_as_bytes(SOURCE+"far.bin").to_float32_array();area_mask=Image.load_from_file(SOURCE+"roles.png")
	if near_data.size()!=NX*NX or area_mask==null or far_data.size()!=int(info.far_dims[0])*int(info.far_dims[1]):fail("missing genuine source bytes");return
	scene=Node3D.new();root.add_child(scene);prepare_materials();build_terrain()
	if not plants() or not stones() or not light():fail("missing genuine source art");return
	build_tire();camera_follow()
	if not verified_meter("scene_start_before_warmup"):fail("runtime physical camera/world meter missing at scene start");return
	await draw_frames(20)
	# Raycast genuine visible mesh collider at six actual route points before motion.
	await physics_frame;var ss:=scene.get_world_3d().direct_space_state;var max_error:=0.
	for i in 6:
		var q:=Vector2(-i*30.,-i*3.75);var h:=height(q);var ray:=PhysicsRayQueryParameters3D.create(Vector3(q.x,h+2.,q.y),Vector3(q.x,h-2.,q.y));ray.exclude=[tire.get_rid()];var result:=ss.intersect_ray(ray)
		if result.is_empty() or result.collider!=ground:fail("survey collider missing");return
		max_error=maxf(max_error,absf(result.position.y-h))
	if max_error>.026:fail("survey mesh/collider parity");return
	if not verified_meter("before_first_frame"):fail("runtime physical camera/world meter mismatch");return
	await capture("01-real-meadow-launch")
	tire.freeze=false;tire.linear_velocity=heading*7.;tire.angular_velocity=Vector3.UP.cross(heading)*7./float(spec.radius)
	var start:=tire.position
	for i in (120 if compact else 360):
		await physics_frame
		var q:=Vector2(tire.position.x,tire.position.z)
		if not valid(q):fail("body left source crop");return
		var on_ground:=false
		for c in tire.surface_manifolds:
			if c.collider==ground and c.impulse>0.:source_contacts+=1;on_ground=true
		if on_ground:finish.step_contact(tire,true,"GRASS",normal(q),1./120.)
		tire.deformation.apply(hero);peak_speed=maxf(peak_speed,tire.linear_velocity.length());camera_follow()
		if i in [119,239,359]:await capture("%02d-actual-rolling-%ds"%[2+int(i/120),int(i/120)+1])
	var travelled:=Vector2(tire.position.x-start.x,tire.position.z-start.z).length();var fall:=start.y-tire.position.y
	if travelled<(4. if compact else 9.) or fall<.4 or source_contacts<20:fail("natural physics witness insufficient");return
	if not verified_meter("after_actual_roll"):fail("runtime physical camera/world meter changed");return
	# Deliberate fixed overview; actual same native scene and current body, not
	# a game menu or altered tire position. Stop camera motion only for evidence.
	tire.freeze=true;cam.position=Vector3(13.,14.,-16.);cam.look_at(Vector3(-48.,-4.,-7.));lens.frustum_focus_distance=cam.position.distance_to(Vector3(-48.,-4.,-7.));lens.frustum_focal_length=30.;await draw_frames(8);await capture("05-source-geography-overview")
	var report:={"arm":arm,"compact_review":compact,"actual_runtime_meter":meters,"actual_source_texture_witness":source_texture_witness,"modeled_physical_meter_note":"relative HDR calibration scene scale, no claimed absolute source lux; original pose/real terrain source geometry unchanged","renderer":RenderingServer.get_current_rendering_method(),"rendering_device":RenderingServer.get_video_adapter_name(),"strict_forward_plus":true,"actual_game_tire_mesh":"TireMesh.build_hero_carcass + TireFinish + TireDeformableBody","real_source_near_triangles":near_triangles,"far_context_triangles":far_triangles,"actual_plant_instances":grass_count,"actual_stone_scan_colliders":stone_count,"actual_ray_height_error_max_m":max_error,"actual_ground_solver_contacts":source_contacts,"actual_travel_m":travelled,"actual_fall_m":fall,"peak_speed_mps":peak_speed,"min_camera_ground_clearance_m":min_clearance,"initial_launch_mps":7.,"fixture_launch_local_xz":[0,-5],"fixture_launch_is_5m_north_of_board_route_to_clear_inferred_wall":true,"frames":pose_reports,"source":info,"scope":"isolated fixture; no full career/UI/score, no real GPU or entire map claim"}
	var file:=FileAccess.open(output+"/pilot-result.json",FileAccess.WRITE);file.store_string(JSON.stringify(report,"\t"));print("IRISH_NATIVE_PILOT_OK ",JSON.stringify(report));quit()
