extends SceneTree
# Separate real native Free Exploration map UI pressure tread fixture. Real public controls and Space only;
# no direct target/physics/score/time/camera/state modification.
const FLAGS:=["--irish-scale","--highland-scale","--regional-landcover-art","--regional-horizon-art","--highland-light-normal-field","--regional-ground-ecology","--regional-woodland-groves","--dolomite-strata","--caldera-eroded","--caldera-lithofacies","--caldera-expedition-targets","--caldera-lava-art","--caldera-lava-art-refined","--true-scale-swiss","--swiss-survey-detail","--swiss-village-realist","--swiss-surveyed-skyline","--swiss-exterior-dtm","--true-scale-everest"]
var g:Node3D
var output:FileAccess
var checks:=0
var bad:=0
var launch_frame:=0
var last_tick:=-1
const REVISION="6daff8fad36a0f9eb25fb3c45cb706017b93d27c"
const STOP_TICK:=64
const POINT:=Vector2(6.,0.)
var arm:=""
var out:=""
var headless:=false
var native_frames:Dictionary={}
var native_capture_active:=false
const DRY_VIEW_TICKS:=[16,24,32,40,48,56,64]
const Fit=preload("res://scripts/impact_framing.gd")
class PhaseProbe:
	extends Node
	var callback:Callable
	func _physics_process(_delta:float)->void:
		if callback.is_valid():callback.call()
var phase_probes:Array[PhaseProbe]=[]
var phase_active:=false
var confirm_presses:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func vec(p:Vector3)->Array:return v(p)
func v(p:Vector3)->Array:return [p.x,p.y,p.z]
func tf(t:Transform3D)->Dictionary:return {"origin":v(t.origin),"basis":[v(t.basis.x),v(t.basis.y),v(t.basis.z)]}
func record(kind:String,data:Dictionary,flush:=false)->void:
	if output==null:return
	output.store_line(JSON.stringify({"kind":kind,"data":data}))
	if flush:output.flush()
func key(down:bool)->InputEventKey:
	var e:=InputEventKey.new();e.pressed=down;e.keycode=KEY_SPACE;e.physical_keycode=KEY_SPACE
	return e
func body_row()->Dictionary:
	return {"tick":int(g.tick),"actual_physics_frame":Engine.get_physics_frames(),"launch_relative_physics_frame":Engine.get_physics_frames()-launch_frame,
		"actual_process_frame":Engine.get_process_frames(),"time":g.time,"time_scale":Engine.time_scale,"paused":paused,
		"distance":g.distance,"path":g.total_path,"tire":tf(g.tire.global_transform),"velocity":v(g.tire.linear_velocity),"angular_velocity":v(g.tire.angular_velocity),
		"world_life_clock":g.world.life_clock,"score":g.stage_score,"impact_count":g.impact_count,"fixed_hits":g.fixed_hit_count,"hits":g.career_hits.hits.duplicate(true),
		"audio_events":g.foley.audio_events,"state":g.state,"shots":g.shots,"run_id":g.run_id}
func body_clear(b:RigidBody3D)->bool:
	var cam:Camera3D=g.camera
	var ray:=PhysicsRayQueryParameters3D.create(cam.global_position,b.global_position,1|2|4|8)
	var hit:=cam.get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and hit.get("collider")==b
func saves()->Dictionary:
	var ret:Dictionary={}
	for p:String in ["user://descent_career_v2.cfg","user://descent_scores.cfg","user://tirechaos-settings.cfg"]:
		ret[p]=FileAccess.get_sha256(p) if FileAccess.file_exists(p) else "absent"
	return ret
func portable(value:Variant)->Variant:
	if value is Vector3:return v(value)
	if value is Dictionary:
		var result:Dictionary={}
		for k in value:result[k]=portable(value[k])
		return result
	if value is Array:
		var result:Array=[]
		for x in value:result.append(portable(x))
		return result
	return value
func pressure_snapshot()->Dictionary:
	var layer:DryTreadImpression=g.world.trail.dry_pressure
	return portable(layer.snapshot()) if is_instance_valid(layer) else {}
