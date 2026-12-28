extends SceneTree
# Actual isolated Garage Studio, true physical mesh and original camera.
# Optional future native gate saves direct SubViewport readbacks only;
# headless never pretends to produce pixels or visual quality approval.
const Studio=preload("res://scripts/career_garage_studio.gd")
const Review=preload("res://scripts/garage_studio_surface_review.gd")
const SourceStudio=preload("res://scripts/career_tire_studio_lighting.gd")
const Art=preload("res://scripts/career_tire_art.gd")
const Runtime=preload("res://scripts/career_runtime.gd")
const SUBJECTS=["child_bike","luxury_car","ultra_mining_truck"]
var studio:SubViewportContainer
var checks:=0
var bad:=0
var capture_dir:=""
var source_sha:=""
var captures:Array[Dictionary]=[]
var rows:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func frames(n:=4)->void:
	for i in n:await process_frame
func v(vv:Vector3)->Array:return [vv.x,vv.y,vv.z]
func aabb(b:AABB)->Array:return [v(b.position),v(b.size)]
func signature(mesh:Mesh)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256)
	for surface in mesh.get_surface_count():
		var a:=mesh.surface_get_arrays(surface)
		for index in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TANGENT,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_INDEX]:
			var data:Variant=a[index]
			if data is PackedVector3Array or data is PackedVector2Array or data is PackedFloat32Array or data is PackedInt32Array:
				h.update(data.to_byte_array())
	return h.finish().hex_encode()
func material_state(p:ShaderMaterial)->Dictionary:
	# Enumerate the actual source uniform names, even on Dummy where shader
	# reflection may return no uniforms. Serialize every actual parameter.
	var parameters:Dictionary={}
	for line in p.shader.code.split("\n"):
		if not line.begins_with("uniform "):continue
		var words:=line.split(" ",false)
		var name:=String(words[2]).split(":")[0].split("=")[0].trim_suffix(";")
		var value:Variant=p.get_shader_parameter(name)
		parameters[name]=value.resource_path if value is Resource else str(value)
	return {"source_sha256":FileAccess.get_sha256(p.shader.resource_path),"parameters":parameters}
func actual_settings()->Dictionary:
	var world:WorldEnvironment
	var lights:Array=[]
	for n in studio.view.get_child(0).get_children():
		if n is WorldEnvironment:world=n
		elif n is DirectionalLight3D:
			lights.append({"rotation":v(n.rotation_degrees),"lux":n.light_intensity_lux,"color":str(n.light_color),"energy":n.light_energy,"shadows":n.shadow_enabled,"bias":n.shadow_bias,"normal_bias":n.shadow_normal_bias})
	var env:=world.environment;var attr:=world.camera_attributes as CameraAttributesPhysical
	return {"ambient":env.ambient_light_energy,"ambient_source":env.ambient_light_source,"sky_energy":env.sky.sky_material.energy_multiplier if env.sky else 0.,"hdr":env.sky.sky_material.panorama.resource_path if env.sky else "","sky_contribution":env.ambient_light_sky_contribution,"reflection_source":env.reflected_light_source,"background_intensity":env.background_intensity,"tonemap":env.tonemap_mode,"aperture":attr.exposure_aperture if attr else 0.,"shutter":attr.exposure_shutter_speed if attr else 0.,"iso":attr.exposure_sensitivity if attr else 0.,"lights":lights,"contact_pos":v(studio.contact_key.position),"contact_lumens":studio.contact_key.light_intensity_lumens,"contact_shadows":studio.contact_key.shadow_enabled,"floor":str(studio.pedestal.material_override.albedo_color),"marker":v(Studio.METER_MARKER)}
func snap(name:String)->void:
	if capture_dir.is_empty():return
	for i in 5:await process_frame;await RenderingServer.frame_post_draw
	var im:Image=studio.view.get_texture().get_image()
	var fname:=name+".png";var path:=capture_dir.path_join(fname)
	var status:=im.save_png(path)
	check(status==OK and im.get_size()==studio.view.size,"actual native direct Studio viewport readback "+fname)
	captures.append({"file":fname,"size":[im.get_width(),im.get_height()],"sha256":FileAccess.get_sha256(path) if status==OK else "","status":status})
