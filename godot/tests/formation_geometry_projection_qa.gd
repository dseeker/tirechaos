extends SceneTree
# Read-only actual source mesh and shader extraction at frozen legal READY.
# Camera and body remain untouched; independent sealed camera rows are projected.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("_run")
func ck(label:String,ok:bool)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func _v(p:Vector3)->Array[float]:return [p.x,p.y,p.z]
func _v4(p:Vector4)->Array[float]:return [p.x,p.y,p.z,p.w]
func _tf(t:Transform3D)->Array:return [_v(t.origin),_v(t.basis.x),_v(t.basis.y),_v(t.basis.z)]
func _key(k:Key,down:bool)->InputEventKey:
	var e:=InputEventKey.new();e.keycode=k;e.physical_keycode=k;e.pressed=down
	return e
func _press(k:Key)->void:
	root.push_input(_key(k,true),true);root.push_input(_key(k,false),true)
func _source(g:Node3D)->Dictionary:
	return {"frame":Engine.get_physics_frames(),"time_scale":Engine.time_scale,"body":_tf(g.tire.global_transform),"velocity":_v(g.tire.linear_velocity),"angular":_v(g.tire.angular_velocity),"frozen":g.tire.freeze,"state":g.state,"tick":g.tick,"score":g.stage_score,"ledger":g.career_hits.snapshot().duplicate(true)}
