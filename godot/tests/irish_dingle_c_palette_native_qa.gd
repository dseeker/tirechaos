extends SceneTree
# Exact original C landscape poses with independently reversible native surface palette/sward.
# Untouched ordinary CAREER READY, no tire launch, teleport, score mutation
# or fake gameplay. Geographic inspection changes ONLY actual camera pose
# and normal source/terrain streaming, explicitly labeled in all receipts.
const VIEWS:=[
	["near-improved-grass",Vector2(32.,56.),.65,Vector2(46.,58.),12],
	["midfield-valley",Vector2(430.,130.),4.,Vector2(590.,80.),12],
	["mapped-wet-grassland",Vector2(792.,336.),1.4,Vector2(814.,284.),22],
	["far-flank-crest",Vector2(950.,-200.),10.,Vector2(840.,170.),12],
	["close-optical-sward",Vector2(32.,56.),.45,Vector2(34.,56.5),12,.10,55.],
]
var source:String
var arm:String
var raw:String
var game:Node3D
var world:MountainWorld
var profile:IrishDingleCoherentTerrain
var checks:=0
var failures:=0
var rows:Array[Dictionary]=[]
var source_receipt:Dictionary={}
var initial_inventory:Array[Dictionary]=[]
var inspection_inventory:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func arg(prefix:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):return a.trim_prefix(prefix)
	return ""
func save_hash()->String:return FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "absent"
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func basis_vec(v:Basis)->Array:return [vec(v.x),vec(v.y),vec(v.z)]
func frames(n:int)->void:
	for i in n:
		await physics_frame
		await process_frame
func digest(bytes:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(bytes)
	return h.finish().hex_encode()
func inventory()->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for child in world.targets.get_children():
		var target:=child as DescentTarget
		if not is_instance_valid(target):continue
		var b:RigidBody3D=target.light_body if is_instance_valid(target.light_body) else target.moving_body
		result.append({"id":target.target_id,"source_placement":bool(target.get_meta("dingle_actual_placement",false)),"source_class":int(target.get_meta("dingle_source_class",-1)),"source_polygon":int(target.get_meta("dingle_source_polygon",0)),"recipe":str(target.get_meta("dingle_actual_recipe","")),"kind":target.kind,"position":vec(target.global_position),"body_position":vec(b.global_position) if is_instance_valid(b) else [],"body_basis":basis_vec(b.global_basis) if is_instance_valid(b) else [],"mass":b.mass if is_instance_valid(b) else target.physical_animal_mass(),"body_freeze":b.freeze if is_instance_valid(b) else false,"skeletal":is_instance_valid(target.animal_skeleton),"broken":target.broken})
	result.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return str(a.id)<str(b.id))
	return result
func actual_ground_ray(p:Vector2)->Dictionary:
	var h:=profile.height(p.x,p.y)
	var origin:=Vector3(p.x,h+80.,p.y);var end:=Vector3(p.x,h-50.,p.y)
	var query:=PhysicsRayQueryParameters3D.create(origin,end)
	query.collide_with_areas=false
	var excluded:Array[RID]=[]
	for i in 12:
		query.exclude=excluded
		var hit:Dictionary=world.get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():break
		var col:=hit.get("collider") as CollisionObject3D
		if col==null:break
		if is_instance_valid(world.regional_stream) and col==world.regional_stream.collider:
			return {"found":true,"point":vec(hit.position),"height_error_m":absf(float(hit.position.y)-h),"collider":String(col.name),"excluded_nonterrain":excluded.size()}
		excluded.append(col.get_rid())
	return {"found":false,"excluded_nonterrain":excluded.size()}
func terrain_receipt(p:Vector2)->Dictionary:
	return {"p":[p.x,p.y],"source_height_m":profile.height(p.x,p.y),"source_collision_height_m":profile.collision_height(p.x,p.y),"world_height_m":world.height(p.x,p.y),"actual_source_class":profile.class_at(p),"actual_source_class_name":profile.class_name_at(p),"actual_physical_surface":world.surface_kind(p.x,p.y),"actual_water_site":profile.water_site_at(p.x,p.y),"actual_source_wet_grass":profile.wet_grassland_at(p),"actual_normal":vec(profile.normal_at(p.x,p.y)),"ray":actual_ground_ray(p)}
func habitat_receipt()->Dictionary:
	var d:Dictionary=world.call("actual_dingle_c_habitat_snapshot")
	return d
