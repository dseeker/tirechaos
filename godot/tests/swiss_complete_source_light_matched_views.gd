extends SceneTree
## Six-arm source-native Swiss composition: crag+photo, surface PBR and
## surveyed lighting independently, all combined, stock, and all negatives.
## Fixed actual source poses, no launch, score or saved profile writes.
const Detail=preload("res://scripts/swiss/swiss_surface_detail.gd")
const Photo=preload("res://scripts/swiss/swiss_photo_macro.gd")
const Policy=preload("res://scripts/swiss/swiss_crag_lod_policy.gd")
const DRAW_FRAMES:=32
const CRAGS:=[
	{"id":"01-northeast-crag","key":Vector2i(9,5),"point":Vector2(1240,-1860),"offset":Vector3(300,90,-120)},
	{"id":"02-west-ridge","key":Vector2i(1,9),"point":Vector2(-4000,860),"offset":Vector3(-220,90,-290)},
	{"id":"03-south-sharp-slope","key":Vector2i(7,12),"point":Vector2(0,2940),"offset":Vector3(140,90,-330)},
	{"id":"04-southwestern-talus","key":Vector2i(3,14),"point":Vector2(-2960,4020),"offset":Vector3(-290,90,-115)},
	{"id":"05-southern-steep-cut","key":Vector2i(3,15),"point":Vector2(-2960,4500),"offset":Vector3(-50,90,-350)}]
const SOURCE_SHA:={
	"res://assets/elevation/swiss/swiss_dem_10m.res":"630ff63bc31849228eadef15acab8bcd447392e7c9b23d49a30ca79db4185f70",
	"res://assets/elevation/swiss/photo/swiss_photo_macro_2048.jpg":"3777fef1380e6d4a1aa552cea9ff674b9a65e39db4f9719cb73b5037d1c4dd67",
	"res://assets/terrain/snow_03_albedo.jpg":"5ea976f2bcfaebff4b725e4ca1fc02d4ffd9f5c2f972cb7ff10473991bf390f7",
	"res://assets/terrain/snow_03_normal.jpg":"b4db0799b1130a7b44eb9f8d24ce1768f144de953c1394ea30fcb3b69da1c9dc",
	"res://assets/terrain/snow_03_roughness.jpg":"1c41e7844032c863c2661261328e9147d7dc36a4fd7b88a43f920fce01144c38",
	"res://assets/elevation/dolomite_survey_wall/rock038_color_height.png":"44c1b1db3979eb054994dccca7871a2e0c0dfc67c2bd11f17ec5c00d49a9838b",
	"res://assets/elevation/dolomite_survey_wall/rock038_surface.png":"fd14007a938b2c704b5833c9008afb39135ed2847388a0d066bbe8da0661bda3"}
var game:Node3D
var world:SwissTerrain
var out:=""
var arm:=""
var requested_cpu_index:=-1
var rows:Array[Dictionary]=[]
func crag_photo_on()->bool:return arm in ["crag-photo","surface","lighting","all"]
func detail_on()->bool:return arm in ["surface","all"]
func lighting_on()->bool:return arm in ["lighting","all"]
var photo_reference:Image
func _initialize()->void:call_deferred("run")
func sha(v:Variant)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(var_to_bytes(v));return h.finish().hex_encode()
func hide_canvas(node:Node)->void:
	if node is CanvasLayer:node.visible=false
	for c in node.get_children():hide_canvas(c)
