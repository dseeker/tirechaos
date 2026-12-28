extends SceneTree
# Lightweight actual production UI/autoload fixture. Uses genuine hub cards,
# focus graph, signals and input dispatch with a tiny navigation scene adapter,
# not a full mountain or mini-game. Separate universal_mode_navigation_qa
# instantiates all actual gameplay scenes.
class SceneAdapter:
	extends Node3D
	var state:="READY"
	var score:=123
	var career_panel:Control
	var game_button:Button
	func _ready()->void:
		game_button=Button.new();game_button.text="Game control"
		game_button.position=Vector2(12,75);add_child(game_button)
		career_panel=ColorRect.new();career_panel.size=Vector2(100,50);add_child(career_panel);career_panel.hide()
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func key(k:Key,shift:=false)->void:
	var e:=InputEventKey.new();e.keycode=k;e.pressed=true;e.shift_pressed=shift;Input.parse_input_event(e)
	await process_frame
	e=InputEventKey.new();e.keycode=k;e.shift_pressed=shift;Input.parse_input_event(e)
	await process_frame
func focused()->Control:return root.gui_get_focus_owner()
func run()->void:
	var s:=SceneAdapter.new();s.scene_file_path=TireModeHub.MODES[0][4];root.add_child(s);current_scene=s
	await process_frame;await process_frame
	var nav:=root.get_node("ModeNavigation")
	var settings:=root.get_node("PlayerSettings")
	check(nav.hub.cards.size()==12 and nav.main_menu_button.visible,"12 production hub buttons and persistent Main Menu")
	var paths:Dictionary={}
	for i in TireModeHub.MODES.size():
		var p:String=TireModeHub.MODES[i][4]
		check(ResourceLoader.exists(p) and not nav.hub.cards[i].disabled and not paths.has(p),"installed distinct selectable mode path: "+p)
		paths[p]=true
		s.scene_file_path=p;s.state="READY" if i%2==0 else "RESULTS"
		var prior:=s.state
		await process_frame
		nav.main_menu_button.pressed.emit()
		check(paused and nav.hub.visible and focused()==nav.hub.hero,"actual menu opens and hero receives focus "+str(i))
		nav.hub.cards[i].pressed.emit()
		check(not paused and not nav.hub.visible and s==current_scene and s.state==prior and s.score==123,"same-mode actual card resumes original state/score "+str(i))
	s.scene_file_path=TireModeHub.MODES[0][4];await process_frame
	# All twelve actual UI cards reachable by Tab in declared visual order.
	nav.open_modes();await process_frame
	var ordered:Array=[nav.hub.back_button]
	for i in TireModeHub.VISUAL_ORDER:ordered.append(nav.hub.cards[i])
	nav.hub.back_button.grab_focus()
	for i in ordered.size():
		check(focused()==ordered[i],"actual Tab focus "+str(i))
		await key(KEY_TAB)
	check(focused()==ordered[0],"Tab wraps inside hub")
	await key(KEY_TAB,true);check(focused()==ordered.back(),"Shift+Tab wraps inside hub")
	# Test actual directional keys at responsive 1-, 2- and 4-column layouts.
	for width in [720.,1000.,1600.,2200.]:
		nav.hub.size=Vector2(width,900)
		nav.hub._responsive_layout()
		check(nav.hub.section_grids[0].columns==(4 if width>=1250. else (2 if width>=760. else 1)),"actual responsive columns at width "+str(width))
		await process_frame
		nav.hub.hero.grab_focus();await key(KEY_DOWN)
		check(focused()==nav.hub.cards[11],"Down from hero enters visually first Free Exploration at width "+str(width))
		await key(KEY_UP);check(focused()==nav.hub.hero,"Up returns hero at width "+str(width))
		for card in nav.hub.cards:
			check(card.get_node_or_null(card.focus_neighbor_left) in ordered and card.get_node_or_null(card.focus_neighbor_right) in ordered and card.get_node_or_null(card.focus_neighbor_top) in ordered and card.get_node_or_null(card.focus_neighbor_bottom) in ordered,"all arrow neighbors stay in hub "+card.name+" width "+str(width))
	nav.hub.cards[8].grab_focus()
	await key(KEY_F12)
	check(settings.panel.visible and paused and focused()==settings.controls["master"],"F12 from focused hub opens settings and master focus")
	var setting_first:Control=settings.controls["master"]
	# Verify the actual visible controls in visual order, including all
	# three footer actions. Never infer the count from the old two-button
	# layout or read the focus links to manufacture the expected traversal.
	var setting_order:Array[Control]=[]
	for control in settings.controls.values():
		if control is Control and control.focus_mode!=Control.FOCUS_NONE:setting_order.append(control)
	var footer:Control=settings.experimental_button.get_parent()
	var restore:=footer.get_child(0) as Button if footer.get_child_count()>0 else null
	check(is_instance_valid(restore) and restore.text=="RESTORE DEFAULTS" and footer.get_child_count()==3 and footer.get_child(1)==settings.experimental_button and footer.get_child(2)==settings.return_button,"actual visible settings footer has Restore Defaults, Experimental Features and Return in visual order")
	if not is_instance_valid(restore):quit(1);return
	setting_order.append(restore);setting_order.append(settings.experimental_button);setting_order.append(settings.return_button)
	check(setting_order[0]==setting_first and setting_order.size()>3,"actual complete settings order starts with master volume")
	var visited:Dictionary={}
	for i in setting_order.size():
		var focus:=focused()
		check(is_instance_valid(focus) and settings.panel.is_ancestor_of(focus) and settings.settings_column.is_ancestor_of(focus) and focus.is_visible_in_tree() and focus==setting_order[i] and not visited.has(focus),"settings Tab stays inside top modal at exact visual control "+str(i)+" "+str(setting_order[i].name))
		visited[focus]=true
		await key(KEY_TAB)
	check(focused()==setting_first and visited.size()==setting_order.size(),"settings keyboard cycle covers each control and returns")
	await key(KEY_TAB,true)
	check(focused()==settings.return_button,"settings Shift+Tab wraps from master to actual Return action")
	await key(KEY_TAB,true)
	check(focused()==settings.experimental_button,"settings Shift+Tab reaches actual Experimental Features action")
	await key(KEY_ENTER)
	check(settings.panel.visible and settings.experimental_visible and not settings.settings_column.visible and paused,"actual keyboard Enter opens Experimental Features")
	var experiment_first:Control
	for feature in settings.experimental_controls.values():
		if not feature.disabled:experiment_first=feature;break
	var feature_state:Dictionary=settings.experimental_snapshot()
	var launch_args:=OS.get_cmdline_user_args()
	# The actual registry intentionally locks every preference during a
	# capture/baseline QA launch. Assert the real effective lock and focus
	# graph rather than requiring an enabled control that cannot exist.
	# In an ordinary launch, a missing enabled switch is still a failure.
	var capture_baseline:bool="--capture-mode" in launch_args or "--baseline-world-preview" in launch_args
	check(feature_state.size()==ExperimentalFeatures.definitions().size() and settings.experimental_controls.size()==feature_state.size() and not feature_state.is_empty(),"actual experiment UI contains every typed registry definition")
	if capture_baseline:
		for spec in ExperimentalFeatures.definitions():
			var id:=String(spec.id)
			var item:CheckButton=settings.experimental_controls.get(id)
			var d:Dictionary=feature_state.get(id,{})
			check(is_instance_valid(item) and d.get("cli_locked",false) and item.disabled and item.focus_mode==Control.FOCUS_NONE,"actual capture baseline locks and removes focus from "+id)
		check(experiment_first==null and focused()==settings.experimental_back and settings.experimental_back.is_visible_in_tree(),"actual capture baseline has no enabled switch and focuses visible Back")
		await key(KEY_TAB)
		check(focused()==settings.experimental_reset,"actual capture experiment Tab reaches Reset, skipping locked switches")
		await key(KEY_TAB)
		check(focused()==settings.experimental_back,"actual capture experiment Tab wraps only the visible actions")
		await key(KEY_TAB,true)
		check(focused()==settings.experimental_reset,"actual capture experiment Shift+Tab reaches Reset")
		await key(KEY_TAB,true)
		check(focused()==settings.experimental_back,"actual capture experiment Shift+Tab reverses to Back")
	else:
		check(is_instance_valid(experiment_first) and focused()==experiment_first and not experiment_first.disabled and experiment_first.focus_mode!=Control.FOCUS_NONE and experiment_first.is_visible_in_tree(),"ordinary actual Experimental Features focuses first enabled switch")
	await key(KEY_ESCAPE)
	check(settings.panel.visible and not settings.experimental_visible and settings.settings_column.visible and paused and focused()==settings.experimental_button,"actual Escape leaves experiments and restores exact prior settings action")
	await key(KEY_TAB)
	check(focused()==settings.return_button,"settings Tab advances to Return after experiments close")
	await key(KEY_TAB)
	check(focused()==setting_first,"settings Tab returns to master after experiments close")
	await key(KEY_F8)
	check(settings.panel.visible and nav.hub.visible and paused,"F8 does not change hidden underlying mode while settings is open")
	var quality:OptionButton=settings.controls["quality"]
	quality.get_popup().popup();await process_frame
	check(quality.get_popup().visible,"actual settings quality dropdown open")
	await key(KEY_ESCAPE)
	check(settings.panel.visible and not quality.get_popup().visible,"Escape dismisses dropdown, not settings layer")
	await key(KEY_ESCAPE)
	check(not settings.panel.visible and nav.hub.visible and paused and focused()==nav.hub.cards[8],"Escape restores exact hub focus under settings")
	await key(KEY_ESCAPE)
	check(not paused and not nav.menu_open,"Escape resumes original scene")
	s.game_button.grab_focus();await key(KEY_ESCAPE)
	check(nav.pause_panel.visible and paused and focused()==nav.resume_button,"Escape focuses pause Resume")
	nav.choose_button.grab_focus();await key(KEY_F12)
	check(settings.panel.visible and paused,"Settings overlays pause")
	await key(KEY_ESCAPE)
	check(not settings.panel.visible and paused and nav.pause_panel.visible and focused()==nav.choose_button,"Close settings restores pause focus")
	await key(KEY_ESCAPE)
	check(not paused and focused()==s.game_button,"Resume restores prior gameplay control")
	nav.main_menu_button.grab_focus();nav.open_modes();nav.resume()
	check(focused()!=nav.main_menu_button,"Menu click does not retain focus that eats next Space launch")
	paused=true;nav.open_modes();nav.resume();check(paused,"Pre-existing pause preserved");paused=false
	Engine.time_scale=.25;nav.open_pause();nav.resume();check(Engine.time_scale==.25,"Resume does not alter existing slow motion");Engine.time_scale=1.
	s.career_panel.show();await process_frame
	check(not nav.main_menu_button.visible,"Visible garage modal hides global menu")
	nav.open_modes();check(not nav.menu_open,"Cannot stack global hub over another visible modal")
	s.career_panel.hide();await process_frame
	check(nav.main_menu_button.visible,"Closing modal returns persistent Main Menu")
	# Actual controller routes next state to installable scene without a
	# forced change on same-mode selection; full mode switch suite separate.
	current_scene=null;s.queue_free();await process_frame
	print("NAVIGATION FOCUS QA %d assertions, %d failures"%[checks,failures])
	quit(1 if failures>0 else 0)