func actual_legacy_track()->Dictionary:
	var t:TireTrail=g.world.trail
	return {"run_count":t.run_count,"run_peak":t.run_peak,"total_count":t.count,"peak":t.peak,"previous_grounded":t.previous_grounded,"previous":v(t.previous) if t.previous.is_finite() else [],"previous_velocity":v(t.previous_velocity),"actual_legacy_batch_count":t.batches.size()}
func actual_tread_source_geometry(support:Dictionary)->Dictionary:
	# Independent genuine same-frame readback, not a call to candidate
	# observe_source. Raw actual contacts retained in the support row.
	var tf_source:Transform3D=g.tire.global_transform
	var spec:Dictionary=g.effective_spec()
	var result:Dictionary={"actual_body_transform":tf(tf_source),"actual_width_m":float(spec.width),"actual_radius_m":float(spec.radius),"actual_selected_tire":str(spec.id),"actual_look_index":CareerTireArt.LOOK_IDS.find(str(spec.id)),"actual_contact_centroid":[]}
	if support.eligible_source_indices.is_empty():return result
	var weighted:=Vector3.ZERO
	var sum_j:=0.
	for i in support.eligible_source_indices:
		var source:Dictionary=support.actual_finite_samples[i]
		var point:=Vector3(float(source.point[0]),float(source.point[1]),float(source.point[2]))
		var impulse:=float(source.actual_impulse_ns)
		weighted+=point*impulse;sum_j+=impulse
	var centroid:=weighted/sum_j
	var local:=tf_source.affine_inverse()*centroid
	var axle:=tf_source.basis.z.normalized()
	var middle:=centroid-axle*local.z
	middle.y=g.world.surface_fx_height(middle.x,middle.z)
	result["actual_contact_centroid"]=v(centroid)
	result["actual_contact_normal"]=v(g.world.normal_at(centroid.x,centroid.z))
	result["actual_local_contact"]=v(local)
	result["actual_tire_axis"]=v(axle)
	result["actual_centerline"]=v(middle)
	result["actual_centerline_surface"]=g.world.surface_kind(middle.x,middle.z)
	result["actual_centerline_in_lake"]=g.world.in_lake(middle.x,middle.z)
	return result
func actual_ground_observation()->Dictionary:
	var best:Dictionary={}
	for m in g.tire.surface_manifolds:
		if not is_instance_valid(m.collider) or m.collider!=g.world.surface or float(m.impulse)<=0. or not m.point.is_finite() or not m.velocity.is_finite():continue
		if best.is_empty() or float(m.impulse)>float(best.impulse):best=m
	var current:String=g.world.surface_kind(g.tire.global_position.x,g.tire.global_position.z)
	var stats:Dictionary=pressure_snapshot()
	if best.is_empty():return {"current_surface":current,"actual_terrain_positive":false,"actual_source":{},"stats":stats}
	var p:Vector3=best.point;var n:Vector3=g.world.normal_at(p.x,p.z);var velocity:Vector3=best.velocity
	var dt:=float(best.get("dt",0.))
	var impulse:=float(best.impulse)
	return {"current_surface":current,"actual_terrain_positive":true,"actual_source":{"position":v(p),"normal":v(n),"terrain_kind":g.world.surface_kind(p.x,p.z),"actual_impulse_ns":impulse,"actual_solver_dt":dt,"actual_load_ratio":impulse/maxf(.0001,g.tire.mass*9.82*dt),"actual_speed_mps":velocity.slide(n).length(),"actual_slip_mps":maxf(0.,float(best.slip)),"actual_mass_kg":g.tire.mass,"actual_width_m":float(g.effective_spec().width),"actual_radius_m":float(g.effective_spec().radius),"actual_wetness":0.0},"actual_ground_in_lake":g.world.in_lake(p.x,p.z),"actual_outside":g.world.outside_map(g.tire.global_position),"stats":stats}
