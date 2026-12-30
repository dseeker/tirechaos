extends SceneTree
# Predeclared natural Irish hero scout, current source only. Genuine Free
# Exploration Atlas and original manual C/Space controls; no body/prop
# transform, velocity, launch force, target, score or effect injection.
const FLAGS:=["--irish-scale","--highland-scale","--regional-landcover-art","--regional-horizon-art","--highland-light-normal-field","--regional-ground-ecology","--regional-woodland-groves","--dolomite-strata","--caldera-eroded","--caldera-lithofacies","--caldera-expedition-targets","--caldera-lava-art","--caldera-lava-art-refined","--true-scale-swiss","--swiss-survey-detail","--swiss-village-realist","--swiss-surveyed-skyline","--swiss-exterior-dtm","--true-scale-everest"]
const Fit=preload("res://scripts/impact_framing.gd")
const POINT:=Vector2(220.,-27.)
const EXPECTED_SITES:={"B0-SITE-52":{"xz":Vector2(516.96,-26.57),"catalog":"pitchfork_rack","mass":11.},"B0-SITE-53":{"xz":Vector2(560.,-25.91),"catalog":"","mass":.18},"B0-SITE-54":{"xz":Vector2(603.99,-27.24),"catalog":"apple_press","mass":52.},"B0-SITE-55":{"xz":Vector2(629.14,-19.86),"catalog":"","mass":.18}}
const MAX_TICKS:=4800
var g:Node3D
var tire_id:="ultra_mining_truck"
var camera_mode:="skate"
var out:=""
var before_save:Dictionary={}
var initial:Dictionary={}
var frames:Array[Dictionary]=[]
var contacts:Array[Dictionary]=[]
var named:Dictionary={}
var fragment_witnesses:Dictionary={}
var errors:Array[String]=[]
var confirm_presses:=0
var atlas_selection:Dictionary={}
var output:FileAccess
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
func tap(k:Key)->void:
	for down:bool in [true,false]:
		var e:=InputEventKey.new();e.pressed=down;e.keycode=k;e.physical_keycode=k;root.push_input(e,true)
func mouse_button(b:Button,down:bool)->InputEventMouseButton:
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
	e.position=b.get_global_rect().get_center();e.global_position=e.position
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
	return e
func body(b:RigidBody3D)->Dictionary:return {"pose":tf(b.global_transform),"velocity":vec(b.linear_velocity),"spin":vec(b.angular_velocity),"mass":b.mass,"frozen":b.freeze}
func current_fragments()->Dictionary:
	var d:Dictionary={}
	for b in g.world.debris.get_children():
		if b is RigidBody3D:d[str(b.get_instance_id())]=b
	return d
func target_snapshot(t:DescentTarget)->Dictionary:
	return {"id":t.target_id,"catalog":t.prop_catalog_id,"kind":t.kind,"broken":t.broken,"actual_prop_mass":t.prop_mass,"actual_light_mass":t.career_light_mass,"position":vec(t.global_position),"actual_light_body":body(t.light_body) if is_instance_valid(t.light_body) else {}}
func write_row(label:String,d:Dictionary)->void:
	if output!=null:
		output.store_line(JSON.stringify({"kind":label,"data":d}))
		if label!="tick":output.flush()
