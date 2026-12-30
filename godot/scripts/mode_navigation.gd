extends CanvasLayer
## Persistent, mode-independent navigation. Never destroys a run merely by
## opening a menu; switching or explicitly restarting resets the scene.
const CAMPAIGN="res://scenes/descent.tscn"
const NEXT_CAMPAIGN="res://scenes/descent_next_gen.tscn"
const TRUE_SCALE_EVEREST="res://scenes/everest_nextgen_stage.tscn"
const TRUE_SCALE_SWISS="res://scenes/swiss_nextgen_stage.tscn"
const ControllerMenuReview=preload("res://scripts/controller_menu_review.gd")
const DevSession=preload("res://scripts/developer_sandbox_session.gd")
const NativeSafeAreaOwner=preload("res://scripts/native_touch_safe_area_owner_review.gd")
var campaign_scene:=CAMPAIGN
var main_menu_button:Button
var pause_panel:ColorRect
var hub:TireModeHub
var was_paused:=false
var prior_focus:WeakRef
var menu_open:=false
var pending_scene_change:=false
var resume_button:Button
var restart_button:Button
var choose_button:Button
var developer_code:=DevSession.new()
var dev_badge:PanelContainer
var controller_menu:RefCounted
var touch_review:TouchFirstControls
var native_hub_safe_area:Variant
# Exact native opt-in Hub owner is suspended across the real Settings modal.
var _native_hub_settings_panel_id:=0
var _native_hub_settings_scene_id:=0
var _native_settings_previous_kind:=""
var _native_safe_kind:=""
var _native_safe_content:WeakRef
var _native_safe_scene:WeakRef
var _native_career_scene:WeakRef
var _native_career_outer:WeakRef
var _native_career_launch:WeakRef
var _native_career_garage:WeakRef
var _native_garage_return_launch:=false
var _native_nav_return_launch:=false
# Exact independent Swiss Career scene identity; shared native owner only.
var _native_swiss_scene:WeakRef
var _native_swiss_outer:WeakRef
var _native_swiss_interior:WeakRef
var _native_swiss_dock:WeakRef
var _native_nav_return_swiss:=false
var _native_swiss_fault:=""
var _native_swiss_sheet:WeakRef
var _native_swiss_sheet_kind:=""
var _native_swiss_sheet_scene_id:=0
var _native_swiss_after_sheet_scene_id:=0
var heading_font:Font=preload("res://assets/fonts/BebasNeue-Regular.ttf")

func _ready()->void:
	layer=95
	process_mode=Node.PROCESS_MODE_ALWAYS
	main_menu_button=_button("☰  MAIN MENU  [F8]",Vector2(190,42))
	main_menu_button.name="MainMenuButton"
	add_child(main_menu_button)
	main_menu_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	main_menu_button.offset_left=-105
	main_menu_button.offset_right=105
	main_menu_button.offset_top=8
	main_menu_button.offset_bottom=50
	main_menu_button.pressed.connect(open_modes)
	_build_pause_panel()
	hub=TireModeHub.new()
	hub.name="UniversalModeHub"
	hub.external_choose=select_mode
	hub.external_close=resume
	add_child(hub)
	hub.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_developer_badge()
	if ExperimentalFeatures.runtime_requested(&"touch_first_controls"):
		touch_review=TouchFirstControls.new()
		touch_review.name="TouchFirstControls"
		add_child(touch_review)
		if NativeSafeAreaOwner.requested(OS.get_cmdline_user_args(),OS.has_feature("ios"),true,DisplayServer.get_name()=="headless"):
			native_hub_safe_area=NativeSafeAreaOwner.new()
			native_hub_safe_area.name="NativeHubSafeAreaReview"
			add_child(native_hub_safe_area)
	get_tree().scene_changed.connect(_refresh_button)
	if ControllerMenuReview.enabled():
		controller_menu=ControllerMenuReview.new()
		get_viewport().gui_focus_changed.connect(controller_menu.focus_changed)
		get_tree().scene_changed.connect(controller_menu.cancel)
		Input.joy_connection_changed.connect(controller_menu.joy_connection_changed)

func _process(_delta:float)->void:
	_refresh_button()
	if is_instance_valid(controller_menu):controller_menu.refresh(self)
	if not _developer_code_surface():developer_code.reset()

func _refresh_button()->void:
	var scene:=get_tree().current_scene
	if is_instance_valid(scene) and scene.scene_file_path in [CAMPAIGN,NEXT_CAMPAIGN]:
		campaign_scene=scene.scene_file_path
	elif is_instance_valid(scene) and scene.scene_file_path in [TRUE_SCALE_EVEREST,TRUE_SCALE_SWISS]:
		campaign_scene=NEXT_CAMPAIGN
	var everest:=is_instance_valid(scene) and scene.scene_file_path==TRUE_SCALE_EVEREST
	# Stage 6 has a dedicated left status strip; reserve the right edge
	# for navigation. Preserve existing positions in all other modes.
	var anchor_x:=1.0 if everest else 0.5
	main_menu_button.anchor_left=anchor_x
	main_menu_button.anchor_right=anchor_x
	main_menu_button.offset_left=-230.0 if everest else -105.0
	main_menu_button.offset_right=-20.0 if everest else 105.0
	var menu_y:=118.0 if is_instance_valid(scene) and scene.scene_file_path in [CAMPAIGN,NEXT_CAMPAIGN,FreeExplorePlacement.SCENE] else (12.0 if everest else 8.0)
	main_menu_button.offset_top=menu_y
	main_menu_button.offset_bottom=menu_y+(touch_review.target_minimum() if is_instance_valid(touch_review) else 42.0)
	main_menu_button.visible=is_instance_valid(scene) and not menu_open and not _other_modal_visible()
	if is_instance_valid(dev_badge):
		dev_badge.visible=DevSession.enabled
		var top:=4.0 if menu_open or _developer_code_surface() else 70.0
		dev_badge.offset_top=top;dev_badge.offset_bottom=top+44.