func actual_all_ground_support()->Dictionary:
	# Separate read-only diagnostic: actual individual Jolt manifold source
	# entries, not the formal deformation patch clustering. Keep strongest
	# existing witness unchanged; sum only genuine same-world terrain,
	# dry DIRT point and source ground-facing contact below the tire.
	var samples:Array[Dictionary]=[]
	var eligible:Array[int]=[]
	var sum_j:=0.;var peak_j:=0.;var common_dt:=0.
	var center:Vector3=g.tire.global_position
	var actual_surface:Node=g.world.surface
	for i in g.tire.surface_manifolds.size():
		var m:Dictionary=g.tire.surface_manifolds[i]
		var col:Node=m.get("collider") as Node
		var point:Vector3=m.point;var velocity:Vector3=m.velocity
		var impulse:=float(m.impulse);var dt:=float(m.get("dt",0.))
		if not point.is_finite() or not velocity.is_finite() or not is_finite(impulse) or not is_finite(dt):continue
		var same:=is_instance_valid(col) and col==actual_surface
		var kind:String=g.world.surface_kind(point.x,point.z)
		var n:Vector3=g.world.normal_at(point.x,point.z)
		var below:float=(point-center).dot(n)
		var lake:bool=g.world.in_lake(point.x,point.z)
		var outside:bool=g.world.outside_map(center)
		var qualifies:=same and impulse>0. and dt>0. and kind=="DIRT" and not lake and not outside and n.is_finite() and n.length_squared()>=.9 and below<0.
		var sample:Dictionary={"source_index":i,"collider_id":str(col.get_instance_id()) if is_instance_valid(col) else "absent","actual_same_terrain":same,"point":v(point),"velocity":v(velocity),"normal":v(n),"point_below_center_m":below,"actual_impulse_ns":impulse,"actual_dt":dt,"actual_slip":float(m.slip),"actual_kind":kind,"actual_in_lake":lake,"actual_outside":outside,"eligible":qualifies}
		samples.append(sample)
		if qualifies:
			eligible.append(i);sum_j+=impulse;peak_j=maxf(peak_j,impulse)
			if common_dt==0.:common_dt=dt
	var mass:float=g.tire.mass
	return {"tick":int(g.tick),"actual_world_surface_id":str(actual_surface.get_instance_id()),"actual_tire_center":v(center),"actual_mass_kg":mass,"actual_surface_manifold_count":g.tire.surface_manifolds.size(),"actual_finite_samples":samples,"eligible_source_indices":eligible,"actual_dirt_support_sum_ns":sum_j,"actual_dirt_strongest_ns":peak_j,"actual_dt":common_dt,"actual_dirt_support_ratio":sum_j/maxf(.0001,mass*9.82*common_dt) if common_dt>0. else 0.}
func observe_solver_phase(label:String,priority:int)->void:
	# Two read-only probes bracket original source _physics_process. The
	# real TireDeformableBody integration counter identifies which exact
	# manifold generation was consumed; no time-shift assumption.
	if not phase_active or output==null or not output.is_open() or not is_instance_valid(g) or g.state!="RUNNING" or g.tick>STOP_TICK:return
	var ground:=actual_ground_observation()
	ground["tick"]=int(g.tick)
	var support:=actual_all_ground_support()
	record("dry_phase_"+label,{"game_tick":int(g.tick),"actual_engine_physics_frame":Engine.get_physics_frames(),"actual_manifold_generation":int(g.tire.fitting_contact_tick),"actual_tire_instance_id":str(g.tire.get_instance_id()),"actual_source_physics_priority":g.process_physics_priority,"observer_physics_priority":priority,"ground":ground,"support":support,"actual_tread_source_geometry":actual_tread_source_geometry(support),"actual_legacy_track":actual_legacy_track()},true)
func install_phase_probes()->void:
	phase_active=true
	var pre:=PhaseProbe.new();pre.name="ReadOnlyDrySolverBeforeGame";pre.process_physics_priority=-100
	pre.callback=observe_solver_phase.bind("before",pre.process_physics_priority)
	root.add_child(pre);phase_probes.append(pre)
	var post:=PhaseProbe.new();post.name="ReadOnlyDrySolverAfterGame";post.process_physics_priority=100
	post.callback=observe_solver_phase.bind("after",post.process_physics_priority)
	root.add_child(post);phase_probes.append(post)