func material_receipt()->Dictionary:
	var mat:=world.ground_material as ShaderMaterial
	var result:Dictionary={"actual_shader":mat.shader.resource_path if is_instance_valid(mat) and mat.shader!=null else "","bound":false}
	var material=world.get("dingle_c_surface_material")
	var habitat=world.get("dingle_c_surface_habitat")
	if material!=null and is_instance_valid(material):
		result["bound"]=true;result["source_ok"]=bool(material.source_ok);result["same_habitat_owner"]=material.habitat==habitat;result["receipt"]=material.receipt
		var atlas:=mat.get_shader_parameter("c_source_atlas") as Texture2D
		if is_instance_valid(atlas):
			var im:=atlas.get_image()
			if im!=null:
				var bytes:=im.get_data()
				result["actual_atlas_size"]=[im.get_width(),im.get_height()]
				result["actual_atlas_format"]=int(im.get_format());result["actual_atlas_rgba_float"]=im.get_format()==Image.FORMAT_RGBAF;result["actual_atlas_bytes"]=bytes.size();result["actual_atlas_sha"]=digest(bytes)
		var maps:Array=[]
		for i in 6:
			var row:Array=[]
			for field in ["c_color_","c_normal_","c_orm_"]:
				var tex:=mat.get_shader_parameter(field+str(i)) as Texture2D
				row.append(tex.resource_path if is_instance_valid(tex) else "")
			maps.append(row)
		result["actual_pbr_maps"]=maps
		if mat.shader.resource_path=="res://shaders/irish_dingle_c_sward_palette.gdshader":
			result["actual_palette"]=bool(mat.get_shader_parameter("c_palette_review"));result["actual_sward"]=bool(mat.get_shader_parameter("c_sward_review"))
			var c_tex:=mat.get_shader_parameter("c_sward_color") as Texture2D;var d_tex:=mat.get_shader_parameter("c_sward_data") as Texture2D
			result["actual_sward_color"]=c_tex.resource_path if is_instance_valid(c_tex) else "";result["actual_sward_data"]=d_tex.resource_path if is_instance_valid(d_tex) else ""
	return result
func lighting_receipt()->Dictionary:
	var env:=world.env;var sun:DirectionalLight3D
	for c in world.get_children():
		if c is DirectionalLight3D:sun=c;break
	if env==null or env.sky==null or sun==null or world.exposure==null:return {}
	var sky:=env.sky.sky_material as ShaderMaterial
	var tex:Texture2D=sky.get_shader_parameter("panorama") as Texture2D if sky!=null else null
	return {"source_sky":tex.resource_path if tex!=null else "","source_sun_direction":vec(sun.global_basis.z),"source_lux":sun.light_intensity_lux,"source_temperature":sun.light_temperature,"source_angular_distance":sun.light_angular_distance,"shadow_enabled":sun.shadow_enabled,"shadow_max_distance":sun.directional_shadow_max_distance,"fog_density":env.fog_density,"fog_color":str(env.fog_light_color),"fog_light_energy":env.fog_light_energy,"fog_aerial_perspective":env.fog_aerial_perspective,"background_intensity":env.background_intensity,"ambient_energy":env.ambient_light_energy,"tonemap":env.tonemap_mode,"tonemap_exposure":env.tonemap_exposure,"exposure_f":world.exposure.exposure_aperture,"exposure_iso":world.exposure.exposure_sensitivity,"exposure_shutter":world.exposure.exposure_shutter_speed,"physical_units":bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false))}
func source_summary()->Dictionary:
	var apron_vertices:Array=[]
	for i in 4:
		var mesh:=world.regional_stream.get_node_or_null("ScenicApron_%d"%i) as MeshInstance3D
		if is_instance_valid(mesh) and is_instance_valid(mesh.mesh):
			var arr:Array=mesh.mesh.surface_get_arrays(0);apron_vertices.append(arr[Mesh.ARRAY_VERTEX].size())
	var props:=0;var animals:=0
	for r in initial_inventory:
		props+=int(str(r.id).begins_with("B0-DINGLE-PROP-"))
		animals+=int(str(r.id).begins_with("B0-DINGLE-FAUNA-"))
	return {"world_has_actual_c":world.has_actual_dingle_c(),"loaded":profile.loaded,"active":profile.actual_dingle_c_active,"source_height_sha":profile.source_height_sha,"source_class_sha":profile.source_class_sha,"source_apron_sha":profile.source_apron_sha,"native_height_posts":profile.heights.size(),"native_class_bytes":profile.classes.size(),"native_apron_posts":profile.apron.size(),"fine_spacing_m":profile.fine_spacing_m,"coarse_spacing_m":profile.coarse_spacing_m,"dense_geometry":profile.dense_geometry,"source_min":[profile.minimum.x,profile.minimum.y],"source_max":[profile.maximum.x,profile.maximum.y],"actual_apron_vertices":apron_vertices,"authored_pond_active":profile.authored_pond_active,"actual_physical_target_count":world.target_count,"actual_props":props,"actual_animals":animals,"actual_wildlife":world.wildlife.size(),"actual_habitat":habitat_receipt(),"actual_material":material_receipt(),"actual_lighting":lighting_receipt()}
