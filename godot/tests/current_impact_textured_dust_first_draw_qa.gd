extends SceneTree
## Tiny real native material first-draw only. No target, physical contact,
## gameplay scene, gameplay camera or real force/score inference.
const SIZE:=Vector2i(320,240)
const DUST_MASK:=1<<19
const DRAW_TICKS:=[5,8,12,24,36]
var fails:=0
var checks:=0
var readback_log:FileAccess
var diagnostic_dir:=""
var layout:Dictionary={}
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:fails+=1
	print("PASS " if ok else "FAIL ",label)
func sha_file(path:String)->String:return FileAccess.get_sha256(path)
func alpha_stats(im:Image)->Dictionary:
	im.convert(Image.FORMAT_RGBA8);var bytes:=im.get_data();var opaque:=0;var nonzero:=0;var total:=0.;var lo:=255;var hi:=0
	for i in range(3,bytes.size(),4):
		var a:int=bytes[i];lo=mini(lo,a);hi=maxi(hi,a);total+=float(a)/255.
		if a>0:nonzero+=1
		if a>127:opaque+=1
	return {"min":lo,"max":hi,"nonzero":nonzero,"opaque":opaque,"weighted":total}
func quality_witness(viewport:Viewport)->Dictionary:
	return {"scale_3d":viewport.scaling_3d_scale,"scale_3d_mode":viewport.scaling_3d_mode,"taa":viewport.use_taa,"msaa_3d":viewport.msaa_3d,"screen_space_aa":viewport.screen_space_aa,"anisotropic":viewport.anisotropic_filtering_level}
func image_witness(viewport:Viewport,im:Image,label:String)->Dictionary:
	var tex:=viewport.get_texture()
	var empty:=im==null or im.is_empty()
	var size_value:Vector2=tex.get_size() if tex!=null else Vector2.ZERO
	var visible:=viewport.get_visible_rect()
	var q:Dictionary={"label":label,"actual_texture_size":[size_value.x,size_value.y],"actual_visible_rect":[visible.position.x,visible.position.y,visible.size.x,visible.size.y],"image_empty":empty,"actual_image_size":[0,0] if empty else [im.get_width(),im.get_height()],"actual_image_format":-1 if empty else im.get_format(),"quality":quality_witness(viewport),"objects":viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_OBJECTS_IN_FRAME),"primitives":viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),"draw_calls":viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)}
	if viewport is Window:
		var win:=viewport as Window
		q["window_size"]=[win.size.x,win.size.y]
		q["content_scale_size"]=[win.content_scale_size.x,win.content_scale_size.y]
		q["content_scale_mode"]=win.content_scale_mode
		q["content_scale_aspect"]=win.content_scale_aspect
		q["content_scale_factor"]=win.content_scale_factor
	return q
func record_readback(q:Dictionary)->void:
	if readback_log!=null:
		readback_log.store_line(JSON.stringify(q));readback_log.flush()
func preflight_root_layout()->bool:
	# The released project uses a 1600x900 canvas layout; this independent
	# diagnostic requested a 320x240 window. Observe ACTUAL pixels before
	# considering any layout adjustment. Never resize/crop an image or
	# modify render quality. This is not a full-game render.
	await process_frame;await RenderingServer.frame_post_draw
	await process_frame;await RenderingServer.frame_post_draw
	var actual_before:=root.get_texture().get_image()
	var before:=image_witness(root,actual_before,"root-layout-before")
	if actual_before!=null and not actual_before.is_empty():
		before["diagnostic_png_save_status"]=actual_before.save_png(diagnostic_dir.path_join("root-layout-before.png"))
	record_readback(before)
	layout={"before":before,"changed_content_scale_size":false,"after":before}
	if actual_before==null or actual_before.is_empty():return false
	if actual_before.get_size()!=SIZE:
		# Only fix an observed actual mismatch caused by the known released
		# canvas layout. Unsupported or unexplained configurations stay RED.
		if root.size!=SIZE or root.content_scale_mode!=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS or root.content_scale_size!=Vector2i(1600,900) or not is_equal_approx(root.content_scale_factor,1.):return false
		root.content_scale_size=SIZE
		layout.changed_content_scale_size=true
		await process_frame;await RenderingServer.frame_post_draw
		await process_frame;await RenderingServer.frame_post_draw
		var actual_after:=root.get_texture().get_image()
		var after:=image_witness(root,actual_after,"root-layout-after")
		if actual_after!=null and not actual_after.is_empty():
			after["diagnostic_png_save_status"]=actual_after.save_png(diagnostic_dir.path_join("root-layout-after.png"))
		record_readback(after);layout.after=after
		if actual_after==null or actual_after.is_empty() or actual_after.get_size()!=SIZE:return false
	return root.size==SIZE and layout.before.quality==layout.after.quality and layout.before.content_scale_mode==layout.after.content_scale_mode and layout.before.content_scale_aspect==layout.after.content_scale_aspect and layout.before.content_scale_factor==layout.after.content_scale_factor