func run()->void:
	var args:=OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):capture_dir=arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--source-sha="):source_sha=arg.trim_prefix("--source-sha=")
	if capture_dir.is_empty() or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or source_sha.length()!=40:
		print("REFUSE PIXEL CAPTURE: actual native Forward+ and exact source SHA required");quit(2);return
	DirAccess.make_dir_recursive_absolute(capture_dir)
	root.size=Vector2i(1280,720)
	studio=Studio.new();root.add_child(studio);studio.size=Vector2(960,540);studio.auto_orbit=false
	await frames(9)
	if not studio.has_method("set_detail_view") or not "--garage-detail-view-review" in args:
		print("REFUSE CAPTURE: exact held Detail composition and explicit flag required");quit(2);return
	var physical:bool=ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)
	var active:=Review.effective(args,RenderingServer.get_current_rendering_method(),OS.has_feature("web"),true)
	var settings:=actual_settings()
	check(physical and settings.hdr==SourceStudio.HDR_PATH and settings.ambient_source==Environment.AMBIENT_SOURCE_SKY and is_equal_approx(settings.sky_contribution,1.) and is_equal_approx(settings.sky_energy,1.) and is_equal_approx(settings.ambient,.82) and settings.aperture==8. and settings.shutter==100. and settings.iso==280.,"actual accepted baseline studio exposure and sky fixed")
	for id in SUBJECTS:
		var spec:=Art.lookup(id)
		for variant in [0,1]:
			studio.display_tire(id,variant,variant);studio.angle=0.;studio._pose();await frames(3)
			var model:MeshInstance3D=studio.model
			var p:=model.material_override as ShaderMaterial
			check(p.shader.resource_path==( "res://shaders/career_tire_studio_surface_review.gdshader" if active else "res://shaders/career_tire_preview.gdshader"),"actual selected surface arm")
			var count:=0;var primitive_signatures:Array=[];var pose_signatures:Array=[];var fitting_materials:Array=[]
			if is_instance_valid(studio.fitting_visual):
				for node in studio.fitting_visual.find_children("*","MultiMeshInstance3D",true,false):
					var mm:MultiMesh=(node as MultiMeshInstance3D).multimesh
					count+=mm.instance_count;primitive_signatures.append(signature(mm.mesh))
					var fm:StandardMaterial3D=(node as MultiMeshInstance3D).material_override
					fitting_materials.append({"color":str(fm.albedo_color),"metallic":fm.metallic,"roughness":fm.roughness})
					var poses:Array=node.get_meta("preview_instance_transforms",[])
					if not poses.is_empty():pose_signatures.append(var_to_bytes(poses).hex_encode().sha256_text())
			check((count>0)==(variant>0) and (not pose_signatures.is_empty())==(variant>0),"actual exact held floor support composition")
			var name:String=id+("-stock" if variant==0 else "-custom-fitting-01")
			for detail in [false,true]:
				check(bool(studio.call("set_detail_view",detail)),"explicit Detail/True Scale toggle")
				await frames(3)
				check(studio.camera.fov==Studio.HUMAN_FOV and (studio.camera.position==Studio.HUMAN_EYE)==(not detail) and model.scale==Vector3.ONE,"actual fixed original true-scale or deliberate Detail framing")
				check(settings==actual_settings(),"actual lighting remains matched")
				var row:Dictionary={"id":id,"design":variant,"fitting_level":variant,"fitting_id":Runtime.Fittings.id_for_level(id,variant),"radius_m":spec.radius,"mass_kg":spec.mass,"actual_mesh_signature":signature(model.mesh),"mesh_bounds":aabb(model.mesh.get_aabb()),"mesh_position":v(model.position),"mesh_scale":v(model.scale),"yaw":model.rotation.y,"fitting_instance_count":count,"fitting_primitive_signatures":primitive_signatures,"preview_pose_signatures":pose_signatures,"fitting_materials":fitting_materials,"reported_support":aabb(studio.local_support),"support_floor_contact_y":studio.local_support.position.y+model.position.y,"shader":p.shader.resource_path,"material_state":material_state(p),"livery_index":p.get_shader_parameter("livery_index"),"camera_eye":v(studio.camera.position),"camera_target":v(studio.target_center),"fov":studio.camera.fov,"viewport":[studio.view.size.x,studio.view.size.y],"detail":detail}
				rows.append(row);var stem:String=name+("-detail" if detail else "-true-scale");print("STUDIO_SURFACE_GEOMETRY ",JSON.stringify(row))
				await snap(stem);model.hide();await snap(stem+"-background-diagnostic");model.show()
			check(bool(studio.call("set_detail_view",false)) and studio.camera.position==Studio.HUMAN_EYE,"exact fixed eye restored after inspection")
	var manifest:=FileAccess.open(capture_dir.path_join("studio-surface-native-manifest.json"),FileAccess.WRITE)
	manifest.store_string(JSON.stringify({"source_sha":source_sha,"engine":Engine.get_version_info(),"actual_renderer":RenderingServer.get_current_rendering_method(),"actual_display":DisplayServer.get_name(),"physical_light_units":physical,"runtime_args":args,"hdr_source_sha256":FileAccess.get_sha256(SourceStudio.HDR_PATH),"arm":"surface" if active else "baseline","settings":settings,"geometry":rows,"captures":captures,"native_readback_only":true},"  "));manifest.close()
	print("STUDIO SURFACE NATIVE QA %d assertions, %d failures; capture count %d"%[checks,bad,captures.size()]);quit(1 if bad>0 else 0)
