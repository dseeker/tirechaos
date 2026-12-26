extends SceneTree
## Actual game-screen inventory. One case per process; no synthetic UI, no
## fake game state/results. Read-only eligibility demonstrations explicitly
## labeled; renderer and source SHA recorded next to each original PNG.
const SCENES={
	"descent":"res://scenes/descent_next_gen.tscn","avalanche":"res://scenes/avalanche.tscn","bowling":"res://scenes/tire_bowling.tscn","curling":"res://scenes/tire_curling.tscn","creator":"res://scenes/chaos_creator.tscn","tutorial":"res://scenes/tire_lab.tscn","dizzy":"res://scenes/dizzy_derby.tscn","ring":"res://scenes/ring_toss.tscn","golf":"res://scenes/tire_golf.tscn","artist":"res://scenes/avalanche_artist.tscn","speed":"res://scenes/speed_demon.tscn","explore":"res://scenes/descent_explore.tscn",
	"hub":"res://scenes/tire_bowling.tscn","garage":"res://scenes/descent_next_gen.tscn","hud-standalone":""
}
const R=preload("res://scripts/career_runtime.gd")
var case_id:=""
var phase:="ready"
var source_sha:=""
var output:=""
var rows:Array[Dictionary]=[]
var gaps:Array[Dictionary]=[]
var g:Node3D
var nav:Node
var fixture_context:="fresh local session"
var failure:=false
var max_ticks:=10000
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func settle(n:int)->void:
	for i in n:await process_frame
func state()->String:
	if not is_instance_valid(g):return "STANDALONE CONTROL FIXTURE"
	if g is TireTrials:return str(TireTrials.State.keys()[g.state])
	if g is AdvancedTireTrials:return str(AdvancedTireTrials.State.keys()[g.state])
	if g is AvalancheGame:return g.phase
	if g is ChaosCreator:return "ROLLING" if g.running else "EDITOR"
	if "outcome" in g:return str(g.outcome)
	if "state" in g:return str(g.state)
	return "UNKNOWN"
func details()->Dictionary:
	var d:Dictionary={"state":state()}
	if not is_instance_valid(g):return d
	for key in ["stage_score","score","score_base","hits","knocked","last_hits","shots","shot","biome","launches","released","power","aim","pitch","offset","selected_tire_id","outcome","running","active"]:
		if key in g:
			var value:Variant=g.get(key)
			if value is String or value is float or value is int or value is bool:d[key]=value
	if "career" in g and g.career!=null:d["read_only_career"]=g.career.read_only;d["selected_career_tire"]=g.career.selected_id
	if "career_panel" in g and is_instance_valid(g.career_panel) and g.career_panel.visible:
		var panel:Control=g.career_panel
		d["garage_inspected_index"]=panel.inspected;d["actual_livery_preview"]=panel.preview_design;d["actual_fitting_preview"]=panel.fitting_preview
		d["actual_livery_label"]=panel.livery_title.text;d["actual_fitting_label"]=panel.fitting_title.text
	if "last_result" in g and g.last_result is Dictionary:d["last_result"]=g.last_result
	if "stage_result" in g and g.stage_result is Dictionary:d["stage_result"]=g.stage_result
	if "result" in g and g.result is Dictionary:d["result"]=g.result
	var body:RigidBody3D
	if "active_tire" in g and g.active_tire is RigidBody3D:body=g.active_tire
	elif "tire" in g and g.tire is RigidBody3D:body=g.tire
	if is_instance_valid(body):d["body_mass_kg"]=body.mass;d["body_position"]=LabTrace.vec(body.global_position);d["body_speed_mps"]=body.linear_velocity.length()
	return d
func manifest()->void:
	var f:=FileAccess.open(output.path_join("manifest.json"),FileAccess.WRITE)
	if f!=null:
		f.store_string(JSON.stringify({"schema":1,"case":case_id,"phase_requested":phase,"source_sha":source_sha,"renderer":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name(),"physical_light_units":bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)),"resolution":[1280,720],"runtime_args":OS.get_cmdline_user_args(),"fixtures":"actual game nodes; entitlement-only demonstrations identified per row, no injected game scores/results","screens":rows,"gaps":gaps,"failure":failure},"  "));f.close()
