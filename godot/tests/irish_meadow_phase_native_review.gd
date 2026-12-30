extends SceneTree
## Actual full stage-0 world with a fixed, explicit QA observation camera.
## No claim of player footage; no physics launch, score edit, material override,
## removed scenery or post-processed raster. Each arm has fresh original settings.
var game:Node3D
var world:MountainWorld
var profile:RegionalTerrainScale
var art:RegionalLandcoverArt
var camera:Camera3D
var out:=""
var revision:=""
var arm:=""
var scene:=""
var checks:=0
var failures:=0
var rows:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func arg(key:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key+"="):return a.trim_prefix(key+"=")
	return ""
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func vec2(v:Vector2)->Array:return [v.x,v.y]
func checksum(bytes:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(bytes);return h.finish().hex_encode()
func state()->Dictionary:
	var tire:RigidBody3D=game.tire
	return {"tire_position":vec(tire.global_position),"linear":vec(tire.linear_velocity),"angular":vec(tire.angular_velocity),"frozen":tire.freeze,"state":game.state,"score":game.stage_score,"tick":game.tick,"distance":game.distance,"hits":game.career_hits.hits.size()}
func cover(p:Vector2)->Color:return art.weights(p,profile.height(p.x,p.y),profile.normal_at(p.x,p.y))
func find_site(center:Vector2)->Vector2:
	# Search exact source field, stable distance order. The whole near sample
	# footprint must be class-0 dominant; no art-arm-dependent selection.
	for radius in [0,4,8,12,16,24,32,40,48,64,80]:
		for i in (1 if radius==0 else 16):
			var angle:=float(i)*TAU/16.0
			var p:=center+Vector2(cos(angle),sin(angle))*float(radius)
			if not Rect2(profile.minimum+Vector2.ONE*20.,profile.maximum-profile.minimum-Vector2.ONE*40.).has_point(p):continue
			if cover(p).r<.6:continue
			var enough:=true
			for d in [Vector2(2,0),Vector2(-2,0),Vector2(0,2),Vector2(0,-2)]:
				if cover(p+d).r<.5:enough=false
			if enough:return p
	return Vector2.INF
func path_for(mat:ShaderMaterial,key:String)->String:
	var tex:=mat.get_shader_parameter(key) as Texture2D
	return tex.resource_path if is_instance_valid(tex) else ""
func report()->void:
	var f:=FileAccess.open(out.path_join("native-summary.json"),FileAccess.WRITE)
	if f==null:quit(3);return
	f.store_string(JSON.stringify({"revision":revision,"arm":arm,"scene":scene,"checks":checks,"failures":failures,"rows":rows,"scope":"actual full native stage fixed QA observation, not gameplay footage or art acceptance","editorial_accepted":false}, "\t"));f.close()
func finish()->void:
	report();RenderingServer.render_loop_enabled=false
	quit(1 if failures>0 else 0)
func run()->void:
	out=arg("--capture-dir");revision=arg("--source-sha");arm=arg("--meadow-arm");scene=arg("--meadow-scene")
	if out.is_empty() or revision.length()!=40 or arm not in ["stock","tevy","phase","negative"] or scene not in ["mapped","procedural"]:quit(2);return
	DirAccess.make_dir_recursive_absolute(out)
	check(DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus" and RenderingServer.get_current_rendering_driver_name()=="vulkan","actual native Vulkan Forward+")
	if failures>0:finish();return
	RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game)
	for i in 8:await physics_frame
	game.career.read_only=true
	world=game.world;profile=world.regional_profile;art=world.regional_landcover_art
	check(profile!=null and is_instance_valid(art) and (profile is IrishMappedTerrain)==(scene=="mapped"),"actual requested original full stage profile")
	if failures>0:finish();return
	var mat:ShaderMaterial=world.ground_material
	var stream:RegionalTerrainStream=world.regional_stream
	var settings:=root.get_node("PlayerSettings")
	var expected_tevy:=arm!="stock";var expected_phase:=arm=="phase"
	var actual_paths:Dictionary={}
	for k in 4:
		for prefix in ["color_","normal_","orm_"]:
			var key:String=str(prefix)+str(k);actual_paths[key]=path_for(mat,key)
	check(game.quality and int(settings.values.quality)==2 and is_equal_approx(root.scaling_3d_scale,1.0),"actual default High native full render scale, no lowered quality")
	check(game.state=="READY" and game.tire.freeze and game.stage_score==0 and game.career_hits.hits.is_empty(),"actual original frozen READY before inspection")
	check(bool(mat.get_shader_parameter("turf_source_orm"))==expected_tevy and bool(mat.get_shader_parameter("use_meadow_phase_blend"))==expected_phase,"actual native shader uniforms match startup flag arm")
	check((actual_paths.color_0==RegionalLandcoverArt.TEVY_MEADOW_COLOR)==expected_tevy and (actual_paths.normal_0==RegionalLandcoverArt.TEVY_MEADOW_NORMAL)==expected_tevy and (actual_paths.orm_0==RegionalLandcoverArt.TEVY_MEADOW_ORM)==expected_tevy,"actual exact imported class0 textures")
	check(stream.material==mat and mat.shader.resource_path==("res://shaders/irish_mapped_landcover.gdshader" if scene=="mapped" else "res://shaders/regional_landcover.gdshader"),"actual stage ground material bound into live LOD stream")
	if failures>0:finish();return
	# QA observer, original world lighting and all geometry, with same
	# current native camera attributes. READY tire is untouched.
	var original:Camera3D=game.camera
	camera=Camera3D.new();root.add_child(camera)
	camera.attributes=original.attributes;camera.environment=original.environment
	camera.near=original.near;camera.far=original.far;camera.keep_aspect=original.keep_aspect;camera.make_current()
	paused=true
	var before:=state()
	var weight_hash:=checksum(art.image.get_data())
	## Exact raster qualified centers (class1, [224,23,8,0] at center and each
	## cardinal +/-2m), nearest to original low-field anchors: 98, 76.03, 10m.
	## Prior actual run52811080255 was RED at the original east anchor.
	var anchors:Array=[IrishMappedTerrain.START,Vector2(5,1785),Vector2(-1113,1397),Vector2(-1449,1059)] if scene=="mapped" else [Vector2(20,0),Vector2(380,-110),Vector2(740,100),Vector2(970,0)]
	for i in anchors.size():
		var p:=find_site(anchors[i])
		check(p.is_finite(),"actual source field dominant class0 site "+str(i))
		if not p.is_finite():finish();return
		var point:=Vector3(p.x,profile.height(p.x,p.y),p.y)
		world.sync_region(point,Vector3.ZERO)
		var tile:=stream._key(point)
		check(stream.fine.has(tile),"actual local collision mesh resident "+str(i))
		if not stream.fine.has(tile):finish();return
		# Alternate genuinely low near-field and wider scenic positions,
		# exactly same geometry and exposure between material arms.
		var dir:=Vector3(1,0,.35).normalized() if i%2==0 else Vector3(-.4,0,1).normalized()
		var height_m:=1.15 if i%2==0 else 5.0
		var eye:=point-dir*(2.5 if i%2==0 else 12.0)
		eye.y=profile.height(eye.x,eye.z)+height_m
		camera.global_position=eye
		camera.look_at(point+Vector3.UP*.1+dir*(2. if i%2==0 else 9.))
		camera.fov=75.0 if i%2==0 else 65.0
		var pose:=str(camera.global_transform)
		RenderingServer.render_loop_enabled=true
		for j in 3:
			await process_frame
			await RenderingServer.frame_post_draw
		var img:=root.get_texture().get_image()
		var draw_calls:=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var primitives:=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		check(img!=null and not img.is_empty() and img.get_size()==Vector2i(1280,720) and draw_calls>0 and primitives>0 and root.get_camera_3d()==camera,"actual root native framebuffer and live source geometry "+str(i))
		if failures>0:finish();return
		var name:="field-%d.png"%i
		var file:=out.path_join(name)
		check(img.save_png(file)==OK,"actual native PNG write "+str(i))
		if failures>0:finish();return
		var c:=cover(p)
		rows.append({"field":i,"file":name,"png_sha256":FileAccess.get_sha256(file),"pixel_size":[img.get_width(),img.get_height()],"source_xz":vec2(p),"source_height":point.y,"class_weights":[c.r,c.g,c.b,c.a],"source_weights_sha256":weight_hash,"actual_shader":mat.shader.resource_path,"texture_paths":actual_paths,"actual_orm":bool(mat.get_shader_parameter("turf_source_orm")),"actual_phase":bool(mat.get_shader_parameter("use_meadow_phase_blend")),"camera_pose":pose,"camera_eye":vec(eye),"fov":camera.fov,"clearance_m":eye.y-profile.height(eye.x,eye.z),"tile":[tile.x,tile.y],"native_scale":root.scaling_3d_scale,"msaa":int(root.msaa_3d),"taa":root.use_taa,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"draw_calls":draw_calls,"primitives":primitives,"unchanged_ready":state()==before,"physical":state()})
		report()
		RenderingServer.render_loop_enabled=false
		check(state()==before and checksum(art.image.get_data())==weight_hash,"no score, tire, physics tick or classifier mutation during inspection")
		if failures>0:finish();return
	finish()