func _other_modal_visible()->bool:
	var settings:=get_node_or_null("/root/PlayerSettings")
	if is_instance_valid(settings) and is_instance_valid(settings.panel) and settings.panel.visible:return true
	var scene:=get_tree().current_scene
	if not is_instance_valid(scene):return false
	for key in ["mode_hub","career_panel","garage_panel","exploration_panel"]:
		if key in scene:
			var panel:Variant=scene.get(key)
			if is_instance_valid(panel) and panel is Control and panel.visible:return true
	return false

func _developer_code_surface()->bool:
	# Never intercept text entry, gameplay keys, settings or unrelated modals.
	if pending_scene_change:return false
	var settings:=get_node_or_null("/root/PlayerSettings")
	if is_instance_valid(settings) and is_instance_valid(settings.panel) and settings.panel.visible:return false
	var scene:=get_tree().current_scene
	if not is_instance_valid(scene):return false
	var focus:=get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:return false
	if focus is OptionButton and focus.get_popup().visible:return false
	if menu_open and is_instance_valid(hub) and hub.visible:return true
	for key in ["mode_hub","career_panel","garage_panel"]:
		if key in scene:
			var panel:Variant=scene.get(key)
			if is_instance_valid(panel) and panel is Control and panel.visible:return true
	return false

func _developer_key(event:InputEventKey)->bool:
	if not _developer_code_surface() or event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		developer_code.reset();return false
	var key:=event.unicode
	if key==0 and event.keycode>=KEY_A and event.keycode<=KEY_Z:key=event.keycode
	# Shift can be used to type uppercase without interrupting the code.
	if event.keycode==KEY_SHIFT:return false
	var letter:=String.chr(key) if key>0 else ""
	if developer_code.feed(letter,Time.get_ticks_msec()):
		pending_scene_change=true
		DevSession.enabled=not DevSession.enabled
		_switch_developer_mode.call_deferred()
		return true
	# Matching prefixes are consumed only on the approved menu/garage surface.
	return not developer_code.prefix.is_empty()

func _switch_developer_mode()->void:
	# A fresh scene receives a fresh in-memory practice profile. Never carry
	# the sandbox into the real career or serialize artificial entitlements.
	var scene:=get_tree().current_scene
	if DevSession.enabled:DevSession.return_context.clear()
	if is_instance_valid(scene) and "career" in scene:
		var runtime:Variant=scene.get("career")
		if runtime!=null and runtime.has_method("cancel"):
			if DevSession.enabled and not runtime.progress.developer_sandbox and not runtime.exploring():
				var previous_stage:int=int(scene.get("biome")) if "biome" in scene else (5 if scene.scene_file_path==TRUE_SCALE_EVEREST else (4 if scene.scene_file_path.ends_with("swiss_nextgen_stage.tscn") else -1))
				if previous_stage>=0:DevSession.return_context={"stage":previous_stage,"mode":runtime.mode,"tire_id":runtime.selected_id,"equip_choice":runtime.selected_choice}
			runtime.cancel()
	resume()
	if not DevSession.enabled:
		get_tree().set_meta("developer_return_context",DevSession.return_context.duplicate())
		DevSession.return_context.clear()
	for key in ["everest_stage_runtime","everest_return_runtime","everest_return_stage","legacy_return","swiss_stage_runtime","swiss_return_runtime","swiss_return_stage","free_explore_runtime","free_explore_stage"]:
		if get_tree().has_meta(key):get_tree().remove_meta(key)
	get_tree().paused=false;Engine.time_scale=1.0;campaign_scene=NEXT_CAMPAIGN
	var err:=get_tree().change_scene_to_file(NEXT_CAMPAIGN)
	if err==OK:
		await get_tree().scene_changed
		pending_scene_change=false
		var loaded:=get_tree().current_scene
		if is_instance_valid(loaded) and loaded.has_method("_toggle_garage"):loaded.call_deferred("_toggle_garage")
	else:
		DevSession.enabled=not DevSession.enabled
		pending_scene_change=false
		open_modes()

