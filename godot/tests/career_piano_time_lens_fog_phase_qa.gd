extends SceneTree
## Separate isolated native CPU Vulkan fog temporal mechanism diagnostic; original raster RED stays.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("_run")
func ck(label:String,ok:bool)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func _frames(n:int)->void:
	for i in n:await physics_frame
func _key(code:Key)->void:
	var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=true;Input.parse_input_event(e)
	e=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=false;Input.parse_input_event(e)
func _v(v:Vector3)->Array[float]:return [v.x,v.y,v.z]
func _transform(t:Transform3D)->Array:return [_v(t.origin),_v(t.basis.x),_v(t.basis.y),_v(t.basis.z)]
func _sha(data:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(data);return h.finish().hex_encode()
func _mesh(m:MeshInstance3D)->Dictionary:
	if not is_instance_valid(m) or m.mesh==null:return {}
	var surfaces:Array[String]=[]
	for i in m.mesh.get_surface_count():surfaces.append(_sha(var_to_bytes(m.mesh.surface_get_arrays(i))))
	var material:=m.material_override
	return {"class":m.mesh.get_class(),"path":m.mesh.resource_path,"surface_sha256":surfaces,"aabb_pos":_v(m.mesh.get_aabb().position),"aabb_size":_v(m.mesh.get_aabb().size),"local":_transform(m.transform),"material_class":material.get_class() if material!=null else "","material_path":material.resource_path if material!=null else "","shader_sha256":_sha((material as ShaderMaterial).shader.code.to_utf8_buffer()) if material is ShaderMaterial and (material as ShaderMaterial).shader!=null else ""}
func _geometry(g:Node3D,b:CareerIntactPiano)->Dictionary:
	var meshes:Array[Dictionary]=[];var shapes:Array[Dictionary]=[]
	for node in b.get_children():
		if node is MeshInstance3D:meshes.append(_mesh(node))
		if node is CollisionShape3D:
			var box:=node.shape as BoxShape3D
			if box!=null:shapes.append({"local":_transform(node.transform),"size":_v(box.size)})
	return {"tire_mesh":_mesh(g.tire_visual),"piano_meshes":meshes,"piano_shapes":shapes}
func _contact(d:Dictionary)->Dictionary:
	return {"solver_frame":int(d.physics_frame),"receipt_frame":Engine.get_physics_frames(),"direct":bool(d.direct),"actor":str(d.actor.name),"estimated_impulse_ns":float(d.estimated_impulse_ns),"signed_gap_m":float(d.signed_gap_m),"local_shape":int(d.local_shape),"other_shape":int(d.other_shape),"contact":_v(d.contact),"other_contact":_v(d.other_contact),"normal":_v(d.normal),"estimated_impulse":_v(d.estimated_impulse),"incoming":_v(d.incoming),"actor_after":_v(d.actor_after),"body_before":_v(d.body_before),"body_after":_v(d.body_after),"body_spin_after":_v(d.body_spin_after),"body_pose":_transform(d.pose)}
func _unvec(v:Array)->Vector3:return Vector3(v[0],v[1],v[2])
func _untransform(t:Array)->Transform3D:return Transform3D(Basis(_unvec(t[1]),_unvec(t[2]),_unvec(t[3])),_unvec(t[0]))
# Presentation-only fixed120 director; do not write Engine.time_scale or source bodies.
func _film_time(t:float)->float:
	if t<.16:
		var u:=t/.16
		return t-.7*.16*(u*u*u-.5*u*u*u*u)
	var result:=t-.7*(t-.08)
	if t>2.95:
		var out_u:float=(t-2.95)/1.05
		result+=.7*1.05*(out_u*out_u*out_u-.5*out_u*out_u*out_u*out_u)
	return result
func _v4(v:Vector4)->Array[float]:return [v.x,v.y,v.z,v.w]
func _proxy_mesh(source:MeshInstance3D,parent:Node3D)->MeshInstance3D:
	var proxy:=MeshInstance3D.new()
	proxy.mesh=source.mesh # exact source mesh shared read-only
	if source.material_override!=null:proxy.material_override=source.material_override.duplicate() as Material
	parent.add_child(proxy);proxy.transform=source.transform
	return proxy
func _sample(records:Array,t:float)->Dictionary:
	var sample:=_film_time(t)*120.0
	var lo:=floori(sample);var hi:=ceili(sample);var f:=sample-float(lo)
	var a:Dictionary=records[lo];var b:Dictionary=records[hi]
	return {"lo":lo,"hi":hi,"fraction":f,"tire":_untransform(a.tire_pose).interpolate_with(_untransform(b.tire_pose),f),"piano":_untransform(a.piano_pose).interpolate_with(_untransform(b.piano_pose),f),"tire_local":_untransform(a.tire_visual_local).interpolate_with(_untransform(b.tire_visual_local),f),"chase":_untransform(a.camera_pose).interpolate_with(_untransform(b.camera_pose),f),"chase_fov":lerpf(float(a.camera_fov),float(b.camera_fov),f),"tire_v":_unvec(a.tire_v).lerp(_unvec(b.tire_v),f)}
func _draw(vp:SubViewport,warm:int,stem:String)->Dictionary:
	# Independent actual drawing callbacks, not image reuse or screenshot endpoint.
	for k in range(warm):await RenderingServer.frame_post_draw
	var captures:Array[Dictionary]=[]
	for i in 2:
		await RenderingServer.frame_post_draw
		var image:Image=vp.get_texture().get_image()
		if image==null or image.is_empty():return {"ok":false,"captures":captures}
		image.convert(Image.FORMAT_RGBA8)
		var path:="user://"+stem+"-"+str(i)+".png"
		var rc:=image.save_png(path)
		captures.append({"path":path,"rgba_sha256":_sha(image.get_data()),"png_sha256":FileAccess.get_sha256(path) if rc==OK else "missing","width":image.get_width(),"height":image.get_height(),"saved":rc==OK,"objects":vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_OBJECTS_IN_FRAME),"draw_calls":vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)})
	return {"ok":captures.size()==2 and captures[0].saved and captures[1].saved and captures[0].width==1280 and captures[0].height==720 and captures[1].width==1280 and captures[1].height==720,"stable":captures.size()==2 and captures[0].rgba_sha256==captures[1].rgba_sha256,"captures":captures}