func physical_hash()->Dictionary:
	var values:Array[String]=[];var kinds:Dictionary={};var faces:=0
	for b in world.find_children("*","StaticBody3D",true,false):
		if not b.is_in_group(SwissTerrain.COLLISION_GROUP):continue
		var kind:=str(b.get_meta("surface_kind",""));assert(not kind.is_empty());kinds[kind]=int(kinds.get(kind,0))+1
		for c in b.get_children():
			if c is CollisionShape3D and c.shape is ConcavePolygonShape3D:
				var f:PackedVector3Array=c.shape.get_faces();faces+=int(f.size()/3)
				values.append(sha([kind,b.global_transform,b.collision_layer,b.collision_mask,b.physics_material_override.friction,b.physics_material_override.bounce,c.transform,c.disabled,f]))
	values.sort();assert(values.size()>0 and faces>0)
	var visuals:Array[String]=[]
	for k:Vector2i in world.fine:
		for m in world.fine[k].find_children("*","MeshInstance3D",true,false):
			assert(m.material_override==world.visual_material);visuals.append(sha([m.global_transform,m.mesh.surface_get_arrays(0)]))
	visuals.sort();assert(not visuals.is_empty())
	return {"sha256":sha(values),"bodies":values.size(),"triangles":faces,"kinds":kinds,"near_visual_sha256":sha(visuals),"near_visual_count":visuals.size()}
func coarse_hash()->Dictionary:
	var hashes:Array[String]=[];var count:=0;var visible:=0;var hist:Dictionary={}
	for z in 16:
		for x in 16:
			var k:=Vector2i(x,z);var m:MeshInstance3D=world.coarse[k];assert(m.material_override==world.visual_material)
			var a:=m.mesh.surface_get_arrays(0);count+=int(a[Mesh.ARRAY_INDEX].size()/3);visible+=int(m.visible)
			var step:=world.visual_coarse_stride_for_chunk(k);hist[str(step)]=int(hist.get(str(step),0))+1
			hashes.append(sha([k,m.position,a]))
	return {"sha256":sha(hashes),"triangles":count,"visible":visible,"stride_counts":hist}
func fine_keys()->Array:
	var keys:Array[String]=[]
	for k:Vector2i in world.fine:keys.append("%d,%d"%[k.x,k.y])
	keys.sort();return keys
func witness(k:Vector2i)->Dictionary:
	var m:MeshInstance3D=world.coarse[k];var a:=m.mesh.surface_get_arrays(0);var vertices:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var max_runtime_error:=0.0;var max_source_error:=0.0;var authored_pond_posts:=0
	for v:Vector3 in vertices:
		var gx:=k.x*64+roundi(v.x/10.0);var gz:=k.y*64+roundi(v.z/10.0)
		var exact:float=SwissTerrain.DEM.sample_vertex(gx,gz);var runtime:float=world._sample_vertex(gx,gz)
		max_runtime_error=maxf(max_runtime_error,absf(v.y-runtime))
		if absf(exact-runtime)>.0001:authored_pond_posts+=1
		else:max_source_error=maxf(max_source_error,absf(v.y-exact))
	var step:=world.visual_coarse_stride_for_chunk(k);var triangles:=int(a[Mesh.ARRAY_INDEX].size()/3)
	assert(max_runtime_error<.0001 and max_source_error<.0001 and triangles==Policy.triangle_count(step))
	return {"key":[k.x,k.y],"stride":step,"visible":m.visible,"physical_near":world.fine.has(k),"vertices":vertices.size(),"triangles":triangles,"geometry_sha256":sha(a),"actual_runtime_max_post_error_m":max_runtime_error,"unmodified_source_max_post_error_m":max_source_error,"authored_pond_modified_emitted_vertices":authored_pond_posts}