func snapshot()->Dictionary:
	var actor:RigidBody3D=g.tire
	var cam:DescentCamera=g.camera
	var spec:Dictionary=g.effective_spec()
	var f:=Fit.projected(cam,actor.global_position,actor.global_basis,float(spec.radius),float(spec.width))
	var target_views:Dictionary={}
	for id in named:
		var t:DescentTarget=named[id]
		if not is_instance_valid(t):continue
		var point:=t.global_position
		var clearance:bool=cam.is_position_in_frustum(point)
		target_views[id]={"actual_target_center_in_frustum":clearance,"actual_target_position":vec(point),"actual_target_broken":t.broken}
	var ray:=PhysicsRayQueryParameters3D.create(cam.global_position,actor.global_position,1)
	var terrain_clear:=cam.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	return {"tick":int(g.tick),"actual_physics_frame":Engine.get_physics_frames(),"actual_process_frame":Engine.get_process_frames(),"actual_source_time":g.time,"actual_time_scale":Engine.time_scale,"speed_mps":actor.linear_velocity.length(),"position":vec(actor.global_position),"velocity":vec(actor.linear_velocity),"spin":vec(actor.angular_velocity),"path":g.total_path,"score":g.stage_score,"actual_hit_ids":g.career_hits.hits.keys(),"state":g.state,"camera":{"manual":cam.manual,"shot":cam.shot,"pose":tf(cam.global_transform),"fov":cam.fov,"subject_distance_m":cam.global_position.distance_to(actor.global_position),"actual_subject_center_in_frustum":cam.is_position_in_frustum(actor.global_position),"actual_terrain_sight_clear":terrain_clear,"actual_ground_eye_m":cam.global_position.y-g.world.height(cam.global_position.x,cam.global_position.z),"actual_tire_ring_height_ratio":f.bounds.size.y,"actual_tire_ring_full":f.full,"actual_targets":target_views}}
func observe_fragments()->void:
	for id in fragment_witnesses:
		var row:Dictionary=fragment_witnesses[id]
		var b:=instance_from_id(int(id)) as RigidBody3D
		if not is_instance_valid(b):continue
		var start:Array=row.initial.pose.origin
		var displacement:=b.global_position.distance_to(Vector3(start[0],start[1],start[2]))
		row["peak_speed_mps"]=maxf(float(row.peak_speed_mps),b.linear_velocity.length())
		row["peak_displacement_m"]=maxf(float(row.peak_displacement_m),displacement)
		row["actual_observations"]=int(row.actual_observations)+1
		fragment_witnesses[id]=row
func finish(code:int)->void:
	var r:Dictionary={"exact_formal_base":"288ddc91b0488c4c94ec1976d49e5660bc032036","tire":tire_id,"camera_mode":camera_mode,"headless_source_only":true,"native_raster_proven":false,"public_media_eligible":false,"setup":initial,"actual_atlas_selection":atlas_selection,"actual_contacts":contacts,"actual_fragment_witnesses":fragment_witnesses,"actual_rows":frames.size(),"actual_last":frames.back() if not frames.is_empty() else {},"actual_natural_state":g.state if is_instance_valid(g) else "","qa_observation_bound_ticks":MAX_TICKS,"recordless_save_before":before_save,"recordless_save_after":saves(),"errors":errors}
	if is_instance_valid(g):g.trace.close()
	if output!=null:output.close();output=null
	if not out.is_empty() and DirAccess.dir_exists_absolute(out):
		var f:=FileAccess.open(out.path_join("actual-hero-summary.json"),FileAccess.WRITE)
		if f!=null:f.store_string(JSON.stringify(r,"\t")+"\n")
	print("IRISH HERO ACTUAL SOURCE ",tire_id," ",camera_mode," rows=",frames.size()," contacts=",contacts.size()," errors=",errors)
	quit(code if errors.is_empty() else maxi(code,1))