func _actual_optics_row(cam:Camera3D,lens:CinematicLens,attrs:CameraAttributesPhysical,tire_proxy:Node3D,piano_proxy:Node3D,tire_visual:MeshInstance3D,row:Dictionary,source_window:Array)->Dictionary:
	# Exact previously executed engine presentation rows. Actual camera and
	# independent physical attributes are reconstructed, never live source.
	var sampled:=_sample(source_window,float(row.internal)/120.0)
	tire_proxy.global_transform=_untransform(row.tire)
	piano_proxy.global_transform=_untransform(row.piano)
	tire_visual.transform=sampled.tire_local
	cam.global_transform=_untransform(row.camera)
	lens.restore(row.optics,attrs)
	attrs.frustum_near=cam.near;attrs.frustum_far=cam.far
	cam.fov=lens.fov_degrees()
	var pr:=cam.get_camera_projection()
	return {"tire":_transform(tire_proxy.global_transform),"piano":_transform(piano_proxy.global_transform),"camera":_transform(cam.global_transform),"fov":cam.fov,"projection":[_v4(pr.x),_v4(pr.y),_v4(pr.z),_v4(pr.w)],"optics":lens.snapshot(),"tire_framed":cam.is_position_in_frustum(tire_proxy.global_position),"piano_framed":cam.is_position_in_frustum(piano_proxy.global_position)}
func _environment_state(env:Environment,vp:SubViewport)->Dictionary:
	return {"volumetric_fog":env.volumetric_fog_enabled,"density":env.volumetric_fog_density,"length":env.volumetric_fog_length,"fog_history":env.volumetric_fog_temporal_reprojection_enabled,"fog_history_amount":env.volumetric_fog_temporal_reprojection_amount,"fog_sky_affect":env.volumetric_fog_sky_affect,"ordinary_fog":env.fog_enabled,"ordinary_fog_density":env.fog_density,"ssao":env.ssao_enabled,"ssil":env.ssil_enabled,"glow":env.glow_enabled,"sky_mode":env.sky.process_mode if env.sky!=null else -1,"sky_radiance":env.sky.radiance_size if env.sky!=null else -1,"taa":vp.use_taa,"debanding":vp.use_debanding,"screen_space_aa":vp.screen_space_aa,"scale":vp.scaling_3d_scale}
