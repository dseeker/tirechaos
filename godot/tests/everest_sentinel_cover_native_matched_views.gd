extends SceneTree
## Actual native terrain-only fixed-camera diagnostic, no launch/no gameplay
## camera claim. Same source survey relief and lighting all three arms.
const Cover=preload("res://scripts/everest/everest_sentinel_cover.gd")
const SITES:=[Vector2(-1500,210),Vector2(-2910,5370),Vector2(2760,2550)]
const LABELS:=["snow","bare","unknown"]
const DRAW_FRAMES:=32
var arm:=""
var out:=""
var cpu_index:=-1
var rows:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func v(p:Vector3)->Array:return [p.x,p.y,p.z]
func image_sha(im:Image)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(im.get_data());return h.finish().hex_encode()
func hide_canvas(node:Node)->void:
	if node is CanvasLayer:node.visible=false
	for c in node.get_children():hide_canvas(c)
func sha(data:Variant)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(var_to_bytes(data));return h.finish().hex_encode()
func terrain_witness(w:EverestTerrain)->Dictionary:
	var hashes:Array[String]=[];var faces:=0
	for k in w.fine:
		var body:StaticBody3D=w.fine[k];var c:=body.get_child(0) as CollisionShape3D
		assert(c!=null and c.shape is ConcavePolygonShape3D)
		var f:PackedVector3Array=(c.shape as ConcavePolygonShape3D).get_faces();faces+=int(f.size()/3)
		hashes.append(sha([k,body.global_transform,body.collision_layer,body.collision_mask,body.physics_material_override.friction,body.physics_material_override.bounce,c.transform,f]))
	hashes.sort();return {"count":hashes.size(),"triangles":faces,"sha256":sha(hashes)}
func geometry_witness(w:EverestTerrain)->Dictionary:
	var hashes:Array[String]=[];var triangles:=0
	for z in EverestTerrain.CHUNKS:
		for x in EverestTerrain.CHUNKS:
			var k:=Vector2i(x,z);var m:MeshInstance3D=w.coarse[k]
			var a:Array=m.mesh.surface_get_arrays(0);triangles+=int(a[Mesh.ARRAY_INDEX].size()/3)
			hashes.append(sha([k,m.position,a]))
	return {"count":hashes.size(),"triangles":triangles,"sha256":sha(hashes),"geology_sha256":sha(w.geology_colors),"dem_sha256":FileAccess.get_sha256("res://assets/elevation/everest/everest_dem_30m.tres")}
