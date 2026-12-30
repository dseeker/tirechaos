extends SceneTree
# Original real user routes only: genuine Free Atlas child/giant and original
# natural Career child impact. Native/headless distinction is strict.
const FLAGS:=["--irish-scale","--highland-scale","--regional-landcover-art","--regional-horizon-art","--highland-light-normal-field","--regional-ground-ecology","--regional-woodland-groves","--dolomite-strata","--caldera-eroded","--caldera-lithofacies","--caldera-expedition-targets","--caldera-lava-art","--caldera-lava-art-refined","--true-scale-swiss","--swiss-survey-detail","--swiss-village-realist","--swiss-surveyed-skyline","--swiss-exterior-dtm","--true-scale-everest"]
const Fit=preload("res://scripts/impact_framing.gd")
const POINT:=Vector2(6.,5.)
const SITE:="B0-SITE-88"
const SAMPLE_FREE:=[16,24,32,40,48,56,64,96,128,160,180,210,240]
const SAMPLE_IMPACT:=[526,534,542,546,550,558,566,574,590,606,622,650]
var g:Node3D
var target:DescentTarget
var target_shape:Dictionary={}
var route:="child-occlusion"
var arm:="stock"
var out:=""
var before_save:Dictionary={}
var initial:Dictionary={}
var frames:Array[Dictionary]=[]
var errors:Array[String]=[]
var confirm_presses:=0
var rest_vertices:=PackedVector3Array()
func _initialize()->void:call_deferred("run")
func need(ok:bool,label:String)->bool:
	if not ok:errors.append(label);printerr("FAIL "+label)
	else:print("PASS "+label)
	return ok
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func tf(t:Transform3D)->Dictionary:return {"origin":vec(t.origin),"basis":[vec(t.basis.x),vec(t.basis.y),vec(t.basis.z)]}
func saves()->Dictionary:
	var ret:Dictionary={}
	for p:String in ["user://descent_career_v2.cfg","user://descent_scores.cfg","user://tirechaos-settings.cfg"]:
		ret[p]=FileAccess.get_sha256(p) if FileAccess.file_exists(p) else "absent"
	return ret
func tap_space()->void:
	for down:bool in [true,false]:
		var e:=InputEventKey.new();e.pressed=down;e.keycode=KEY_SPACE;e.physical_keycode=KEY_SPACE;root.push_input(e,true)
func mouse_button(b:Button,down:bool)->InputEventMouseButton:
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
	e.position=b.get_global_rect().get_center();e.global_position=e.position
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
	return e
func body(b:RigidBody3D)->Dictionary:
	return {"pose":tf(b.global_transform),"velocity":vec(b.linear_velocity),"spin":vec(b.angular_velocity),"mass":b.mass,"frozen":b.freeze}
func physical()->Dictionary:
	var debris:Array[Dictionary]=[]
	for p in g.world.debris.get_children():
		if p is RigidBody3D:debris.append({"name":str(p.name),"body":body(p)})
	debris.sort_custom(func(a:Dictionary,b:Dictionary):return a.name<b.name)
	var actual_target:Dictionary={}
	if is_instance_valid(target):
		actual_target={"id":target.target_id,"broken":target.broken,"pose":tf(target.global_transform),"body":body(target.light_body) if is_instance_valid(target.light_body) else {}}
	return {"tick":int(g.tick),"actual_physics_frame":Engine.get_physics_frames(),"actual_process_frame":Engine.get_process_frames(),"time":g.time,"time_scale":Engine.time_scale,"paused":paused,"distance":g.distance,"path":g.total_path,"tire":body(g.tire),"world_life_clock":g.world.life_clock,"score":g.stage_score,"impact_count":g.impact_count,"fixed_hits":g.fixed_hit_count,"hits":g.career_hits.hits.duplicate(true),"audio_events":g.foley.audio_events,"state":g.state,"shots":g.shots,"run_id":g.run_id,"actual_target":actual_target,"actual_debris":debris,"deformation":{"count":g.tire.deformation.contact_count,"impulse":g.tire.deformation.normal_impulse,"peak_squash":g.tire.deformation.peak_squash,"peak_stretch":g.tire.deformation.peak_stretch,"updates":g.tire.deformation.update_count}}
func mesh_source()->bool:
	var mesh:Mesh=g.tire_visual.mesh
	if mesh==null:return false
	for i in mesh.get_surface_count():
		var a:=mesh.surface_get_arrays(i)
		var verts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		rest_vertices.append_array(verts)
	return rest_vertices.size()>1000