func _build_developer_badge()->void:
	dev_badge=PanelContainer.new()
	dev_badge.name="DeveloperSandboxIndicator"
	dev_badge.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(dev_badge)
	dev_badge.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	dev_badge.offset_left=-180.;dev_badge.offset_right=180.;dev_badge.offset_top=70.;dev_badge.offset_bottom=114.
	var box:=StyleBoxFlat.new();box.bg_color=Color("#202126");box.border_color=Color("#ffb35d");box.set_border_width_all(2);box.set_corner_radius_all(4)
	dev_badge.add_theme_stylebox_override("panel",box)
	var caption:=Label.new();caption.text="DEV MODE  /  TEST SANDBOX\nNO CAREER OR MODE RECORDS"
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	caption.mouse_filter=Control.MOUSE_FILTER_IGNORE
	caption.add_theme_font_override("font",heading_font);caption.add_theme_font_size_override("font_size",19);caption.add_theme_color_override("font_color",Color("#ffcf83"))
	dev_badge.add_child(caption);dev_badge.hide()

func _notification(what:int)->void:
	if not is_instance_valid(controller_menu):return
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:controller_menu.input_boundary()
	elif what==NOTIFICATION_PAUSED:controller_menu.cancel()

func _input(event:InputEvent)->void:
	if is_instance_valid(controller_menu) and controller_menu.handle(self,event):
		get_viewport().set_input_as_handled();return
	if not event is InputEventKey or not event.pressed or event.echo:return
	if _developer_key(event):
		get_viewport().set_input_as_handled()
		return
	if event.keycode not in [KEY_ESCAPE,KEY_F8]:return
	if not is_instance_valid(get_tree().current_scene) or pending_scene_change or _other_modal_visible():return
	get_viewport().set_input_as_handled()
	if menu_open:
		if event.keycode==KEY_F8 and pause_panel.visible:open_modes()
		else:resume()
	elif event.keycode==KEY_F8:
		open_modes()
	else:
		open_pause()

func _open()->bool:
	if pending_scene_change or not is_instance_valid(get_tree().current_scene) or _other_modal_visible():return false
	if not menu_open:
		# Retire an actual launch owner before the pause/Hub overlays it.
		_native_nav_return_launch=_native_safe_kind=="launch" and _retire_native_safe_surface()
		var sheet_return:=_native_swiss_sheet_resume_pending()
		_native_nav_return_swiss=(_native_safe_kind=="swiss_launch" and _retire_native_safe_surface()) or sheet_return
		if sheet_return:_native_swiss_after_sheet_scene_id=0
		menu_open=true
		var owner:=get_viewport().gui_get_focus_owner()
		# A clicked Main Menu button must not eat the next Space launch.
		prior_focus=weakref(owner) if owner!=null and owner!=main_menu_button else null
		was_paused=get_tree().paused
		get_tree().paused=true
	main_menu_button.hide()
	return true

func open_pause()->void:
	if not _open():return
	_stop_native_hub_safe_area()
	hub.hide()
	pause_panel.show()
	resume_button.grab_focus()

func open_modes()->void:
	if not _open():return
	pause_panel.hide()
	hub.show()
	_start_native_hub_safe_area()
	if not hub.cards.is_empty():hub.cards[0].grab_focus()

func _native_hub_settings_panel()->Control:
	var settings:Variant=get_node_or_null("/root/PlayerSettings")
	return settings.panel as Control if is_instance_valid(settings) and is_instance_valid(settings.panel) else null

func _native_ref(value:WeakRef)->Variant:
	return value.get_ref() if value!=null else null

func native_safe_review_requested()->bool:
	return is_instance_valid(native_hub_safe_area) and is_instance_valid(touch_review) and ExperimentalFeatures.runtime_requested(&"touch_first_controls") and NativeSafeAreaOwner.requested(OS.get_cmdline_user_args(),OS.has_feature("ios"),true,DisplayServer.get_name()=="headless")

func native_safe_reflow_active()->bool:
	return native_safe_review_requested() and not _native_safe_kind.is_empty() and bool(native_hub_safe_area.snapshot().get("active",false))

func _native_settings_content()->Control:
	var settings:Variant=get_node_or_null("/root/PlayerSettings")
	if not is_instance_valid(settings) or not is_instance_valid(settings.touch_settings_card):return null
	var content:=settings.touch_settings_card.get_parent() as Control
	return content if is_instance_valid(content) and content.name=="TouchSettingsSafeArea" and content.get_parent()==_native_hub_settings_panel() else null

func _native_career_matches(scene:Node)->bool:
	return is_instance_valid(scene) and scene==get_tree().current_scene and scene==_native_ref(_native_career_scene) and is_instance_valid(_native_ref(_native_career_outer)) and is_instance_valid(_native_ref(_native_career_launch)) and is_instance_valid(_native_ref(_native_career_garage))

func _native_swiss_matches(scene:Node)->bool:
	if not is_instance_valid(scene) or scene!=get_tree().current_scene or scene!=_native_ref(_native_swiss_scene):return false
	var outer:Control=_native_ref(_native_swiss_outer) as Control
	var interior:Control=_native_ref(_native_swiss_interior) as Control
	var dock:Variant=_native_ref(_native_swiss_dock)
	return is_instance_valid(outer) and is_instance_valid(interior) and is_instance_valid(dock) and interior.get_parent()==outer and dock.get_parent()==interior and dock.native_safe_parent==interior and scene.get("career_touch_launch_panel")==dock