func take(name:String,inspection:bool,anchor:Vector2,focus:Vector3=Vector3.ZERO)->void:
	RenderingServer.render_loop_enabled=true
	for i in 2:
		await process_frame
		await RenderingServer.frame_post_draw
	var actual_cam:=root.get_camera_3d()
	var img:=root.get_texture().get_image();var t:RigidBody3D=game.tire
	var path:=raw.path_join(name+".png")
	var good:=is_instance_valid(actual_cam) and img!=null and img.get_width()==1280 and img.get_height()==720 and img.save_png(path)==OK
	ck(good,"original actual 1280x720 native "+name)
	if good:
		var row:Dictionary={"name":name,"path":path.get_file(),"sha256":FileAccess.get_sha256(path),"width":img.get_width(),"height":img.get_height(),"inspection_only":inspection,"engine_tick":Engine.get_physics_frames(),"process_frame":Engine.get_process_frames(),"game_time":game.time,"state":game.state,"run_id":game.run_id,"score":game.stage_score,"hits":game.career_hits.hits.duplicate(true),"tire":vec(t.global_position),"tire_velocity":vec(t.linear_velocity),"tire_angular":vec(t.angular_velocity),"tire_freeze":t.freeze,"path_m":game.total_path,"view_eye":vec(actual_cam.global_position),"view_focus":vec(focus if inspection else actual_cam.global_position-actual_cam.global_basis.z),"view_basis":basis_vec(actual_cam.global_basis),"fov":actual_cam.fov,"current_name":String(actual_cam.name),"actual_camera_current":actual_cam.current,"director":game.camera.director_snapshot() if not inspection else {},"lens":game.camera.lens_snapshot() if not inspection else {},"eye_clearance_m":actual_cam.global_position.y-profile.height(actual_cam.global_position.x,actual_cam.global_position.z),"terrain":terrain_receipt(anchor),"actual_habitat":habitat_receipt(),"hud":game.hud_art.get_script().resource_path,"launch_controls_visible":game.launch_controls.visible if not inspection else false}
		rows.append(row)
		var f:=FileAccess.open(raw.path_join("views.partial.jsonl"),FileAccess.READ_WRITE if FileAccess.file_exists(raw.path_join("views.partial.jsonl")) else FileAccess.WRITE)
		if f!=null:f.seek_end();f.store_line(JSON.stringify(row));f.close()
	RenderingServer.render_loop_enabled=false