func render_frame(path:String,viewport:Viewport,transparent:bool)->Dictionary:
	var image:=viewport.get_texture().get_image()
	var witness:=image_witness(viewport,image,path.get_file())
	if image==null or image.is_empty():
		witness["reason"]="actual framebuffer empty";record_readback(witness);return {}
	if image.get_size()!=SIZE:
		witness["reason"]="actual framebuffer wrong size"
		witness["diagnostic_png_save_status"]=image.save_png(diagnostic_dir.path_join("mismatched-"+path.get_file()))
		record_readback(witness);return {}
	var stats:=alpha_stats(image) if transparent else {}
	var status:=image.save_png(path)
	witness["png_save_status"]=status;record_readback(witness)
	if status!=OK:return {}
	return {"path":path.get_file(),"sha256":sha_file(path),"width":image.get_width(),"height":image.get_height(),"alpha":stats,"objects":witness.objects,"primitives":witness.primitives,"draw_calls":witness.draw_calls}
func run()->void:
	var args:=OS.get_cmdline_user_args();var arm:="";var path:="";var revision:=""
	for a in args:
		if a.begins_with("--dust-first-draw-arm="):arm=a.trim_prefix("--dust-first-draw-arm=")
		if a.begins_with("--capture-dir="):path=a.trim_prefix("--capture-dir=")
		if a.begins_with("--review-revision="):revision=a.trim_prefix("--review-revision=")
	var positive:=arm in ["textured","legacy-air"]
	if arm not in ["scoped","textured","negative","legacy-air"] or revision.length()!=40 or path.is_empty() or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan":quit(2);return
	if DirAccess.make_dir_recursive_absolute(path)!=OK:quit(3);return
	diagnostic_dir=path.path_join("readback-diagnostic")
	if DirAccess.make_dir_recursive_absolute(diagnostic_dir)!=OK:quit(3);return
	readback_log=FileAccess.open(diagnostic_dir.path_join("readback.jsonl"),FileAccess.WRITE)
	if readback_log==null:quit(3);return
	check(ImpactContactAtlas.scoped_impact_only_active(),"actual scoped hard material active for all arms")
	check(ExperimentalFeatures.runtime_requested(&"impact_textured_dust")==positive,"actual startup dust flag and negative")
	check(not SurfaceParticleAtlas.enabled() and not MaterialShardFX.enabled(),"shared old rolling adapters remain OFF")
	check(root.size==SIZE,"actual root requested 320x240")
	var layout_ok:bool=await preflight_root_layout()
	var layout_file:=FileAccess.open(diagnostic_dir.path_join("root-layout.json"),FileAccess.WRITE)
	if layout_file==null:quit(3);return
	layout_file.store_string(JSON.stringify(layout));layout_file.close()
	check(layout_ok,"actual root native diagnostic layout and framebuffer size, render quality unchanged")
	if not layout_ok:quit(8);return
	var world:=MountainWorld.new();root.add_child(world)
	var xz:=Vector2(7.25,-2.5);var ground_y:float=world.surface_fx_height(xz.x,xz.y);var origin:=Vector3(xz.x,ground_y+.40,xz.y)
	var env_node:=WorldEnvironment.new();var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color(.19,.22,.24);env.background_intensity=14500.;env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color(.82,.86,.92);env.ambient_light_energy=.55;env.tonemap_mode=Environment.TONE_MAPPER_AGX;env.tonemap_exposure=1.;env_node.environment=env
	var exposure:=CameraAttributesPhysical.new();exposure.exposure_aperture=8.;exposure.exposure_shutter_speed=250.;exposure.exposure_sensitivity=125.;env_node.camera_attributes=exposure;world.add_child(env_node)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-46.,-40.,0.);sun.light_intensity_lux=72000.;sun.light_temperature=5550.;sun.shadow_enabled=false;world.add_child(sun)
	# Diagnostic neutral visual floor only (no collider/pretend source terrain).
	var floor:=MeshInstance3D.new();var plane:=PlaneMesh.new();plane.size=Vector2(8.,8.);var floor_mat:=StandardMaterial3D.new();floor_mat.albedo_color=Color(.27,.29,.26);floor_mat.roughness=1.;plane.material=floor_mat;floor.mesh=plane;world.add_child(floor);floor.global_position=Vector3(xz.x,ground_y,xz.y)
	var cam:=Camera3D.new();world.add_child(cam);cam.global_position=origin+Vector3(-1.3,1.05,2.1);cam.look_at(origin+Vector3(.32,.08,0.));cam.fov=65.;cam.near=.04;cam.far=30.;cam.make_current()
	var root_taa:=root.use_taa
	var fx:=ImpactSpectacle.new();world.add_child(fx);fx.global_position=origin
	var profile:=ImpactSpectacle.profile(47.,5.,false,.30,0);profile.energy_j=47.;profile.impulse_ns=0.;profile.actual_tire_radius_m=.30
	var bound:=fx.configure(Vector3(3.,.1,1.),0,profile)
	var dust:CPUParticles3D;var seeds:Dictionary={}
	for child in fx.get_children():
		if child is CPUParticles3D:
			if is_equal_approx(child.lifetime,1.10):dust=child
			# Fixture-only exact repeated material presentation seed, never a
			# change in production event or simulation. Actual engine emission.
			child.emitting=false;child.use_fixed_seed=true;child.seed=91461+roundi(child.lifetime*100.);child.restart(true);child.emitting=true;seeds[str(child.lifetime)]=child.seed
	if not is_instance_valid(dust):quit(4);return
	var dmat:=dust.mesh.surface_get_material(0) as ShaderMaterial;check(dmat!=null,"actual dust ShaderMaterial bound")
	if dmat==null:quit(4);return
	var expected_shader:="res://shaders/impact_textured_dust.gdshader" if positive else "res://shaders/impact_dust.gdshader"
	check(dmat.shader.resource_path==expected_shader and dust.amount==int(profile.dust) and is_equal_approx(dust.lifetime,1.1),"actual selected source and released emitter amount/lifetime")
	if positive:
		var source:=dmat.get_shader_parameter("particle_atlas") as Texture2D;check(source!=null and source.resource_path==SurfaceParticleAtlas.SOURCE and sha_file(SurfaceParticleAtlas.SOURCE)=="e982e09bc2a82b9c5c2103b2323fea659e046351221d582fb21646151e92350a","actual source atlas identity")
	if arm=="legacy-air":check(fx.ring_material.shader.resource_path=="res://shaders/impact_air_ring_legacy.gdshader","actual explicit legacy-air exact source")
	# Actual unoccluded dust-only neutral render, same live particle emitter and
	# camera. Root still sees all effects; diagnostic adds a cull bit, no removal.
	for node in root.find_children("*","VisualInstance3D",true,false):
		if (node.layers&DUST_MASK)!=0:quit(5);return
	var old_layers:=dust.layers;dust.layers=old_layers|DUST_MASK
	var vp:=SubViewport.new();vp.size=SIZE;vp.world_3d=root.find_world_3d();vp.transparent_bg=true;vp.use_taa=false;vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS;root.add_child(vp)
	var nc:=Camera3D.new();vp.add_child(nc);nc.global_transform=cam.global_transform;nc.fov=cam.fov;nc.near=cam.near;nc.far=cam.far;nc.cull_mask=DUST_MASK;nc.make_current()
	var neutral_env:=env.duplicate() as Environment;neutral_env.background_mode=Environment.BG_CLEAR_COLOR;neutral_env.background_color=Color(0,0,0,0);nc.environment=neutral_env
	check(root.get_camera_3d()==cam and vp.find_world_3d()==root.find_world_3d() and nc.global_transform==cam.global_transform and not vp.use_taa and root.use_taa==root_taa,"actual shared-world dust-only neutral diagnostic, original current root camera and TAA unchanged")
	var rows:Array=[];var valid_alpha:=0
	for tick in range(1,37):
		await process_frame;await RenderingServer.frame_post_draw
		if tick not in DRAW_TICKS:continue
		var main:=render_frame(path.path_join("full-%02d.png"%tick),root,false);var neutral:=render_frame(path.path_join("neutral-%02d.png"%tick),vp,true)
		check(not main.is_empty() and not neutral.is_empty() and int(main.draw_calls)>0 and int(neutral.draw_calls)>0,"actual frame_post_draw/readback and renderer counters at tick "+str(tick))
		if main.is_empty() or neutral.is_empty():quit(6);return
		var stats:Dictionary=neutral.alpha;var aabb:=dust.capture_aabb();var active:bool=int(stats.nonzero)>0 and int(stats.nonzero)<SIZE.x*SIZE.y and int(stats.min)==0 and int(stats.max)>0 and aabb.size.length()>0.
		if active:valid_alpha+=1
		rows.append({"draw_tick":tick,"actual_process_frames":Engine.get_process_frames(),"fx_age":fx.age,"dust_active_aabb":str(aabb),"dust_emitting":dust.emitting,"actual_source_still_bound":dmat.shader.resource_path==expected_shader,"full":main,"neutral":neutral})
	check(valid_alpha>=3,"at least three actual nonempty mixed-alpha emitted dust frames, not a fully opaque/empty mask")
	dust.layers=old_layers;check(dust.layers==old_layers and root.use_taa==root_taa,"actual diagnostic layer restored and root TAA unchanged")
	var result:Dictionary={"revision":revision,"arm":arm,"scope":"tiny first-draw isolated decorative source, not gameplay or physical contact","engine":Engine.get_version_info(),"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"gpu":RenderingServer.get_video_adapter_name(),"camera_transform":str(cam.global_transform),"camera_fov":cam.fov,"source_origin":LabTrace.vec(origin),"actual_parent_ground_y":ground_y,"root_taa":root_taa,"neutral_taa":vp.use_taa,"actual_root_layout":layout,"dust_shader":expected_shader,"dust_amount":dust.amount,"dust_lifetime":dust.lifetime,"dust_base_size":str((dust.mesh as QuadMesh).size),"air_shader":fx.ring_material.shader.resource_path,"bound_chip_presentation":bound,"fixture_only_seeds":seeds,"valid_alpha_frames":valid_alpha,"rows":rows,"checks":checks,"fails":fails}
	var file:=FileAccess.open(path.path_join("actual-first-draw.json"),FileAccess.WRITE)
	if file==null:quit(7);return
	file.store_string(JSON.stringify(result));file.close();vp.render_target_update_mode=SubViewport.UPDATE_DISABLED;vp.queue_free()
	if is_instance_valid(world.targets) and world.targets.get_parent()==null:world.targets.free()
	if is_instance_valid(world.debris) and world.debris.get_parent()==null:world.debris.free()
	world.queue_free();await process_frame;quit(1 if fails else 0)
