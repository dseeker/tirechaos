extends SceneTree
## Actual native Forward+ diagnostic. In inspection mode three parked real
## scene views, no physics manipulation; separate legal 120-tick launch mode.
const H=preload("res://scripts/dolomite_geographic_horizon.gd")
const CAPTURE_FRAMES:=32
var g:Node3D
var cam:Camera3D
var stream:RegionalTerrainStream
var profile:DolomiteSurveyTerrain
var horizon:DolomiteGeographicHorizon
var out:=""
var arm:=""
var route_only:=false
var requested_gpu:=-1
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame;await process_frame
func hide_canvas(node:Node)->void:
	if node is CanvasLayer:node.visible=false
	for c in node.get_children():hide_canvas(c)
func sha(v:Variant)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(var_to_bytes(v));return h.finish().hex_encode()
func write_report(path:String,row:Dictionary)->void:
	var f:=FileAccess.open(out.path_join(path),FileAccess.WRITE);assert(f!=null);f.store_string(JSON.stringify(row,"\t")+"\n");f.close()
func pose(n:Node3D)->Array:
	var t:=n.global_transform
	return [LabTrace.vec(t.origin),LabTrace.vec(t.basis.x),LabTrace.vec(t.basis.y),LabTrace.vec(t.basis.z)]