func rest_projection(cam:Camera3D)->Dictionary:
	# Exact actual live source mesh rest vertices transformed by the real
	# moving tire pose. This is NOT a native GPU deformed shader/raster read.
	var viewport:=cam.get_viewport().get_visible_rect().size
	var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF);var outside:=0;var near:=0
	for local in rest_vertices:
		var p:Vector3=g.tire_visual.global_transform*local
		if -cam.to_local(p).z<=cam.near:near+=1;continue
		var uv:=cam.unproject_position(p)/viewport
		if not uv.is_finite():near+=1;continue
		lo=lo.min(uv);hi=hi.max(uv)
		if uv.x<0. or uv.x>1. or uv.y<0. or uv.y>1.:outside+=1
	return {"source_vertex_count":rest_vertices.size(),"actual_rest_outside_vertices":outside,"actual_rest_near_vertices":near,"bounds":[lo.x,lo.y,hi.x,hi.y],"actual_rest_only":true}
func observed_sight(cam:Camera3D,p:Vector3,radius:float,eye:Vector3)->Dictionary:
	var origin:=p
	origin.y=maxf(origin.y,float(g.world.height(p.x,p.z))+.16)
	var space:=cam.get_world_3d().direct_space_state
	var center:=PhysicsRayQueryParameters3D.create(origin,eye,3)
	center.hit_from_inside=true;center.hit_back_faces=true
	var edge:=PhysicsRayQueryParameters3D.create(origin+Vector3.UP*minf(radius*.55,.85),eye,3)
	edge.hit_from_inside=true;edge.hit_back_faces=true
	var c:=space.intersect_ray(center);var e:=space.intersect_ray(edge)
	return {"actual_center_prop_ray_clear":c.is_empty(),"actual_upper_prop_ray_clear":e.is_empty(),"actual_center_is_named_occluder":c.get("collider")==target,"actual_upper_is_named_occluder":e.get("collider")==target}
func camera_row(sample:bool)->Dictionary:
	var cam:DescentCamera=g.camera
	var spec:Dictionary=g.effective_spec()
	var f:=Fit.projected(cam,g.tire.global_position,g.tire.global_basis,float(spec.radius),float(spec.width))
	var bounds:Rect2=f.bounds
	var active:bool=cam.skate.active and cam.shot==8
	var forward:Vector3=cam.skate.forward
	var v:Vector3=g.tire.linear_velocity
	var flat:=Vector3(v.x,0.,v.z)
	var lead:=flat*(.15 if arm in ["comfort","comfort-stock"] else .12)+forward.cross(Vector3.UP).normalized()*cam.skate.sway
	# Read-only actual source base mount calculation; neither the actual
	# camera nor the solver is moved. Actual desired current eye similarly.
	var base:Vector3=cam.skate._action_target(cam,g.world,Callable(),g.tire.global_position,forward,lead,0.)
	var chosen:Vector3=cam.skate._action_target(cam,g.world,Callable(),g.tire.global_position,forward,lead,float(cam.skate.action_turn))
	return {"actual_shot":cam.shot,"actual_manual":cam.manual,"actual_skate_active":active,"pose":tf(cam.global_transform),"fov":cam.fov,"near":cam.near,"actual_sight":observed_sight(cam,g.tire.global_position,float(spec.radius),cam.global_position),"actual_source_base_sight":observed_sight(cam,g.tire.global_position,float(spec.radius),base),"actual_source_chosen_sight":observed_sight(cam,g.tire.global_position,float(spec.radius),chosen),"actual_base_eye":vec(base),"actual_chosen_eye":vec(chosen),"actual_ring_bound_height":bounds.size.y,"actual_ring_proxy_full":f.full,"actual_distance_m":cam.global_position.distance_to(g.tire.global_position),"actual_ground_eye_m":cam.global_position.y-g.world.height(cam.global_position.x,cam.global_position.z),"actual_skate":cam.skate.snapshot(),"actual_action":cam.skate.action_snapshot(),"actual_rest_mesh":rest_projection(cam) if sample else {}}