func _phase_draw(vp:SubViewport,stem:String)->Dictionary:
	for i in 16:await RenderingServer.frame_post_draw
	var captures:Array[Dictionary]=[]
	var unique:Dictionary={}
	for i in range(16):
		await RenderingServer.frame_post_draw
		var image:Image=vp.get_texture().get_image()
		if image==null or image.is_empty():return {"ok":false,"captures":captures,"unique":unique.size()}
		image.convert(Image.FORMAT_RGBA8)
		var file:="user://fog-phase-"+stem+"-"+str(i)+".png"
		var rc:=image.save_png(file)
		var digest:=_sha(image.get_data());unique[digest]=true
		captures.append({"phase_index":i,"actual_draw_frame":Engine.get_frames_drawn(),"path":file,"rgba_sha256":digest,"png_sha256":FileAccess.get_sha256(file) if rc==OK else "missing","width":image.get_width(),"height":image.get_height(),"saved":rc==OK,"objects":vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_OBJECTS_IN_FRAME),"draw_calls":vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)})
	var ok:=captures.size()==16
	for c in captures:ok=ok and c.saved and c.width==1280 and c.height==720 and c.objects>0 and c.draw_calls>0
	for i in range(1,captures.size()):ok=ok and int(captures[i].actual_draw_frame)==int(captures[i-1].actual_draw_frame)+1
	return {"ok":ok,"captures":captures,"unique":unique.size(),"exact":unique.size()==1}