func run()->void:
	var trace:=""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hero-tire="):tire_id=a.trim_prefix("--hero-tire=")
		if a.begins_with("--hero-camera="):camera_mode=a.trim_prefix("--hero-camera=")
		if a.begins_with("--hero-raw="):out=a.trim_prefix("--hero-raw=")
		if a.begins_with("--trace="):trace=a.trim_prefix("--trace=")
	if tire_id not in ["ultra_mining_truck","monster_truck"] or camera_mode not in ["skate","formation"] or out.is_empty() or DirAccess.dir_exists_absolute(out) or trace!=out.path_join("runtime.jsonl") or not OS.has_feature("editor") or DisplayServer.get_name()!="headless" or Engine.physics_ticks_per_second!=120 or not OS.get_environment("XDG_DATA_HOME").contains("irish-hero-source-qa"):quit(2);return
	if DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	output=FileAccess.open(out.path_join("hero-observations.jsonl"),FileAccess.WRITE)
	if output==null:quit(2);return
	before_save=saves()
	change_scene_to_file("res://scenes/tire_lab.tscn");await scene_changed
	for i in 2:await physics_frame
	var nav:=root.get_node("ModeNavigation");nav.open_modes();await process_frame
	if not need(nav.hub.cards.size()==12 and nav.hub.cards[11].visible,"actual original Free Exploration destination"):finish(3);return
	nav.hub.cards[11].pressed.emit()
	for i in 550:
		await process_frame
		var m:=current_scene
		if is_instance_valid(m) and m.has_method("explore_stage_index") and int(m.call("explore_stage_index"))==0 and m.get("state")=="READY" and is_instance_valid(m.get("exploration_panel")):g=m;break
	if not need(is_instance_valid(g) and g.exploration_mode and g.career.exploring() and g.career.read_only and Array(WorldPreviewProfile.selected())==FLAGS and g.world.regional_profile is IrishRegionalTerrain and not g.world.regional_profile is IrishMappedTerrain,"actual original Irish published regional recordless setup"):finish(3);return
	for i in 6:await physics_frame
	for t in g.world.targets.get_children():
		if t is DescentTarget and EXPECTED_SITES.has(t.target_id):named[t.target_id]=t
	if not need(named.size()==EXPECTED_SITES.size(),"actual authored distinct predeclared physical target IDs"):finish(3);return
	var catalog:Array[Dictionary]=[]
	for id in EXPECTED_SITES:
		var t:DescentTarget=named[id];var spec:Dictionary=EXPECTED_SITES[id]
		var mass:=t.career_light_mass if t.career_light_mass>0. else t.prop_mass
		if not need(Vector2(t.global_position.x,t.global_position.z).distance_to(spec.xz)<.10 and t.prop_catalog_id==spec.catalog and absf(mass-spec.mass)<.01 and not t.broken,"actual unchanged target geometry/catalog/mass "+id):finish(3);return
		catalog.append(target_snapshot(t))
	var source_ground:float=FreeExplorePlacement.ground(g.world,POINT)
	var ground_to_first:float=source_ground-float(named["B0-SITE-52"].global_position.y)
	if not need(ground_to_first>35.,"actual real downhill runway source elevation"):finish(3);return
	var panel:FreeExplorePanel=g.exploration_panel
	if not need(panel.visible and not panel.busy and tire_id in g.career.progress.available_tires_for_mode(g.career.mode),"actual legal UI recordless chosen real tire"):finish(3);return
	panel.tire_picker.select(CareerProgress.TIRE_IDS.find(tire_id))
	panel.x_spin.value=POINT.x;panel.z_spin.value=POINT.y
	panel.shell_scroll.ensure_control_visible(panel.confirm_button)
	for i in 3:await process_frame
	var confirm_rect:=panel.confirm_button.get_global_rect()
	atlas_selection={"requested":[POINT.x,POINT.y],"actual_spin":[panel.x_spin.value,panel.z_spin.value],"actual_step":[panel.x_spin.step,panel.z_spin.step],"actual_map":[panel.map.selected.x,panel.map.selected.y],"actual_confirm_visible":panel.confirm_button.is_visible_in_tree(),"actual_confirm_disabled":panel.confirm_button.disabled,"actual_confirm_rect":[confirm_rect.position.x,confirm_rect.position.y,confirm_rect.size.x,confirm_rect.size.y],"actual_root_contains_center":root.get_visible_rect().has_point(confirm_rect.get_center()),"actual_status":panel.status.text}
	print("ATLAS ACTUAL ",atlas_selection)
	if not need(atlas_selection.actual_step==[1.,1.] and atlas_selection.actual_spin==[POINT.x,POINT.y],"actual original integer coordinate widgets represent the predeclared point"):finish(4);return
	if not need(panel.map.selected==POINT and str(panel.tire_picker.get_item_metadata(panel.tire_picker.selected))==tire_id and panel.confirm_button.is_visible_in_tree() and root.get_visible_rect().has_point(panel.confirm_button.get_global_rect().get_center()) and not panel.confirm_button.disabled,"actual original visible Atlas selection and valid ground confirm"):finish(4);return
	panel.confirm_button.pressed.connect(func():confirm_presses+=1)
	root.push_input(mouse_button(panel.confirm_button,true),true);root.push_input(mouse_button(panel.confirm_button,false),true)
	if not need(confirm_presses==1 and panel.busy,"actual one genuine UI confirmation"):finish(4);return
	for i in 160:
		if not panel.busy:break
		await physics_frame
	if not need(not panel.visible and not panel.busy and g.exploration_origin==POINT and g.career.selected_id==tire_id and g.tire.freeze and Vector2(g.tire.global_position.x,g.tire.global_position.z)==POINT and g.state=="READY","actual legal physically seated real selected tire, no launch"):finish(4);return
	# Both original camera choices are real public C cycles. Equal ordinary
	# waiting budget; no direct camera write or automatic hit hijack.
	var cycles:=8 if camera_mode=="skate" else 2
	for i in 8:
		if i<cycles:tap(KEY_C)
		await process_frame
	var expected_view:=8 if camera_mode=="skate" else 7
	if not need(g.camera.manual==expected_view,"actual original public C manual camera selection"):finish(4);return
	g.aim_slider.value=0.;g.power_slider.value=g.power_slider.max_value
	var launch_speed:float=g.power_slider.max_value
	if not need(not g._radial_launch() and g.aim_slider.value==0. and g.power_slider.value==launch_speed and g.tire.freeze and g.stage_score==0 and g.career_hits.hits.is_empty() and launch_speed>0. and launch_speed<=13.5,"actual original allowed source max power, no staged velocity"):finish(4);return
	var before_pose:=tf(g.tire.global_transform)
	tap(KEY_SPACE)
	if not need(g.state=="RUNNING" and g.run_id==1 and g.tick==0 and not g.tire.freeze and tf(g.tire.global_transform)==before_pose and is_equal_approx(g.tire.linear_velocity.length(),launch_speed),"actual sole original legal Space release"):finish(4);return
	initial={"start_xz":[POINT.x,POINT.y],"actual_ahead_elevation_drop_m":ground_to_first,"actual_catalog":catalog,"actual_camera_manual":g.camera.manual,"actual_launch_speed":launch_speed,"actual_launch_body":body(g.tire),"actual_tire":g.career.selected_id,"actual_confirm_presses":confirm_presses,"actual_recordless":g.career.read_only}
	write_row("setup",initial)
	var known_hits:Dictionary={}
	var previous_fragments:=current_fragments()
	var last:=0
	for i in MAX_TICKS+16:
		await physics_frame
		if g.tick!=last:
			if g.tick!=last+1:
				need(false,"actual consecutive game solver tick "+str(g.tick));break
			last=g.tick
			var row:=snapshot()
			frames.append(row);write_row("tick",row)
			var now:=current_fragments()
			var fresh_ids:Array=[]
			for id in g.career_hits.hits:
				if not known_hits.has(id):fresh_ids.append(id)
			for id in fresh_ids:
				known_hits[id]=true
				var actual:Dictionary={"id":id,"tick":int(g.tick),"actual_engine_physics_frame":Engine.get_physics_frames(),"actual_process_frame":Engine.get_process_frames(),"source_accepted":g.career_hits.hits[id].duplicate(true),"actual_tire_speed":g.tire.linear_velocity.length(),"actual_source_target":target_snapshot(named[id]) if named.has(id) and is_instance_valid(named[id]) else {},"new_physical_fragment_ids":[]}
				# Actual newly created real rigid source debris; no synthetic
				# explosion. Associate only unambiguous single accepted hit.
				var new_ids:Array=[]
				for k in now:
					if not previous_fragments.has(k):new_ids.append(k)
				if fresh_ids.size()==1:
					for k in new_ids:
						var b:RigidBody3D=now[k]
						fragment_witnesses[k]={"created_for":id,"actual_spawn_tick":int(g.tick),"actual_name":str(b.name),"initial":body(b),"peak_speed_mps":b.linear_velocity.length(),"peak_displacement_m":0.,"actual_observations":0}
					actual.new_physical_fragment_ids=new_ids
				contacts.append(actual);write_row("accepted_contact",actual)
			observe_fragments()
			previous_fragments=now
		if g.state!="RUNNING" or g.tick>=MAX_TICKS:break
	need(frames.size()>=120 and saves()==before_save and g.career.read_only,"actual observed natural source route and unchanged ordinary save bytes")
	need(g.camera.manual==expected_view,"actual original manual camera stayed selected")
	finish(0)
