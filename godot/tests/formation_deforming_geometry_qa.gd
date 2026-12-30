extends SceneTree
# Actual moving source shader deformation witness, real GUI and legal Space.
# No source camera/body/world/target/score/clock setters or simulation override.
var checks:=0
var failures:=0
var launch_frame:=0
var out:FileAccess
var g:Node3D
var geometry:Array=[]
var shader_mat:ShaderMaterial
var first_hit_frame:=-1
var envelope:=0.0
func _initialize()->void:call_deferred("_run")
func ck(label:String,ok:bool)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func row(kind:String,data:Dictionary)->void:
	out.store_line(JSON.stringify({"kind":kind,"data":data}))
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func tf(t:Transform3D)->Array:return [vec(t.origin),vec(t.basis.x),vec(t.basis.y),vec(t.basis.z)]
func digest(path:String)->String:return FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "missing"
func press(k:Key)->void:
	for down in [true,false]:
		var e:=InputEventKey.new();e.keycode=k;e.physical_keycode=k;e.pressed=down;root.push_input(e,true)
func visible_rect(c:Control)->Rect2:
	var rect:=c.get_global_rect().intersection(root.get_visible_rect())
	var p:=c.get_parent()
	while p!=null:
		if p is Control and p.clip_contents:rect=rect.intersection(p.get_global_rect())
		p=p.get_parent()
	return rect
func click(c:Control,at:=Vector2(-1,-1))->bool:
	if not is_instance_valid(c) or not c.is_visible_in_tree() or (c is BaseButton and c.disabled):return false
	var rect:=visible_rect(c)
	var point:=rect.get_center() if at.x<0.0 else at
	if rect.size.x<12.0 or rect.size.y<12.0 or not rect.has_point(point):return false
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=point;e.global_position=point;e.pressed=down
		e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
		root.push_input(e,true)
	return true
func body()->Dictionary:
	return {"frame":Engine.get_physics_frames()-launch_frame,"tick":g.tick,"time":g.time,"time_scale":Engine.time_scale,"paused":g.paused,"tire":tf(g.tire.global_transform),"velocity":vec(g.tire.linear_velocity),"angular_velocity":vec(g.tire.angular_velocity),"distance":g.distance,"path":g.total_path,"world_life_clock":g.world.life_clock,"score":g.stage_score,"impact_count":g.impact_count,"fixed_hits":g.fixed_hit_count,"hits":g.career_hits.hits.duplicate(true),"state":g.state,"shots":g.shots,"run_id":g.run_id}
func optics()->Dictionary:
	var c:DescentCamera=g.camera
	return {"frame":Engine.get_physics_frames()-launch_frame,"process_frame":Engine.get_process_frames(),"manual":c.manual,"shot":c.shot,"camera":tf(c.global_transform),"lens":c.lens.snapshot(),"adaptation":c.formation_lens_last.duplicate(true),"framing":FormationLensReview.actual_framing(c,g.tire.position,envelope)}