func native_safe_surface_current(kind:String,content:Control,backdrop:Control,scene:Node)->bool:
	# The actual binder callback uses only this explicitly registered surface,
	# never a discovered Control or an underlying unrelated modal.
	return _native_safe_kind==kind and _native_ref(_native_safe_content)==content and _native_ref(_native_safe_scene)==scene and _native_surface_topmost(kind,content,backdrop,scene)

func _native_surface_topmost(kind:String,content:Control,backdrop:Control,scene:Node)->bool:
	if not native_safe_review_requested() or not is_instance_valid(content) or not content.is_visible_in_tree() or not is_instance_valid(scene) or scene!=get_tree().current_scene:return false
	var settings_panel:=_native_hub_settings_panel()
	if not is_instance_valid(settings_panel) or not settings_panel.is_inside_tree():return false
	if kind=="settings":
		return settings_panel==backdrop and settings_panel.is_visible_in_tree() and content==_native_settings_content()
	if settings_panel.visible:return false
	if kind=="hub":
		return menu_open and is_instance_valid(hub) and hub==backdrop and hub.is_visible_in_tree() and hub.shell==content and is_instance_valid(pause_panel) and not pause_panel.visible
	if kind=="swiss_launch":
		if not _native_swiss_matches(scene) or menu_open or pending_scene_change or _other_modal_visible() or touch_review.native_swiss_touch_sheet_visible():return false
		var dock:Control=_native_ref(_native_swiss_dock) as Control
		return backdrop==null and _native_ref(_native_swiss_interior)==content and is_instance_valid(dock) and dock.is_visible_in_tree()
	if not _native_career_matches(scene) or menu_open or pending_scene_change:return false
	var garage:Variant=_native_ref(_native_career_garage)
	if kind=="garage":
		var legacy_hub:Variant=scene.get("mode_hub")
		var legacy_garage:Variant=scene.get("garage_panel")
		if (is_instance_valid(legacy_hub) and legacy_hub.visible) or (is_instance_valid(legacy_garage) and legacy_garage.visible):return false
		return is_instance_valid(garage) and garage==backdrop and garage.is_visible_in_tree() and garage.native_safe_margin==content
	if kind=="launch":
		return backdrop==null and _native_ref(_native_career_launch)==content and not _other_modal_visible()
	return false

func _register_native_surface(kind:String,content:Control,backdrop:ColorRect,outer:Control,scene:Node,minimum:Callable=Callable(),prepare_before_fit:Callable=Callable())->bool:
	if prepare_before_fit.is_valid() and kind!="garage":return false
	if not _native_safe_kind.is_empty() or not _native_surface_topmost(kind,content,backdrop,scene):return false
	_native_safe_kind=kind
	_native_safe_content=weakref(content)
	_native_safe_scene=weakref(scene)
	var cancel:Callable=touch_review.cancel_native_surface_reflow.bind(kind,content,backdrop,scene)
	if kind=="hub":cancel=touch_review.cancel_native_hub_reflow.bind(hub)
	if not native_hub_safe_area.register_native_root(get_tree().root,content,true,cancel,backdrop,outer,minimum,prepare_before_fit):
		_native_safe_kind=""
		_native_safe_content=null
		_native_safe_scene=null
		return false
	if kind=="hub":hub.set_native_safe_area_pilot(true)
	if kind=="garage":backdrop.call("set_native_safe_area_pilot",true)
	return true

func _retire_native_safe_surface()->bool:
	if not is_instance_valid(native_hub_safe_area) or _native_safe_kind.is_empty():return false
	var kind:=_native_safe_kind
	var content:Control=_native_ref(_native_safe_content) as Control
	var before:Dictionary=native_hub_safe_area.snapshot()
	# Keep exact identity until the owner finishes restoring its own offsets;
	# its callback must still see the current real topmost surface.
	native_hub_safe_area.unregister_native_root()
	var after:Dictionary=native_hub_safe_area.snapshot()
	if kind=="hub" and is_instance_valid(hub):hub.set_native_safe_area_pilot(false)
	var garage:Variant=_native_ref(_native_career_garage)
	if kind=="garage" and is_instance_valid(garage):garage.set_native_safe_area_pilot(false)
	_native_safe_kind=""
	_native_safe_content=null
	_native_safe_scene=null
	if not is_instance_valid(content):return false
	var actual_offsets:=Vector4(content.offset_left,content.offset_top,content.offset_right,content.offset_bottom)
	return bool(before.get("active",false)) and str(before.get("fault","")).is_empty() and not bool(after.get("active",true)) and str(after.get("fault","")).is_empty() and after.get("actual_offsets")==before.get("baseline") and actual_offsets==before.get("baseline")

func _start_native_hub_safe_area()->void:
	if _native_hub_settings_panel_id!=0 or not native_safe_review_requested() or not is_instance_valid(hub) or not is_instance_valid(hub.shell):return
	_register_native_surface("hub",hub.shell,hub,null,get_tree().current_scene)

func _stop_native_hub_safe_area()->void:
	_native_hub_settings_panel_id=0
	_native_hub_settings_scene_id=0
	_native_settings_previous_kind=""
	_retire_native_safe_surface()