func stop(code:int)->void:
	native_capture_active=false
	if RenderingServer.frame_post_draw.is_connected(capture_real_draw):RenderingServer.frame_post_draw.disconnect(capture_real_draw)
	# Final true bracket has already been recorded. Disable both callbacks
	# synchronously before closing the file, even though quit is deferred.
	phase_active=false
	for probe in phase_probes:
		if is_instance_valid(probe):
			probe.set_physics_process(false);probe.callback=Callable();probe.queue_free()
	phase_probes.clear()
	if is_instance_valid(g):g.trace.close()
	if output!=null:output.close();output=null
	print("FREE LEGAL DRY TREAD SOURCE checks=",checks," errors=",bad)
	call_deferred("quit",code if bad==0 else 1)
func mouse_button(b:Button,down:bool)->InputEventMouseButton:
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
	e.position=b.get_global_rect().get_center();e.global_position=e.position
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
	return e
func actual_map_receipt(panel:FreeExplorePanel)->Dictionary:
	var rect:=panel.confirm_button.get_global_rect()
	var visible_rect:=root.get_visible_rect()
	return {"panel_visible":panel.visible,"busy":panel.busy,"marker":[panel.map.selected.x,panel.map.selected.y],"spin":[panel.x_spin.value,panel.z_spin.value],"selected_tire":str(panel.tire_picker.get_item_metadata(panel.tire_picker.selected)),"actual_confirm_visible":panel.confirm_button.is_visible_in_tree(),"actual_confirm_disabled":panel.confirm_button.disabled,"confirm_rect":[rect.position.x,rect.position.y,rect.size.x,rect.size.y],"confirm_center":[rect.get_center().x,rect.get_center().y],"confirm_center_in_root":visible_rect.has_point(rect.get_center()),"actual_ui_status":panel.status.text}
func free_camera_view()->Dictionary:
	var spec:Dictionary=g.effective_spec()
	var f:=Fit.projected(g.camera,g.tire.global_position,g.tire.global_basis,float(spec.radius),float(spec.width))
	var bounds:Rect2=f.bounds
	return {"camera_current":root.get_camera_3d()==g.camera,"camera":tf(g.camera.global_transform),"manual":g.camera.manual,"shot":g.camera.shot,"fov":g.camera.fov,"lens":g.camera.lens_snapshot(),"tire_bounds":[bounds.position.x,bounds.position.y,bounds.end.x,bounds.end.y],"tire_whole":f.full,"tire_line_clear":body_clear(g.tire)}
func native_quality()->Dictionary:
	var image_texture:Texture2D=root.get_texture()
	return {"display":DisplayServer.get_name(),"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"vendor":RenderingServer.get_video_adapter_vendor(),"root_taa":root.use_taa,"root_msaa":int(root.msaa_3d),"root_scale":root.scaling_3d_scale,"root_ssaa":int(root.screen_space_aa),"root_texture_metadata_size":[image_texture.get_width(),image_texture.get_height()],"root_window_size":[root.size.x,root.size.y],"logical_size":[root.get_visible_rect().size.x,root.get_visible_rect().size.y],"content_scale_size":[root.content_scale_size.x,root.content_scale_size.y],"content_scale_mode":int(root.content_scale_mode),"content_scale_aspect":int(root.content_scale_aspect),"content_scale_factor":root.content_scale_factor,"physical_light_units":ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units")}
func native_quality_valid()->bool:
	var q:=native_quality()
	return q.renderer=="forward_plus" and q.driver=="vulkan" and q.root_taa and q.root_msaa==1 and is_equal_approx(q.root_scale,1.) and root.size==Vector2i(960,540) and root.get_visible_rect().size.is_equal_approx(Vector2(1600,900)) and root.content_scale_size==Vector2i(1600,900) and root.content_scale_mode==Window.CONTENT_SCALE_MODE_CANVAS_ITEMS and is_equal_approx(root.content_scale_factor,1.) and q.physical_light_units
