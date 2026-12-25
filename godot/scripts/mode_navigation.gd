extends CanvasLayer
## Persistent, mode-independent navigation. Never destroys a run merely by
## opening a menu; switching or explicitly restarting resets the scene.
const CAMPAIGN="res://scenes/descent.tscn"
const NEXT_CAMPAIGN="res://scenes/descent_next_gen.tscn"
const TRUE_SCALE_EVEREST="res://scenes/everest_nextgen_stage.tscn"
const TRUE_SCALE_SWISS="res://scenes/swiss_nextgen_stage.tscn"
var campaign_scene:=CAMPAIGN
var main_menu_button:Button
var pause_panel:ColorRect
var hub:TireModeHub
var was_paused:=false
var menu_open:=false
var pending_scene_change:=false
var resume_button:Button
var restart_button:Button
var choose_button:Button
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
	get_tree().scene_changed.connect(_refresh_button)

func _process(_delta:float)->void:
	_refresh_button()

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
	main_menu_button.offset_bottom=menu_y+42.0
	main_menu_button.visible=is_instance_valid(scene) and not menu_open and not _other_modal_visible()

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

func _input(event:InputEvent)->void:
	if not event is InputEventKey or not event.pressed or event.echo:return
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
	if pending_scene_change or not is_instance_valid(get_tree().current_scene):return false
	if not menu_open:
		menu_open=true
		was_paused=get_tree().paused
		get_tree().paused=true
	main_menu_button.hide()
	return true

func open_pause()->void:
	if not _open():return
	hub.hide()
	pause_panel.show()
	resume_button.grab_focus()

func open_modes()->void:
	if not _open():return
	pause_panel.hide()
	hub.show()
	if not hub.cards.is_empty():hub.cards[0].grab_focus()

func resume()->void:
	if not menu_open:return
	menu_open=false
	pause_panel.hide()
	hub.hide()
	get_tree().paused=was_paused
	main_menu_button.show()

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