func suspend_native_hub_for_settings(panel:Control)->void:
	# PlayerSettings calls before actual panel.show, so the exact current
	# surface can retire while topmost. Never arm a return after a fault.
	if not native_safe_review_requested() or not is_instance_valid(panel) or panel!=_native_hub_settings_panel() or not panel.is_inside_tree() or panel.visible:return
	var previous:=_native_safe_kind
	var scene:=get_tree().current_scene
	var scene_id:=scene.get_instance_id() if is_instance_valid(scene) else 0
	var retired:=not previous.is_empty() and _retire_native_safe_surface()
	if not retired and previous.is_empty() and _native_swiss_sheet_resume_pending():
		previous="swiss_launch"
		_native_swiss_after_sheet_scene_id=0
		retired=true
	if retired and scene_id!=0:
		_native_hub_settings_panel_id=panel.get_instance_id()
		_native_hub_settings_scene_id=scene_id
		_native_settings_previous_kind=previous

func native_settings_opened(panel:Control)->void:
	if not native_safe_review_requested() or not is_instance_valid(panel) or panel!=_native_hub_settings_panel() or not panel.is_visible_in_tree():return
	var content:=_native_settings_content()
	if is_instance_valid(content):_register_native_surface("settings",content,panel as ColorRect,null,get_tree().current_scene)

func native_settings_before_hide(panel:Control)->void:
	if _native_safe_kind=="settings" and is_instance_valid(panel) and panel==_native_hub_settings_panel() and panel.is_visible_in_tree():
		if not _retire_native_safe_surface():
			_native_hub_settings_panel_id=0
			_native_hub_settings_scene_id=0
			_native_settings_previous_kind=""

func resume_native_hub_after_settings(panel:Control)->void:
	if _native_hub_settings_panel_id==0 or not is_instance_valid(panel) or panel!=_native_hub_settings_panel() or panel.get_instance_id()!=_native_hub_settings_panel_id:return
	if not panel.is_inside_tree() or panel.visible or panel.is_visible_in_tree():return
	var scene:=get_tree().current_scene
	var same_scene:bool=is_instance_valid(scene) and scene.get_instance_id()==_native_hub_settings_scene_id
	var previous:=_native_settings_previous_kind
	_native_hub_settings_panel_id=0
	_native_hub_settings_scene_id=0
	_native_settings_previous_kind=""
	if not same_scene:return
	match previous:
		"hub":_start_native_hub_safe_area()
		"garage":_start_native_garage_safe_area()
		"launch":_start_native_launch_safe_area()
		"swiss_launch":_start_native_swiss_safe_area()

func configure_native_career_ui(scene:Node,interior:Control,outer:Control,garage:Control)->void:
	# Explicit actual Descent career surface only, deferred until current
	# scene identity is known. No scanning other stages or modes.
	if not native_safe_review_requested() or not is_instance_valid(scene) or scene!=get_tree().current_scene:return
	var script:Script=scene.get_script() as Script
	if not is_instance_valid(script) or script.resource_path!="res://scripts/descent.gd":return
	if not bool(scene.get("next_gen_career")) or bool(scene.get("exploration_mode")):return
	if not is_instance_valid(interior) or not is_instance_valid(outer) or not is_instance_valid(garage) or scene.get("career_panel")!=garage or interior.get_parent()!=outer or garage.get_parent()!=outer:return
	if interior.name!="NativeCareerLaunchSafeInterior" or outer.name!="NativeCareerFullHUDRoot":return
	if _native_ref(_native_career_scene)!=null:return
	_native_career_scene=weakref(scene)
	_native_career_launch=weakref(interior)
	_native_career_outer=weakref(outer)
	_native_career_garage=weakref(garage)
	_start_native_launch_safe_area()

func retire_native_career_ui(scene:Node)->void:
	if scene!=_native_ref(_native_career_scene):return
	if _native_ref(_native_safe_scene)==scene:
		if _native_safe_kind in ["launch","garage"]:
			# Actual scene-backed controls are dying, unlike persistent Hub/
			# Settings. Do not write old offsets or retain their callback.
			var content:Control=_native_ref(_native_safe_content) as Control
			if is_instance_valid(native_hub_safe_area) and is_instance_valid(content):native_hub_safe_area.abandon_native_scene_root(scene,content)
			_native_safe_kind=""
			_native_safe_content=null
			_native_safe_scene=null
		else:_retire_native_safe_surface()
	_native_hub_settings_panel_id=0
	_native_hub_settings_scene_id=0
	_native_settings_previous_kind=""
	_native_garage_return_launch=false
	_native_nav_return_launch=false
	_native_career_scene=null
	_native_career_launch=null
	_native_career_outer=null
	_native_career_garage=null

func _start_native_launch_safe_area()->void:
	var scene:Node=_native_ref(_native_career_scene) as Node
	if not _native_career_matches(scene):return
	var interior:Control=_native_ref(_native_career_launch) as Control
	var outer:Control=_native_ref(_native_career_outer) as Control
	var minimum:=Callable(scene,"native_launch_safe_minimum")
	if minimum.is_valid():_register_native_surface("launch",interior,null,outer,scene,minimum)