func actual_native_dust()->Dictionary:
	var dust:CPUParticles3D=g.terrain_fx.dust
	var m:ShaderMaterial=g.terrain_fx.dust_material
	var quad:QuadMesh=dust.mesh as QuadMesh
	var c:Color=m.get_shader_parameter("tint")
	return {"actual_emitting":dust.emitting,"actual_amount":dust.amount,"lifetime":dust.lifetime,"actual_quad_m":[quad.size.x,quad.size.y],"actual_shader":m.shader.resource_path,"actual_tint":[c.r,c.g,c.b,c.a],"actual_material_bound":quad.material==m,"actual_shadow_off":dust.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"actual_contact_frames":g.terrain_fx.dust_contact_frames}
func actual_texture(t:Texture2D)->Dictionary:
	return {"path":t.resource_path,"source_sha256":FileAccess.get_sha256(t.resource_path),"size":[t.get_width(),t.get_height()]} if is_instance_valid(t) else {}
func actual_mesh_tail(node:MeshInstance3D,tail_count:int)->Dictionary:
	if not is_instance_valid(node) or not node.mesh is ArrayMesh:return {}
	var mesh:ArrayMesh=node.mesh as ArrayMesh
	var arr:Array=mesh.surface_get_arrays(0)
	var pos:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
	var norm:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
	var tex:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV]
	var col:PackedColorArray=arr[Mesh.ARRAY_COLOR]
	var ix:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
	var secondary:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV2] if arr[Mesh.ARRAY_TEX_UV2]!=null else PackedVector2Array()
	var tan:PackedFloat32Array=arr[Mesh.ARRAY_TANGENT] if arr[Mesh.ARRAY_TANGENT]!=null else PackedFloat32Array()
	var tail:Array=[]
	var logical:=root.get_visible_rect().size
	var scale:=Vector2(960.,540.)/logical
	for k in range(maxi(0,pos.size()-tail_count),pos.size()):
		var p:=node.to_global(pos[k])
		var uv_row:=tex[k]
		var c:=col[k]
		var front:bool=not g.camera.is_position_behind(p)
		var projected:Vector2=g.camera.unproject_position(p)*scale if front else Vector2.ZERO
		tail.append({"actual_world_vertex":v(p),"actual_normal":v(norm[k]),"actual_uv":[uv_row.x,uv_row.y],"actual_uv2":[secondary[k].x,secondary[k].y] if secondary.size()==pos.size() else [],"actual_color":[c.r,c.g,c.b,c.a],"actual_front":front,"actual_projected_px":[projected.x,projected.y] if front else [],"actual_within_png":front and projected.x>=0. and projected.y>=0. and projected.x<960. and projected.y<540.,"actual_tangent":[tan[k*4],tan[k*4+1],tan[k*4+2],tan[k*4+3]] if tan.size()==pos.size()*4 else []})
	return {"actual_vertex_count":pos.size(),"actual_normal_count":norm.size(),"actual_uv_count":tex.size(),"actual_uv2_count":secondary.size(),"actual_tangent_float_count":tan.size(),"actual_color_count":col.size(),"actual_index_count":ix.size(),"actual_shadow_off":node.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"actual_tail":tail}
func actual_native_legacy_strip()->Dictionary:
	var trail:TireTrail=g.world.trail
	return {"actual_material":trail.material.shader.resource_path,"actual_batch_count":trail.batches.size(),"actual_legacy_run_count":trail.run_count,"actual_legacy_run_peak":trail.run_peak,"actual_latest_strip":actual_mesh_tail(trail.batches.back(),10) if not trail.batches.is_empty() else {}}
