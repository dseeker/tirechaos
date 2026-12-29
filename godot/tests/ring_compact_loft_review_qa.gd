extends SceneTree
## Actual public Ring Toss narrow launch controls. Stock/negative narrow
## baseline failures remain RED; positive must use real visible pointer input.
const KEY:=&"ring_compact_loft_hud"
var checks:=0
var bad:=0
var expected:=false
var width:=720
var height:=400
var rows:Array[Dictionary]=[]
var native_out:=""
var native_frames:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func check(v:bool,s:String)->void:
	checks+=1;bad+=int(not v);print("PASS " if v else "FAIL ",s)
func frames(n:=4)->void:
	for i in n:await process_frame
func click_at(point:Vector2)->void:
	var m:=InputEventMouseMotion.new();m.position=point;m.global_position=point;root.push_input(m,true)
	await process_frame
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new();e.position=point;e.global_position=point;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=pressed
		root.push_input(e,true);await process_frame
func click(c:Control)->void:await click_at(c.get_global_rect().get_center())
func fits(c:Control,view:Rect2)->bool:
	return is_instance_valid(c) and c.is_visible_in_tree() and view.grow(1.).encloses(c.get_global_rect())
func measure(g:AdvancedTireTrials,label:String)->bool:
	var v:=root.get_visible_rect()
	var h:=g.timing_hud as GolfTimingHUD
	var dock:=g.trial_controls
	var names:=["aim","power","offset_minus","offset_plus","loft_input","loft_minus","loft_plus","charge","manual_launch"]
	var controls:Array[Control]=[h.aim_dial,h.power_meter,h.offset_minus,h.offset_plus,h.loft_input,h.loft_minus,h.loft_plus,h.charge_button,h.set_button]
	var all_inside:=fits(dock,v)
	var no_overlap:=true
	var rects:Dictionary={}
	for i in controls.size():
		var c:=controls[i]
		var r:=c.get_global_rect()
		all_inside=all_inside and fits(c,v) and dock.get_global_rect().grow(1.).encloses(r)
		rects[names[i]]=str(r)
		for j in i:no_overlap=no_overlap and not r.grow(-.5).intersects(controls[j].get_global_rect().grow(-.5))
	var nav:=root.get_node("ModeNavigation")
	var menu_clear:bool=fits(nav.main_menu_button,v) and not nav.main_menu_button.get_global_rect().intersects(dock.get_global_rect())
	var reflow:=expected and v.size.x<900.
	var actual_parent:=h.loft_box.get_parent()
	if reflow:
		var stage_panel:=g.top_label.get_parent().get_parent() as Control
		var score_panel:=g.score_label.get_parent().get_parent() as Control
		var header_clear:bool=not stage_panel.get_global_rect().intersects(dock.get_global_rect()) and not score_panel.get_global_rect().intersects(dock.get_global_rect())
		check(header_clear and dock.size.y<=v.size.y*.64,"actual compact dock leaves header separate and bounds height "+label)
		check(h.offset_minus.size.x>=44. and h.offset_minus.size.y>=44. and h.offset_plus.size.x>=44. and h.offset_plus.size.y>=44. and h.loft_input.size.y>=44. and h.loft_minus.size.x>=44. and h.loft_minus.size.y>=44. and h.loft_plus.size.x>=44. and h.loft_plus.size.y>=44. and h.set_button.size.y>=44. and h.power_meter.size.y>=44.,"actual compact pointer minimum targets 44px "+label)
		check(not h.loft_caption.visible and h.loft_input.prefix=="LOFT","actual compact input retains visible loft identification without a second heading row "+label)
	else:
		check(h.loft_caption.visible and h.loft_input.prefix=="" and h.custom_minimum_size.y==166. and h.power_meter.custom_minimum_size.y==62.,"actual original wide control layout restored "+label)
	check(h.ring_compact_reflow==reflow and actual_parent==(h.power_column if reflow else h.control_row),"actual independent responsive policy and real existing loft parent "+label)
	check(all_inside,"actual "+label+" all aim/power/offset/loft/charge/manual-launch targets inside viewport and dock")
	check(no_overlap and menu_clear,"actual "+label+" pointer targets separate and universal navigation safe")
	check(h.loft_input.size.y>=34. and h.loft_plus.size.x>=44. and h.loft_plus.size.y>=32. and h.set_button.size.y>=40. and h.charge_button.size.y>=55.,"actual "+label+" usable pointer target sizes")
	rows.append({"label":label,"actual_view":str(v),"actual_dock":str(dock.get_global_rect()),"controls":rects,"reflow":h.ring_compact_reflow,"inside":all_inside,"no_overlap":no_overlap,"menu_clear":menu_clear,"power":g.power,"aim":g.aim,"offset":g.offset,"loft":g.pitch,"state":g.state,"shot":g.shot})
	return all_inside and no_overlap and menu_clear