func _start_native_garage_safe_area()->void:
	var scene:Node=_native_ref(_native_career_scene) as Node
	if not _native_career_matches(scene):return
	var garage:Variant=_native_ref(_native_career_garage)
	var outer:Control=_native_ref(_native_career_outer) as Control
	if not is_instance_valid(garage.native_safe_margin):return
	if garage.touch_short_layout_requested:
		# Never capture a stale overflowing Container's offsets as an inset
		# baseline. The existing hidden layout only restores its original zero.
		var margin:Control=garage.native_safe_margin
		if Vector4(margin.offset_left,margin.offset_top,margin.offset_right,margin.offset_bottom)!=Vector4.ZERO:return
		_register_native_surface("garage",margin,garage as ColorRect,outer,scene,Callable(),Callable(garage,"native_short_prepare_before_fit"))
	else:_register_native_surface("garage",garage.native_safe_margin,garage as ColorRect,outer,scene)

func native_career_garage_before_show(garage:Control)->void:
	if not is_instance_valid(garage) or garage!=_native_ref(_native_career_garage) or not _native_career_matches(get_tree().current_scene) or garage.visible:return
	_native_garage_return_launch=_native_safe_kind=="launch" and _retire_native_safe_surface()

func native_career_garage_opened(garage:Control)->void:
	if not is_instance_valid(garage) or garage!=_native_ref(_native_career_garage) or not garage.is_visible_in_tree():return
	if bool(garage.get("touch_short_layout_requested")):_start_native_garage_safe_area.call_deferred()
	else:_start_native_garage_safe_area()

func native_garage_layout_settled(garage:Control)->void:
	if not is_instance_valid(garage) or garage!=_native_ref(_native_career_garage) or not native_safe_reflow_active() or _native_safe_kind!="garage":return
	var margin:Control=garage.get("native_safe_margin") as Control
	if native_safe_surface_current("garage",margin,garage,get_tree().current_scene):native_hub_safe_area.request_sample()

func native_career_garage_before_hide(garage:Control)->void:
	if is_instance_valid(garage) and garage==_native_ref(_native_career_garage) and garage.is_visible_in_tree() and _native_safe_kind=="garage":
		if not _retire_native_safe_surface():_native_garage_return_launch=false

func native_career_garage_closed(garage:Control)->void:
	if not is_instance_valid(garage) or garage!=_native_ref(_native_career_garage) or garage.visible or not _native_garage_return_launch:return
	_native_garage_return_launch=false
	_start_native_launch_safe_area()

func configure_native_swiss_ui(scene:Node,interior:Control,outer:Control,dock:Control)->void:
	# Only the explicit real Swiss Career scene, not Explore or other stages.
	# The original full-screen 3D viewport remains outside this safe interior.
	if not native_safe_review_requested() or not is_instance_valid(scene) or scene!=get_tree().current_scene or scene.scene_file_path!=TRUE_SCALE_SWISS:return
	var script:Script=scene.get_script() as Script
	if not is_instance_valid(script) or script.resource_path!="res://scripts/swiss/swiss_nextgen_stage.gd":return
	var career:Variant=scene.get("career")
	if not is_instance_valid(career) or career.exploring():return
	if not is_instance_valid(interior) or not is_instance_valid(outer) or not is_instance_valid(dock) or scene.get("career_touch_launch_panel")!=dock or scene.get("native_swiss_interior")!=interior or scene.get("native_swiss_outer")!=outer:return
	if interior.name!="NativeSwissLaunchSafeInterior" or outer.name!="NativeSwissFullHUDRoot" or dock.name!="SwissCareerTouchLaunchPanel" or interior.get_parent()!=outer or dock.get_parent()!=interior or dock.get("native_safe_parent")!=interior:return
	if not NativeSafeAreaOwner.eligible_layout(get_tree().root,interior,null,outer):return
	if is_instance_valid(_native_ref(_native_career_scene)) or is_instance_valid(_native_ref(_native_swiss_scene)):return
	_native_swiss_scene=weakref(scene)
	_native_swiss_outer=weakref(outer)
	_native_swiss_interior=weakref(interior)
	_native_swiss_dock=weakref(dock)
	_native_swiss_fault=""
	_start_native_swiss_safe_area()

func _start_native_swiss_safe_area()->void:
	var scene:Node=_native_ref(_native_swiss_scene) as Node
	if not _native_swiss_matches(scene) or not _native_swiss_fault.is_empty() or not _native_safe_kind.is_empty():return
	var interior:Control=_native_ref(_native_swiss_interior) as Control
	var outer:Control=_native_ref(_native_swiss_outer) as Control
	if not _native_surface_topmost("swiss_launch",interior,null,scene):return
	var minimum:=Callable(scene,"native_swiss_launch_minimum")
	if not minimum.is_valid():return
	# Refuse impossible fixed targets even when actual physical insets are zero.
	# The owner independently checks prospective real safe extent and minima
	# again before and after the authoritative touch cancellation callback.
	var needed:Variant=minimum.call()
	var visible_size:=get_tree().root.get_visible_rect().size
	if not needed is Vector2 or not needed.is_finite() or needed.x<0.0 or needed.y<0.0 or needed.x>visible_size.x or needed.y>visible_size.y:
		_native_swiss_fault="Swiss dock minimum exceeds full logical surface"
		return
	if not _register_native_surface("swiss_launch",interior,null,outer,scene,minimum):_native_swiss_fault="Swiss native safe registration refused"