func actual_native_tread()->Dictionary:
	var layer:DryTreadImpression=g.world.trail.dry_pressure
	if not is_instance_valid(layer):return {}
	var m:ShaderMaterial=layer.material
	var t:Texture2D=m.get_shader_parameter("tread_atlas")
	var soil:Texture2D=m.get_shader_parameter("soil_color")
	var normal:Texture2D=m.get_shader_parameter("soil_normal")
	var rough:Texture2D=m.get_shader_parameter("soil_roughness")
	return {"actual_shader":m.shader.resource_path,"actual_material_bound":layer.marks.is_empty() or layer.marks.back().material_override==m,"actual_tread_atlas":actual_texture(t),"actual_soil_color":actual_texture(soil),"actual_soil_normal":actual_texture(normal),"actual_soil_roughness":actual_texture(rough),"actual_batch_count":layer.marks.size(),"actual_latest_strip":actual_mesh_tail(layer.marks.back(),14) if not layer.marks.is_empty() else {},"actual_source":pressure_snapshot()}
func capture_real_draw()->void:
	if not native_capture_active or not is_instance_valid(g) or g.state!="RUNNING" or g.tick not in DRY_VIEW_TICKS or native_frames.has(g.tick):return
	var tick:int=g.tick
	var frame:Image=root.get_texture().get_image()
	var rs_tex:RID=RenderingServer.viewport_get_texture(root.get_viewport_rid())
	var rs_image:Image=RenderingServer.texture_2d_get(rs_tex) if rs_tex.is_valid() else null
	var same_readback:=rs_image!=null and frame!=null and rs_image.get_size()==frame.get_size() and rs_image.get_format()==frame.get_format() and rs_image.get_data()==frame.get_data()
	var file_name:="native-%03d.png"%tick
	var q:=native_quality()
	var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var tris:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var ok:=frame!=null and not frame.is_empty() and frame.get_size()==Vector2i(960,540) and same_readback and native_quality_valid() and draws>0 and tris>0
	if ok:ok=frame.save_png(out.path_join(file_name))==OK
	check(ok,"actual rendered native root PNG tick "+str(tick))
	if not ok:return
	native_frames[tick]=true
	record("native_draw",{"tick":tick,"actual_engine_drawn_frame":Engine.get_frames_drawn(),"actual_process_frame":Engine.get_process_frames(),"actual_engine_physics_frame":Engine.get_physics_frames(),"quality":q,"actual_draw_calls":draws,"actual_primitives":tris,"raw_png":file_name,"actual_png_sha256":FileAccess.get_sha256(out.path_join(file_name)),"actual_size":[frame.get_width(),frame.get_height()],"actual_image_format":int(frame.get_format()),"actual_rs_texture_valid":rs_tex.is_valid(),"actual_rs_image_size":[rs_image.get_width(),rs_image.get_height()],"actual_rs_image_format":int(rs_image.get_format()),"actual_rs_readback_equals_root":same_readback,"physical":body_row(),"camera":free_camera_view(),"actual_fine_dust":actual_native_dust(),"native_tread":actual_native_tread(),"actual_legacy_strip":actual_native_legacy_strip(),"actual_ground":actual_ground_observation()},true)