func gap(screen:String,why:String,required:=true)->void:
	gaps.append({"screen":screen,"why":why,"observed_state":state(),"required":required})
	if required:failure=true
	print("UX_INVENTORY_GAP ",JSON.stringify(gaps.back()));manifest()
func snap(screen:String,note:="")->void:
	RenderingServer.render_loop_enabled=true
	for i in 3:await process_frame;await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image();var name:="%s-%s.png"%[case_id,screen];var path:=output.path_join(name)
	if im.get_size()!=Vector2i(1280,720) or im.save_png(path)!=OK:
		RenderingServer.render_loop_enabled=false;gap(screen,"native framebuffer save/resolution failed");return
	var row:Dictionary={"id":case_id+"/"+screen,"mode":case_id,"screen":screen,"file":name,"sha256":FileAccess.get_sha256(path),"width":im.get_width(),"height":im.get_height(),"actual_scene":g.scene_file_path if is_instance_valid(g) else "standalone real Control fixture","source_sha":source_sha,"renderer":RenderingServer.get_current_rendering_method(),"fixture_context":fixture_context,"observed_state":state(),"state_data":details(),"note":note}
	rows.append(row);print("UX_INVENTORY_SCREEN ",JSON.stringify(row));manifest();RenderingServer.render_loop_enabled=false
func reveal(c:Control)->void:
	var ancestor:=c.get_parent()
	while is_instance_valid(ancestor):
		if ancestor is ScrollContainer:
			ancestor.ensure_control_visible(c);await settle(5)
		ancestor=ancestor.get_parent()
func click(c:Control)->void:
	if not is_instance_valid(c) or not c.is_visible_in_tree():return
	await reveal(c)
	# Control rectangles are logical canvas coordinates, not physical
	# readback pixels. Canvas-items stretch (1600×900 ->1280×720) must
	# NEVER discard the visible right/bottom controls using root.size.
	var logical:=Vector2(root.content_scale_size) if root.content_scale_size.x>0 else root.get_visible_rect().size
	var visible_rect:=c.get_global_rect().intersection(Rect2(Vector2.ZERO,logical))
	var ancestor:=c.get_parent()
	while is_instance_valid(ancestor):
		if ancestor is Control and (ancestor is ScrollContainer or ancestor.clip_contents):visible_rect=visible_rect.intersection(ancestor.get_global_rect())
		ancestor=ancestor.get_parent()
	if visible_rect.size.x<4. or visible_rect.size.y<4.:
		print("UX_INPUT_CLIPPED ",c.get_path()," control=",c.get_global_rect()," logical=",logical," physical=",root.size);return
	var pos:=visible_rect.get_center()
	print("UX_INPUT_CLICK ",c.get_path()," logical_center=",pos," control=",c.get_global_rect()," logical=",logical," visible=",root.get_visible_rect()," physical=",root.size," state_before=",state())
	await click_point(pos);print("UX_INPUT_AFTER state=",state())
func click_point(pos:Vector2)->void:
	var motion:=InputEventMouseMotion.new();motion.position=pos;motion.global_position=pos;root.push_input(motion,true);await process_frame
	for pressed in [true,false]:
		var event:=InputEventMouseButton.new();event.position=pos;event.global_position=pos;event.button_index=MOUSE_BUTTON_LEFT;event.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0;event.pressed=pressed;root.push_input(event,true);await process_frame
func key(code:Key)->void:
	for pressed in [true,false]:
		var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=pressed;root.push_input(e,true);await process_frame
