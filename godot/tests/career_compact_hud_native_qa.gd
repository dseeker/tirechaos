extends SceneTree
## Real native ordinary Ireland launch, genuine first impact, P pause/resume
## and actual automatic return. Screens and samples are captured from the
## live viewport; no direct UI sync, cue, solver, position or score injection.
const Mission=preload("res://scripts/career_mission_readout.gd")
const ImpactReadout=preload("res://scripts/career_impact_readout.gd")
var game:Node3D
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func ck(label:String,ok:bool)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func arg(prefix:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):return a.trim_prefix(prefix)
	return ""
func rect(v:Rect2)->Array:return [v.position.x,v.position.y,v.size.x,v.size.y]
func v3(v:Vector3)->Array:return [v.x,v.y,v.z]
func frame()->void:
	await process_frame
	await RenderingServer.frame_post_draw
func snap(dir:String,name:String)->void:
	var img:=root.get_texture().get_image()
	if img!=null and img.get_size()==root.size:img.save_png(dir.path_join(name+".png"))
func label_row(l:Label,scale:float)->Dictionary:
	var region:=l.get_global_rect()
	return {"text":l.text,"visible":l.is_visible_in_tree(),"rect":rect(region),"font_logical_px":l.get_theme_font_size("font_size"),"font_physical_px":l.get_theme_font_size("font_size")*scale,"lines":l.get_line_count(),"visible_lines":l.get_visible_line_count()}
func ui()->Dictionary:
	var view:=root.get_visible_rect();var window:=Vector2(root.size)
	var scale:=minf(window.x/view.size.x,window.y/view.size.y)
	var mission:Label=game.mission_status;var objectives:Label=game.career_objectives;var powerup:Label=game.powerup_status
	var rows:Dictionary={"mission":label_row(mission,scale),"objectives":label_row(objectives,scale),"powerup":label_row(powerup,scale)}
	var b:Rect2=game.objective_column.get_global_rect();var font_clear:=true;var overlap_clear:=true;var bounds_clear:=true;var visible_lines_complete:=true
	for l:Label in [mission,objectives,powerup]:
		if not l.is_visible_in_tree():continue
		font_clear=font_clear and l.get_theme_font_size("font_size")*scale>=13.999
		bounds_clear=bounds_clear and view.grow(.5).encloses(l.get_global_rect()) and b.grow(.5).encloses(l.get_global_rect())
		visible_lines_complete=visible_lines_complete and l.get_line_count()==l.get_visible_line_count()
		for other:Label in [mission,objectives,powerup]:
			if other==l or not other.is_visible_in_tree():continue
			overlap_clear=overlap_clear and l.get_global_rect().intersection(other.get_global_rect()).get_area()<=.05
	var span:=CareerCompactHUD.objective_span(view.size)
	var span_clear:=b.position.x>=span.x-.5 and b.end.x<=span.y+.5
	var e:float=.5*game.tire.mass*pow(game.last_impact_speed/3.6,2.)/1000.
	return {"actual_compact_owner":game.compact_hud_layout_active,"actual_secondary_hidden":game.compact_hud_secondary_hidden,"actual_contact_cue":CareerCompactHUD.contact_cinematic(game),"actual_cue_active":game.impact_cinematic.active,"actual_paused":game.paused,"labels":rows,"objective_rect":rect(b),"actual_font_clear":font_clear,"actual_rows_clear":overlap_clear and bounds_clear and visible_lines_complete,"actual_compact_span_clear":span_clear,"energy":ImpactReadout.energy(e,game.last_impulse>0.),"load":ImpactReadout.load(game.last_force_kn,game.last_impulse>0.),"actual_load_label":game.force_label.text,"actual_event":game.event_label.text,"launch_controls":game.launch_controls.is_visible_in_tree(),"wide_dock_active":game.career_launch_instrument.desktop_wide_dock.active}