func run()->void:
	var revision:="";var trace_path:=""
	var args:=OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--review-revision="):revision=a.trim_prefix("--review-revision=")
		if a.begins_with("--review-arm="):arm=a.trim_prefix("--review-arm=")
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		if a.begins_with("--trace="):trace_path=a.trim_prefix("--trace=")
	headless=DisplayServer.get_name()=="headless"
	var allowed:PackedStringArray=["--v04-world-preview","--review-native-stills"]
	if arm!="stock":allowed.append("--dry-tread-impression")
	if arm=="negative":allowed.append("--no-dry-tread-impression")
	var bare:PackedStringArray=[]
	for a in args:
		if not a.contains("="):bare.append(a)
	bare.sort();allowed.sort()
	if revision!=REVISION or arm not in ["stock","pressure","negative"] or out.is_empty() or trace_path!=out.path_join("runtime.jsonl") or DirAccess.dir_exists_absolute(out) or headless or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan" or Engine.physics_ticks_per_second!=120 or bare!=allowed or args.size()!=allowed.size()+5 or "--trace-stride=1" not in args:quit(2);return
	if DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	output=FileAccess.open(out.path_join("observations.jsonl"),FileAccess.WRITE)
	if output==null:quit(2);return
	var expected:=arm=="pressure"
	var setup:Dictionary={"arm":arm,"runtime_revision":REVISION,"engine":Engine.get_version_info(),"headless":false,"actual_native_quality":native_quality(),"dry_grit":DrySoilGrit.active(),"dry_pressure":DryTreadImpression.active(),"scope":ImpactContactAtlas.scoped_impact_only_active(),"dust":ExperimentalFeatures.runtime_requested(&"impact_textured_dust"),"shared_surface":SurfaceParticleAtlas.enabled(),"shared_shards":MaterialShardFX.enabled(),"shared_atlas":ImpactContactAtlas.enabled(),"save_before":saves()}
	record("setup",setup,true)
	check(setup.dry_pressure==expected and not setup.dry_grit and not setup.scope and not setup.dust and not setup.shared_surface and not setup.shared_shards and not setup.shared_atlas,"actual independent dry pressure source arms")
	if bad:stop(2);return
	g=load("res://scenes/descent_explore.tscn").instantiate();root.add_child(g)
	for i in 6:await physics_frame
	var panel:FreeExplorePanel=g.exploration_panel
	check(g.state=="READY" and g.exploration_mode and g.career.exploring() and g.career.read_only and g.career.selected_id=="child_bike" and is_equal_approx(g.tire.mass,.36),"actual recordless public Free Exploration fresh child tire")
	check(g.world.regional_profile is IrishRegionalTerrain and not g.world.regional_profile is IrishMappedTerrain and Array(WorldPreviewProfile.selected())==FLAGS,"actual same authored Irish and official19 flags")
	check(g.trace.file!=null and g.trace.path==trace_path and is_instance_valid(panel) and panel.visible and not panel.busy,"actual open public Atlas UI and source trace")
	if bad:stop(4);return
	# Existing public UI SpinBoxes update actual marker and validate normal
	# source map status. Source button receives real GUI mouse press/release;
	# never call explore_place directly or emit its signal to force placement.
	panel.x_spin.value=POINT.x;panel.z_spin.value=POINT.y
	panel.shell_scroll.ensure_control_visible(panel.confirm_button)
	for i in 3:await process_frame
	var receipt:=actual_map_receipt(panel)
	receipt["initial_pose"]=tf(g.tire.global_transform)
	receipt["source_selected_surface"]=g.world.surface_kind(POINT.x,POINT.y)
	receipt["source_ground_height"]=FreeExplorePlacement.ground(g.world,POINT)
	record("map_ui_before",receipt,true)
	check(receipt.marker==[POINT.x,POINT.y] and receipt.spin==receipt.marker and receipt.selected_tire=="child_bike" and receipt.source_selected_surface=="DIRT" and receipt.actual_confirm_visible and not receipt.actual_confirm_disabled and receipt.confirm_center_in_root,"actual live map UI marker/coordinate/child choice/valid DIRT confirm")
	if bad:stop(4);return
	panel.confirm_button.pressed.connect(func():confirm_presses+=1)
	root.push_input(mouse_button(panel.confirm_button,true),true)
	root.push_input(mouse_button(panel.confirm_button,false),true)
	check(confirm_presses==1 and panel.busy,"actual one source GUI confirmation press and asynchronous ground validation")
	if bad:stop(4);return
	for i in 120:
		if not panel.busy:break
		await physics_frame
	check(not panel.visible and not panel.busy and g.state=="READY" and g.exploration_origin==POINT and g.career.selected_id=="child_bike" and is_equal_approx(g.tire.mass,.36),"actual legal UI source confirmed physical seat and closed map")
	if bad:stop(4);return
	var physical_point:Vector3=g.tire.global_position
	check(Vector2(physical_point.x,physical_point.z)==POINT and g.tire.freeze and is_equal_approx(g.tire.linear_velocity.length(),0.) and g.world.surface_kind(physical_point.x,physical_point.z)=="DIRT","actual unlaunched legal placed tire readback on DIRT")
	var ray:=PhysicsRayQueryParameters3D.create(Vector3(POINT.x,receipt.source_ground_height+80.,POINT.y),Vector3(POINT.x,receipt.source_ground_height-80.,POINT.y),1)
	var hit:Dictionary=g.world.get_world_3d().direct_space_state.intersect_ray(ray)
	check(not hit.is_empty() and hit.get("collider")==g.world.surface and hit.normal.y>=FreeExplorePlacement.MIN_NORMAL_Y,"actual resident source ground collider/normal at confirmed point")
	record("placement",{"public_ui_confirm_count":confirm_presses,"actual_pose":tf(g.tire.global_transform),"actual_source_seat":v(g.exploration_seat),"actual_ground":v(hit.position) if not hit.is_empty() else [],"actual_ground_normal":v(hit.normal) if not hit.is_empty() else [],"actual_source_same_terrain":not hit.is_empty() and hit.get("collider")==g.world.surface,"actual_source_recordless":g.career.read_only},true)
	if bad:stop(4);return
	g.aim_slider.value=0.;g.power_slider.value=g.power_slider.max_value
	var before_pose:=tf(g.tire.global_transform)
	record("launch_ready",{"actual_pose":before_pose,"aim":g.aim_slider.value,"power":g.power_slider.value,"actual_origin":[g.exploration_origin.x,g.exploration_origin.y],"recordless":g.career.read_only},true)
	check(not g._radial_launch() and g.power_slider.value==13. and g.aim_slider.value==0. and g.stage_score==0 and g.career_hits.hits.is_empty(),"actual legal ordinary launch UI after map placement")
	if bad:stop(4);return
	launch_frame=Engine.get_physics_frames()
	root.push_input(key(true),true);root.push_input(key(false),true)
	check(g.state=="RUNNING" and not g.tire.freeze and g.tick==0 and tf(g.tire.global_transform)==before_pose and is_equal_approx(g.tire.linear_velocity.length(),13.),"actual single Space ordinary launch at confirmed source pose, no staged speed")
	record("launch",body_row(),true)
	if bad:stop(4);return
	install_phase_probes()
	record("native_quality_after_launch",native_quality(),true)
	check(native_quality_valid(),"actual root window and authored logical native quality unchanged, 960x540 Forward+ TAA/MSAA2; actual raster verified separately at draw")
	if bad:stop(4);return
	native_capture_active=true
	RenderingServer.frame_post_draw.connect(capture_real_draw)
	last_tick=0
	for i in STOP_TICK+4:
		await physics_frame
		if g.tick!=last_tick:
			check(g.tick==last_tick+1,"actual consecutive source solver tick "+str(g.tick));last_tick=g.tick
			var row:=body_row()
			record("tick",row,true)
			if g.tick in DRY_VIEW_TICKS:record("dry_view",{"tick":int(g.tick),"physical":row,"camera":free_camera_view(),"actual_ground":actual_ground_observation()},true)
		if g.state!="RUNNING" or g.tick>=STOP_TICK:break
	if not native_frames.has(STOP_TICK):await RenderingServer.frame_post_draw
	check(native_frames.size()==DRY_VIEW_TICKS.size(),"actual seven real frame_post_draw windows")
	check(g.tick==STOP_TICK and g.state=="RUNNING" and g.career.read_only and g.career_hits.hits.is_empty() and g.stage_score==0 and Engine.time_scale==1. and g.total_path>2. and saves()==setup.save_before,"actual bounded free dry rolling without target collision, save write or time change")
	var final:Dictionary=pressure_snapshot()
	if expected:
		check(not final.is_empty() and final.actual_source_ticks==28 and final.actual_high_ticks==9 and final.actual_episodes==2 and final.actual_run_stamps==26 and final.actual_max_width_m<=.05501 and final.actual_min_width_m>0. and final.actual_peak_pressure_fraction>.95 and not final.terrain_displaced and final.physical_colliders==0,"actual genuine early DIRT pressure source, width, episode and persistent imprint")
	else:check(final.is_empty(),"actual default/explicit negative no pressure imprint")
	record("result",{"checks":checks,"failures":bad,"last":body_row(),"save_after":saves(),"final_dry_pressure":final,"art_accepted":false},true)
	stop(int(bad>0))