func pause_view(screen:="pause")->void:
	if not is_instance_valid(nav):gap(screen,"persistent navigation unavailable");return
	nav.open_pause();await settle(3)
	if nav.pause_panel.visible and paused:await snap(screen,"Actual universal pause overlay; live mode remains loaded.")
	else:gap(screen,"actual pause panel did not open")
	nav.resume();await settle(2)
func hub()->void:
	# Real current scene remains behind the actual universal menu; no fake
	# UI-only replacement or live miniature scene loading.
	nav.open_modes();await settle(8)
	if not nav.hub.visible or not paused:gap("top","actual mode hub missing");return
	await snap("top","Actual 12-mode launcher, top viewport.")
	nav.hub.cards[10].grab_focus();nav.hub.scroll.ensure_control_visible(nav.hub.cards[10]);await settle(8)
	await snap("bottom","Actual launcher scrolled to remaining mode thumbnails.")
	nav.resume();await settle(3)
	await pause_view()
	var settings:Node=root.get_node_or_null("PlayerSettings")
	if is_instance_valid(settings):
		settings.toggle_menu();await settle(4)
		if settings.panel.visible:await snap("settings","Actual settings opened; no settings changed.")
		else:gap("settings","settings menu not visible")
		settings.toggle_menu()
func garage_tab(ui:Control,index:int)->void:
	# New showroom keeps only one details tab visible. Earlier exact source
	# used stacked controls; support both without bypassing the actual UI.
	if "preview_tabs" in ui and ui.preview_tabs.size()>index:
		await click(ui.preview_tabs[index]);await settle(5)
		if ui.active_preview_tab!=index:gap("garage-tab-"+str(index),"actual showroom tab failed to open")
func garage()->void:
	if not g.next_gen_career or not g.career.read_only or g.state!="READY":gap("fresh","read-only actual career garage not ready");return
	g._toggle_garage();await settle(25)
	var ui:Control=g.career_panel
	if not ui.visible or ui.rows.size()!=15:gap("fresh","actual 15-tire garage missing");return
	await snap("fresh","Fresh read-only collection; no artificial career medals.")
	if ui.livery_buttons.size()!=3 or ui.fitting_buttons.size()!=3:gap("styles","three-style/fitting controls absent from actual garage");return
	# A locked preview is a real intended UI behavior, not an earned item.
	await garage_tab(ui,0)
	await click(ui.livery_buttons[1]);await settle(16)
	if ui.preview_design==1:await snap("locked-custom","Actual locked custom livery inspection, no unlock or equip.")
	else:gap("locked-custom","actual style click failed")
	await garage_tab(ui,1)
	await click(ui.fitting_buttons[2]);await settle(16)
	if ui.fitting_preview!=2:
		ui.fitting_buttons[2].grab_focus();await settle(5);await key(KEY_ENTER);await settle(12)
	if ui.fitting_preview==2:
		await reveal(ui.fitting_apply);await snap("locked-fitting","Actual fitting scroll region showing the locked gate and tradeoffs.")
		await reveal(ui.hero_studio);await snap("locked-fitting-model","Actual real tire studio mesh after selecting locked fitting preview.")
	else:gap("locked-fitting","actual fitting click failed")
	# Explicit entitlement-only, read-only demonstration. Not real career
	# achievements; no player save and no fake results screen.
	var profile:R.Progress=g.career.progress
	profile.clean_stars=[3,3,3,3,3,3];profile.mastery_stars=[3,3,3,3,3,3]
	profile.records["mastery:irish_meadows:quarry_loader"]={"clears":1,"best_stars":2}
	profile.records["mastery:irish_meadows:mining_truck"]={"clears":1,"best_stars":3}
	fixture_context="read-only entitlement demo; prior medals/eligibility seeded solely to inspect available garage choices, not earned play"
	ui.refresh();await settle(12)
	if profile.available_tires().size()!=15:gap("demo-collection","fixture eligibility incomplete");return
	await snap("demo-collection","All-15 entitlement demonstration; upper collection.")
	ui.catalog_scroll.ensure_control_visible(ui.rows[14]);await settle(7);await click(ui.rows[14]);await settle(16)
	if ui.inspected!=14:gap("demo-legendary","actual legendary card not selected")
	else:
		await garage_tab(ui,0)
		await click(ui.livery_buttons[2]);await settle(16)
		if ui.preview_design!=2:
			ui.livery_buttons[2].grab_focus();await settle(5);await key(KEY_ENTER);await settle(12)
		if ui.preview_design!=2:gap("demo-elite-livery","Actual Elite preview did not select; keep observed livery truth",false)
		await garage_tab(ui,1)
		await click(ui.fitting_buttons[1]);await settle(18)
		if ui.fitting_preview!=1:
			ui.fitting_buttons[1].grab_focus();await settle(5);await key(KEY_ENTER);await settle(12)
		if ui.fitting_preview!=1:gap("demo-legendary-fitting","Actual fitting choice did not select")
		else:
			await reveal(ui.fitting_apply);await snap("demo-legendary-fitting","Actual giant tire %s / %s fitting controls; no saved upgrade claim."%[ui.livery_title.text,ui.fitting_title.text])
		await reveal(ui.hero_studio);await snap("demo-legendary","Actual giant tire %s / %s real studio mesh; no saved upgrade claim."%[ui.livery_title.text,ui.fitting_title.text])
	ui.stage_picker.show_popup();await settle(6)
	if ui.stage_picker.get_popup().visible:await snap("stage-picker","Actual six-stage picker popup.")
	else:gap("stage-picker","actual popup not visible")
	ui.stage_picker.get_popup().hide();ui.hide();await settle(4)