func _run()->void:
	var profile:=OS.get_environment("FORMATION_DEFORM_QA_PROFILE")
	var path:=OS.get_environment("FORMATION_DEFORM_QA_OUTPUT")
	if OS.get_environment("FORMATION_DEFORM_QA_ISOLATED")!="1" or not OS.get_environment("XDG_DATA_HOME").contains("formation-deform-qa") or profile!="positive" or path.is_empty():
		printerr("disposable Formation deformation QA profile/output/data isolation required");quit(2);return
	out=FileAccess.open(path,FileAccess.WRITE)
	if out==null:quit(2);return
	var save_before:=digest(CareerProgress.SAVE_PATH)
	var settings_path:="user://tirechaos-settings.cfg"
	var settings_before:=digest(settings_path)
	var settings:=root.get_node("PlayerSettings")
	ck("actual profile flags, saved comfort, normal 120Hz source",FormationLensReview.enabled()==(profile in ["positive","comfort"]) and bool(settings.values.get("reduce_motion",false))==(profile=="comfort") and Engine.physics_ticks_per_second==120)
	ck("actual native Forward+ rendering and live render loop",DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus" and RenderingServer.is_render_loop_enabled())
	if failures:out.close();quit(2);return
	change_scene_to_file("res://scenes/tire_lab.tscn");await scene_changed
	for i in 3:await process_frame
	press(KEY_F8);await process_frame
	var nav:=root.get_node("ModeNavigation")
	ck("actual public F8 opens mode Hub",nav.hub.visible)
	# Exact ordinary stage0 selected by ordinary default source metadata;
	# scroll preparation only, no hidden activation.
	var card:Button=nav.hub.cards[11]
	var parent:=card.get_parent()
	while parent!=null and not parent is ScrollContainer:parent=parent.get_parent()
	if parent is ScrollContainer:parent.ensure_control_visible(card)
	for i in 3:await process_frame
	ck("actual visible original exploration card click",click(card))
	for i in 500:
		await process_frame
		var candidate:=current_scene
		if is_instance_valid(candidate) and candidate.has_method("explore_stage_index") and int(candidate.call("explore_stage_index"))==0 and candidate.get("state")=="READY" and is_instance_valid(candidate.get("exploration_panel")):
			g=candidate;break
	if g==null:ck("actual Irish default map READY",false);quit(3);return
	for i in 3:await process_frame
	var panel:FreeExplorePanel=g.exploration_panel
	var site:Vector2=panel.map.selected
	ck("actual source default legal map marker and selected child",panel.visible and not panel.confirm_button.disabled and g.career.exploring() and g.career.read_only and CareerProgress.TIRE_IDS[panel.tire_picker.selected]=="child_bike")
	ck("actual visible original ground confirmation click",click(panel.confirm_button))
	for i in 200:
		await physics_frame
		if not panel.busy:break
	ck("actual placement accepted with frozen source tire",not panel.visible and g.state=="READY" and g.tire.freeze and g.career.selected_id=="child_bike" and is_equal_approx(g.tire.mass,.36) and Vector2(g.tire.position.x,g.tire.position.z).distance_to(site)<.01)
	envelope=FormationLensReview.subject_envelope(g.tire_visual)
	ck("actual conservative source mesh envelope",envelope>float(g.effective_spec().radius))
	# Use actual visible slider, then real End input, never assign Range.value.
	var slider:HSlider=g.power_slider
	var slider_rect:=visible_rect(slider)
	ck("actual visible original power slider clicked",click(slider,Vector2(slider_rect.end.x-2.0,slider_rect.get_center().y)))
	press(KEY_END)
	var focus:=root.gui_get_focus_owner()
	if is_instance_valid(focus):focus.release_focus()
	ck("actual legal source maximum power and original zero heading",slider.value==13.0 and g.speed==13.0 and absf(g.aim)<.00001)
	press(KEY_C);press(KEY_C)
	for i in 3:await process_frame
	ck("actual two public camera inputs selected Formation",g.camera.manual==DescentCamera.Shot.FORMATION and g.camera.shot==DescentCamera.Shot.FORMATION)
	row("before",{"profile":profile,"site":[site.x,site.y],"source_position":vec(g.tire.position),"power":slider.value,"aim":g.aim,"save_before":save_before,"settings_before":settings_before,"actual_engine":str(Engine.get_version_info().hash)})
	if failures:out.close();quit(4);return
	ck("actual exact active source shader mesh extracted once",_extract_mesh())
	if failures:out.close();quit(4);return
	launch_frame=Engine.get_physics_frames();press(KEY_SPACE)
	ck("actual public Space legal launch",g.state=="RUNNING" and not g.tire.freeze and g.tick==0 and is_equal_approx(g.tire.linear_velocity.length(),13.0))
	row("body",body())
	var last_frame:=0;var contiguous:=true;var one_x:=true;var manual:=true;var process_seen:=-1;var samples:=0;var active_samples:=0;var close_active:=0;var hit_window_active:=0;var malformed:=0
	for i in 720:
		await physics_frame
		var b:=body()
		contiguous=contiguous and b.frame==last_frame+1
		last_frame=b.frame
		one_x=one_x and b.time_scale==1.0 and not b.paused
		manual=manual and g.camera.manual==DescentCamera.Shot.FORMATION and not g.impact_cinematic.active and not g.wildlife_orbit.active
		row("body",b)
		if first_hit_frame<0 and g.career_hits.hits.has("B0-SITE-07"):first_hit_frame=int(b.frame)
		if Engine.get_process_frames()!=process_seen:
			process_seen=Engine.get_process_frames()
			var sample:Dictionary=_shader_sample()
			samples+=1;row("shader_sample",sample)
			if not sample.get("valid",false):malformed+=1
			else:
				if sample.active_contact:
					active_samples+=1
					if sample.close_camera:close_active+=1
				if sample.hit_window_contact:hit_window_active+=1
		if g.state!="RUNNING":break
	ck("actual contiguous declared moving horizon and source motion",contiguous and last_frame>0 and (last_frame==720 or g.state=="RESULTS") and g.distance>4.0)
	ck("actual Formation manual, live one-x, no automatic cinematic",one_x and manual)
	ck("actual source contact and score observed, not staged",g.career_hits.hits.size()>0 and g.stage_score>0)
	ck("actual active shader values and near source deformed sample",samples>0 and malformed==0 and active_samples>0 and close_active>0)
	ck("actual scored target aftermath shader strain observed",first_hit_frame>0 and hit_window_active>0)
	ck("actual save and settings unchanged",save_before==digest(CareerProgress.SAVE_PATH) and settings_before==digest(settings_path))
	row("end",{"profile":profile,"checks":checks,"failures":failures,"horizon":last_frame,"actual_natural_result":g.state=="RESULTS","natural_terminal_qualified":false,"raster_qualified":false,"samples":samples,"active_samples":active_samples,"close_active":close_active,"hit_window_active":hit_window_active,"first_hit_frame":first_hit_frame,"malformed":malformed})
	out.close()
	var sealed:=FileAccess.get_sha256(path)
	print("FORMATION_DEFORM_SEALED ",sealed)
	var source_body:Node=g.tire
	RenderingServer.set_render_loop_enabled(false)
	var stopped:=not RenderingServer.is_render_loop_enabled()
	current_scene=null;g.queue_free()
	await process_frame;await process_frame
	var disposed:=not is_instance_valid(g) and not is_instance_valid(source_body) and current_scene==null
	var cleanup_ok:=stopped and disposed and FileAccess.get_sha256(path)==sealed and save_before==digest(CareerProgress.SAVE_PATH) and settings_before==digest(settings_path)
	var receipt:=FileAccess.open("user://formation-deform-cleanup-receipt.json",FileAccess.WRITE)
	if receipt==null:quit(8);return
	receipt.store_string(JSON.stringify({"sealed_sha256":sealed,"cleanup_ok":cleanup_ok,"render_stopped_after_witness":stopped,"source_disposed":disposed}))
	receipt.close();print("FORMATION_DEFORM_CLEANUP_QUIT ",cleanup_ok);quit(0 if failures==0 and cleanup_ok else 1)

func _extract_mesh()->bool:
	var mesh_node:MeshInstance3D=g.tire_visual
	if mesh_node.mesh==null or mesh_node.mesh.get_surface_count()!=1 or mesh_node.get_child_count()!=0:return false
	var mat:Material=mesh_node.get_active_material(0)
	if not mat is ShaderMaterial:return false
	shader_mat=mat as ShaderMaterial
	if shader_mat.shader==null or shader_mat.shader.resource_path!="res://shaders/career_tire_preview.gdshader" or FileAccess.get_sha256(shader_mat.shader.resource_path)!="bf5b11240ac2fc91132b191ac5ab6b4d5c7f1ad5c570bf5d23967900c2cf0fb4":return false
	var arrays:Array=mesh_node.mesh.surface_get_arrays(0)
	var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var seen:Dictionary={}
	for p in vertices:seen[p]=true
	for item in seen.keys():
		var vertex:Vector3=item
		geometry.append(vec(vertex))
	var box:=mesh_node.get_aabb()
	row("geometry",{"actual_vertex_count":vertices.size(),"unique_vertices":geometry,"aabb_position":vec(box.position),"aabb_size":vec(box.size),"authored_cull_margin":mesh_node.extra_cull_margin,"shader_sha256":FileAccess.get_sha256(shader_mat.shader.resource_path),"source_material_path":shader_mat.shader.resource_path})
	return not geometry.is_empty()

func _uniform(key:StringName)->Dictionary:
	var current:Variant=shader_mat.get_shader_parameter(key)
	var evidence:="actual_material"
	if current==null:
		current=RenderingServer.material_get_param(shader_mat.get_rid(),key)
		evidence="actual_rendering_server_material"
	if current==null:
		current=RenderingServer.shader_get_parameter_default(shader_mat.shader.get_rid(),key)
		evidence="actual_rendering_server_default"
	if current==null:return {"evidence":"unavailable","value":null}
	if current is Vector4:current=[current.x,current.y,current.z,current.w]
	elif current is Vector3:current=vec(current)
	return {"evidence":evidence,"value":current}

func _shader_sample()->Dictionary:
	var mesh_node:MeshInstance3D=g.tire_visual
	var current_material:Material=mesh_node.get_active_material(0)
	var uniforms:Dictionary={}
	for key in ["radius","width","bead_radius","contact_patch_a","contact_patch_b","contact_point_a","contact_point_b","contact_registration","thermal_char"]:
		uniforms[key]=_uniform(StringName(key))
	var valid:bool=current_material==shader_mat
	for value in uniforms.values():valid=valid and value.value!=null
	var a:Variant=uniforms.contact_patch_a.value;var b:Variant=uniforms.contact_patch_b.value
	var active:bool=valid and a is Array and b is Array and absf(float(a[3]))+absf(float(b[3]))>.00001
	var actual_deformation:Dictionary=g.tire.deformation.snapshot()
	var real_contact:bool=int(actual_deformation.contacts)>0 and float(actual_deformation.impulse)>0.0
	if active:
		valid=valid and ((absf(float(a[3]))<=.00001 or uniforms.contact_patch_a.evidence!="actual_rendering_server_default") and (absf(float(b[3]))<=.00001 or uniforms.contact_patch_b.evidence!="actual_rendering_server_default"))
	var cam:DescentCamera=g.camera
	var projection:=cam.get_camera_projection()
	var near_m:=maxf(2.4,cam.subject_radius*7.0)
	var far_m:=maxf(7.5,cam.subject_radius*17.0)
	var distance:=cam.global_position.distance_to(g.tire.global_position)
	var excursion:=clampf(inverse_lerp(near_m,far_m,distance),0.0,1.0)
	return {"frame":Engine.get_physics_frames()-launch_frame,"process_frame":Engine.get_process_frames(),"valid":valid,"active_contact":active and real_contact,"close_camera":excursion<.25,"hit_window_contact":active and first_hit_frame>0 and Engine.get_physics_frames()-launch_frame-first_hit_frame<=12 and maxf(absf(float(a[3])),absf(float(b[3])))>=.03 if active else false,"source_snapshot":{"a":[actual_deformation.a.x,actual_deformation.a.y,actual_deformation.a.z,actual_deformation.a.w],"b":[actual_deformation.b.x,actual_deformation.b.y,actual_deformation.b.z,actual_deformation.b.w],"point_a":vec(actual_deformation.point_a),"point_b":vec(actual_deformation.point_b),"registration":vec(actual_deformation.registration),"impulse":actual_deformation.impulse,"contacts":actual_deformation.contacts},"uniforms":uniforms,"actual_mesh_pose":tf(mesh_node.global_transform),"camera":tf(cam.global_transform),"projection":[[projection.x.x,projection.x.y,projection.x.z,projection.x.w],[projection.y.x,projection.y.y,projection.y.z,projection.y.w],[projection.z.x,projection.z.y,projection.z.z,projection.z.w],[projection.w.x,projection.w.y,projection.w.z,projection.w.w]],"focal_mm":cam.lens.focal_mm,"distance_m":distance}