func target_witness(g:Node3D)->Dictionary:
	var a:Array=[]
	for k:Vector2i in g.targets.placements:
		for q in g.targets.placements[k]:a.append([q.id,q.position,q.radius,q.category,q.mass,q.get("recipe","")])
	a.sort_custom(func(x,y):return String(x[0])<String(y[0]))
	return {"count":a.size(),"sha256":sha(a)}
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		if a.begins_with("--geographic-view-arm="):arm=a.trim_prefix("--geographic-view-arm=")
		if a.begins_with("--selected-cpu-index="):cpu_index=a.trim_prefix("--selected-cpu-index=").to_int()
	if out.is_empty() or cpu_index<0 or arm not in ["stock","positive","negative"] or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan" or OS.has_feature("web") or WebProfile.compatibility():quit(2);return
	var positive:=arm=="positive";var args:=OS.get_cmdline_user_args()
	assert(ExperimentalFeatures.runtime_requested(&"everest_sentinel_cover")==positive and ("--everest-sentinel-cover-review" in args)==(arm!="stock") and ("--no-everest-sentinel-cover-review" in args)==(arm=="negative"))
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("contact_shadows",true,false);settings.set_value("outdoor_atmosphere",0,false)
	var runtime:=CareerRuntime.new();runtime.setup_exploration();set_meta("everest_stage_runtime",runtime)
	var g:Node3D=load("res://scenes/everest_nextgen_stage.tscn").instantiate();root.add_child(g)
	for i in 6:await physics_frame
	assert(g.state=="READY" and g.tire.freeze and runtime.read_only and runtime.exploring())
	g.set_process(false);g.set_physics_process(false);g.director.set_process(false);g.director.set_physics_process(false);hide_canvas(root)
	var w:EverestTerrain=g.world;var m:=w.visual_material
	assert(w.survey_relief_visual and ExperimentalFeatures.runtime_requested(&"surveyed_cinema_lighting"))
	var source_im:=Cover.validated_image();assert(source_im!=null and image_sha(source_im)==Cover.RAW_SHA)
	var actual_class:=m.get_shader_parameter("sentinel_cover_classes") as Texture2D;var actual_weight:=m.get_shader_parameter("sentinel_cover_weights") as Texture2D
	assert(bool(m.get_shader_parameter("sentinel_cover_visual"))==positive and w.sentinel_cover_visual==positive)
	var binding:Dictionary={"actual_active":positive,"actual_resource_raw_sha256":"","dimensions":[]}
	if positive:
		assert(actual_class!=null and actual_class==actual_weight and actual_class.get_width()==769 and actual_class.get_height()==769 and image_sha(actual_class.get_image())==Cover.RAW_SHA)
		binding.actual_resource_raw_sha256=image_sha(actual_class.get_image());binding.dimensions=[769,769]
	else:assert(actual_class==null and actual_weight==null)
	var env_node:WorldEnvironment=g.find_children("*","WorldEnvironment",true,false)[0];var sun:DirectionalLight3D=g.find_children("*","DirectionalLight3D",true,false)[0];var env:=env_node.environment
	assert(env_node.has_meta("surveyed_daylight_stage") and sun.has_meta("surveyed_daylight_stage"))
	var light:Dictionary={"sun_basis":str(sun.global_basis),"sun_lux":sun.light_intensity_lux,"sky_intensity":env.background_intensity,"ambient_energy":env.ambient_light_energy,"exposure":env.tonemap_exposure,"ssao":env.ssao_enabled,"ssil":env.ssil_enabled,"volumetric":env.volumetric_fog_enabled}
	var before_geometry:=geometry_witness(w);var before_targets:=target_witness(g)
	assert(before_geometry.count==64 and before_geometry.triangles==131072 and before_targets.count==1521)
	DirAccess.make_dir_recursive_absolute(out)
	var cam:EverestScaleDirector=g.director;cam.make_current()
	var direction:=Vector3(-.43,0,.59).normalized()
	var physical:CameraAttributesPhysical=g.exposure.duplicate();physical.frustum_near=.12;physical.frustum_far=12000.;physical.frustum_focal_length=12.0/tan(deg_to_rad(55.0*.5));physical.frustum_focus_distance=CinematicLens.hyperfocal_m(physical.frustum_focal_length,physical.exposure_aperture);cam.attributes=physical
	for i in 3:
		var site:Vector2=SITES[i];var ground:=Vector3(site.x,w.height(site.x,site.y),site.y)
		w.request_chunks(ground)
		for j in 3:await physics_frame
		var before:=terrain_witness(w)
		var aim:=ground+Vector3.UP*.1
		var eye:=ground+direction*65.0;eye.y=maxf(w.height(eye.x,eye.z)+25.0,aim.y+32.0)
		var min_clearance:=INF
		for j in 99:
			var p:=eye.lerp(aim,float(j)*.01);min_clearance=minf(min_clearance,p.y-w.height(p.x,p.z))
		assert(min_clearance>1.0)
		var sample:=Cover.source_sample(source_im,site);var klass:Color=sample.klass;var weight:Color=sample.weight
		var expected_class:="snow" if klass.r>.1 else ("bare" if klass.g>.1 else ("other" if klass.b>.1 else "unknown"))
		assert(expected_class==LABELS[i])
		var dem=EverestTerrain.DEM;var post:=Vector2i((site-dem.origin_m)/dem.spacing_m)
		var normal:=EverestMaterialCoverage.source_normal(dem,post.x,post.y)
		var old:float=EverestMaterialCoverage.weights(site,ground.y+dem.absolute_datum_m,normal,EverestMaterialCoverage.shape_at(dem,post.x,post.y),true).rock
		var covered:=Cover.visual_exposed(old,1.0-normal.y,klass,weight)
		assert((covered<old-.02 if i==0 else (covered>old+.02 if i==1 else covered==old)))
		cam.global_position=eye;cam.look_at(aim)
		for j in DRAW_FRAMES:await RenderingServer.frame_post_draw
		var im:=root.get_texture().get_image();assert(im!=null and im.get_size()==Vector2i(960,540))
		var name:="geographic-%s.png"%LABELS[i];var file:=out.path_join(name);assert(im.save_png(file)==OK)
		var target_uv:=cam.unproject_position(aim)/root.get_visible_rect().size
		assert(absf(target_uv.x-.5)<1e-4 and absf(target_uv.y-.5)<1e-4 and terrain_witness(w)==before and g.tire.freeze and g.state=="READY" and g.stage_score==0 and g.hit_ids.is_empty())
		rows.append({"name":name,"source_center_class":expected_class,"source_center_weight":[weight.r,weight.g,weight.b],"source_center_stock_visual_exposed":old,"source_center_candidate_visual_exposed":covered,"source_center_active_visual_exposed":covered if positive else old,"source_center_world":v(ground),"eye":v(cam.global_position),"aim":v(aim),"camera_forward":v(-cam.global_basis.z),"min_DEM_los_clearance_m":min_clearance,"fov":physical.get_fov(),"focal_mm":physical.frustum_focal_length,"target_uv":[target_uv.x,target_uv.y],"physics":before,"sha256":FileAccess.get_sha256(file),"viewport":[root.get_visible_rect().size.x,root.get_visible_rect().size.y],"actual_framebuffer":[im.get_width(),im.get_height()]})
	assert(geometry_witness(w)==before_geometry and target_witness(g)==before_targets)
	var report:Dictionary={"arm":arm,"source_binding":binding,"terrain":before_geometry,"targets":before_targets,"lighting":light,"rows":rows,"adapter":RenderingServer.get_video_adapter_name(),"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"selected_cpu_index":cpu_index,"no_launch_no_score":true,"terrain_only_fixed_camera_diagnostic":true,"visual_acceptance":false}
	var file:=FileAccess.open(out.path_join("report.json"),FileAccess.WRITE);assert(file!=null);file.store_string(JSON.stringify(report,"",true,true)+"\n");file.close();quit()