func finish(code:int)->void:
	var r:Dictionary={"route":route,"arm":arm,"headless_only":true,"native_shader_or_raster_proven":false,"actual_source_launch":initial,"actual_named_target":target_shape,"actual_rows":frames,"actual_save_before":before_save,"actual_save_after":saves(),"errors":errors}
	if is_instance_valid(g):g.trace.close()
	if not out.is_empty() and DirAccess.dir_exists_absolute(out):
		var f:=FileAccess.open(out.path_join("actual-skate-action.json"),FileAccess.WRITE)
		if f!=null:f.store_string(JSON.stringify(r,"\t")+"\n")
	print("ACTUAL SKATE ACTION ",route," ",arm," rows=",frames.size()," errors=",errors)
	quit(code if errors.is_empty() else maxi(code,1))
func run()->void:
	var trace:=""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--skate-route="):route=a.trim_prefix("--skate-route=")
		if a.begins_with("--skate-arm="):arm=a.trim_prefix("--skate-arm=")
		if a.begins_with("--skate-raw="):out=a.trim_prefix("--skate-raw=")
		if a.begins_with("--trace="):trace=a.trim_prefix("--trace=")
	if route!="child-occlusion" or arm not in ["stock","positive","negative","comfort-stock","comfort"] or out.is_empty() or DirAccess.dir_exists_absolute(out) or trace!=out.path_join("runtime.jsonl") or not OS.has_feature("editor") or DisplayServer.get_name()!="headless" or Engine.physics_ticks_per_second!=120 or not OS.get_environment("XDG_DATA_HOME").contains("skate-action-qa"):quit(2);return
	if DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	before_save=saves()
	var settings:=root.get_node("PlayerSettings")
	settings.set_value("reduce_motion",arm in ["comfort","comfort-stock"],false)
	var enabled:=arm in ["positive","comfort"]
	var effective:=arm=="positive"
	if not need(ExperimentalFeatures.runtime_requested(&"skate_action_framing")==enabled,"actual optional startup feature and negative"):finish(3);return
	var free:=route!="child-impact"
	var tire_id:="ultra_mining_truck" if route=="giant-free" else "child_bike"
	g=load("res://scenes/descent_explore.tscn" if free else "res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in (6 if free else 5):await physics_frame
	if not need(g.state=="READY" and g.next_gen_career and g.career.selected_id=="child_bike" and Array(WorldPreviewProfile.selected())==FLAGS and g.world.regional_profile is IrishRegionalTerrain and not g.world.regional_profile is IrishMappedTerrain,"actual original published profile and fresh READY"):finish(3);return
	if free:
		var panel:FreeExplorePanel=g.exploration_panel
		if not need(g.exploration_mode and g.career.exploring() and g.career.read_only and is_instance_valid(panel) and panel.visible and not panel.busy,"actual original recordless Free Atlas"):finish(3);return
		panel.tire_picker.select(CareerProgress.TIRE_IDS.find(tire_id))
		panel.x_spin.value=POINT.x;panel.z_spin.value=POINT.y
		panel.shell_scroll.ensure_control_visible(panel.confirm_button)
		for i in 3:await process_frame
		if not need(panel.map.selected==POINT and str(panel.tire_picker.get_item_metadata(panel.tire_picker.selected))==tire_id and panel.confirm_button.is_visible_in_tree() and not panel.confirm_button.disabled and root.get_visible_rect().has_point(panel.confirm_button.get_global_rect().get_center()),"actual visible legal original Atlas selector, point, confirm"):finish(4);return
		panel.confirm_button.pressed.connect(func():confirm_presses+=1)
		root.push_input(mouse_button(panel.confirm_button,true),true);root.push_input(mouse_button(panel.confirm_button,false),true)
		if not need(confirm_presses==1 and panel.busy,"actual original GUI confirm one press"):finish(4);return
		for i in 120:
			if not panel.busy:break
			await physics_frame
		if not need(not panel.visible and not panel.busy and g.exploration_origin==POINT and g.career.selected_id==tire_id and g.tire.freeze and Vector2(g.tire.global_position.x,g.tire.global_position.z)==POINT,"actual public confirmed physical seat and no auto launch"):finish(4);return
	for t in g.world.targets.get_children():
		if t is DescentTarget and t.target_id==SITE:target=t;break
	var authored:Vector3=Vector3(4.,g.world.height(4.,7.8),7.8)+g.world.normal_at(4.,7.8)*.53
	if not need(is_instance_valid(target) and not target.broken and target.kind==6 and target.collision_layer==2 and target.has_meta("career_wildlife_foreground") and target.graze_origin.distance_to(authored)<.005,"actual unchanged authored source sheep habitat and current collider"):finish(4);return
	var actual_box:BoxShape3D
	for child in target.get_children():
		if child is CollisionShape3D and child.shape is BoxShape3D and not child.disabled:
			actual_box=child.shape;break
	if not need(is_instance_valid(actual_box) and actual_box.size.is_equal_approx(Vector3(.5,.85,1.21)),"actual original source box geometry and collision layer"):finish(4);return
	target_shape={"id":target.target_id,"kind":target.kind,"foreground":target.has_meta("career_wildlife_foreground"),"authored_seed":[4.,7.8],"authored_ground_pose":vec(authored),"graze_origin":vec(target.graze_origin),"layer":target.collision_layer,"pose":tf(target.global_transform),"box_size":vec(actual_box.size)}
	if not need(mesh_source(),"actual live source tire mesh rest vertex readback"):finish(4);return
	var spec:Dictionary=g.effective_spec()
	var expected_speed:=4.
	g.aim_slider.value=0.;g.power_slider.value=expected_speed
	if not need(not g._radial_launch() and g.aim_slider.value==0. and is_equal_approx(g.power_slider.value,expected_speed) and g.tire.freeze and g.stage_score==0 and g.career_hits.hits.is_empty(),"actual original legal aim and conservative source power"):finish(4);return
	var before_pose:=tf(g.tire.global_transform)
	tap_space()
	if not need(g.state=="RUNNING" and g.run_id==1 and not g.tire.freeze and g.tick==0 and tf(g.tire.global_transform)==before_pose and is_equal_approx(g.tire.linear_velocity.length(),expected_speed),"actual sole original Space launch, no source velocity/body write"):finish(4);return
	initial={"route":route,"tire":tire_id,"radius":spec.radius,"width":spec.width,"mass":g.tire.mass,"actual_rest_vertices":rest_vertices.size(),"aim":g.aim_slider.value,"power":expected_speed,"actual_body":body(g.tire),"recordless":g.career.read_only,"confirm_presses":confirm_presses}
	var stop_tick:=240
	var last_tick:=0
	var first_hit:Dictionary={}
	var active_frames:=0
	var sphere_clear_frames:=0
	var bad_pose_frames:=0
	var max_emergency:=0
	var max_azimuth:=0
	var actual_rest_samples:=0
	for i in stop_tick+12:
		await physics_frame
		if g.tick!=last_tick:
			if not need(g.tick==last_tick+1,"actual consecutive source solver tick "+str(g.tick)):break
			last_tick=g.tick
			var sample:bool=g.tick in (SAMPLE_FREE if free else SAMPLE_IMPACT)
			var p:=physical();var c:=camera_row(sample)
			frames.append({"physical":p,"camera":c})
			if c.actual_skate_active:
				active_frames+=1
				var skate:Dictionary=c.actual_skate
				var action:Dictionary=c.actual_action
				var good:bool=action.effective==effective and is_equal_approx(float(action.fixed_eye_m),.46) and is_equal_approx(float(action.fixed_distance_m),3.6 if effective else 4.8)
				if not good:bad_pose_frames+=1
				sphere_clear_frames+=int(bool(skate.get("camera_sphere_clear",false)) and c.actual_ground_eye_m>=.29)
				max_emergency=maxi(max_emergency,int(skate.get("emergency_cuts",0)));max_azimuth=maxi(max_azimuth,int(action.azimuth_changes))
				if sample:
					actual_rest_samples+=1
			if first_hit.is_empty() and not g.career_hits.hits.is_empty():first_hit=p.duplicate(true)
		if g.state!="RUNNING" or g.tick>=stop_tick:break
	need(len(frames)==stop_tick and g.state=="RUNNING" and g.total_path>1.0 and saves()==before_save,"actual bounded continuing physical route and unchanged ordinary save bytes")
	need(active_frames>=64 and bad_pose_frames==0 and sphere_clear_frames>=int(float(active_frames)*.95) and actual_rest_samples>=3,"actual shared source Skate fixed eye/distance, physical camera sphere and actual live mesh sample")
	need(max_azimuth<=ceili(float(stop_tick)/120./.40)+1 and (effective or max_azimuth==0),"optional prop azimuth hysteresis bounded; default/negative/comfort no new steering")
	if free:
		need(g.career.read_only,"actual Free Exploration remains recordless")
	finish(0)