func material_witness()->Dictionary:
	var m:=world.visual_material;var photo_on:=crag_photo_on();var surface_on:=detail_on()
	assert(m.shader.resource_path==(Detail.SHADER if surface_on else Detail.BASELINE_SHADER))
	assert(bool(m.get_shader_parameter("swiss_photo_macro_enabled"))==photo_on)
	if surface_on:assert(bool(m.get_shader_parameter("swiss_surface_detail_enabled")))
	var inputs:Dictionary={}
	for key in ["leafy_meadow","snow_albedo","snow_normal","snow_roughness","rock_albedo","rock_normal","rock_roughness","grass_albedo","grass_normal","grass_roughness"]:
		var t:Texture2D=m.get_shader_parameter(key);assert(t!=null);inputs[key]={"path":t.resource_path,"size":[t.get_width(),t.get_height()]}
	if photo_on:
		var t:Texture2D=m.get_shader_parameter("swiss_photo_macro");assert(t!=null and t.resource_path==Photo.DESKTOP and t.get_size()==Vector2(2048,2048));assert(m.get_shader_parameter("swiss_photo_bounds")==Vector4(-4960,-5280,10240,10240))
		inputs["swiss_photo_macro"]={"path":t.resource_path,"size":[t.get_width(),t.get_height()],"sha256":FileAccess.get_sha256(t.resource_path)}
	if surface_on:
		for key in Detail.MAPS:
			var t:Texture2D=m.get_shader_parameter(key);assert(t!=null and t.resource_path==Detail.MAPS[key]);var expected:=2048 if key.begins_with("swiss_weathered") else 1024;assert(t.get_width()==expected and t.get_height()==expected)
			inputs[key]={"path":t.resource_path,"size":[t.get_width(),t.get_height()],"sha256":FileAccess.get_sha256(t.resource_path)}
	return {"shader":m.shader.resource_path,"photo_active":photo_on,"surface_active":surface_on,"actual_bound_textures":inputs}
func optical_reference(p:Vector2)->Dictionary:
	var uv:=Photo.uv_for_local(p);assert(uv.x>=0 and uv.x<1 and uv.y>=0 and uv.y<1)
	var ix:=clampi(floori(uv.x*2048),0,2047);var iz:=clampi(floori(uv.y*2048),0,2047);var c:=photo_reference.get_pixel(ix,iz)
	return {"source_uv":[uv.x,uv.y],"source_texel":[ix,iz],"dated_photo_rgb":[c.r,c.g,c.b],"not_albedo":true}
func environment_witness()->Dictionary:
	var en:WorldEnvironment=game.find_children("*","WorldEnvironment",true,false)[0];var e:=en.environment;var sun:DirectionalLight3D=game.find_children("*","DirectionalLight3D",true,false)[0]
	return {"tonemap":e.tonemap_mode,"exposure":e.tonemap_exposure,"sky_intensity":e.background_intensity,"sky_energy":e.background_energy_multiplier,"ambient_source":e.ambient_light_source,"ambient_energy":e.ambient_light_energy,"fog_mode":e.fog_mode,"fog_density":e.fog_density,"fog_color":str(e.fog_light_color),"fog_light_energy":e.fog_light_energy,"volume":e.volumetric_fog_enabled,"volume_density":e.volumetric_fog_density,"sun_lux":sun.light_intensity_lux,"sun_transform":str(sun.global_transform),"sun_color":str(sun.light_color),"shadow_distance":sun.directional_shadow_max_distance,"shadow_bias":sun.shadow_bias,"shadow_normal_bias":sun.shadow_normal_bias,"surveyed_meta":en.has_meta("surveyed_daylight_stage"),"ssao":e.ssao_enabled,"ssao_radius":e.ssao_radius,"ssao_intensity":e.ssao_intensity,"ssil":e.ssil_enabled,"ssil_radius":e.ssil_radius,"ssil_intensity":e.ssil_intensity,"volume_length":e.volumetric_fog_length,"volume_anisotropy":e.volumetric_fog_anisotropy,"sky_radiance_size":e.sky.radiance_size}