func horizon_meshes()->Dictionary:
	var rows:Dictionary={};var total:=0
	var needle:=Vector2i(4100,5500);var needle_value:Variant=null
	for c in stream.get_children():
		if not c is MeshInstance3D or not String(c.name).begins_with("GeographicHorizon"):continue
		var m:=c as MeshInstance3D
		assert(m.mesh is ArrayMesh and m.mesh.get_surface_count()==1 and m.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		assert(m.get_child_count()==0 and m.material_override!=null)
		var a:Array=m.mesh.surface_get_arrays(0);var vv:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var nn:PackedVector3Array=a[Mesh.ARRAY_NORMAL];var ii:PackedInt32Array=a[Mesh.ARRAY_INDEX]
		var count:=int(ii.size()/3);total+=count
		var area:=0.0;var min_area:=INF
		for i in range(0,ii.size(),3):
			var p:=vv[ii[i]];var q:=vv[ii[i+1]];var r:=vv[ii[i+2]]
			var v:=Vector2(q.x-p.x,q.z-p.z).cross(Vector2(r.x-p.x,r.z-p.z))*.5
			min_area=minf(min_area,v);area+=v
		assert(min_area>0.0 and vv.size()==nn.size())
		rows[String(m.name)]={"triangle_count":count,"vertices":vv.size(),"arrays_sha256":sha(a),"area_xz":area,"min_triangle_area_xz":min_area,"transform":pose(m),"material_shader":(m.material_override as ShaderMaterial).shader.resource_path,"cast_shadow":m.cast_shadow}
		if String(m.name).begins_with("GeographicHorizonLOD_0_"):
			for i in vv.size():
				var p:=vv[i]
				if p.x==needle.x and p.z==needle.y:
					var v:= [p.y,LabTrace.vec(nn[i])]
					assert(needle_value==null or needle_value==v);needle_value=v
	assert(rows.size()==32 and total==(854200 if arm=="positive" else 502280))
	assert((needle_value!=null)==(arm=="positive"))
	if needle_value!=null:assert(absf(float(needle_value[0])-1670.0)<.002)
	return {"rows":rows,"triangles":total,"actual_source_post_xz":[needle.x,needle.y],"actual_source_post_vertex":needle_value,"actual_registered_source_world_y":horizon.height(Vector2(needle)),"actual_render_meshes_only":true}
func physical_shapes()->Dictionary:
	var rows:Array=[]
	var keys:Array=stream.fine.keys();keys.sort_custom(func(a,b):return a.x<b.x or (a.x==b.x and a.y<b.y))
	for k in keys:
		var s:CollisionShape3D=stream.fine[k].shape
		assert(s.shape is HeightMapShape3D and s.get_parent()==stream.collider and not s.disabled)
		var h:=s.shape as HeightMapShape3D
		rows.append([[k.x,k.y],pose(s),h.map_width,h.map_depth,sha(h.map_data)])
	return {"fine_count":rows.size(),"fine_source_shapes":rows,"shape_sha256":sha(rows),"actual_playable_bounds":stream.snapshot().physical_bounds,"actual_collider_layer":stream.collider.collision_layer,"actual_collider_mask":stream.collider.collision_mask,"actual_collision_grid_m":profile.fine_spacing_m}
func targets()->Dictionary:
	var rows:Array=[]
	for n in g.world.targets.get_children():
		if n is DescentTarget:
			var t:=n as DescentTarget
			rows.append([t.target_id,t.kind,LabTrace.vec(t.global_position),LabTrace.vec(t.graze_origin),t.career_light_mass,t.prop_catalog_id,t.prop_mass,t.collision_layer,t.collision_mask,t.broken])
	rows.sort_custom(func(a,b):return String(a[0])<String(b[0]))
	assert(rows.size()>0)
	return {"count":rows.size(),"sha256":sha(rows)}
func tire_row()->Dictionary:
	return {"position":LabTrace.vec(g.tire.global_position),"linear_velocity":LabTrace.vec(g.tire.linear_velocity),"angular_velocity":LabTrace.vec(g.tire.angular_velocity),"pose":pose(g.tire),"score":g.stage_score,"distance":g.total_path,"hits":g.career_hits.hits.keys(),"state":g.state,"shots":g.shots}
func source_los(eye:Vector3,target:Vector3)->Dictionary:
	# Analytic current source height query only, not raster visibility or
	# segmentation. Existing surveyed apron, exterior source and datum seam.
	var max_margin:=-INF;var max_at:=0.0
	var steps:=maxi(2,ceili(eye.distance_to(target)/10.0))
	for i in range(1,steps):
		var t:=float(i)/steps;var p:=eye.lerp(target,t)
		var d:=horizon.height(Vector2(p.x,p.z))-p.y
		if d>max_margin:max_margin=d;max_at=t
	return {"samples":steps-1,"max_source_above_sightline_m":max_margin,"fraction_along":max_at,"approximate_source_occluded":max_margin>1.0,"raster_visibility_claim":false}
func capture(label:String,source_point:Vector3,aim:Vector3=Vector3.INF,eye:Vector3=Vector3.INF,fov:float=0.0)->Dictionary:
	if eye.is_finite():cam.global_position=eye;cam.look_at(aim);cam.fov=fov
	var h=g.world.regional_upland_landscape
	if h!=null and is_instance_valid(h.get("dense_forest")):h.dense_forest.sync_view(cam.global_position,g.tire.global_position,true)
	RenderingServer.render_loop_enabled=true
	for i in CAPTURE_FRAMES:await process_frame;await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image();assert(image!=null and not image.is_empty() and image.get_size()==Vector2i(960,540))
	var path:=out.path_join(label+".png");assert(image.save_png(path)==OK)
	var logical:=root.get_visible_rect();assert(logical.size==Vector2(1600,900))
	var proj:=cam.unproject_position(source_point);var pixel:Variant=null;var projection_xy:Variant=null
	if proj.is_finite():projection_xy=[proj.x,proj.y]
	var frustum:=cam.is_position_in_frustum(source_point)
	if proj.is_finite() and frustum and not cam.is_position_behind(source_point):
		var uv:=(proj-logical.position)/logical.size
		var pp:=Vector2i(roundi(uv.x*960.),roundi(uv.y*540.))
		if pp.x>=0 and pp.x<960 and pp.y>=0 and pp.y<540:pixel=[pp.x,pp.y]
	var physical:Dictionary={}
	if cam.attributes is CameraAttributesPhysical:
		var attr:=cam.attributes as CameraAttributesPhysical;physical={"actual_focal_mm":attr.frustum_focal_length,"actual_focus_m":attr.frustum_focus_distance,"actual_aperture":attr.exposure_aperture,"actual_iso":attr.exposure_sensitivity,"actual_shutter_inverse_s":attr.exposure_shutter_speed}
	var row:={"name":label,"camera":pose(cam),"actual_projection_sha256":sha(cam.get_camera_projection()),"actual_physical_camera_attributes":physical,"fov":cam.fov,"near":cam.near,"far":cam.far,"logical":[logical.size.x,logical.size.y],"framebuffer":[960,540],"actual_source_point":LabTrace.vec(source_point),"projected_source_logical":projection_xy,"source_in_frustum":frustum,"projected_source_pixel":pixel,"source_line_of_sight":source_los(cam.global_position,source_point),"sha256":FileAccess.get_sha256(path),"draw_frames":CAPTURE_FRAMES}
	write_report(label+".json",row)
	RenderingServer.render_loop_enabled=false
	return row
func run()->void:
	var args:=OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		elif a.begins_with("--horizon-arm="):arm=a.trim_prefix("--horizon-arm=")
		elif a.begins_with("--selected-cpu-index="):requested_gpu=a.trim_prefix("--selected-cpu-index=").to_int()
		elif a=="--horizon-legal-route-only":route_only=true
	if out.is_empty() or arm not in ["stock","positive","negative"] or requested_gpu<0 or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan" or RenderingServer.get_rendering_device()==null or OS.has_feature("web") or OS.has_feature("mobile"):quit(2);return
	assert(WorldPreviewProfile.dolomite_geographic_active())
	assert((H.NEAR_POSTS_FLAG in args)==(arm!="stock") and (H.NEAR_POSTS_NEGATIVE in args)==(arm=="negative") and H.native_near_spacing()==(20. if arm=="positive" else 40.))
	DirAccess.make_dir_recursive_absolute(out);seed(9127)
	RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(4)
	# Exact prior fixture eligibility only, no tire or physical/score injection.
	for i in 2:g.career.progress.clean_stars[i]=2;g.career.progress.clean_scores[i]=10000
	assert(g._career_set_stage(2,0));await ticks(5)
	stream=g.world.regional_stream;cam=g.camera;profile=g.world.regional_profile as DolomiteSurveyTerrain
	assert(stream!=null and cam!=null and profile!=null and profile.loaded and g.state=="READY" and g.tire.freeze and cam.far>=64000.)
	horizon=DolomiteGeographicHorizon.new();assert(horizon.configure(profile))
	var metrics:Dictionary=stream.geographic_horizon_metrics
	assert(metrics.mesh_count==32 and metrics.triangles==(854200 if arm=="positive" else 502280) and metrics.has("actual_render_only_near_source_post_spacing_m")== (arm=="positive"))
	var initial_geo:=horizon_meshes();var initial_shapes:=physical_shapes();var initial_targets:=targets()
	var before_save:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	var common:={"actual_renderer":RenderingServer.get_current_rendering_method(),"actual_render_driver":RenderingServer.get_current_rendering_driver_name(),"actual_adapter":RenderingServer.get_video_adapter_name(),"requested_cpu_index":requested_gpu,"arm":arm,"route_only":route_only,"actual_horizon_metrics":metrics,"actual_horizon_meshes":initial_geo,"actual_initial_playable_shapes":initial_shapes,"actual_initial_targets":initial_targets,"actual_profile_source":profile.field.snapshot(),"actual_initial_terrain_profile":profile.survey_snapshot(),"actual_initial_tire":tire_row(),"saved_before":before_save}
	write_report("initial.json",common)
	if route_only:
		# Same source natural setup and public launch as registered named route;
		# explicit fixed prefix only, no natural terminal/score success claim.
		g._select_tire(3);g.slow_enabled=false;g.aim_slider.value=0.;g.power_slider.value=g.power_slider.max_value
		await physics_frame
		var launch_input:={"aim":g.aim_slider.value,"power":g.power_slider.value,"tire":g.career.selected_id}
		g.launch();assert(g.state=="RUNNING" and not g.tire.freeze)
		var rows:Array=[]
		for i in 120:
			await physics_frame;rows.append(tire_row())
		assert(rows.size()==120 and g.state=="RUNNING" and g.total_path>0.)
		var after:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
		assert(after==before_save)
		write_report("report.json",{"arm":arm,"actual_native_context":true,"route_only":true,"launch_input":launch_input,"actual_body_rows":rows,"actual_body_rows_sha256":sha(rows),"actual_final_shapes":physical_shapes(),"saved_after":after,"natural_terminal_claim":false,"actual_source_mesh_geometry_changes_only":true})
	else:
		g.set_process(false);g.set_physics_process(false);cam.set_process(false);cam.set_physics_process(false);stream.set_process(false);g.process_mode=Node.PROCESS_MODE_DISABLED;cam.make_current();hide_canvas(root)
		var p:=Vector2(4100,5500);var target:=Vector3(p.x,horizon.height(p),p.y)
		var rows:Array=[]
		rows.append(await capture("01-actual-ready",target))
		var e:=Vector3(-12.,profile.height(-12.,0.)+5.,0.);var angle:=deg_to_rad(135.);var dir:=Vector3(sin(angle),-.035,-cos(angle)).normalized()
		rows.append(await capture("02-summit-southeast-135",target,e+dir*1000.,e,55.))
		# Predeclared actual source exterior inspection camera from existing
		# measured apron, not a fictional photo or gameplay camera.
		var q:=Vector2(3000,4000);var eye:=Vector3(q.x,horizon.height(q)+40.,q.y)
		rows.append(await capture("03-source-maximum-post-inspection",target,target,eye,40.))
		var after:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
		assert(rows.size()==3 and g.tire.freeze and g.state=="READY" and before_save==after and initial_shapes==physical_shapes() and initial_targets==targets())
		write_report("report.json",{"arm":arm,"actual_native_context":true,"route_only":false,"actual_frames":rows,"actual_parked_tire":tire_row(),"actual_final_shapes":physical_shapes(),"saved_after":after,"no_launch_or_score":true,"actual_source_mesh_geometry_changes_only":true,"art_acceptance":false})
	g.queue_free();await process_frame;RenderingServer.render_loop_enabled=true;await RenderingServer.frame_post_draw;quit(0)
