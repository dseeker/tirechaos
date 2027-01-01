extends "res://tests/irish_dingle_c_gameplay_short_native_qa.gd"
## Additional read-only ring evidence at exactly the inherited original native
## gameplay frame. No target, camera, particle or tire writes.

func observed_material(mesh:Mesh)->String:
	if mesh==null or mesh.get_surface_count()<1:return ""
	var mat:=mesh.surface_get_material(0)
	return mat.shader.resource_path if mat is ShaderMaterial and mat.shader!=null else (mat.get_class() if mat!=null else "")

func live_gust_snapshot()->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	if not is_instance_valid(game) or not is_instance_valid(game.world):return out
	for node in get_nodes_in_group(ImpactSpectacle.GROUP):
		var fx:=node as ImpactSpectacle
		if not is_instance_valid(fx) or fx.get_parent()!=game.world or fx.is_queued_for_deletion() or not is_instance_valid(fx.ring) or not is_instance_valid(fx.ring_material):continue
		var emitters:Array[Dictionary]=[]
		for child in fx.get_children():
			var p:=child as CPUParticles3D
			if not is_instance_valid(p):continue
			var mesh:Mesh=p.mesh
			emitters.append({"amount":p.amount,"lifetime":p.lifetime,"direction":v(p.direction),"spread":p.spread,"minimum_speed":p.initial_velocity_min,"maximum_speed":p.initial_velocity_max,"gravity":v(p.gravity),"scale_min":p.scale_amount_min,"scale_max":p.scale_amount_max,"angular_min":p.angular_velocity_min,"angular_max":p.angular_velocity_max,"mesh_class":mesh.get_class() if mesh!=null else "","mesh_extent":v(mesh.get_aabb().size) if mesh!=null else [],"shader":observed_material(mesh),"shadow":int(p.cast_shadow)})
		var ring_mesh:Mesh=fx.ring.mesh
		var mat:ShaderMaterial=fx.ring_material
		out.append({"source_position":v(fx.global_position),"actual_age":fx.age,"actual_ring_visible":fx.ring.is_visible_in_tree(),"actual_legacy_streak":fx.legacy_air,"actual_legacy_ring":fx.ring_legacy,"actual_shader":mat.shader.resource_path,"actual_opacity":mat.get_shader_parameter("opacity"),"actual_tint":str(mat.get_shader_parameter("tint")) if not fx.ring_legacy else "legacy shader constant","actual_phase":mat.get_shader_parameter("phase") if not fx.ring_legacy else -1.,"ring_transform":tf(fx.ring.global_transform),"ring_mesh_class":ring_mesh.get_class(),"ring_mesh_extent":v(ring_mesh.get_aabb().size),"ring_scale_peak":fx.scale_peak,"emitters":emitters})
	return out

func visual_snapshot()->Dictionary:
	var world:=game.world as MountainWorld
	var profile:=world.regional_profile as IrishDingleCoherentTerrain
	var stream:=world.regional_stream
	var low:=world.dingle_c_low_habitat
	var env:=world.get_world_3d().environment
	var vistas:Array=[]
	for n in stream.get_children():
		var m:=n as MeshInstance3D
		if is_instance_valid(m) and String(m.name).begins_with("ActualDingleVista_") and m.mesh is ArrayMesh:
			vistas.append({"name":String(m.name),"tri":(m.mesh as ArrayMesh).surface_get_array_index_len(0)/3,"shader":m.material_override.shader.resource_path if m.material_override is ShaderMaterial else ""})
	var configured:Dictionary={}
	for k:String in ["irish_actual_dingle_c_visual_normals","irish_actual_dingle_c_wide_vista","irish_actual_dingle_c_apron_art_review","irish_actual_dingle_c_daylight_review","irish_actual_dingle_c_photo_sward_review","irish_dingle_c_impact_dust_gust_review"]:
		configured[k]=ExperimentalFeatures.runtime_requested(StringName(k))
	var source_photo:Dictionary={}
	if is_instance_valid(low) and is_instance_valid(low.photo_sward):
		source_photo=low.photo_sward.snapshot()
	return {"configured":configured,"actual_normal_active":profile.visual_normal_active,"normal_source_valid":is_instance_valid(profile.visual_normal_source),"actual_vistas":vistas,"actual_apron_art":stream.dingle_c_apron_art_metrics,"actual_fog":env.fog_density,"actual_daylight_active":world.irish_dingle_c_daylight_active,"actual_photo_active":not source_photo.is_empty(),"actual_photo":source_photo,"actual_habitat":world.actual_dingle_c_habitat_snapshot(),"render_stats":{"draw_calls":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),"objects":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),"primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)}}

func native_capture()->void:
	if native_pending.is_empty():return
	var key0:=native_pending
	var before:=native_receipts.size()
	var actual:=live_gust_snapshot()
	var actual_visual:=visual_snapshot()
	super.native_capture()
	if native_receipts.size()!=before+1:return
	var frame:Dictionary=native_receipts[-1]
	var record:Dictionary={"key":key0,"actual_frame_sha256":frame.sha256,"actual_physics_frame":frame.actual_physics_frame,"actual_process_frame":frame.actual_process_frame,"actual_c_gust_effective":ExperimentalFeatures.runtime_requested(&"irish_dingle_c_impact_dust_gust_review"),"actual_c_world":game.world.has_actual_dingle_c(),"actual_atlas_enabled":ImpactContactAtlas.enabled(),"actual_explicit_legacy_ring":"--legacy-impact-air-ring" in OS.get_cmdline_user_args(),"actual_live_gusts":actual,"actual_visual":actual_visual}
	var out:=native_dir.path_join("native-actual-gust.jsonl")
	var f:=FileAccess.open(out,FileAccess.READ_WRITE if FileAccess.file_exists(out) else FileAccess.WRITE)
	if f==null:check(false,"durable actual native gust receipt");return
	f.seek_end();f.store_line(JSON.stringify(record));f.close()