func ready_controls()->void:
	if case_id=="explore":
		if is_instance_valid(g.exploration_panel) and g.exploration_panel.visible:
			await snap("map","Actual free exploration coordinate and tire planner; recordless session.")
			var planner:Control=g.exploration_panel
			# Confirm the currently displayed legal map point through the
			# actual button, not by teleporting a running body. A blocked
			# initial point remains an observed gap, not a fake placement.
			if not planner.confirm_button.disabled:
				await click(planner.confirm_button)
				for i in 180:
					await physics_frame
					if not planner.busy:break
				if not planner.visible and g.exploration_origin.is_finite():await snap("map-confirmed","Actual validated pre-release world placement, recordless.")
				else:gap("map-confirmed","actual physical placement did not confirm",false)
			else:gap("map-confirmed","actual planner rejected initial coordinate",false)
			if planner.visible:planner.close()
			await settle(4)
		else:gap("map","actual explore planner did not open")
	await snap("ready","Actual initial screen; no aim or power preselected by capture fixture.")
	# Capture the actual existing input widget through native pointer events.
	if "timing_hud" in g and is_instance_valid(g.timing_hud) and g.timing_hud.visible:
		var hud:Control=g.timing_hud
		var dial:Rect2=hud.aim_dial.get_global_rect();var meter:Rect2=hud.power_meter.get_global_rect()
		await click_point(dial.position+Vector2(dial.size.x*.65,dial.size.y*.32))
		await click_point(meter.position+Vector2(meter.size.x*.48,meter.size.y*.4))
		if hud.offset_enabled:await click(hud.offset_plus)
		if "loft_input" in g and is_instance_valid(g.loft_input):g.loft_input.value=35.
		await settle(5);await snap("manual-aim","Actual pointer-driven aim and power; displayed selected values from backing game controls.")