func physical(origin:int)->Dictionary:
	var t:RigidBody3D=game.tire
	return {"engine_tick":Engine.get_physics_frames()-origin,"position":v3(t.global_position),"velocity":v3(t.linear_velocity),"angular":v3(t.angular_velocity),"sleeping":t.sleeping,"paused":game.paused,"frozen":t.freeze,"state":game.state,"score":game.stage_score,"time":game.time,"hits":game.career_hits.hits.duplicate(true),"cue":game.impact_cinematic.active,"cue_elapsed":game.impact_cinematic.elapsed,"cue_factor":game.cinematic_factor}
func input(key:Key)->void:
	var e:=InputEventKey.new();e.pressed=true;e.keycode=key;game.call("_unhandled_input",e)
func run()->void:
	var arm:=arg("--hud-arm=");var dir:=arg("--receipt-dir=");var requested:=arm=="positive"
	ck("actual declared native arm and fresh profile",arm in ["stock","positive","negative"] and not dir.is_empty() and OS.get_environment("CAREER_COMPACT_HUD_NATIVE")=="1" and not FileAccess.file_exists("user://descent_career_v2.cfg"))
	ck("actual native renderer and physical 1280x720 window",DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus" and root.size==Vector2i(1280,720))
	ck("actual optional native owner requested and negative wins",ExperimentalFeatures.runtime_requested(CareerCompactHUD.ID)==requested and ExperimentalFeatures.cli_decision(CareerCompactHUD.ID)==(null if arm=="stock" else requested))
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game)
	for i in 120:await physics_frame
	await frame()
	ck("actual real Ireland READY child and zero score",game.state=="READY" and game.next_gen_career and game.biome==0 and game.career.selected_id=="child_bike" and game.speed==12. and game.aim==0. and game.stage_score==0 and game.career_hits.hits.is_empty())
	ck("actual native eligible and real compact dock unchanged",CareerCompactHUD.eligible(root.get_visible_rect().size,Vector2(root.size)) and game.career_launch_instrument.desktop_wide_dock.active)
	ck("actual source compact owner active only in positive",game.compact_hud_layout_active==requested)
	var u:=ui();var capture:Dictionary={"ready":u};var physical_rows:Array[Dictionary]=[];var images:Array[String]=[]
	ck("actual READY secondary lines present, mission and bonus explicit",u.labels.mission.text.contains("STAGE CLEAR") and u.labels.mission.text.contains("BONUS") and u.labels.objectives.visible and u.labels.powerup.visible and not u.actual_secondary_hidden)
	if requested:ck("actual READY physical font and independent safe label layout",u.actual_font_clear and u.actual_rows_clear and u.actual_compact_span_clear)
	DirAccess.make_dir_recursive_absolute(dir);snap(dir,"ready");images.append("ready")
	input(KEY_SPACE);var origin:=Engine.get_physics_frames()
	ck("actual public legal Space launch",game.state=="RUNNING" and not game.tire.freeze and absf(game.tire.linear_velocity.length()-12.)<.12)
	var cue_frames:=0;var prior_seen:=false;var paused_seen:=false;var resumed_seen:=false;var return_seen:=false;var ordinary_ready:=false
	for i in 420:
		await frame()
		var p:=physical(origin);var s:=ui();physical_rows.append(p)
		if not prior_seen and not s.actual_contact_cue and not ordinary_ready and i>=2:
			capture["rolling"]=s;snap(dir,"rolling");images.append("rolling");ordinary_ready=true
		if s.actual_contact_cue and not game.paused:
			prior_seen=true;cue_frames+=1
			if not capture.has("impact") and cue_frames>=4:
				capture["impact"]=s;snap(dir,"impact");images.append("impact")
				ck("actual genuine direct first impact cue and earned score",game.impact_cinematic.active and game.last_impulse>0. and game.stage_score>0 and not game.career_hits.hits.is_empty())
				ck("actual adaptive real J/N label retained",s.energy.contains("J") and s.load.contains("N") and s.actual_load_label==s.load)
				if requested:ck("actual cue prioritizes exact primary mission, hides only secondary lines",s.labels.mission.text==Mission.stage_line(game.biome,game.stage_score,game.career_hits.hits.size()) and not s.labels.objectives.visible and not s.labels.powerup.visible and s.actual_secondary_hidden and s.actual_font_clear and s.actual_rows_clear and s.actual_compact_span_clear)
				else:ck("actual stock cue retains original secondary lines",s.labels.mission.text.contains("BONUS") and s.labels.objectives.visible and not s.actual_secondary_hidden)
			if cue_frames>=8 and not paused_seen:
				input(KEY_P);paused_seen=true
				var pause_before:=physical(origin)
				await frame();var paused_ui:=ui();capture["paused"]=paused_ui;snap(dir,"paused");images.append("paused")
				for hold in 3:await frame()
				var pause_after:=physical(origin)
				ck("actual user pause retains same genuine cue without simulation/score advancement",game.paused and game.tire.freeze and pause_before.position==pause_after.position and pause_before.time==pause_after.time and pause_before.score==pause_after.score and pause_before.hits==pause_after.hits and pause_before.cue_elapsed==pause_after.cue_elapsed and pause_after.cue)
				ck("actual pause restores secondary mission text and no active contact overlay",not paused_ui.actual_contact_cue and paused_ui.labels.mission.text.contains("BONUS") and paused_ui.labels.objectives.visible and paused_ui.labels.powerup.visible and not paused_ui.actual_secondary_hidden)
				if requested:ck("actual paused compact label readability and bounds restored",paused_ui.actual_font_clear and paused_ui.actual_rows_clear and paused_ui.actual_compact_span_clear)
				input(KEY_P);await frame();var resumed:=ui();capture["resumed"]=resumed;snap(dir,"resumed");images.append("resumed");resumed_seen=true
				ck("actual P resume returns to same existing contact cue",not game.paused and resumed.actual_contact_cue and game.impact_cinematic.active and game.career_hits.hits.size()==pause_after.hits.size())
				if requested:ck("actual resume restores compact cue hierarchy",resumed.actual_secondary_hidden and not resumed.labels.objectives.visible and not resumed.labels.powerup.visible and resumed.actual_font_clear and resumed.actual_rows_clear)
		if prior_seen and resumed_seen and not s.actual_contact_cue and not game.paused:
			capture["returned"]=s;snap(dir,"returned");images.append("returned");return_seen=true
			ck("actual automatic cue completion restores ordinary secondary mission",not game.impact_cinematic.active and s.labels.mission.text.contains("BONUS") and s.labels.objectives.visible and s.labels.powerup.visible and not s.actual_secondary_hidden)
			if requested:ck("actual returned compact font and safe label bounds",s.actual_font_clear and s.actual_rows_clear and s.actual_compact_span_clear)
			break
	ck("actual complete native continuous route with genuine cue, pause, resume and return",prior_seen and paused_seen and resumed_seen and return_seen and cue_frames>=8 and images.size()==6 and physical_rows.size()>10 and game.career_hits.launches==1 and game.state=="RUNNING")
	ck("actual no fabricated career save",not FileAccess.file_exists("user://descent_career_v2.cfg"))
	var report:Dictionary={"arm":arm,"checks":checks,"failures":failures,"actual_renderer":RenderingServer.get_current_rendering_method(),"actual_window":rect(Rect2(Vector2.ZERO,Vector2(root.size))),"cue_frames":cue_frames,"images":images,"observed_ui":capture,"physical_rows":physical_rows,"score":game.stage_score,"ledger":game.career_hits.hits.duplicate(true)}
	game.set_process(false);game.set_physics_process(false);game.process_mode=Node.PROCESS_MODE_DISABLED
	if game.fixed_camera_presentation!=null:game.fixed_camera_presentation.close(game.camera)
	game.trace.close()
	var f:=FileAccess.open(dir.path_join("receipt.json"),FileAccess.WRITE);f.store_string(JSON.stringify(report));f.close()
	print("CAREER_COMPACT_HUD_NATIVE_QA %d/%d"%[checks-failures,checks]);quit(0 if failures==0 else 1)
