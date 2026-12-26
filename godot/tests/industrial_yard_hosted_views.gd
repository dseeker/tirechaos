extends SceneTree
# Fixed inspection cameras in the actual industrial course, NOT replay/gameplay frames.
var lab:Node3D
var yard:IndustrialCourse
var cam:Camera3D
var exposure:CameraAttributesPhysical
var out:=""
var source_sha:=""
var rows:Array[Dictionary]=[]
var failures:=0
func _initialize()->void:call_deferred("run")
func _digest(v:Variant)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(var_to_bytes(v));return h.finish().hex_encode()
func _physics_signature(yard:IndustrialCourse)->Dictionary:
	var statics:Array=[]
	for body in yard.find_children("*","StaticBody3D",true,false):
		var shape:CollisionShape3D=body.find_children("*","CollisionShape3D",true,false)[0]
		var kind:=shape.shape.get_class();var data:Variant=null
		if shape.shape is BoxShape3D:data=shape.shape.size
		elif shape.shape is ConcavePolygonShape3D:data=shape.shape.get_faces()
		statics.append([body.transform,body.collision_layer,body.collision_mask,shape.transform,kind,data])
	var targets:Array=[]
	for t in yard.targets:
		var shape:CollisionShape3D=t.get_child(0);var data:Variant=null
		if shape.shape is BoxShape3D:data=shape.shape.size
		elif shape.shape is CylinderShape3D:data=Vector2(shape.shape.radius,shape.shape.height)
		elif shape.shape is ConvexPolygonShape3D:data=shape.shape.points
		targets.append([t.target_kind,t.mass,t.points,t.displacement_threshold,t.collision_layer,t.collision_mask,shape.shape.get_class(),data,t.physics_material_override.friction,t.physics_material_override.bounce])
	return {"statics":statics.size(),"static_digest":_digest(statics),"targets":targets.size(),"target_digest":_digest(targets),"placement_digest":_digest(yard.placements)}

func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		if a.begins_with("--capture-source-sha="):source_sha=a.trim_prefix("--capture-source-sha=")
	var rd:=RenderingServer.get_rendering_device()
	var driver:=RenderingServer.get_current_rendering_driver_name()
	var device:=rd.get_device_name() if rd else "none"
	if out.is_empty() or source_sha.length()!=40 or not source_sha.is_valid_hex_number(false) or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or driver!="vulkan" or rd==null or not ("llvmpipe" in device.to_lower() or "lavapipe" in device.to_lower()) or not bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)):
		printerr("Actual CPU Vulkan Forward+ renderer/physical profile required");quit(2);return
	print("INDUSTRIAL FORWARD REVIEW DEVICE ",JSON.stringify({"renderer":RenderingServer.get_current_rendering_method(),"driver":driver,"device":device,"source_sha":source_sha}))
	if DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings")
	settings.set_value("quality",2,false);settings.set_value("contact_shadows",false,false)
	DesktopVisualQuality.apply_viewport(root,2)
	lab=load("res://scenes/tire_lab.tscn").instantiate();root.add_child(lab)
	for i in 12:await physics_frame
	yard=lab.arena as IndustrialCourse
	if yard==null or not yard.reference_art_enabled or not lab.full_course or lab.active or lab.outcome!="READY":quit(3);return
	var expected:bool="--industrial-yard-pbr" in OS.get_cmdline_user_args()
	var shader:=yard.ground_shader.shader.resource_path
	var actual:bool=shader.ends_with("industrial_course_ground_detail.gdshader")
	if actual!=expected or root.msaa_3d!=Viewport.MSAA_2X or not root.use_taa:quit(4);return
	var maps:Dictionary={}
	if actual:
		for key in ["asphalt_color","asphalt_normal","asphalt_arm"]:
			var tex:Texture2D=yard.ground_shader.get_shader_parameter(key)
			if tex==null or tex.get_size()!=Vector2(1024,1024):quit(4);return
			maps[key]={"path":tex.resource_path,"width":tex.get_width(),"height":tex.get_height()}
		maps["scale_m"]=yard.ground_shader.get_shader_parameter("asphalt_scale_m")
	var world:=yard.find_children("*","WorldEnvironment",false,false)[0] as WorldEnvironment
	exposure=world.camera_attributes as CameraAttributesPhysical
	if exposure==null:quit(5);return
	cam=lab.camera;cam.make_current()
	lab.set_process(false);lab.set_physics_process(false)
	cam.set_process(false);cam.set_physics_process(false)
	for c in lab.find_children("*","CanvasLayer",true,false):c.visible=false
	var pose:Transform3D=lab.tire.global_transform
	var physics_signature:=_physics_signature(yard)
	paused=true
	await shot("01-launch-gantry",Vector2(6.,0.),Vector3(-19.,12.,-9.),60.)
	await shot("02-near-asphalt",Vector2(76.,0.),Vector3(-7.,3.8,-5.),62.)
	await shot("03-container-side",Vector2(68.,-11.),Vector3(-15.,8.5,17.),58.)
	await shot("04-asphalt-transition",Vector2(95.,3.),Vector3(-9.,4.5,-8.),65.)
	await shot("05-lower-dock",Vector2(268.,0.),Vector3(-24.,10.,-10.),64.)
	var same_ready:bool=lab.tire.global_transform==pose and not lab.active and lab.outcome=="READY" and lab.score==0 and _physics_signature(yard)==physics_signature
	var f:=FileAccess.open(out.path_join("industrial-yard-views.json"),FileAccess.WRITE)
	if f==null:quit(6);return
	var sun:=yard.key_light
	f.store_string(JSON.stringify({"renderer":RenderingServer.get_current_rendering_method(),"driver":driver,"adapter":RenderingServer.get_video_adapter_name(),"device":device,"software_review":true,"physical_units":true,"source_sha":source_sha,"taa":root.use_taa,"msaa":root.msaa_3d,"candidate":actual,"shader":shader,"asset_bindings":maps,"reference_art_shared":yard.reference_art_enabled,"same_ready_tire":same_ready,"physics_signature":physics_signature,"lighting":{"sky_source":(yard.environment.sky.sky_material as ShaderMaterial).get_shader_parameter("panorama").resource_path,"sun_temperature":sun.light_temperature,"sun_angular_distance":sun.light_angular_distance,"sun_lux":sun.light_intensity_lux,"sun_direction":LabTrace.vec(sun.global_basis.z),"sky_nits":yard.environment.background_intensity,"tonemap":yard.environment.tonemap_mode,"ambient_energy":yard.environment.ambient_light_energy,"fog_density":yard.environment.fog_density},"args":OS.get_cmdline_user_args(),"shots":rows},"\t")+"\n")
	f.close();quit(1 if failures>0 or rows.size()!=5 or not same_ready else 0)