func shot(label:String,q:Vector2,offset:Vector3,target:Vector3,vfov:float,tile:Vector2i,is_crag:bool)->void:
	var ground:=Vector3(q.x,world.height(q.x,q.y),q.y)
	if not is_crag:
		world.request_chunks(ground);game.landmarks.sync(ground)
		for i in 2:await physics_frame
	else:
		assert(not world.fine.has(tile) and world.coarse[tile].visible)
	var eye:=ground+offset
	eye.y=maxf(eye.y,world.height(eye.x,eye.z)+(30.0 if is_crag else maxf(2.0,offset.y*.22)))
	var cam:EverestScaleDirector=game.director;cam.make_current();cam.global_position=eye;cam.look_at(target)
	var physical:CameraAttributesPhysical=game.exposure.duplicate();physical.frustum_near=.12;physical.frustum_far=12000.0;physical.frustum_focal_length=12.0/tan(deg_to_rad(vfov*.5));physical.frustum_focus_distance=CinematicLens.hyperfocal_m(physical.frustum_focal_length,physical.exposure_aperture);cam.attributes=physical
	for i in DRAW_FRAMES:await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image();assert(image!=null and not image.is_empty() and image.get_size()==Vector2i(960,540))
	var dest:=out.path_join(label+".png");assert(image.save_png(dest)==OK)
	var evidence:=witness(tile)
	if is_crag:assert(evidence.visible and not evidence.physical_near and evidence.stride==(2 if crag_photo_on() else 4) and evidence.authored_pond_modified_emitted_vertices==0)
	var row:Dictionary={"name":label,"is_crag":is_crag,"source_xz_m":[q.x,q.y],"ground_world":LabTrace.vec(ground),"terrain_altitude_m":world.altitude_m(ground.y),"eye_world":LabTrace.vec(cam.global_position),"target_world":LabTrace.vec(target),"camera_forward":LabTrace.vec(-cam.global_basis.z),"physical_vertical_fov_deg":physical.get_fov(),"physical_focal_mm":physical.frustum_focal_length,"focus_m":physical.frustum_focus_distance,"frustum_near":physical.frustum_near,"frustum_far":physical.frustum_far,"manual_ev100":log(physical.exposure_aperture*physical.exposure_aperture*physical.exposure_shutter_speed*100.0/physical.exposure_sensitivity)/log(2.0),"width":image.get_width(),"height":image.get_height(),"sha256":FileAccess.get_sha256(dest),"terrain_tile_witness":evidence,"physical_collision":physical_hash(),"fine_keys":fine_keys(),"photo_source_reference":optical_reference(q)}
	assert(game.tire.freeze and game.state=="READY" and game.stage_score==0 and game.hit_ids.is_empty());rows.append(row);print("SWISS_INDEPENDENT_MATCHED_VIEW ",JSON.stringify(row))