func _run()->void:
	if OS.get_environment("FORMATION_GEOMETRY_QA_ISOLATED")!="1" or not OS.get_environment("XDG_DATA_HOME").contains("formation-geometry-qa"):
		printerr("disposable isolated data directory required");quit(2);return
	var profile:=OS.get_environment("FORMATION_GEOMETRY_QA_PROFILE")
	var tire_id:=OS.get_environment("FORMATION_GEOMETRY_QA_TIRE")
	if profile!="positive" or tire_id!="ultra_mining_truck":quit(2);return
	var positive:=profile in ["positive","comfort"];var comfort:=profile=="comfort"
	var save_before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	var settings_path:="user://tirechaos-settings.cfg"
	var settings_before:=FileAccess.get_sha256(settings_path) if FileAccess.file_exists(settings_path) else "missing"
	var settings:=root.get_node_or_null("PlayerSettings")
	ck("actual existing preference and typed optional registry",is_instance_valid(settings) and bool(settings.values.get("reduce_motion",false))==comfort and FormationLensReview.enabled()==positive and ExperimentalFeatures.defaults().get("formation_lens_adaptation")==false)
	if failures:quit(3);return
	change_scene_to_file("res://scenes/tire_lab.tscn");await scene_changed
	for i in 2:await physics_frame
	var nav:=root.get_node("ModeNavigation");nav.open_modes();await process_frame
	set_meta(FreeExplorePlacement.STAGE_META,0);nav.hub.cards[11].pressed.emit()
	var g:Node3D
	for i in 500:
		await process_frame
		var candidate:=current_scene
		if is_instance_valid(candidate) and candidate.has_method("explore_stage_index") and int(candidate.call("explore_stage_index"))==0 and is_instance_valid(candidate.get("world")) and candidate.get("state")=="READY" and is_instance_valid(candidate.get("exploration_panel")):
			g=candidate;break
	if g==null:ck("actual Irish exploration READY",false);quit(4);return
	for i in 3:await physics_frame
	var panel:FreeExplorePanel=g.exploration_panel
	ck("actual real open map and read-only progression",panel.visible and g.career.exploring() and g.career.read_only)
	var site:=Vector2(g.tire.position.x,g.tire.position.z)
	panel.tire_picker.select(CareerProgress.TIRE_IDS.find(tire_id))
	panel.map.selected=site;panel._picked(site)
	ck("actual legal existing default map placement for real selected tire",not panel.confirm_button.disabled)
	if panel.confirm_button.disabled:quit(5);return
	panel.confirm_button.pressed.emit()
	for i in 100:
		await physics_frame
		if not panel.busy:break
	ck("actual selected real tire and frozen READY",not panel.visible and g.career.selected_id==tire_id and g.tire.freeze and g.state=="READY")
	if failures:quit(6);return
	var cam:DescentCamera=g.camera
	var envelope:=FormationLensReview.subject_envelope(g.tire_visual)
	ck("actual source mesh envelope and actual camera tire radius",envelope>float(g.effective_spec().radius) and cam.subject_radius==float(g.effective_spec().radius) and (not positive or cam.formation_subject_envelope==envelope))
	var before:=_source(g)
	var mesh_rows:Array[Dictionary]=[]
	var pending:Array[Node3D]=[g.tire_visual]
	while not pending.is_empty():
		var n:Node3D=pending.pop_back()
		for c in n.get_children():
			if c is Node3D:pending.append(c)
		if not n is MeshInstance3D:continue
		var m:=n as MeshInstance3D
		if m.mesh==null or not m.is_visible_in_tree():continue
		var box:AABB=m.get_aabb()
		var surfaces:Array[Dictionary]=[]
		for i in m.mesh.get_surface_count():
			var mat:Material=m.get_active_material(i)
			var material_row:Dictionary=_material(mat)
			var arrays:Array=m.mesh.surface_get_arrays(i)
			var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var unique:Dictionary={}
			for v in verts:unique[v]=true
			var points:Array=[]
			for v in unique.keys():
				var p:Vector3=v
				points.append(_v(p))
			ck("actual visible surface has known rest shader and all mesh vertices",not points.is_empty() and material_row.get("rest_verified",false))
			surfaces.append({"surface":i,"vertex_count":verts.size(),"unique_vertices":points,"material":material_row})
		ck("actual per-mesh AABB and authored extra cull margin",box==m.mesh.get_aabb() and m.extra_cull_margin>=0.0 and not surfaces.is_empty())
		mesh_rows.append({"relative_path":str(g.tire.get_path_to(m)),"transform":_tf(m.global_transform),"aabb_position":_v(box.position),"aabb_size":_v(box.size),"authored_cull_margin":m.extra_cull_margin,"surfaces":surfaces})
	ck("actual at least one source mesh and expected authored primary shader margin",not mesh_rows.is_empty() and is_equal_approx(g.tire_visual.extra_cull_margin,float(g.effective_spec().radius)*.4))
	var after:=_source(g)
	ck("actual source unchanged by read-only extraction",before==after and before.frozen and before.time_scale==1.0 and before.velocity==[0.0,0.0,0.0])
	var save_after:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	var settings_after:=FileAccess.get_sha256(settings_path) if FileAccess.file_exists(settings_path) else "missing"
	ck("actual user save and settings unchanged",save_before==save_after and settings_before==settings_after)
	var f:=FileAccess.open("user://formation-geometry-witness.json",FileAccess.WRITE)
	if f==null:quit(7);return
	f.store_string(JSON.stringify({"profile":profile,"tire_id":tire_id,"source_site":[site.x,site.y],"source_radius":cam.subject_radius,"source_envelope":envelope,"source_before":before,"source_after":after,"mesh_rows":mesh_rows,"save_before":save_before,"save_after":save_after,"settings_before":settings_before,"settings_after":settings_after,"checks":checks,"failures":failures,"camera_mutated":false,"actual_raster_qualified":false}))
	f.close()
	# Nothing below this boundary can change the sealed actual source witness.
	# Native CPU Vulkan may retain a large live world at automatic teardown.
	# Explicit ordinary scene disposal first, and no new drawing after the
	# readback, with separate cleanup proof and genuine engine quit required.
	if DisplayServer.get_name()=="headless":
		quit(0 if failures==0 else 1);return
	var sealed_hash:=FileAccess.get_sha256("user://formation-geometry-witness.json")
	var cleanup_start:=Time.get_ticks_msec()
	print("FORMATION_GEOMETRY_SEALED ",sealed_hash)
	var source_body:Node=g.tire
	var render_active:=RenderingServer.is_render_loop_enabled()
	RenderingServer.set_render_loop_enabled(false)
	var render_stopped:=not RenderingServer.is_render_loop_enabled()
	print("FORMATION_GEOMETRY_CLEANUP_RENDER_STOPPED ",render_stopped)
	current_scene=null
	g.queue_free()
	await process_frame
	await process_frame
	var disposed:=not is_instance_valid(g) and not is_instance_valid(source_body) and current_scene==null
	var cleanup_save:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	var cleanup_settings:=FileAccess.get_sha256(settings_path) if FileAccess.file_exists(settings_path) else "missing"
	var sealed_unchanged:=FileAccess.get_sha256("user://formation-geometry-witness.json")==sealed_hash
	var cleanup_ok:=render_active and render_stopped and disposed and sealed_unchanged and cleanup_save==save_after and cleanup_settings==settings_after
	var receipt:=FileAccess.open("user://formation-geometry-cleanup-receipt.json",FileAccess.WRITE)
	if receipt==null:quit(8);return
	receipt.store_string(JSON.stringify({"sealed_sha256":sealed_hash,"sealed_unchanged":sealed_unchanged,"native_render_loop_was_active":render_active,"native_render_loop_stopped_after_witness":render_stopped,"actual_source_scene_and_body_disposed":disposed,"actual_two_process_frames":true,"save_unchanged":cleanup_save==save_after,"settings_unchanged":cleanup_settings==settings_after,"source_checks":checks,"source_failures":failures,"cleanup_ok":cleanup_ok,"cleanup_elapsed_ms":Time.get_ticks_msec()-cleanup_start}))
	receipt.close()
	print("FORMATION_GEOMETRY_CLEANUP_QUIT ",cleanup_ok)
	quit(0 if failures==0 and cleanup_ok else 1)

