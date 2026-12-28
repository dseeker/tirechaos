extends "res://tests/swiss_full_resort_catalog_public_route_qa.gd"
## Prepared-only full native exact public route view gate. Never invoked by
## headless suite; root approval is separate for each actual renderer arm.
## Independent same-stage/player actions as the verified 45/45 route.
## Capture only true READY or accepted solver event poses, with the entire
## native 2m terrain and actual stock/candidate target. No physical mutation.
const FLAGS:PackedStringArray=["--swiss-resort-full-catalog-review","--swiss-resort-catalog-jolt-radius-review","--swiss-resort-catalog-qualified14-review"]
var output_dir:="";var arm:="";var phase:=""
func valid_arm()->bool:
	var args:=OS.get_cmdline_user_args()
	if arm=="active":return Array(FLAGS).all(func(v):return v in args and "--no-"+v.trim_prefix("--") not in args) and Catalog.allowed() and Catalog.qualified_requested() and Catalog.qualified_eligible("ski_rack")
	if arm=="stock":return Array(FLAGS).all(func(v):return v not in args and "--no-"+v.trim_prefix("--") not in args) and not Catalog.allowed()
	if arm=="negative":return Array(FLAGS).all(func(v):return v in args and "--no-"+v.trim_prefix("--") in args) and not Catalog.allowed()
	return false
func body_snapshot(body:RigidBody3D)->Dictionary:
	var rows:Array=[]
	for c in body.get_children():
		if c is CollisionShape3D:
			var shape:Shape3D=c.shape
			var points:Variant=shape.points if shape is ConvexPolygonShape3D else (LabTrace.vec(shape.size) if shape is BoxShape3D else [shape.radius,shape.height] if shape is CylinderShape3D else str(shape))
			rows.append([str(c.transform),shape.get_class(),str(points),shape.margin])
	return {"id":body.get_meta("target_id",str(body.name)),"transform":str(body.global_transform),"linear":LabTrace.vec(body.linear_velocity),"angular":LabTrace.vec(body.angular_velocity),"frozen":body.freeze,"sleeping":body.sleeping,"mass":body.mass,"com":LabTrace.vec(body.center_of_mass),"layers":[body.collision_layer,body.collision_mask],"ccd":body.continuous_cd,"geometry_signature":JSON.stringify(rows).sha256_text()}
func pose(g:Node,target:RigidBody3D)->Dictionary:
	var fine:Array[String]=[];var precise:Array[String]=[]
	for k in g.world.fine:fine.append(str(k))
	for k in g.world.survey_detail.active:precise.append(str(k))
	fine.sort();precise.sort()
	return {"target":body_snapshot(target),"tire":body_snapshot(g.tire),"state":g.state,"elapsed":g.elapsed,"score":g.stage_score,"hits":g.ledger.hits.duplicate(true),"fine":fine,"precise":precise,"path_m":g.path_length}
func canvases(node:Node,rows:Array)->void:
	if node is CanvasLayer:rows.append({"node":node,"was":node.visible});node.visible=false
	for c in node.get_children():canvases(c,rows)