func launch_actual()->bool:
	if g is TireTrials or g is AdvancedTireTrials:
		if "timing_hud" in g and is_instance_valid(g.timing_hud) and g.timing_hud.visible:
			await click(g.timing_hud.set_button);await ticks(5)
			if state() not in ["ROLLING","RUNNING"]:
				# Report pointer gap first, then test the real accessible focused
				# keyboard path. No direct signal, state/score or solver mutation.
				gap("pointer-launch","actual SET POWER click failed; test keyboard parity separately",false)
				g.timing_hud.set_button.grab_focus();await settle(3);await key(KEY_ENTER);await ticks(5)
			return state() in ["ROLLING","RUNNING"]
		# An older source can be inventoried accurately, but never passed
		# off as the new timing interface. Do not solve the shot for it.
		g.power_slider.value=lerpf(g.power_slider.min_value,g.power_slider.max_value,.48)
		g.angle_slider.value=lerpf(g.angle_slider.min_value,g.angle_slider.max_value,.55)
		return g.launch()
	if g is AvalancheGame:return g.begin(false)
	if g is ChaosCreator:
		# Actual legal editor placement, not pre-existing or fake results.
		var placement_ok:=true
		for item in [Vector3(0,8,0),Vector3(1,13,-2),Vector3(2,17,3)]:placement_ok=g.add_object(int(item.x),item.y,item.z) and placement_ok
		if placement_ok:await snap("editor-layout","Actual legal creator layout with separately placed crate, barrel, boulder before release.")
		else:gap("editor-layout","actual creator placement rejected",false)
		return g.launch()
	if case_id=="tutorial":g.launch();return g.active
	if case_id in ["descent","explore"]:
		if not g.career.read_only:return false
		g.power_slider.value=lerpf(g.power_slider.min_value,g.power_slider.max_value,.48);g.aim_slider.value=0.
		g.launch();return g.state=="RUNNING"
	return false
func running_state()->bool:
	if g is AvalancheGame:return g.phase in ["COUNTDOWN","RELEASE","PREVIEW"]
	if g is ChaosCreator:return g.running
	if case_id=="tutorial":return g.active
	return state() in ["ROLLING","RUNNING"]
func result_state()->bool:
	if g is AvalancheGame:return g.phase in ["RESULTS","PREVIEW_COMPLETE"]
	if g is ChaosCreator:return not g.running and g.launches>0
	if case_id=="tutorial":return not g.active and g.outcome!="READY"
	return state() in ["RESULT","RESULTS","COMPLETE","RUN COMPLETE","OFF MAP"]
func full_mode()->void:
	await ready_controls()
	if phase=="ready":await pause_view();return
	if not await launch_actual():gap("in-play","actual legal launch rejected");await pause_view();return
	for i in 1800:
		await physics_frame
		if g is AvalancheGame:
			if g.released>=20:break
		elif i>=18:break
	if running_state():await snap("in-play","Actual advancing solver after explicit release; no injected motion or score.")
	else:gap("in-play","run terminated before visible advancing frame")
	await pause_view()
	for i in max_ticks:
		if result_state():break
		await physics_frame
	if result_state():await snap("results","Actual observed one-attempt result/editor return; result may be a failed shot, not a full campaign completion.")
	else:gap("results","bounded natural wait expired; results not fabricated")
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--inventory-case="):case_id=arg.trim_prefix("--inventory-case=")
		if arg.begins_with("--inventory-phase="):phase=arg.trim_prefix("--inventory-phase=")
		if arg.begins_with("--inventory-source="):source_sha=arg.trim_prefix("--inventory-source=")
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--inventory-max-ticks="):max_ticks=clampi(int(arg.trim_prefix("--inventory-max-ticks=")),60,120000)
	if case_id not in SCENES or phase not in ["ready","all"] or source_sha.length()!=40 or output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false;manifest()
	if case_id=="hud-standalone":gap("standalone","use dedicated actual golf_timing_hud_qa.gd fixture; not a game screen",false);quit(0);return
	var path:String=SCENES[case_id]
	if change_scene_to_file(path)!=OK:gap("entry","actual game scene failed to load");quit(2);return
	await scene_changed;await settle(10);g=current_scene;nav=root.get_node_or_null("ModeNavigation")
	if case_id=="hub":await hub()
	elif case_id=="garage":await garage()
	else:await full_mode()
	manifest();print("UX_INVENTORY_SUMMARY case=",case_id," captured=",rows.size()," gaps=",gaps.size()," failure=",failure);quit(1 if failure else 0)
