extends SceneTree
# Controlled actual source camera path: no gameplay launch and no source
# body writes. Every actual optical update uses same real source World3D
# and fixed camera dt; actual moving route is a separate proof.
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
	if OS.get_environment("FORMATION_LENS_QA_ISOLATED")!="1" or not OS.get_environment("XDG_DATA_HOME").contains("formation-lens-qa"):
		printerr("disposable isolated data directory required");quit(2);return
	var profile:=OS.get_environment("FORMATION_LENS_QA_PROFILE")
	var tire_id:=OS.get_environment("FORMATION_LENS_QA_TIRE")
	if profile not in ["stock","positive","negative","comfort"] or tire_id not in ["child_bike","ultra_mining_truck"]:quit(2);return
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
	# Deterministic same original source READY camera initialization,
	# as in Descent.prepare, no source tire/body state mutation.
	cam.initialized=false;cam.shot=DescentCamera.Shot.LAUNCH
	cam.reset_transient();cam.last_forward=Vector3(cos(g.aim),0,sin(g.aim))
	cam.update_camera(.016,g.tire.position,Vector3.ZERO,false,g.world)
	ck("actual original automatic camera before real public mode input",cam.manual==0 and cam.reduce_motion==comfort)
	_press(KEY_C);_press(KEY_C)
	ck("actual two original public camera cycles select Formation Drone",cam.manual==DescentCamera.Shot.FORMATION)
	var before:=_source(g)
	var initial_camera:Dictionary={"pose":_tf(cam.global_transform),"fov":cam.fov,"lens":cam.lens_snapshot()}
	var rows:Array[Dictionary]=[]
	var detail_count:=0;var near_count:=0;var far_count:=0;var unresolved:=0;var safety_caps:=0
	for i in 2400:
		# Actual existing Formation flight + optical branch, same fixed
		# dt independent of outer display cadence. No await or physics frame.
		cam.update_camera(1.0/120.0,g.tire.position,g.tire.linear_velocity,false,g.world)
		var adaptation:Dictionary=cam.formation_lens_last.duplicate(true)
		var framing:=FormationLensReview.actual_framing(cam,g.tire.position,envelope)
		var lens_row:Dictionary=cam.lens.snapshot()
		var projection:=cam.get_camera_projection()
		var item:Dictionary={"step":i+1,"camera":_tf(cam.global_transform),"fov":cam.fov,"projection":[_v4(projection.x),_v4(projection.y),_v4(projection.z),_v4(projection.w)],"formation":cam.formation.snapshot(),"lens":lens_row,"framing":framing,"adaptation":adaptation}
		rows.append(item)
		if profile=="positive":
			var actual_excursion:=clampf(inverse_lerp(maxf(2.4,cam.subject_radius*7.0),maxf(7.5,cam.subject_radius*17.0),cam.formation.measured_distance),0.0,1.0)
			if actual_excursion<.15 and lens_row.deep and lens_row.focal_mm<35.0:near_count+=1
			if actual_excursion>.8 and lens_row.deep and lens_row.focal_mm<35.0:far_count+=1
		if profile=="positive" and adaptation.get("valid",false):
			if not lens_row.deep and lens_row.focal_mm>=50.0 and lens_row.aperture_f<7.0 and framing.all_corners:detail_count+=1
			if not framing.all_corners:unresolved+=1
			if adaptation.get("safety_cap",false) or adaptation.get("safety_wide",false):safety_caps+=1
			if not lens_row.deep and lens_row.focal_mm>=50.0 and not framing.all_corners:ck("actual shallow telephoto never clips actual conservative source envelope",false)
		elif profile!="positive" and not adaptation.is_empty():ck("ordinary, negative and Reduce Motion use original camera lens path",false)
	ck("actual 2400 fixed original Formation flight/camera optical updates",rows.size()==2400 and cam.formation.active and is_equal_approx(cam.formation.elapsed,20.0))
	if profile=="positive":
		ck("actual low/near action wide, high/far landscape deep and fitted real shallow telephoto",near_count>0 and far_count>0 and detail_count>0)
		ck("actual valid optical plans resolve all conservative source corners",unresolved==0)
	else:
		var stock_profile:=true
		for row in rows:stock_profile=stock_profile and row.lens.profile=="FORMATION_DRONE" and row.lens.deep and row.adaptation.is_empty()
		ck("actual original fixed 28mm wide target path retained",stock_profile and is_equal_approx(float(rows.back().lens.target_focal_mm),28.0))
	var after:=_source(g)
	ck("actual source physics frame, body, velocity, score and clock untouched by camera fixture",before==after and before.time_scale==1.0)
	var save_after:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	var settings_after:=FileAccess.get_sha256(settings_path) if FileAccess.file_exists(settings_path) else "missing"
	ck("actual saved progress and settings unchanged",save_before==save_after and settings_before==settings_after)
	var f:=FileAccess.open("user://formation-lens-review-witness.json",FileAccess.WRITE)
	if f==null:quit(7);return
	f.store_string(JSON.stringify({"profile":profile,"tire_id":tire_id,"source_site":[site.x,site.y],"source_radius":cam.subject_radius,"source_envelope":envelope,"comfort":comfort,"actual_enabled":FormationLensReview.enabled(),"initial_camera":initial_camera,"source_before":before,"source_after":after,"rows":rows,"counts":{"near":near_count,"far":far_count,"detail":detail_count,"unresolved_valid":unresolved,"safety_caps":safety_caps},"checks":checks,"failures":failures,"save_before":save_before,"save_after":save_after,"settings_before":settings_before,"settings_after":settings_after,"diagnostic_camera_only":true,"live_gameplay_qualified":false,"raster_qualified":false}))
	f.close();print("FORMATION_LENS_REVIEW ",tire_id," ",profile," %d/%d"%[checks-failures,checks]);quit(0 if failures==0 else 1)
