extends SceneTree
## Fixed actual authored ice-target native inspection separate from any
## gameplay route. Existing target is streamed PARKED (>80m source focus).
## Camera poses are explicit QA, NOT claimed as released gameplay camera.
const ID:="EVEREST-TARGET-0427"
const SITE:=Vector2(-2461.6962890625,34.18818664550781)
const DRAW_FRAMES:=32
var arm:=""
var out:=""
var cpu_index:=-1
var rows:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func v(p:Vector3)->Array:return [p.x,p.y,p.z]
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
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		if a.begins_with("--ice-view-arm="):arm=a.trim_prefix("--ice-view-arm=")
		if a.begins_with("--selected-cpu-index="):cpu_index=a.trim_prefix("--selected-cpu-index=").to_int()
	if out.is_empty() or cpu_index<0 or arm not in ["stock","positive","negative"] or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan" or OS.has_feature("web") or WebProfile.compatibility():quit(2);return
	var positive:=arm=="positive"
	assert(ExperimentalFeatures.runtime_requested(&"everest_ice_proxy_review")==positive)
	assert(("--everest-ice-proxy-review" in OS.get_cmdline_user_args())==(arm!="stock"))
	assert(("--no-everest-ice-proxy-review" in OS.get_cmdline_user_args())==(arm=="negative"))
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("contact_shadows",true,false);settings.set_value("outdoor_atmosphere",0,false)
	var runtime:=CareerRuntime.new();runtime.setup_exploration();set_meta("everest_stage_runtime",runtime)
	var g:Node3D=load("res://scenes/everest_nextgen_stage.tscn").instantiate();root.add_child(g)
	for i in 6:await physics_frame
	assert(g.state=="READY" and g.tire.freeze and runtime.read_only and runtime.exploring())
	g.set_process(false);g.set_physics_process(false);g.director.set_process(false);g.director.set_physics_process(false);hide_canvas(root)
	var w:EverestTerrain=g.world
	assert(w.survey_relief_visual and ExperimentalFeatures.runtime_requested(&"surveyed_cinema_lighting"))
	var focus:=Vector2(SITE.x+110.0,SITE.y)
	var p:=Vector3(SITE.x,w.height(SITE.x,SITE.y),SITE.y)
	var fp:=Vector3(focus.x,w.height(focus.x,focus.y),focus.y)
	w.request_chunks(fp);g.targets.sync(fp)
	for i in 3:await physics_frame
	var b:=g.targets.live.get(ID) as RigidBody3D
	assert(is_instance_valid(b) and b.freeze and b.position.x==SITE.x and b.position.z==SITE.y and b.get_meta("base_points")==400 and b.get_meta("target_category")=="ice")
	var terrain_before:=terrain_witness(w)
	var env_node:WorldEnvironment=g.find_children("*","WorldEnvironment",true,false)[0];var sun:DirectionalLight3D=g.find_children("*","DirectionalLight3D",true,false)[0];var env:=env_node.environment
	assert(env_node.has_meta("surveyed_daylight_stage") and sun.has_meta("surveyed_daylight_stage"))
	var lighting:Dictionary={"sun_basis":str(sun.global_basis),"sun_lux":sun.light_intensity_lux,"sky_intensity":env.background_intensity,"ambient_energy":env.ambient_light_energy,"exposure":env.tonemap_exposure,"ssao":env.ssao_enabled,"ssil":env.ssil_enabled,"volumetric":env.volumetric_fog_enabled}
	var c:=b.get_child(0) as CollisionShape3D
	var vm:MeshInstance3D=b.get_child(1)
	assert(c!=null and vm!=null and (c.shape is ConvexPolygonShape3D if positive else c.shape is SphereShape3D))
	var source:Dictionary={"id":ID,"site":[SITE.x,SITE.y],"ground":v(p),"body_position":v(b.position),"mass":b.mass,"category":b.get_meta("target_category"),"score":b.get_meta("base_points"),"frozen":b.freeze,"layer":b.collision_layer,"mask":b.collision_mask,"shape":c.shape.get_class(),"mesh":vm.mesh.get_class(),"source_proxy":b.get_meta("ice_proxy_asset",""),"prior_radius":1.7365972995758057,"visual_bounds":[v(vm.get_aabb().position),v(vm.get_aabb().size)],"dem_sha256":FileAccess.get_sha256("res://assets/elevation/everest/everest_dem_30m.tres")}
	if positive:
		var mat:=vm.material_override as StandardMaterial3D
		assert(mat!=null and mat.albedo_texture!=null and mat.normal_texture!=null and mat.roughness_texture!=null and b.has_meta("ice_proxy_asset"))
		source["actual_material"]={"albedo":mat.albedo_texture.resource_path,"normal":mat.normal_texture.resource_path,"roughness":mat.roughness_texture.resource_path,"albedo_sha":FileAccess.get_sha256(mat.albedo_texture.resource_path),"normal_sha":FileAccess.get_sha256(mat.normal_texture.resource_path),"roughness_sha":FileAccess.get_sha256(mat.roughness_texture.resource_path)}
		source["actual_hull_points"]=(c.shape as ConvexPolygonShape3D).points.size()
	DirAccess.make_dir_recursive_absolute(out)
	var base:=Vector3(-.43,0,.59).normalized()
	var cam:EverestScaleDirector=g.director;cam.make_current()
	for i in 3:
		var angle:float=[0.,42.,-45.][i]
		var distance:float=[8.,8.,12.][i]
		var direction:=base.rotated(Vector3.UP,deg_to_rad(angle))
		var eye:Vector3=p+direction*distance+Vector3.UP*float([3.2,3.8,5.0][i])
		eye.y=maxf(eye.y,w.height(eye.x,eye.z)+1.5)
		var aim:=p+Vector3.UP*1.35
		cam.global_position=eye;cam.look_at(aim)
		var physical:CameraAttributesPhysical=g.exposure.duplicate();physical.frustum_near=.12;physical.frustum_far=12000.;physical.frustum_focal_length=12.0/tan(deg_to_rad(44.0*.5));physical.frustum_focus_distance=CinematicLens.hyperfocal_m(physical.frustum_focal_length,physical.exposure_aperture);cam.attributes=physical
		for j in DRAW_FRAMES:await RenderingServer.frame_post_draw
		var im:=root.get_texture().get_image();assert(im!=null and im.get_size()==Vector2i(960,540))
		var name:="ice-parked-%02d.png"%i;var file:=out.path_join(name);assert(im.save_png(file)==OK)
		var box:=vm.get_aabb();var minp:=Vector2.INF;var maxp:=-Vector2.INF
		for x in [0.,1.]:
			for y in [0.,1.]:
				for z in [0.,1.]:
					var world_point:Vector3=vm.global_transform*(box.position+box.size*Vector3(x,y,z))
					assert(not cam.is_position_behind(world_point))
					var uv:=cam.unproject_position(world_point)/root.get_visible_rect().size
					minp=minp.min(uv);maxp=maxp.max(uv)
		assert(minp.x>=0.0 and minp.y>=0.0 and maxp.x<=1.0 and maxp.y<=1.0 and maxp.y-minp.y>.10)
		assert(b.freeze and b.position==Vector3(source.body_position[0],source.body_position[1],source.body_position[2]) and g.tire.freeze and g.state=="READY" and g.stage_score==0 and g.hit_ids.is_empty())
		rows.append({"name":name,"eye":v(cam.global_position),"aim":v(aim),"camera_forward":v(-cam.global_basis.z),"fov":physical.get_fov(),"focal_mm":physical.frustum_focal_length,"subject_uv_min":[minp.x,minp.y],"subject_uv_max":[maxp.x,maxp.y],"sha256":FileAccess.get_sha256(file),"viewport":[root.get_visible_rect().size.x,root.get_visible_rect().size.y],"actual_framebuffer":[im.get_width(),im.get_height()]})
	assert(terrain_witness(w)==terrain_before)
	var report:Dictionary={"terrain":terrain_before,"lighting":lighting,"arm":arm,"source":source,"rows":rows,"adapter":RenderingServer.get_video_adapter_name(),"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"selected_cpu_index":cpu_index,"no_launch_no_score":true,"actual_native_fixed_camera_inspection":true,"visual_acceptance":false}
	var file:=FileAccess.open(out.path_join("report.json"),FileAccess.WRITE);assert(file!=null);file.store_string(JSON.stringify(report,"",true,true)+"\n");file.close();quit()