func finish(initial_save:String,initial_tire:Vector3)->void:
	var report:Dictionary={"source":source,"arm":arm,"actual_flags":OS.get_cmdline_user_args(),"feature_state":ExperimentalFeatures.snapshot(root.get_node("PlayerSettings").experimental_values),"source_profile":world.regional_profile.get_script().resource_path,"actual_source_receipt":source_receipt,"initial_inventory":initial_inventory,"inspection_inventory":inspection_inventory,"final_inventory":inventory(),"initial_tire":vec(initial_tire),"final_tire":vec(game.tire.global_position),"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info(),"taa":root.use_taa,"msaa":int(root.msaa_3d),"scale":root.scaling_3d_scale,"save_unchanged":save_hash()==initial_save,"checks":checks,"failures":failures,"rows":rows,"landscape_inspection_only":true,"gameplay_cue_claim":false,"editorial_accepted":false,"whole_map_accepted":false,"physical_gpu_claim":false}
	game.trace.close()
	var f:=FileAccess.open(raw.path_join("report.json"),FileAccess.WRITE)
	if f==null:quit(3);return
	f.store_string(JSON.stringify(report,"  "));f.close();quit(int(failures!=0))
func run()->void:
	source=arg("--source-sha=");arm=arg("--landscape-arm=");raw=arg("--capture-dir=")
	if source.length()!=40 or arm not in ["stock","positive","negative"] or raw.is_empty() or DisplayServer.get_name()=="headless" or OS.get_environment("IRISH_DINGLE_C_LANDSCAPE_ISOLATED")!="1" or OS.get_cmdline_user_args().has("--capture-mode"):quit(2);return
	var initial_save:=save_hash()
	DirAccess.make_dir_recursive_absolute(raw)
	RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game);current_scene=game
	await frames(12)
	world=game.world;profile=world.regional_profile as IrishDingleCoherentTerrain
	var cam:=root.get_camera_3d()
	if not is_instance_valid(world) or not is_instance_valid(profile) or not is_instance_valid(cam):quit(3);return
	ck(game.state=="READY" and game.tire.freeze and game.biome==0 and game.stage_score==0 and game.career_hits.hits.is_empty() and game.career.selected_id=="child_bike" and initial_save=="absent","actual ordinary C career READY, no injected progress or capture mode")
	ck(world.has_actual_dingle_c() and profile.loaded and profile.actual_dingle_c_active and not profile.authored_pond_active,"actual coherent C terrain, authored pond OFF")
	ck(game.aim_slider.value==0. and game.power_slider.value==12. and game.launch_button.is_visible_in_tree(),"actual normal untouched launch controls; no launch action performed")
	initial_inventory=inventory()
	source_receipt=source_summary()
	ck(int(source_receipt.actual_props)==69 and int(source_receipt.actual_animals)==47 and int(source_receipt.actual_physical_target_count)==116 and int(source_receipt.actual_wildlife)==47,"actual original C target inventory; no old source transplanted")
	var initial_tire:Vector3=game.tire.global_position
	await take("00-actual-c-ready",false,Vector2(initial_tire.x,initial_tire.z))
	game.set_process(false);game.set_physics_process(false)
	game.camera.set_process(false);game.camera.set_physics_process(false);cam.set_process(false);cam.set_physics_process(false);cam.make_current()
	inspection_inventory=inventory()
	for layer in game.find_children("*","CanvasLayer",true,false):layer.visible=false
	var nav:=root.get_node_or_null("ModeNavigation") as CanvasLayer
	if is_instance_valid(nav):nav.visible=false
	for i in VIEWS.size():
		var v:Array=VIEWS[i];var anchor:Vector2=v[1];var aim:Vector2=v[3]
		var h:=profile.height(anchor.x,anchor.y);var eye:=Vector3(anchor.x,h+float(v[2]),anchor.y)
		var focus:=Vector3(aim.x,profile.height(aim.x,aim.y)+(float(v[5]) if v.size()>5 else .7),aim.y)
		var chosen_fov:float=float(v[6]) if v.size()>6 else 65.
		ck(profile.class_at(anchor)==int(v[4]) and profile.water_site_at(anchor.x,anchor.y)<0 and world.surface_kind(anchor.x,anchor.y)=="GRASS","actual source dry physical grass "+String(v[0]))
		cam.global_position=eye;cam.look_at(focus)
		if cam.attributes is CameraAttributesPhysical:
			var attr:=cam.attributes as CameraAttributesPhysical;attr.frustum_focal_length=12./tan(deg_to_rad(chosen_fov)*.5)
		cam.fov=chosen_fov
		world.sync_region(Vector3(anchor.x,h,anchor.y))
		var low=world.get("dingle_c_low_habitat")
		if is_instance_valid(low):low.call("_sync",anchor)
		await frames(4)
		var ray:=actual_ground_ray(anchor)
		ck(bool(ray.get("found",false)) and float(ray.get("height_error_m",999.))<=.025,"actual physical C source triangle height "+String(v[0]))
		await take("%02d-%s"%[i+1,String(v[0])],true,anchor,focus)
	ck(game.tire.global_position.is_equal_approx(initial_tire) and game.stage_score==0 and game.career_hits.hits.is_empty() and game.state=="READY" and game.tire.freeze,"geographic inspection never changed actual tire or score")
	ck(save_hash()==initial_save,"actual ordinary C career save unchanged")
	ck(source_receipt.actual_lighting==lighting_receipt(),"actual source sky/lighting unchanged throughout material-only inspection")
	finish(initial_save,initial_tire)