func shot(label:String,q:Vector2,offset:Vector3,vfov:float)->void:
	var focus:=Vector3(q.x,yard.surface_height(q.x,q.y)+.4,q.y)
	var eye:=focus+offset
	eye.y=maxf(eye.y,yard.surface_height(eye.x,eye.z)+maxf(2.0,offset.y*.22))
	cam.global_position=eye;cam.look_at(focus)
	var physical:CameraAttributesPhysical=exposure.duplicate()
	physical.frustum_near=.12;physical.frustum_far=600.0
	physical.frustum_focal_length=12.0/tan(deg_to_rad(vfov*.5))
	physical.frustum_focus_distance=CinematicLens.hyperfocal_m(physical.frustum_focal_length,physical.exposure_aperture)
	cam.attributes=physical
	RenderingServer.render_loop_enabled=true
	var frames:=14 if rows.is_empty() else 4
	var draws:=0;var primitives:=0
	for i in frames:
		await process_frame
		await RenderingServer.frame_post_draw
		draws=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		primitives=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		print("INDUSTRIAL FORWARD REVIEW FRAME ",label," ",i+1," draws=",draws," primitives=",primitives)
	var im:=root.get_texture().get_image()
	var err:=ERR_CANT_CREATE if im==null or im.is_empty() else im.save_png(out.path_join(label+".png"))
	RenderingServer.render_loop_enabled=false
	if err!=OK or draws<=0 or primitives<=0 or im.get_size()!=Vector2i(480,270):
		failures+=1;printerr("INDUSTRIAL CAPTURE ERROR ",label," ",err);return
	var row:={"name":label,"source_xz_m":[q.x,q.y],"ground_world":LabTrace.vec(focus),"eye_world":LabTrace.vec(eye),"target_world":LabTrace.vec(focus),"physical_vertical_fov_deg":physical.get_fov(),"physical_focal_mm":physical.frustum_focal_length,"manual_ev100":log(physical.exposure_aperture*physical.exposure_aperture*physical.exposure_shutter_speed*100.0/physical.exposure_sensitivity)/log(2.0),"frames":frames,"draws":draws,"primitives":primitives,"width":im.get_width(),"height":im.get_height(),"sha256":FileAccess.get_sha256(out.path_join(label+".png"))}
	rows.append(row);print("ACTUAL INDUSTRIAL YARD VIEW ",JSON.stringify(row))