func native_swiss_panel_before_hide(scene:Node,dock:Control)->void:
	if _native_swiss_matches(scene) and dock==_native_ref(_native_swiss_dock) and dock.is_visible_in_tree() and _native_safe_kind=="swiss_launch":
		if not _retire_native_safe_surface():_native_swiss_fault="Swiss native owner did not restore before hide"

func native_swiss_panel_opened(scene:Node,dock:Control)->void:
	if _native_swiss_matches(scene) and dock==_native_ref(_native_swiss_dock) and dock.is_visible_in_tree():_start_native_swiss_safe_area()

func _native_swiss_sheet_resume_pending()->bool:
	var scene:Node=_native_ref(_native_swiss_scene) as Node
	return _native_swiss_after_sheet_scene_id!=0 and _native_swiss_matches(scene) and scene.get_instance_id()==_native_swiss_after_sheet_scene_id

func native_swiss_before_touch_sheet(adapter:Node,sheet:Control,kind:String)->void:
	# Only the existing Swiss dock owner may suspend for an actual new binder
	# sheet. No owner of the sheet itself is introduced. Called before sharing
	# sheet identity with the binder, so cancellation cannot close the new sheet.
	var scene:Node=_native_ref(_native_swiss_scene) as Node
	if adapter!=touch_review or not _native_swiss_matches(scene) or not is_instance_valid(sheet) or sheet.is_inside_tree() or is_instance_valid(_native_ref(_native_swiss_sheet)) or touch_review.native_swiss_touch_sheet_visible():return
	if kind not in ["choice","actions"] or sheet.name!=("TouchChoiceSheet" if kind=="choice" else "TouchActionsSheet"):return
	if _native_safe_kind=="swiss_launch":
		if not _retire_native_safe_surface():
			_native_swiss_fault="Swiss native owner did not restore before touch sheet"
			return
	elif _native_safe_kind.is_empty() and _native_swiss_sheet_resume_pending():
		_native_swiss_after_sheet_scene_id=0
	else:return
	_native_swiss_sheet=weakref(sheet)
	_native_swiss_sheet_kind=kind
	_native_swiss_sheet_scene_id=scene.get_instance_id()

func native_swiss_after_touch_sheet(adapter:Node,sheet:Control,kind:String)->void:
	if adapter!=touch_review or not is_instance_valid(sheet) or sheet!=_native_ref(_native_swiss_sheet) or kind!=_native_swiss_sheet_kind or sheet.get_parent()!=adapter or sheet.visible:return
	var scene:Node=_native_ref(_native_swiss_scene) as Node
	var same:=_native_swiss_matches(scene) and scene.get_instance_id()==_native_swiss_sheet_scene_id
	_native_swiss_sheet=null
	_native_swiss_sheet_kind=""
	_native_swiss_sheet_scene_id=0
	if not same:return
	# Action may immediately open the real Settings/Hub in the same call;
	# those existing modal handoff paths consume the pending return instead.
	_native_swiss_after_sheet_scene_id=scene.get_instance_id()
	_resume_native_swiss_after_sheet.call_deferred(_native_swiss_after_sheet_scene_id)

func _resume_native_swiss_after_sheet(scene_id:int)->void:
	if not _native_swiss_sheet_resume_pending() or _native_swiss_after_sheet_scene_id!=scene_id:return
	_native_swiss_after_sheet_scene_id=0
	_start_native_swiss_safe_area()

func native_swiss_surface_snapshot()->Dictionary:
	var scene:Node=_native_ref(_native_swiss_scene) as Node
	var owner:Dictionary=native_hub_safe_area.snapshot() if is_instance_valid(native_hub_safe_area) and _native_safe_kind=="swiss_launch" else {}
	return {"configured":_native_swiss_matches(scene),"kind":_native_safe_kind,"active":bool(owner.get("active",false)),"sheet_suspended":is_instance_valid(_native_ref(_native_swiss_sheet)),"sheet_return_pending":_native_swiss_after_sheet_scene_id!=0,"fault":_native_swiss_fault if not _native_swiss_fault.is_empty() else str(owner.get("fault",""))}

func retire_native_swiss_ui(scene:Node)->void:
	if scene!=_native_ref(_native_swiss_scene):return
	if _native_ref(_native_safe_scene)==scene:
		if _native_safe_kind=="swiss_launch":
			# Dying scene Controls must not receive old offsets or callbacks.
			var content:Control=_native_ref(_native_safe_content) as Control
			if is_instance_valid(native_hub_safe_area) and is_instance_valid(content):native_hub_safe_area.abandon_native_scene_root(scene,content)
			_native_safe_kind=""
			_native_safe_content=null
			_native_safe_scene=null
		else:_retire_native_safe_surface()
	_native_hub_settings_panel_id=0
	_native_hub_settings_scene_id=0
	_native_settings_previous_kind=""
	_native_nav_return_swiss=false
	_native_swiss_scene=null
	_native_swiss_outer=null
	_native_swiss_interior=null
	_native_swiss_dock=null
	_native_swiss_fault=""
	_native_swiss_sheet=null
	_native_swiss_sheet_kind=""
	_native_swiss_sheet_scene_id=0
	_native_swiss_after_sheet_scene_id=0