func _run()->void:
	if OS.get_environment("CAREER_PIANO_TIME_LENS_FOG_PHASE_ISOLATED")!="1" or not OS.get_environment("XDG_DATA_HOME").contains("career-piano-time-lens-fog-phase-qa"):
		printerr("isolated disposable data directory required");quit(2);return
	var raw_path:=OS.get_environment("CAREER_PIANO_TIME_LENS_ACTUAL_RECORD")
	if not FileAccess.file_exists(raw_path) or FileAccess.get_sha256(raw_path)!="c2f77345a8ceb2d601ff541a2463847106ad6dfcca180f88a044163680345214":
		printerr("exact prior actual qualified contact record required");quit(2);return
	var raw:Variant=JSON.parse_string(FileAccess.get_file_as_string(raw_path))
	if not raw is Dictionary or raw.failures!=0 or not raw.one_x or raw.playback_qualified or raw.window.size()!=241:
		printerr("actual source record invalid");quit(2);return
	var optical_path:=OS.get_environment("CAREER_PIANO_TIME_LENS_ACTUAL_OPTICAL")
	if not FileAccess.file_exists(optical_path) or FileAccess.get_sha256(optical_path)!="5b055ff699fc1f4ad74993206d11abfdb289c4b3c766a5350bb5f3e2741bba22":
		printerr("exact prior actual qualified optical record required");quit(2);return
	var optics_raw:Variant=JSON.parse_string(FileAccess.get_file_as_string(optical_path))
	if not optics_raw is Dictionary or optics_raw.failures!=0 or not optics_raw.same_common_rows or optics_raw.source_record_sha256!=FileAccess.get_sha256(raw_path):
		printerr("actual optical record invalid");quit(2);return
	var renderer:Dictionary={"display":DisplayServer.get_name(),"method":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"vendor":RenderingServer.get_video_adapter_vendor(),"adapter_type":RenderingServer.get_video_adapter_type()}
	ck("actual native CPU Vulkan Forward+ renderer",renderer.display!="headless" and renderer.method=="forward_plus" and renderer.driver=="vulkan" and renderer.adapter_type==RenderingDevice.DEVICE_TYPE_CPU and ("llvmpipe" in str(renderer.adapter).to_lower() or "lavapipe" in str(renderer.adapter).to_lower()))
	if failures>0:quit(2);return
	var arm:=0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--piano-route-arm="):arm=arg.trim_prefix("--piano-route-arm=").to_int()
	if arm!=2:quit(2);return
	var before_save:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	var settings_path:="user://tirechaos-settings.cfg"
	if not FileAccess.file_exists(settings_path):quit(2);return
	var settings_hash:=FileAccess.get_sha256(settings_path)
	var settings:=root.get_node_or_null("PlayerSettings")
	if not is_instance_valid(settings) or not bool(settings.get("values").get("reduce_motion",false)):printerr("actual existing Reduce Motion setting must be loaded true");quit(2);return
	var enabled:=CareerIntactPiano.enabled()
	if not enabled or "--career-piano-time-lens-fog-phase" not in OS.get_cmdline_user_args():quit(2);return
	change_scene_to_file("res://scenes/tire_lab.tscn");await scene_changed;await _frames(2)
	var nav:=root.get_node("ModeNavigation");nav.open_modes();await process_frame
	set_meta(FreeExplorePlacement.STAGE_META,0);nav.hub.cards[11].pressed.emit()
	var g:Node3D
	for i in 500:
		await process_frame
		var candidate:=current_scene
		if is_instance_valid(candidate) and candidate.has_method("explore_stage_index") and int(candidate.call("explore_stage_index"))==0 and is_instance_valid(candidate.get("world")) and candidate.get("state")=="READY" and is_instance_valid(candidate.get("exploration_panel")):
			g=candidate;break
	if g==null:ck("actual Irish exploration READY",false);quit(3);return
	await _frames(3)
	var world:MountainWorld=g.world;var panel:FreeExplorePanel=g.exploration_panel
	ck("actual read-only exploration world and original map panel",g.career.exploring() and g.career.read_only and panel.visible)
	ck("actual existing loaded comfort preference honored by live camera",bool(g.camera.reduce_motion) and bool(settings.get("values").get("reduce_motion",false)))
	var target:DescentTarget
	for t in world.targets.get_children():
		if t is DescentTarget and t.prop_catalog_id==CareerIntactPiano.RECIPE and t.target_id=="B0-FUN-00":target=t;break
	if target==null:ck("actual original authored Irish piano exists",false);quit(4);return
	var source_pose:=target.global_transform
	ck("only actual enabled pilot chooses finite child",is_instance_valid(target.piano_body)==enabled)
	if enabled:
		var b:=target.piano_body
		ck("source proxy disabled and exact body starts frozen",target.collision_layer==0 and target.collision_mask==0 and b.freeze and b.parked and absf(b.mass-88.0)<.0001)
		ck("actual physical server30 shapes, original30 visuals",PhysicsServer3D.body_get_shape_count(b.get_rid())==30 and b.get_child_count()==60 and target.prop_pieces.size()==30)
		var exact:=true
		var index:=0
		for c in b.get_children():
			if c is CollisionShape3D:
				var p:Dictionary=target.prop_pieces[index]
				exact=exact and c.shape==p.shape and c.global_transform.is_equal_approx(source_pose*p.transform)
				index+=1
		ck("actual original collision world pose geometry exact",exact and index==30)
		if world.regional_profile:ck("actual streaming register contains piano",target in world.regional_cartons)
	else:
		ck("ordinary proxy unchanged, actual30 original shapes",target.collision_layer==2 and target.collision_mask==(4|8) and PhysicsServer3D.body_get_shape_count(target.get_rid())==30 and target.prop_pieces.size()==30)
	# Predeclared map-placement fan from the actual source geometry only.
	# Neither target nor tire is teleported by QA; actual map selection and
	# confirmation invokes the production safety/physical ground checks.
	var p:=Vector2(source_pose.origin.x,source_pose.origin.z)
	var z:=Vector2(source_pose.basis.z.x,source_pose.basis.z.z).normalized()
	var x:=Vector2(source_pose.basis.x.x,source_pose.basis.x.z).normalized()
	var n:=world.normal_at(p.x,p.y);var down:=Vector2(n.x,n.z).normalized()
	if down.length_squared()<.2:down=Vector2.RIGHT
	var directions:Array[Vector2]=[z,-z,down,-down,x,-x]
	var direction:=directions[arm%6]
	var distances:Array[float]=[4.5,6.0,8.0]
	var offset:=distances[floori(float(arm)/6.0)]
	var site:=p-direction*offset
	print("PIANO LEGAL ROUTE ARM ",arm," site ",site," direction ",direction," authored ",source_pose.origin)
	panel.tire_picker.select(CareerProgress.TIRE_IDS.find("monster_truck"))
	panel.map.selected=site;panel._picked(site)
	if panel.confirm_button.disabled:ck("predeclared legal marker confirmed",false);quit(5);return
	panel.confirm_button.pressed.emit()
	for i in 100:
		await physics_frame
		if not panel.busy:break
	ck("actual map-confirmed selected monster tire frozen at requested spot",not panel.visible and g.career.selected_id=="monster_truck" and g.tire.freeze and Vector2(g.tire.global_position.x,g.tire.global_position.z).distance_to(site)<.05)
	if panel.visible or g.career.selected_id!="monster_truck":quit(5);return
	var yaw:=atan2(direction.y,direction.x)
	g.aim_slider.value=fposmod(rad_to_deg(yaw)+90.0,360.0) if g._radial_launch() else rad_to_deg(yaw)
	g.power_slider.value=g.power_slider.max_value
	var launch_speed:float=g.speed
	ck("legal actual release controls and unchanged authored seat",launch_speed<=float(g.power_slider.max_value) and launch_speed>0.0 and target.global_transform.is_equal_approx(source_pose) and FreeExplorePlacement.release_safe(g,world,site,g.base_tire_spec(),g.aim).is_empty())
	var body:=target.piano_body
	var original_body_pos:=body.global_position
	var geometry:=_geometry(g,body)
	ck("actual source mesh/shape manifest exact 30+30 and tire mesh",geometry.piano_meshes.size()==30 and geometry.piano_shapes.size()==30 and not geometry.tire_mesh.is_empty() and not geometry.tire_mesh.surface_sha256.is_empty())
	if failures>0:quit(6);return
	# Never launch live source. Exact source geometry matched via the same
	# Godot JSON round trip used by original source recorder.
	ck("actual source reconstructed exact recorded mesh/shape manifest",JSON.parse_string(JSON.stringify(geometry))==raw.geometry)
	ck("actual source same legal route metadata; remains frozen READY",g.state=="READY" and g.tire.freeze and body.freeze and absf(launch_speed-float(raw.speed_mps))<.000001 and Vector2(site.x,site.y).distance_to(Vector2(raw.site[0],raw.site[1]))<.00001 and absf(yaw-float(raw.aim))<.000001)
	if failures>0:quit(6);return
	var source_guard:Dictionary={"tire":_transform(g.tire.global_transform),"piano":_transform(body.global_transform),"camera":_transform(g.camera.global_transform),"fov":g.camera.fov,"score":g.stage_score,"ledger":g.career_hits.snapshot().duplicate(true),"state":g.state,"tire_freeze":g.tire.freeze,"body_freeze":body.freeze,"time_scale":Engine.time_scale}
	var vp:=SubViewport.new();vp.name="IsolatedTimeLensRaster"
	vp.size=Vector2i(1280,720);vp.own_world_3d=true;vp.scaling_3d_scale=1.0
	vp.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(vp)
	var scene:=Node3D.new();vp.add_child(scene)
	var tire_proxy:=Node3D.new();scene.add_child(tire_proxy)
	var piano_proxy:=Node3D.new();scene.add_child(piano_proxy)
	var tire_visual:MeshInstance3D=_proxy_mesh(g.tire_visual,tire_proxy)
	var source_mesh_identity:bool=tire_visual.mesh==g.tire_visual.mesh
	var source_visual_count:int=0
	for node in body.get_children():
		if node is MeshInstance3D:
			var original:MeshInstance3D=node
			var proxy:MeshInstance3D=_proxy_mesh(original,piano_proxy)
			source_mesh_identity=source_mesh_identity and proxy.mesh==original.mesh and proxy.transform==original.transform and _mesh(proxy).surface_sha256==_mesh(original).surface_sha256
			if original.material_override!=null:source_mesh_identity=source_mesh_identity and proxy.material_override!=original.material_override
			source_visual_count+=1
	var cam:=Camera3D.new();scene.add_child(cam);cam.make_current()
	cam.near=g.camera.near;cam.far=g.camera.far
	var attrs:CameraAttributesPhysical=g.world.exposure.duplicate() as CameraAttributesPhysical
	cam.attributes=attrs
	var lens:=CinematicLens.new()
	var source_environment:Environment=g.world.env
	var proxy_environment:=WorldEnvironment.new()
	proxy_environment.environment=source_environment.duplicate(true) as Environment
	proxy_environment.camera_attributes=attrs
	scene.add_child(proxy_environment)
	var sun_count:int=0
	var light_receipts:Array[Dictionary]=[]
	for source_node in g.world.get_children():
		if source_node is DirectionalLight3D:
			var source_sun:DirectionalLight3D=source_node
			var proxy_sun:DirectionalLight3D=source_sun.duplicate(0) as DirectionalLight3D
			scene.add_child(proxy_sun);proxy_sun.global_transform=source_sun.global_transform
			light_receipts.append({"lux":proxy_sun.light_intensity_lux,"temperature":proxy_sun.light_temperature,"energy":proxy_sun.light_energy,"source_pose":_transform(source_sun.global_transform),"proxy_pose":_transform(proxy_sun.global_transform),"shadow":proxy_sun.shadow_enabled})
			sun_count+=1
	var sw:World3D=g.get_world_3d();var aw:World3D=vp.find_world_3d()
	var isolated:bool=is_instance_valid(sw) and is_instance_valid(aw) and sw!=aw and sw.get_space().is_valid() and aw.get_space().is_valid() and sw.get_space()!=aw.get_space() and sw.get_scenario().is_valid() and aw.get_scenario().is_valid() and sw.get_scenario()!=aw.get_scenario() and cam.get_world_3d()==aw and tire_proxy.get_world_3d()==aw and piano_proxy.get_world_3d()==aw
	ck("true separate rendering/physics world with exact actual source meshes and independent material instances",isolated and source_mesh_identity and source_visual_count==30 and proxy_environment.environment!=source_environment and sun_count>0)
	var world_receipt:Dictionary={"source_world_id":str(sw.get_instance_id()),"proxy_world_id":str(aw.get_instance_id()),"source_space_rid":str(sw.get_space().get_id()),"proxy_space_rid":str(aw.get_space().get_id()),"source_scenario_rid":str(sw.get_scenario().get_id()),"proxy_scenario_rid":str(aw.get_scenario().get_id()),"lights":light_receipts,"source_mesh_identity":source_mesh_identity,"source_visual_count":source_visual_count}
	var source_after:Dictionary={"tire":_transform(g.tire.global_transform),"piano":_transform(body.global_transform),"camera":_transform(g.camera.global_transform),"fov":g.camera.fov,"score":g.stage_score,"ledger":g.career_hits.snapshot().duplicate(true),"state":g.state,"tire_freeze":g.tire.freeze,"body_freeze":body.freeze,"time_scale":Engine.time_scale}
	ck("actual source READY unchanged before isolated capture disposal",source_guard==source_after and source_after.state=="READY" and source_after.tire_freeze and source_after.body_freeze and source_after.time_scale==1.0)
	# Source game is never launched. Dispose its test scene normally before
	# any warmed raster drawings, ensuring no live gameplay/render overlap.
	current_scene=null
	g.queue_free()
	await process_frame;await process_frame
	ck("actual source test scene disposed before raster, no ongoing live gameplay",not is_instance_valid(g) and not is_instance_valid(body))
	if failures>0:quit(6);return
	var source_window:Array=raw.window
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	# Warm actual copied source sky/radiance and render pipelines first.
	var initial:Dictionary=optics_raw.results["120"].rows[0]
	_actual_optics_row(cam,lens,attrs,tire_proxy,piano_proxy,tire_visual,initial,source_window)
	for k in 24:await RenderingServer.frame_post_draw
	var copied_env:Environment=proxy_environment.environment
	var original_state:=_environment_state(copied_env,vp)
	ck("actual copied native source has volumetric fog and temporal reprojection",original_state.volumetric_fog and original_state.fog_history)
	var close_row:Dictionary=optics_raw.results["120"].rows[300]
	var live_row:Dictionary=_actual_optics_row(cam,lens,attrs,tire_proxy,piano_proxy,tire_visual,close_row,source_window)
	var normalized:Dictionary=JSON.parse_string(JSON.stringify(live_row))
	ck("actual unchanged 56.83mm close optics source row exactly reconstructed",all_fields_match(normalized,close_row) and float(close_row.optics.focal_mm)>56.0 and float(close_row.optics.aperture_f)<3.05)
	var arms:Dictionary={}
	# Deliberate diagnostic only: toggle exactly one copied environment
	# property. Same fixed camera, geometry, material, lighting, viewport;
	# source gameplay scene was already disposed. No quality prescription.
	for profile in ["stock","history-off","restored-negative"]:
		if profile=="history-off":copied_env.volumetric_fog_temporal_reprojection_enabled=false
		if profile=="restored-negative":copied_env.volumetric_fog_temporal_reprojection_enabled=bool(original_state.fog_history)
		var state:=_environment_state(copied_env,vp)
		var expected:=original_state.duplicate(true);expected.fog_history=profile!="history-off"
		ck("actual only copied fog reprojection property differs "+profile,state==expected)
		var phase:Dictionary=await _phase_draw(vp,profile)
		ck("actual sixteen consecutive native software Vulkan 720p phases "+profile,phase.get("ok",false))
		arms[profile]={"env":state,"phase":phase}
	ck("actual copied environment completely restored",_environment_state(copied_env,vp)==original_state)
	# Causal discrimination gate, not a workaround for original visual
	# acceptance: same source fixed pose, stock/restored variable + only
	# disabling jitter history yields exact full pixels across sixteen.
	var causal:bool=arms["stock"].phase.get("ok",false) and arms["history-off"].phase.get("ok",false) and arms["restored-negative"].phase.get("ok",false) and int(arms["stock"].phase.unique)>1 and int(arms["restored-negative"].phase.unique)>1 and int(arms["history-off"].phase.unique)==1
	ck("isolated diagnostic: actual stock and positive-restored phase variation but exact disabled-history phases",causal)
	var after_save:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	ck("actual no gameplay clock write and unchanged settings/progress",Engine.time_scale==1.0 and before_save==after_save and FileAccess.get_sha256(settings_path)==settings_hash)
	var f:=FileAccess.open("user://career-piano-time-lens-fog-phase-witness.json",FileAccess.WRITE)
	if f==null:quit(7);return
	f.store_string(JSON.stringify({"source_record_sha256":FileAccess.get_sha256(raw_path),"source_optical_sha256":FileAccess.get_sha256(optical_path),"diagnostic_only":true,"original_native_raster_gate_qualified":false,"original_cinematic_gate_qualified":false,"full_terrain_qualified":false,"physical_gpu_qualified":false,"renderer":renderer,"world":world_receipt,"source_guard":source_guard,"source_after":source_after,"source_disposed":not is_instance_valid(g),"actual_optics":live_row,"original_environment":original_state,"arms":arms,"causal_discrimination":causal,"checks":checks,"failures":failures,"save_before":before_save,"save_after":after_save,"settings_sha256":settings_hash}))
	f.close();print("CAREER_PIANO_TIME_LENS_FOG_PHASE %d/%d"%[checks-failures,checks])
	quit(0 if failures==0 else 1)
func all_fields_match(actual:Dictionary,expected:Dictionary)->bool:
	for key in ["tire","piano","camera","fov","projection","optics","tire_framed","piano_framed"]:
		if actual.get(key)!=expected.get(key):return false
	return true