func state_values(g:AdvancedTireTrials)->Array:return [g.power,g.aim,g.offset,g.pitch,g.state,g.shot,g.score]
func set_view(w:int,h:int)->void:
	root.content_scale_size=Vector2i(w,h)
	root.size=Vector2i(w,h)
	await frames(9)
func native_frame(g:AdvancedTireTrials,label:String)->void:
	if native_out.is_empty():return
	# Independent actual root raster diagnostic, never run in headless.
	for i in 2:
		await process_frame
		await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	var view:=root.get_visible_rect()
	var file:=native_out.path_join(label+".png")
	var ok:=not im.is_empty() and im.get_size()==root.size and im.get_size()==Vector2i(view.size) and im.save_png(file)==OK
	check(ok,"actual native root PNG matches requested logical viewport "+label)
	if ok:
		native_frames.append({"label":label,"file":label+".png","sha256":FileAccess.get_sha256(file),"size":[im.get_width(),im.get_height()],"actual_view":[view.size.x,view.size.y],"frame":Engine.get_process_frames(),"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),"primitives":Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),"state":g.state,"shot":g.shot,"score":g.score,"renderer":RenderingServer.get_current_rendering_method()})
func finish(g:AdvancedTireTrials,save_before:String)->void:
	var after:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	check(save_before==after,"ordinary career save bytes unchanged")
	print("RING COMPACT ACTUAL ",JSON.stringify({"width":width,"height":height,"expected":expected,"rows":rows,"actual_result":g.last_result if is_instance_valid(g) else {},"checks":checks,"failures":bad,"native_raster_requested":not native_out.is_empty(),"native_frames":native_frames,"native_raster_proven":false,"native_raster_written":not native_out.is_empty() and not native_frames.is_empty() and native_frames.size()==(1 if not is_instance_valid(g) or g.state==AdvancedTireTrials.State.AIM else (4 if expected and width<900 else 2))}))
	quit(int(bad>0))
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if "--execute-ring-compact-loft-qa" not in args:quit(2);return
	var pref:Variant=null
	for a in args:
		if a=="--ring-compact-loft-qa-expect=on":expected=true
		elif a.begins_with("--ring-compact-loft-qa-width="):width=int(a.trim_prefix("--ring-compact-loft-qa-width="))
		elif a.begins_with("--ring-compact-loft-qa-height="):height=int(a.trim_prefix("--ring-compact-loft-qa-height="))
		elif a=="--ring-compact-loft-qa-save=on":pref=true
		elif a=="--ring-compact-loft-qa-save=off":pref=false
		elif a.begins_with("--ring-compact-loft-qa-native-out="):native_out=a.trim_prefix("--ring-compact-loft-qa-native-out=")
	if not native_out.is_empty():
		if DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or DirAccess.dir_exists_absolute(native_out):
			push_error("Native raster requested without actual Forward+ or with existing output");quit(2);return
		if DirAccess.make_dir_recursive_absolute(native_out)!=OK:quit(2);return
	var settings:=root.get_node("PlayerSettings")
	var policy:=ExperimentalFeatures.status(KEY,settings.experimental_values)
	check(not policy.default_on and policy.runtime_effective==expected and settings.experimental_controls.has(String(KEY)),"actual typed startup policy/UI")
	check(not ExperimentalFeatures.requested(KEY,PackedStringArray(["--ring-compact-loft-hud","--no-ring-compact-loft-hud"]),false),"explicit negative wins")
	if pref is bool:
		check(settings.set_experimental_value(String(KEY),pref),"actual public preference setter")
		check(settings.experimental_values[String(KEY)]==pref and settings.experimental_persistence_snapshot().config_matches_preferences,"actual ConfigFile persisted preference")
		check(ExperimentalFeatures.runtime_requested(KEY)==expected,"saved toggle does not mutate live session")
		print("RING COMPACT PREF ",JSON.stringify({"policy":ExperimentalFeatures.status(KEY,settings.experimental_values),"checks":checks,"failures":bad}))
		quit(int(bad>0));return
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	await set_view(width,height)
	var before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	if change_scene_to_file("res://scenes/tire_lab.tscn")!=OK:quit(3);return
	await scene_changed;await frames(6)
	var nav:=root.get_node("ModeNavigation")
	check(fits(nav.main_menu_button,root.get_visible_rect()),"actual public menu visible")
	await click(nav.main_menu_button)
	check(nav.hub.visible and paused,"actual pointer opens public Hub")
	var card:Control=nav.hub.cards[7]
	nav.hub.scroll.ensure_control_visible(card)
	await frames(5)
	check(fits(card,root.get_visible_rect()) and nav.hub.scroll.get_global_rect().has_point(card.get_global_rect().get_center()),"actual scrolled Ring card reachable")
	await click(card)
	var g:AdvancedTireTrials=null
	for i in 300:
		await process_frame
		if current_scene is AdvancedTireTrials and current_scene.scene_file_path=="res://scenes/ring_toss.tscn":g=current_scene as AdvancedTireTrials;break
	if g==null:check(false,"actual Ring scene loaded");finish(g,before);return
	await frames(12)
	var h:=g.timing_hud as GolfTimingHUD
	check(g.state==AdvancedTireTrials.State.AIM and h.is_visible_in_tree() and not h.set_button.disabled and not g.launch_button.visible and g.power==g.power_slider.min_value and g.aim==0. and g.offset==0.,"actual minimal-power manual start; no assisted preset")
	var ok:=measure(g,"initial")
	await native_frame(g,"initial")
	if not ok:
		# Preserve inherited stock/negative narrow RED. Do not select a
		# hidden/offscreen control or bypass it with a direct launch.
		check(false,"actual safe public pointer launch unavailable at inherited narrow layout")
		finish(g,before);return
	var initial:=state_values(g)
	await click(h.loft_plus)
	check(g.pitch==float(initial[3])+1. and g.shot==0 and g.state==AdvancedTireTrials.State.AIM,"actual visible loft plus changes one degree, no launch")
	await click(h.loft_minus)
	check(g.pitch==float(initial[3]),"actual visible loft minus restores exact")
	await click(h.offset_plus);check(g.offset>.0,"actual pointer offset plus")
	await click(h.offset_minus);check(is_zero_approx(g.offset),"actual pointer offset minus restores centered")
	for i in 50:
		if g.pitch>=55.:break
		await click(h.loft_plus)
	check(absf(g.pitch-55.)<.01 and absf(h.loft_input.value-55.)<.01,"actual visible loft controls set exact 55 degrees")
	var r:=h.power_meter.get_global_rect()
	var fraction:=(10.75-h.power_min)/(h.power_max-h.power_min)
	await click_at(r.position+Vector2(5.+fraction*(r.size.x-10.),r.size.y*.5))
	check(absf(g.power-10.75)<.01 and absf(h.power_value-10.75)<.01 and g.state==AdvancedTireTrials.State.AIM and g.shot==0,"actual power meter pointer sets 10.75m/s with no automatic shot")
	var intended:=state_values(g)
	if expected and width<900:
		# Focus is obtained by genuine public pointer actions, not injected.
		await click(h.loft_minus)
		await click(h.loft_plus)
		check(state_values(g)==intended and root.gui_get_focus_owner()==h.loft_plus,"actual final loft pointer restores selection and has focus")
		await set_view(960,540)
		check(measure(g,"resized-wide") and not h.ring_compact_reflow and state_values(g)==intended and root.gui_get_focus_owner()==h.loft_plus,"actual wide restoration preserves selected angle/power/loft and no auto launch")
		await native_frame(g,"resized-wide")
		await set_view(width,height)
		check(measure(g,"resized-narrow") and h.ring_compact_reflow and state_values(g)==intended and root.gui_get_focus_owner()==h.loft_plus,"actual narrow reflow restores same controls and selections")
		await native_frame(g,"resized-narrow")
	check(fits(h.set_button,root.get_visible_rect()) and not h.set_button.disabled,"actual visible accessible manual launch")
	await click(h.set_button)
	check(g.state==AdvancedTireTrials.State.RUNNING and g.shot==1 and is_instance_valid(g.tire),"actual pointer accepted exactly one natural Ring toss")
	for i in 1800:
		await physics_frame
		if g.state==AdvancedTireTrials.State.RESULT:break
	check(g.state==AdvancedTireTrials.State.RESULT and g.last_result.get("landed",false) and g.last_result.distance<.20 and g.last_result.combo==1 and g.last_result.points==100 and g.score==100,"actual full natural physical encirclement and score100 once")
	check(fits(g.launch_button,root.get_visible_rect()) and not g.launch_button.disabled,"actual visible result next button")
	await native_frame(g,"result")
	finish(g,before)
