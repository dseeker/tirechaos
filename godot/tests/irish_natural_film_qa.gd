extends SceneTree
# Actual same scene, source resources and launch; only existing light settings
# differ in the positive arm. No terrain, physics, tire or ledger writes.
var game:Node3D
var world:MountainWorld
var checks:=0
var failures:=0
var output:=""
var arm:=""
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func arg(key:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key+"="):return a.trim_prefix(key+"=")
	return ""
func digest(bytes:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(bytes);return h.finish().hex_encode()
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func _view(cam:Camera3D,name:String,p:Vector2,q:Vector2,height:float)->Dictionary:
	RenderingServer.render_loop_enabled=false
	cam.global_position=Vector3(p.x,world.surface_fx_height(p.x,p.y)+height,p.y)
	cam.look_at(Vector3(q.x,world.surface_fx_height(q.x,q.y)+.4,q.y));cam.fov=65.
	world.sync_region(Vector3(p.x,world.surface_fx_height(p.x,p.y),p.y))
	var geo:=world.regional_upland_landscape
	geo.sync(cam.global_position,Vector3.ZERO,true)
	if is_instance_valid(geo.ground_ecology):geo.ground_ecology.sync(cam.global_position,true)
	if is_instance_valid(geo.living_meadow):geo.living_meadow._sync(p,true)
	for j in 3:await process_frame
	RenderingServer.render_loop_enabled=true
	for j in 3:await process_frame;await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image();var filename:=output+"/"+name+".png"
	var ok:=image!=null and not image.is_empty() and image.save_png(filename)==OK
	ck(ok,"actual native "+name)
	RenderingServer.render_loop_enabled=false
	return {"name":name,"hash":FileAccess.get_sha256(filename) if ok else "","eye":vec(cam.global_position),"basis":[vec(cam.global_basis.x),vec(cam.global_basis.y),vec(cam.global_basis.z)],"fov":cam.fov}
func run()->void:
	output=arg("--capture-dir");arm=arg("--natural-film-arm")
	if output.is_empty() or arm not in ["stock","positive","negative"]:quit(2);return
	var native:=DisplayServer.get_name()!="headless";DirAccess.make_dir_recursive_absolute(output)
	if native:RenderingServer.render_loop_enabled=false
	var save_before:=FileAccess.get_sha256("user://descent_career_v2.cfg") if FileAccess.file_exists("user://descent_career_v2.cfg") else "absent"
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);current_scene=game
	for i in 12:await physics_frame
	world=game.world
	ck(game.state=="READY" and game.next_gen_career and game.biome==0 and game.stage_score==0 and game.career_hits.hits.is_empty() and game.tire.freeze,"actual ordinary Ireland READY and zero ledger")
	var before:Vector3=game.tire.global_position
	var on:=arm=="positive"
	ck(world.irish_natural_film_active==on and ExperimentalFeatures.runtime_requested(&"irish_natural_film_lighting_review")==on,"actual independent flag default/positive/negative")
	var en:WorldEnvironment;var sun:DirectionalLight3D
	for child in world.get_children():
		if child is WorldEnvironment:en=child
		if child is DirectionalLight3D:sun=child
	ck(en!=null and sun!=null and en.environment!=null,"actual world environment and sunlight")
	if en==null or sun==null or en.environment==null:quit(2);return
	var env:=en.environment;var sky:=env.sky.sky_material as ShaderMaterial;var pano:=sky.get_shader_parameter("panorama") as Texture2D
	ck(pano!=null and pano.resource_path==IrishNaturalFilmLighting.HDR_SOURCE and env.ambient_light_source==Environment.AMBIENT_SOURCE_SKY and env.tonemap_mode==Environment.TONE_MAPPER_AGX,"same actual photographed sky and native HDR")
	var ibl:float=sky.get_shader_parameter("irish_film_ibl_balance")
	ck(is_equal_approx(ibl,IrishNaturalFilmLighting.IBL_BALANCE if on else 1.),"actual cubemap-only calibration, fallback exact")
	if on:ck(is_equal_approx(sun.light_intensity_lux,IrishNaturalFilmLighting.DIRECT_LUX) and is_equal_approx(sun.light_temperature,IrishNaturalFilmLighting.DIRECT_K) and is_equal_approx(env.tonemap_agx_contrast,IrishNaturalFilmLighting.AGX_CONTRAST) and is_equal_approx(env.tonemap_agx_white,IrishNaturalFilmLighting.AGX_WHITE) and is_equal_approx(env.tonemap_exposure,IrishNaturalFilmLighting.PRE_TONE_EXPOSURE),"actual authored HDR film resources")
	var unchanged={"sky":pano.resource_path,"sky_size":[pano.get_width(),pano.get_height()],"sky_shader":sky.shader.resource_path,"sun_basis":[vec(sun.global_basis.x),vec(sun.global_basis.y),vec(sun.global_basis.z)],"source_sun":vec(world.sky_sun_direction),"shadow":[sun.shadow_enabled,sun.shadow_bias,sun.shadow_normal_bias,sun.directional_shadow_mode,sun.directional_shadow_max_distance,sun.directional_shadow_split_1,sun.directional_shadow_split_2,sun.directional_shadow_split_3,sun.shadow_contact_shadows_allow],"fog":[env.fog_density,env.fog_light_energy,env.fog_enabled,env.volumetric_fog_enabled],"quality":[env.sky.radiance_size,env.ssao_enabled,env.ssil_enabled,env.glow_enabled],"camera":[game.camera.fov,game.camera.near,game.camera.far],"tire_before":vec(before)}
	var positions:=PackedFloat64Array()
	for x in range(-160,1281,32):
		for z in range(-480,481,32):positions.append(world.surface_fx_height(float(x),float(z)))
	unchanged["geometry_hash"]=digest(positions.to_byte_array())
	var art:=world.regional_landcover_art as RegionalLandcoverArt
	var mat:=world.ground_material as ShaderMaterial
	ck(art!=null and art.opening_atlas!=null and mat!=null,"actual same full landcover PBR material")
	if art==null or mat==null:quit(2);return
	unchanged["atlas_hash"]=digest(art.opening_atlas.get_data());unchanged["ground_shader"]=mat.shader.resource_path;unchanged["atlas_size"]=[art.opening_atlas.get_width(),art.opening_atlas.get_height()]
	var textures:Dictionary={}
	for k in ["color_0","color_1","wetbed_color","wetbed_normal","wetbed_orm"]:
		var tex:=mat.get_shader_parameter(k) as Texture2D
		ck(tex!=null,"same actual source texture "+k)
		if tex!=null:textures[k]=[tex.resource_path,tex.get_width(),tex.get_height()]
	unchanged["textures"]=textures
	var frames:Array=[];var motion:Array=[]
	if native:
		RenderingServer.render_loop_enabled=true
		# Allow the actual incremental source sky radiance to converge
		# before taking the first frame; same number of draws all arms.
		for j in 12:await process_frame;await RenderingServer.frame_post_draw
		var ready:=root.get_texture().get_image();ck(ready!=null and ready.save_png(output+"/00-actual-ready.png")==OK,"actual native READY")
		RenderingServer.render_loop_enabled=false;game.set_process(false);game.set_physics_process(false)
		var cam:=game.camera as Camera3D;cam.set_process(false);cam.set_physics_process(false);cam.make_current()
		for layer in game.find_children("*","CanvasLayer",true,false):layer.visible=false
		for site in [["01-opening-near",Vector2(10.,-9.),Vector2(14.,-12.),1.8],["02-opening-field",Vector2(15.,35.),Vector2(270.,-20.),30.],["03-mid-field",Vector2(290.,-120.),Vector2(415.,-150.),14.],["04-far-horizon",Vector2(360.,190.),Vector2(850.,-130.),110.],["05-lower-pasture",Vector2(650.,120.),Vector2(800.,60.),22.],["06-pond-bank",Vector2(130.,-58.),Vector2(136.,-48.),2.2]]:
			frames.append(await _view(cam,site[0],site[1],site[2],site[3]))
		ck(game.tire.global_position==before and game.stage_score==0 and game.career_hits.hits.is_empty(),"inspection only actual tire/score/ledger unchanged")
	else:
		game.launch()
		ck(game.state=="RUNNING" and not game.tire.freeze,"actual default legal launch")
		for i in 240:
			await physics_frame
			motion.append([vec(game.tire.global_position),vec(game.tire.linear_velocity),vec(game.tire.angular_velocity),game.state,game.stage_score,game.career_hits.hits.size()])
		ck(motion.size()==240 and game.tire.global_position.distance_to(before)>2.,"actual physical route, not a static camera")
	var save_after:=FileAccess.get_sha256("user://descent_career_v2.cfg") if FileAccess.file_exists("user://descent_career_v2.cfg") else "absent"
	ck(save_before==save_after,"actual career file unchanged")
	var report={"arm":arm,"native":native,"active":on,"actual_lighting":{"ibl":ibl,"lux":sun.light_intensity_lux,"temperature":sun.light_temperature,"agx_contrast":env.tonemap_agx_contrast,"agx_white":env.tonemap_agx_white,"exposure":env.tonemap_exposure},"unchanged":unchanged,"frames":frames,"motion":motion,"checks":checks,"failures":failures}
	var out:=FileAccess.open(output+"/receipt.json",FileAccess.WRITE);out.store_string(JSON.stringify(report));out.close();print("IRISH NATURAL FILM QA "+JSON.stringify(report))
	game.trace.close();quit(1 if failures>0 else 0)