func _uniform(mat:ShaderMaterial,key:StringName)->Dictionary:
	var value:Variant=mat.get_shader_parameter(key)
	var evidence:="actual_material"
	if value==null:
		value=RenderingServer.shader_get_parameter_default(mat.shader.get_rid(),key)
		evidence="actual_rendering_server_default"
	if value==null:return {"evidence":"unavailable","value":null}
	if value is Vector4:value=_v4(value)
	elif value is Vector3:value=_v(value)
	return {"evidence":evidence,"value":value}

func _material(mat:Material)->Dictionary:
	if not mat is ShaderMaterial:return {"rest_verified":false,"reason":"unreviewed material type","class":mat.get_class() if mat!=null else ""}
	var shader_mat:=mat as ShaderMaterial
	if shader_mat.shader==null:return {"rest_verified":false,"reason":"missing shader"}
	var path:String=shader_mat.shader.resource_path
	var sha:String=FileAccess.get_sha256(path) if FileAccess.file_exists(path) else ""
	if path!="res://shaders/career_tire_preview.gdshader" or sha!="bf5b11240ac2fc91132b191ac5ab6b4d5c7f1ad5c570bf5d23967900c2cf0fb4":
		return {"rest_verified":false,"reason":"unreviewed shader","path":path,"sha256":sha}
	var a:Dictionary=_uniform(shader_mat,&"contact_patch_a")
	var b:Dictionary=_uniform(shader_mat,&"contact_patch_b")
	var registration:Dictionary=_uniform(shader_mat,&"contact_registration")
	var thermal:Dictionary=_uniform(shader_mat,&"thermal_char")
	# Exact shader only moves VERTEX when summed abs strain >1e-5 or
	# thermal char>.62. Require actual zero strain and no thermal sag;
	# never assume absent uniform means zero.
	var rest:bool=a.value is Array and b.value is Array and registration.value is Array and (thermal.value is float or thermal.value is int)
	if rest:rest=absf(float(a.value[3]))+absf(float(b.value[3]))<=.00001 and float(thermal.value)<=.62
	return {"rest_verified":rest,"path":path,"sha256":sha,"patch_a":a,"patch_b":b,"registration":registration,"thermal_char":thermal,"actual_rest_vertex_displacement_bound_m":0.0 if rest else null}