func resume()->void:
	if not menu_open:return
	_stop_native_hub_safe_area()
	menu_open=false
	pause_panel.hide()
	hub.hide()
	get_tree().paused=was_paused
	main_menu_button.show()
	var previous:Variant=prior_focus.get_ref() if prior_focus!=null else null
	prior_focus=null
	if is_instance_valid(previous) and previous is Control and previous.is_visible_in_tree() and previous.focus_mode!=Control.FOCUS_NONE:
		previous.grab_focus()
	else:
		var owner:=get_viewport().gui_get_focus_owner()
		if is_instance_valid(owner):owner.release_focus()
	if _native_nav_return_launch:
		_native_nav_return_launch=false
		_start_native_launch_safe_area()
	if _native_nav_return_swiss:
		_native_nav_return_swiss=false
		_start_native_swiss_safe_area()

func select_mode(path:String)->void:
	if path==CAMPAIGN:path=campaign_scene
	if not ResourceLoader.exists(path) or not is_instance_valid(get_tree().current_scene):return
	if get_tree().current_scene.scene_file_path==path:
		resume()
		return
	_change(path,false)

func restart()->void:
	if is_instance_valid(get_tree().current_scene):
		_change(get_tree().current_scene.scene_file_path,true)

func _change(path:String,reload:bool)->void:
	if pending_scene_change:return
	pending_scene_change=true
	# Stage 6 retains its authoritative in-memory career profile if a
	# user switches modes or reloads. Active abandoned run is not scored.
	var scene:=get_tree().current_scene
	if is_instance_valid(scene) and scene.scene_file_path in [TRUE_SCALE_EVEREST,TRUE_SCALE_SWISS] and scene.has_method("prepare_navigation_departure"):
		scene.prepare_navigation_departure(reload and path==scene.scene_file_path)
	resume()
	# Paused or slow-motion from the previous scene must never leak to a new one.
	get_tree().paused=false
	Engine.time_scale=1.0
	var result:=get_tree().reload_current_scene() if reload else get_tree().change_scene_to_file(path)
	if result==OK:await get_tree().scene_changed
	pending_scene_change=false
	if result!=OK:open_pause()

func _build_pause_panel()->void:
	pause_panel=ColorRect.new()
	pause_panel.color=Color(0.014,0.025,0.035,0.93)
	pause_panel.mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(pause_panel)
	pause_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center:=CenterContainer.new()
	pause_panel.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card:=PanelContainer.new()
	card.custom_minimum_size=Vector2(500,0)
	var style:=StyleBoxFlat.new()
	style.bg_color=Color("#17282e")
	style.border_color=Color("#e2af62")
	style.set_border_width_all(1)
	style.border_width_top=4
	style.set_corner_radius_all(10)
	style.content_margin_left=28
	style.content_margin_right=28
	style.content_margin_top=20
	style.content_margin_bottom=24
	card.add_theme_stylebox_override("panel",style)
	center.add_child(card)
	var col:=VBoxContainer.new()
	col.add_theme_constant_override("separation",12)
	card.add_child(col)
	var title:=Label.new()
	title.text="TIRE CHAOS / PAUSED"
	title.add_theme_font_override("font",heading_font)
	title.add_theme_font_size_override("font_size",46)
	title.add_theme_color_override("font_color",Color("#f4e3bf"))
	col.add_child(title)
	resume_button=_button("RESUME  [Esc]",Vector2(0,54))
	col.add_child(resume_button)
	resume_button.pressed.connect(resume)
	restart_button=_button("RESTART THIS MODE",Vector2(0,54))
	col.add_child(restart_button)
	restart_button.pressed.connect(restart)
	choose_button=_button("MAIN MENU / MODE SELECTION  [F8]",Vector2(0,54))
	col.add_child(choose_button)
	choose_button.pressed.connect(open_modes)
	var settings_button:=_button("SETTINGS  [F12]",Vector2(0,48))
	col.add_child(settings_button)
	settings_button.pressed.connect(func():
		var settings:=get_node_or_null("/root/PlayerSettings")
		if is_instance_valid(settings):settings.toggle_menu())
	var pause_items:Array[Control]=[resume_button,restart_button,choose_button,settings_button]
	for i in pause_items.size():
		var item:=pause_items[i]
		item.focus_next=item.get_path_to(pause_items[(i+1)%pause_items.size()])
		item.focus_previous=item.get_path_to(pause_items[posmod(i-1,pause_items.size())])
		item.focus_neighbor_top=item.focus_previous
		item.focus_neighbor_bottom=item.focus_next
		item.focus_neighbor_left=item.get_path_to(item)
		item.focus_neighbor_right=item.get_path_to(item)
	pause_panel.hide()

func _button(label:String,size:Vector2)->Button:
	var button:=Button.new()
	button.text=label
	button.custom_minimum_size=size
	button.add_theme_font_override("font",heading_font)
	button.add_theme_font_size_override("font_size",22)
	for state in ["normal","hover","pressed","focus"]:
		var style:=StyleBoxFlat.new()
		style.bg_color=Color("#203239") if state=="normal" else Color("#37545a")
		style.border_color=Color("#f3c078") if state!="normal" else Color("#947a53")
		style.set_border_width_all(1)
		style.set_corner_radius_all(6)
		button.add_theme_stylebox_override(state,style)
	return button