func capture_pose(g:Node,target:RigidBody3D,spec:Dictionary,label:String,offset:Vector2,eye_height:float,look_offset:Vector3,fov:float)->void:
	if not is_instance_valid(target) or not is_instance_valid(g.tire):check(false,label+" missing actual body/tire");return
	var p:Vector2=spec.position;var source_y:float=g.world.height(p.x,p.y)
	var center:=Vector3(p.x,source_y,p.y)+look_offset
	var eye:=Vector3(p.x+offset.x,g.world.height(p.x+offset.x,p.y+offset.y)+eye_height,p.y+offset.y)
	var source_camera:Camera3D=root.get_camera_3d()
	if source_camera==null:check(false,label+" missing actual camera");return
	var before:=pose(g,target);var old_paused:=paused;paused=true
	var hidden:Array=[];canvases(root,hidden)
	var cam:=Camera3D.new();root.add_child(cam);cam.position=eye;cam.look_at(center)
	var optics:CameraAttributesPhysical=g.exposure.duplicate();optics.frustum_near=.12;optics.frustum_far=12000.;optics.frustum_focal_length=12./tan(deg_to_rad(fov*.5));optics.frustum_focus_distance=CinematicLens.hyperfocal_m(optics.frustum_focal_length,optics.exposure_aperture);cam.attributes=optics;cam.make_current()
	RenderingServer.render_loop_enabled=true
	# Bounded fixed number of native draw frames; never physics-frame wait.
	for i in 24:await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image();var name:="7615-"+arm+"-"+label+".png"
	var err:=ERR_CANT_CREATE if im==null or im.is_empty() else im.save_png(output_dir.path_join(name))
	RenderingServer.render_loop_enabled=false;source_camera.make_current();cam.free()
	for entry in hidden:
		if is_instance_valid(entry.node):entry.node.visible=entry.was
	var after:=pose(g,target)
	var input_hashes:Dictionary={}
	for path in ["scripts/regional_target_catalog.gd","scripts/swiss/swiss_full_resort_catalog.gd","scripts/swiss/swiss_target_field.gd","scripts/swiss/swiss_nextgen_stage.gd","scripts/swiss/swiss_terrain.gd","scripts/swiss/swiss_survey_detail.gd","assets/elevation/swiss/swiss_dem_10m.res","shaders/swiss_geospatial.gdshader","assets/skies/kloofendal_43d_clear_puresky.hdr"]:input_hashes[path]=FileAccess.get_sha256("res://"+path)
	# Exact active survey tile source hashes, not camera-only geometry.
	for k in g.world.survey_detail.cache:
		var path:String=g.world.survey_detail._path(k);input_hashes[path]=FileAccess.get_sha256(path)
	var row={"fixture":"actual full public native Swiss stage; fixed source-world inspection camera; no HUD overlay; true source READY or accepted hit pose","arm":arm,"active":Catalog.allowed(),"label":label,"source_id":spec.id,"source_position_xz":[p.x,p.y],"source_category":spec.category,"source_mass":spec.mass,"recipe":"ski_rack","source_hashes":input_hashes,"eye":LabTrace.vec(eye),"look":LabTrace.vec(center),"fov":optics.get_fov(),"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"before":before,"after":after,"physical_pose_unchanged":before==after,"image_sha256":FileAccess.get_sha256(output_dir.path_join(name)) if err==OK else "","width":im.get_width() if err==OK else 0,"height":im.get_height() if err==OK else 0}
	var f:=FileAccess.open(output_dir.path_join(name+".json"),FileAccess.WRITE)
	if f!=null:f.store_string(JSON.stringify(row,"\t")+"\n");f.close()
	paused=old_paused
	check(err==OK and before==after and row.width==1280 and row.height==720 and f!=null,label+" actual PNG, exact target/tire/score/terrain pose unchanged by capture")
	print("SWISS NATIVE PUBLIC SOURCE VIEW ",JSON.stringify(row))
func run()->void:
	var case_id:="7615"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output_dir=a.trim_prefix("--capture-dir=")
		if a.begins_with("--view-arm="):arm=a.trim_prefix("--view-arm=")
		if a.begins_with("--capture-phase="):phase=a.trim_prefix("--capture-phase=")
	if not valid_arm() or phase not in ["ready","impact"] or output_dir.is_empty() or "--execute-native-swiss-catalog-views" not in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or not bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)) or not WorldPreviewProfile.enabled("--swiss-survey-detail"):
		printerr("Exact three-arm native physical Forward+ full fine stage source, approved explicit phase and capture dir required; no render fallback");quit(2);return
	DirAccess.make_dir_recursive_absolute(output_dir);root.size=Vector2i(1280,720);RenderingServer.render_loop_enabled=false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--review-site="):case_id=a.trim_prefix("--review-site=")
	if case_id!="7615" or "--execute-full-swiss-public-route" not in OS.get_cmdline_user_args():printerr("Full public scene is an explicitly scheduled independent gate; nothing run");quit(2);return
	var rec:Dictionary=CASES[case_id];var source_id:="SWISS-TARGET-"+case_id
	var before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	change_scene_to_file("res://scenes/tire_lab.tscn");await scene_changed;await frames(2)
	var nav:=root.get_node("ModeNavigation");nav.open_modes();await process_frame
	check(nav.hub.cards.size()==12 and nav.hub.cards[11].visible,"actual public exploration mode card")
	set_meta(FreeExplorePlacement.STAGE_META,4);nav.hub.cards[11].pressed.emit()
	var g:Node3D
	for i in 500:
		await process_frame
		var maybe:=current_scene
		if is_instance_valid(maybe) and maybe.has_method("explore_stage_index") and int(maybe.call("explore_stage_index"))==4 and maybe.get("state")=="READY" and is_instance_valid(maybe.get("exploration_panel")):g=maybe;break
	if g==null:check(false,"actual Swiss exploration stage READY");quit(3);return
	await frames(3)
	check(g.career.exploring() and g.career.read_only,"actual public exploration read-only career")
	check(g.visual and g.world.survey_detail!=null and g.targets.source_count==8977 and g.exposure is CameraAttributesPhysical,"actual native full source terrain and optics; prior exact full registry")
	if bad>0:quit(3);return
	var spec:Dictionary={}
	for list in g.targets.placements.values():
		for s in list:
			if s.id==source_id:spec=s;break
	if spec.is_empty():check(false,"same actual registered source ID in complete stage");quit(4);return
	check((str(spec.get("full_resort_recipe",""))==rec.recipe) if Catalog.allowed() else str(spec.get("full_resort_recipe","" )).is_empty(),"actual source body candidate/default selection")
	if bad>0:quit(4);return
	var panel:FreeExplorePanel=g.exploration_panel;var release:Vector2=rec.release;var p:Vector2=spec.position
	check(p.distance_to(SOURCE_XZ[case_id])<.05,"same predeclared compact source world seat in full stage")
	if bad>0:quit(4);return
	var dir:Vector2=(p-release).normalized();var desired:=fposmod(roundf((rad_to_deg(atan2(dir.y,dir.x))+90.)/5.)*5.,360.)
	# Existing programmatic public keyboard actions adjust aim before Atlas
	# confirmation, so the real public release clearance uses exact aim.
	panel.close()
	for i in 73:
		var angle:=wrapf(desired-g.heading,-180.,180.)
		if absf(angle)<.01:break
		press(g,KEY_D if angle>0. else KEY_A)
	var heading:float=g.heading
	check(absf(wrapf(desired-heading,-180.,180.))<.01,"public keyboard aim matches predetermined 5-degree route")
	panel.open();panel.tire_picker.select(CareerProgress.TIRE_IDS.find(rec.tire));panel.map.selected=release;panel._picked(release)
	if panel.confirm_button.disabled:check(false,"predeclared recorded release safe: "+panel.status.text);quit(5);return
	panel.confirm_button.pressed.emit()
	for i in 90:
		await physics_frame
		if not panel.busy:break
	check(not panel.visible and g.career.selected_id==rec.tire and g.tire.freeze and Vector2(g.tire.position.x,g.tire.position.z).distance_to(release)<.05,"public actual Atlas placement accepted, frozen correct tire and exact release")
	if bad>0:quit(5);return
	var target:RigidBody3D=g.targets.live.get(source_id)
	check(is_instance_valid(target) and bool(target.get_meta("full_resort_gear",false))==Catalog.allowed() and target.get_meta("target_id")==source_id,"same actual regional target in scene")
	if not is_instance_valid(target):quit(6);return
	var initial:Vector3=target.global_position;var launch_pos:Vector3=g.tire.global_position
	check(not target.contact_monitor and target.max_contacts_reported==0,"ordinary actual unmonitored target contact configuration retained")
	var first_support:=support_sample(g.world,target)
	check(first_support.get("ok",false) and float(first_support.get("actual_support_m",-INF))>=-.035 and float(first_support.get("ray_error_m",INF))<=.015,"actual resident layer1 source terrain support before legal launch")
	if bad>0:quit(6);return
	# Fixed world positions are derived from predeclared site, not current
	# target center or camera motion. All arms use the prior 2m world ground.
	if phase=="ready":
		await capture_pose(g,target,spec,"ready-wide",Vector2(-4.2,3.8),2.0,Vector3(0,.82,0),58.)
		await capture_pose(g,target,spec,"ready-close",Vector2(-2.2,2.4),1.25,Vector3(0,.82,0),54.)
		check(before==(FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"),"ordinary career save bytes unchanged")
		print("SWISS NATIVE READY ",checks-bad,"/",checks," failures=",bad);quit(int(bad>0));return
	for i in 80:
		if absf(float(rec.speed)-g.power)<=.25:break
		press(g,KEY_W if g.power<float(rec.speed) else KEY_S)
	check(absf(float(rec.speed)-g.power)<=.25,"actual public keyboard launch power within quarter m/s")
	press(g,KEY_SPACE)
	check(g.state=="RUNNING" and not g.tire.freeze,"existing public SPACE launch accepted, no injected pose/velocity")
	var hit:Dictionary={};var peak:=0.;var motion:=0.;var after_ticks:=0;var missing_support:=0;var below_ticks:=0;var ray_error:=0.;var min_support:=INF;var worst:Dictionary={}
	for i in 360:
		await physics_frame
		if is_instance_valid(target):
			peak=maxf(peak,target.linear_velocity.length());motion=maxf(motion,target.global_position.distance_to(initial))
			var support:=support_sample(g.world,target)
			if support.get("ok",false):
				var d:float=support.actual_support_m;ray_error=maxf(ray_error,float(support.ray_error_m));below_ticks+=int(d<-.035)
				if d<min_support:min_support=d;worst=support.duplicate(true);worst.tick=i
			else:missing_support+=1
		else:missing_support+=1
		if g.ledger.hits.has(source_id):hit=g.ledger.hits[source_id]
		if not hit.is_empty():after_ticks+=1
		# True credited solver contact only; stock/active can diverge naturally.
		# Never move the tire or target, and pause only for frame readback.
		if after_ticks==1:await capture_pose(g,target,spec,"real-hit",Vector2(-2.8,5.3),2.1,Vector3(.4,.8,0),62.)
		if after_ticks==15:await capture_pose(g,target,spec,"real-hit-plus15",Vector2(-2.8,5.3),2.1,Vector3(.4,.8,0),62.)
		if after_ticks>=90:break
		if g.state!="RUNNING":break
	var rows:Array=[]
	for event in g.score_events:
		if event.event=="physical_target_hit" and event.data.id==source_id:rows.append(event)
	check(not hit.is_empty() and float(hit.get("evidence_ns",0.))>0. and rows.size()==1 and int(rows[0].data.base_points)==440 and g.targets.struck.has(source_id),"actual same target solver credit once and unchanged base440")
	check(motion>.02 and peak>.05,"actual finite physical target displacement")
	check(after_ticks>=90 and missing_support==0 and below_ticks==0 and min_support>=-.035 and ray_error<=.015,"actual same body stays resident and supported by true terrain rays through90 post-contact ticks")
	check(before==(FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"),"ordinary career save bytes unchanged")
	print("SWISS PUBLIC ROUTE ACTUAL ",JSON.stringify({"active":Catalog.allowed(),"id":source_id,"recipe":rec.recipe,"release":[release.x,release.y],"actual_release":LabTrace.vec(launch_pos),"heading":heading,"power":g.power,"hit":hit,"rows":rows,"peak_target_speed_mps":peak,"max_displacement_m":motion,"state":g.state,"first_support":first_support,"worst_support":worst,"min_actual_support_m":min_support,"below_ticks":below_ticks,"missing_support_ticks":missing_support,"max_ray_error_m":ray_error,"post_contact_ticks":after_ticks,"survey_detail":g.world.survey_detail!=null,"registry_count":g.targets.source_count,"resident_peak":g.world.max_resident,"score":g.stage_score}))
	print("SWISS NATIVE IMPACT PUBLIC ROUTE ",checks-bad,"/",checks," failures=",bad);quit(int(bad>0))