func run()->void:
	var args:=OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		elif a.begins_with("--composition-arm="):arm=a.trim_prefix("--composition-arm=")
		elif a.begins_with("--selected-cpu-index="):requested_cpu_index=a.trim_prefix("--selected-cpu-index=").to_int()
	if out.is_empty() or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan" or not bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)) or OS.has_feature("web") or WebProfile.compatibility():quit(2);return
	assert(arm in ["stock","crag-photo","surface","lighting","all","negative"] and requested_cpu_index>=0)
	for f in ["--v04-world-preview","--true-scale-swiss","--swiss-survey-detail","--no-swiss-terrain3d"]:assert(f in args)
	for flag in ["--swiss-survey-crags","--swiss-photo-macro"]:
		var neg:String="--no-"+str(flag).trim_prefix("--")
		assert(WorldPreviewProfile.enabled(flag)==crag_photo_on())
		assert((flag in args)==(crag_photo_on() or arm=="negative") and (neg in args)==(not crag_photo_on()))
	assert(WorldPreviewProfile.enabled("--swiss-surface-detail")==detail_on())
	assert(("--swiss-surface-detail" in args)==(detail_on() or arm=="negative") and ("--no-swiss-surface-detail" in args)==(not detail_on()))
	assert(ExperimentalFeatures.runtime_requested(&"surveyed_cinema_lighting")==lighting_on())
	assert(("--surveyed-cinema-lighting" in args)==(lighting_on() or arm=="negative") and ("--no-surveyed-cinema-lighting" in args)==(not lighting_on()))
	for p in SOURCE_SHA:assert(FileAccess.get_sha256(p)==SOURCE_SHA[p])
	photo_reference=Image.new();assert(photo_reference.load(ProjectSettings.globalize_path(Photo.DESKTOP))==OK and photo_reference.get_size()==Vector2i(2048,2048))
	DirAccess.make_dir_recursive_absolute(out);seed(9127)
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("contact_shadows",false,false);settings.set_value("outdoor_atmosphere",0,false)
	var runtime:=CareerRuntime.new();runtime.read_only=true
	for i in 4:runtime.progress.clean_stars[i]=2;runtime.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	runtime.progress.selected_tire="suv";runtime.selected_id="suv";set_meta("swiss_stage_runtime",runtime)
	game=load("res://scenes/swiss_nextgen_stage.tscn").instantiate();root.add_child(game)
	assert(game.select_release(3));for i in 4:await physics_frame
	world=game.world;assert(world is SwissTerrain and world.survey_detail!=null and not is_instance_valid(game.terrain3d_visual) and world.crag_lod_enabled==crag_photo_on() and game.tire.freeze and game.state=="READY")
	game.set_process(false);game.set_physics_process(false);game.director.set_process(false);game.director.set_physics_process(false);hide_canvas(root)
	var materials:=material_witness();var coarse:=coarse_hash();var initial_shapes:=physical_hash();var initial_keys:=fine_keys();var initial_environment:=environment_witness()
	assert(coarse.triangles==(455680 if crag_photo_on() else 311296))
	assert(initial_environment.surveyed_meta==lighting_on() and initial_environment.ssao==lighting_on() and initial_environment.ssil==lighting_on() and initial_environment.volume==lighting_on())
	# Two previously actual distant crags with no fine-chunk requests, then
	# three previously actual source material poses with identical streaming.
	for index in [1,3]:
		var site:Dictionary=CRAGS[index]
		var point:Vector2=site.point;var target:=Vector3(point.x,world.height(point.x,point.y),point.y)
		await shot(site.id,point,site.offset,target,52.0,site.key,true)
	assert(physical_hash()==initial_shapes and fine_keys()==initial_keys)
	var middle:=Vector2(-2960,3680)
	var rock:=Vector3(middle.x,world.height(middle.x,middle.y)+7,middle.y)
	await shot("06-southwest-rock-snowline",middle,Vector3(-60,45,75),rock,58.0,world._chunk_key(Vector3(middle.x,0,middle.y)),false)
	var east:=world.local_from_lv95(SwissTerrain.VALLEYS[4].lv95);var church:=Vector3(east.x,world.height(east.x,east.y)+22,east.y)
	await shot("03-bergwinkel-valley",east,Vector3(-70,40,80),church-Vector3.UP*13,57.0,world._chunk_key(Vector3(east.x,0,east.y)),false)
	var north:=world.local_from_lv95(SwissTerrain.VALLEYS[1].lv95);var forest:=Vector3(north.x,world.height(north.x,north.y)+12,north.y)
	await shot("04-north-forest-valley",north,Vector3(60,45,-80),forest,58.0,world._chunk_key(Vector3(north.x,0,north.y)),false)
	var near:=SwissTerrain.SOUTHWEST_RIDGE_M;var target:=Vector3(near.x+20,world.height(near.x+20,near.y)+1.2,near.y)
	await shot("05-near-ground-contact",near,Vector3(-6,4,0),target,65.0,world._chunk_key(Vector3(near.x,0,near.y)),false)
	assert(rows.size()==6 and environment_witness()==initial_environment)
	var report:Dictionary={"suite":"source-crag-photo-surface-light-composition","arm":arm,"actual_native_inspection_only":true,"renderer":RenderingServer.get_current_rendering_method(),"render_driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"requested_cpu_index":requested_cpu_index,"draw_frames_each":DRAW_FRAMES,"source_hashes":SOURCE_SHA,"coarse_all_tiles":coarse,"initial_collision":initial_shapes,"initial_fine_keys":initial_keys,"material":materials,"environment":initial_environment,"rows":rows,"no_launch_no_score":true}
	var f:=FileAccess.open(out.path_join("report.json"),FileAccess.WRITE);assert(f!=null);f.store_string(JSON.stringify(report,"\t")+"\n");f.close()
	game.queue_free();await process_frame;await RenderingServer.frame_post_draw;quit(0)
