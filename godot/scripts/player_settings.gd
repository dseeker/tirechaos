extends CanvasLayer
## Persistent desktop settings, separate from earned-tire and campaign saves.
## F12 works across scenes and pauses the game without changing Engine.time_scale.
const StandaloneLighting=preload("res://scripts/standalone_mode_lighting.gd")
const SAVE_PATH="user://tirechaos-settings.cfg"
const DEFAULTS={"master":1.0,"impact":1.0,"rolling":1.0,"ambience":1.0,"quality":2,"contact_shadows":false,"outdoor_atmosphere":0,"lens_strength":1.0,"film_look":false,"reduce_motion":false}
const BUS_NAMES={"master":"Master","impact":"Impact","rolling":"Rolling","ambience":"Ambience"}
const QUALITY_SCALES=[0.6,0.8,1.0]
const WEB_QUALITY_SCALES=[0.6,0.7,0.8] # explicit budget ceiling, three meaningful tiers
const QUALITY_MSAA=[Viewport.MSAA_DISABLED,Viewport.MSAA_2X,Viewport.MSAA_4X]
var values:Dictionary=DEFAULTS.duplicate()
var panel:ColorRect
var was_paused:=false
var prior_focus:WeakRef
var return_button:Button
var controls:Dictionary={}
var status:Label
var heading_font:Font=preload("res://assets/fonts/BebasNeue-Regular.ttf")
signal settings_changed(key:String,value:Variant)

func _ready() -> void:
	layer=100
	process_mode=Node.PROCESS_MODE_ALWAYS
	_ensure_audio_buses()
	load_settings()
	_build_menu()
	if DesktopVisualQuality.active(): get_tree().root.size_changed.connect(_resize_native_viewport)

func _resize_native_viewport() -> void:
	DesktopVisualQuality.apply_viewport(get_tree().root,int(values["quality"]),false)

func _ensure_audio_buses() -> void:
	for key in BUS_NAMES:
		var name:String=BUS_NAMES[key]
		if AudioServer.get_bus_index(name)<0:
			AudioServer.add_bus()
			var idx:=AudioServer.bus_count-1
			AudioServer.set_bus_name(idx,name)
			AudioServer.set_bus_send(idx,"Master")

func load_settings() -> void:
	values=DEFAULTS.duplicate()
	var config:=ConfigFile.new()
	if config.load(SAVE_PATH)==OK and config.get_value("format","version",0)==1:
		for key in DEFAULTS:
			values[key]=_validated(key,config.get_value("settings",key,DEFAULTS[key]))
	apply_all()

func save_settings() -> Error:
	var config:=ConfigFile.new()
	config.set_value("format","version",1)
	for key in DEFAULTS:
		config.set_value("settings",key,values[key])
	# Write a complete config before replacing the old version.
	var err:=config.save(SAVE_PATH+".tmp")
	if err!=OK: return err
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE_PATH+".tmp"),ProjectSettings.globalize_path(SAVE_PATH))

func _validated(key:String,v:Variant) -> Variant:
	if key in ["reduce_motion","contact_shadows","film_look"]: return v if v is bool else DEFAULTS[key]
	if key=="outdoor_atmosphere":return clampi(int(v),0,2) if v is int else DEFAULTS[key]
	if key=="quality":
		return clampi(int(v),0,max_quality_index()) if v is int else DEFAULTS[key]
	if v is float or v is int:
		var n:=float(v)
		if is_finite(n): return clampf(n,0.0,1.0)
	return DEFAULTS[key]

func max_quality_index() -> int:
	return 3 if DesktopVisualQuality.active() else 2

func set_value(key:String,value:Variant,save:=true) -> bool:
	if not DEFAULTS.has(key): return false
	values[key]=_validated(key,value)
	_apply(key)
	settings_changed.emit(key,values[key])
	_refresh_film_control()
	if save:
		var err:=save_settings()
		if is_instance_valid(status): status.text=("SAVED  •  Film preview preference; availability shown above" if key=="film_look" else ("SAVED  •  Applies when next Irish/Caldera/Everest map loads" if key=="outdoor_atmosphere" else "SAVED  •  Applies immediately")) if err==OK else "Could not save settings."
		return err==OK
	return true

func apply_all() -> void:
	for key in values: _apply(key)

func _apply(key:String) -> void:
	if BUS_NAMES.has(key):
		var idx:=AudioServer.get_bus_index(BUS_NAMES[key])
		var linear:=float(values[key])
		AudioServer.set_bus_mute(idx,linear<=0.001)
		AudioServer.set_bus_volume_db(idx,linear_to_db(maxf(linear,0.0001)))
	elif key in ["quality","contact_shadows"]:
		var viewport:=get_tree().root
		var quality:int=values["quality"]
		if DesktopVisualQuality.active():
			if key=="quality": DesktopVisualQuality.apply_viewport(viewport,quality)
			for light in get_tree().get_nodes_in_group(DesktopVisualQuality.SUN_GROUP):
				DesktopVisualQuality.apply_sun(light,quality,values["contact_shadows"])
			if key=="quality":
				for environment in get_tree().get_nodes_in_group(DesktopVisualQuality.SURVEYED_ENV_GROUP):
					DesktopVisualQuality.apply_surveyed_environment(environment,quality)
				for environment in get_tree().get_nodes_in_group(DesktopVisualQuality.OUTDOOR_ENV_GROUP):
					DesktopVisualQuality.apply_outdoor_budget(environment,quality)
				for environment in get_tree().get_nodes_in_group(StandaloneLighting.ENV_GROUP):
					StandaloneLighting.apply_budget(environment,quality)
		elif key=="quality" and DisplayServer.get_name()!="headless":
			apply_compatibility_viewport(viewport,quality,OS.has_feature("web"))

static func compatibility_quality(index:int,web:bool)->Dictionary:
	var tier:=clampi(index,0,QUALITY_SCALES.size()-1)
	return {"scale":WEB_QUALITY_SCALES[tier] if web else QUALITY_SCALES[tier],"msaa":Viewport.MSAA_DISABLED if web else QUALITY_MSAA[tier]}

static func apply_compatibility_viewport(viewport:Viewport,index:int,web:bool)->void:
	var p:=compatibility_quality(index,web)
	viewport.scaling_3d_mode=Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale=p.scale
	viewport.msaa_3d=p.msaa
	viewport.use_taa=false
	viewport.screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED

func restore_defaults() -> void:
	values=DEFAULTS.duplicate()
	apply_all()
	for key in values: settings_changed.emit(key,values[key])
	_sync_controls()
	var err:=save_settings()
	if is_instance_valid(status): status.text="DEFAULTS RESTORED" if err==OK else "Could not save restored defaults."

func _input(event:InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	if event.keycode==KEY_F12 or (is_instance_valid(panel) and panel.visible and event.keycode==KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		if event.keycode==KEY_ESCAPE and _close_dropdowns():return
		toggle_menu()

func _close_dropdowns()->bool:
	var found:=false
	for control in controls.values():
		if control is OptionButton and control.get_popup().visible:
			control.get_popup().hide()
			found=true
	return found

func toggle_menu() -> void:
	if not is_instance_valid(panel): return
	if panel.visible:
		_close_dropdowns()
		panel.hide()
		get_tree().paused=was_paused
		var previous:Variant=prior_focus.get_ref() if prior_focus!=null else null
		prior_focus=null
		if is_instance_valid(previous) and previous is Control and previous.is_visible_in_tree() and previous.focus_mode!=Control.FOCUS_NONE:
			previous.grab_focus()
		else:
			var owner:=get_viewport().gui_get_focus_owner()
			if is_instance_valid(owner):owner.release_focus()
	else:
		var owner:=get_viewport().gui_get_focus_owner()
		prior_focus=weakref(owner) if owner!=null else null
		was_paused=get_tree().paused
		get_tree().paused=true
		_sync_controls()
		panel.show()
		var nav:=get_node_or_null("/root/ModeNavigation")
		return_button.text="BACK TO MODE SELECTION" if is_instance_valid(nav) and nav.hub.visible else ("BACK TO PAUSE MENU" if is_instance_valid(nav) and nav.pause_panel.visible else "RETURN TO GAME")
		controls["master"].grab_focus()

func _build_menu() -> void:
	panel=ColorRect.new()
	panel.color=Color(0.021,0.038,0.049,0.97)
	panel.mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center:=CenterContainer.new()
	panel.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card:=PanelContainer.new()
	card.custom_minimum_size=Vector2(760,0)
	var box:=StyleBoxFlat.new()
	box.bg_color=Color("#14282e")
	box.border_color=Color("#667d7c")
	box.set_border_width_all(1)
	box.border_width_top=4
	box.set_corner_radius_all(14)
	box.content_margin_left=32
	box.content_margin_right=32
	box.content_margin_top=20
	box.content_margin_bottom=24
	card.add_theme_stylebox_override("panel",box)
	center.add_child(card)
	var col:=VBoxContainer.new()
	col.add_theme_constant_override("separation",10)
	card.add_child(col)
	var title:=_label("TIRE CHAOS  /  SETTINGS",46,Color("#f5f8ee"),true)
	col.add_child(title)
	col.add_child(_label(("WEB EDITION    •    RETURN TO GAME" if OS.has_feature("web") else "DESKTOP EDITION    •    F12 / ESC TO RETURN"),17,Color("#7fd0bb"),true))
	col.add_child(_label("AUDIO MIX",25,Color("#ffac75"),true))
	for item in [["master","Master volume"],["impact","Impacts & effects"],["rolling","Tire rolling"],["ambience","World ambience"]]:
		_slider_row(col,item[0],item[1])
	col.add_child(_label("DISPLAY & CINEMATIC COMFORT",25,Color("#ffac75"),true))
	var q:=_row(col,"3D render quality")
	var options:=OptionButton.new()
	options.add_theme_font_size_override("font_size",19)
	var quality_labels:Array=["Performance • 75% / SMAA","Balanced • 90% / TAA","High • native / TAA + 2× MSAA","Ultra • TAA + 4× MSAA / up to 115%"] if DesktopVisualQuality.active() else (["Performance • 60%","Balanced • 70%","High • 80% (WebGL)"] if OS.has_feature("web") else ["Performance • 60% / AA off","Balanced • 80% / 2× MSAA","High • native / 4× MSAA"])
	for text in quality_labels:options.add_item(text)
	options.custom_minimum_size=Vector2(330,42)
	options.item_selected.connect(func(index:int):set_value("quality",index))
	q.add_child(options)
	controls["quality"]=options
	if DesktopVisualQuality.active():
		var shadow_row:=_row(col,"Experimental contact shadows")
		var contact_toggle:=CheckButton.new()
		contact_toggle.text="High/Ultra only • compare off/on"
		contact_toggle.add_theme_font_size_override("font_size",17)
		contact_toggle.toggled.connect(func(on:bool):set_value("contact_shadows",on))
		shadow_row.add_child(contact_toggle)
		controls["contact_shadows"]=contact_toggle
		var sky_row:=_row(col,"Outdoor sky • next outdoor map")
		var skies:=OptionButton.new()
		skies.add_theme_font_size_override("font_size",17)
		for text in ["Original HDRI","Atmospheric HDRI","Volumetric clouds (experimental)"]:skies.add_item(text)
		skies.item_selected.connect(func(index:int):set_value("outdoor_atmosphere",index))
		sky_row.add_child(skies)
		controls["outdoor_atmosphere"]=skies
	_slider_row(col,"lens_strength","Lens optics • 0% off")
	controls["lens_strength"].tooltip_text="Optical distortion, edge dispersion and direct-sun flare. L toggles the scene overlay in-game; Web/GL defaults to off. Performance or Reduce cinematic motion disables the overlay. Physical focus is separate on supported native shots."
	var film_row:=_row(col,"Film camera • preview")
	var film_toggle:=CheckButton.new()
	film_toggle.text="Preview off"
	film_toggle.tooltip_text="Requests the film preview; does not force unsupported renderer effects."
	film_toggle.add_theme_font_size_override("font_size",17)
	film_toggle.toggled.connect(func(on:bool):set_value("film_look",on))
	film_row.add_child(film_toggle)
	controls["film_look"]=film_toggle
	var row:=_row(col,"Reduce cinematic motion")
	var toggle:=CheckButton.new()
	toggle.text="Gentler camera effects"
	toggle.add_theme_font_size_override("font_size",18)
	toggle.toggled.connect(func(on:bool):set_value("reduce_motion",on))
	row.add_child(toggle)
	controls["reduce_motion"]=toggle
	status=_label("Changes apply immediately and are saved locally.",16,Color("#b1cac6"))
	col.add_child(status)
	var actions:=HBoxContainer.new()
	actions.add_theme_constant_override("separation",18)
	col.add_child(actions)
	var reset:=Button.new()
	reset.text="RESTORE DEFAULTS"
	var back:=Button.new()
	return_button=back
	back.text="RETURN TO GAME"
	for b in [reset,back]:
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.custom_minimum_size=Vector2(0,48)
		b.add_theme_font_override("font",heading_font)
		b.add_theme_font_size_override("font_size",25)
		var skin:=StyleBoxFlat.new()
		skin.bg_color=Color("#29454a") if b==reset else Color("#dc6d36")
		skin.set_corner_radius_all(7)
		b.add_theme_stylebox_override("normal",skin)
		actions.add_child(b)
	reset.pressed.connect(restore_defaults)
	back.pressed.connect(toggle_menu)
	# Tab and vertical focus cannot escape into the paused mode or Hub.
	# Left/right remain native for sliders and dropdowns.
	var items:Array[Control]=[]
	for control in controls.values():
		if control is Control and control.focus_mode!=Control.FOCUS_NONE:items.append(control)
	items.append(reset);items.append(back)
	for i in items.size():
		var item:=items[i]
		item.focus_next=item.get_path_to(items[(i+1)%items.size()])
		item.focus_previous=item.get_path_to(items[posmod(i-1,items.size())])
		item.focus_neighbor_top=item.focus_previous
		item.focus_neighbor_bottom=item.focus_next
		if not item is Slider and not item is OptionButton:
			item.focus_neighbor_left=item.get_path_to(item)
			item.focus_neighbor_right=item.get_path_to(item)
	panel.hide()
	_sync_controls()

func _row(col:VBoxContainer,text:String) -> HBoxContainer:
	var row:=HBoxContainer.new()
	row.custom_minimum_size=Vector2(0,39)
	col.add_child(row)
	var title:=_label(text,19,Color("#eef4f1"))
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(title)
	return row

func _slider_row(col:VBoxContainer,key:String,text:String) -> void:
	var row:=_row(col,text)
	var slider:=HSlider.new()
	slider.min_value=0.0
	slider.max_value=1.0
	slider.step=0.05
	slider.custom_minimum_size=Vector2(255,32)
	row.add_child(slider)
	var readout:=_label("100%",18,Color("#7fd0bb"))
	readout.custom_minimum_size.x=58
	row.add_child(readout)
	slider.value_changed.connect(func(value:float):
		readout.text="%d%%"%roundi(value*100)
		set_value(key,value))
	controls[key]=slider
	controls[key+"_label"]=readout

func _sync_controls() -> void:
	if controls.is_empty(): return
	for key in ["master","impact","rolling","ambience","lens_strength"]:
		controls[key].set_value_no_signal(values[key])
		controls[key+"_label"].text="%d%%"%roundi(float(values[key])*100)
	controls["quality"].select(values["quality"])
	if controls.has("contact_shadows"): controls["contact_shadows"].set_pressed_no_signal(values["contact_shadows"])
	if controls.has("outdoor_atmosphere"):controls["outdoor_atmosphere"].select(values["outdoor_atmosphere"])
	controls["reduce_motion"].set_pressed_no_signal(values["reduce_motion"])
	controls["film_look"].set_pressed_no_signal(values["film_look"])
	_refresh_film_control()

# Read the actual current scene overlay gate. No settings mutation or forced opt-in.
func _scene_optics_gate()->int:
	var scene:=get_tree().current_scene
	if not is_instance_valid(scene):return -1
	for layer in scene.find_children("*","CanvasLayer",true,false):
		if layer is CinematicLensFX:return 1 if layer.allowed else 0
	return -1

func _refresh_film_control()->void:
	var compatibility:=WebProfile.compatibility()
	_apply_film_control(compatibility,not compatibility and RenderingServer.get_current_rendering_method()=="forward_plus",_scene_optics_gate())

func _apply_film_control(compatibility:bool,native_forward:bool,overlay:int)->void:
	if not controls.has("film_look"):return
	var button:CheckButton=controls["film_look"]
	var grade:=FilmLookPolicy.request("grade")
	var focus:=FilmLookPolicy.request("focus")
	var motion:=FilmLookPolicy.request("motion")
	var requested:=grade or focus or motion
	if not requested:
		button.text="Requested • launch disabled" if bool(values["film_look"]) else "Preview off"
	else:
		var prefix:="Requested • " if bool(values["film_look"]) else "Launch flag • "
		if bool(values["reduce_motion"]):button.text=prefix+"comfort off"
		elif float(values["lens_strength"])<=.001:button.text=prefix+"strength 0%"
		elif int(values["quality"])<=0:button.text=prefix+"Performance off"
		elif compatibility and not grade:button.text=prefix+"not supported on GL"
		elif not grade and (not native_forward or int(values["quality"])<2):button.text=prefix+"Forward+ High required"
		elif overlay==0:
			button.text=prefix+("focus eligible / L off" if focus and native_forward and int(values["quality"])>=2 else "L overlay off")
		elif overlay<0:button.text=prefix+"in-game preview"
		elif compatibility:button.text=prefix+"reduced grade"
		elif native_forward and int(values["quality"])>=2 and (focus or motion):button.text=prefix+"native effects"
		else:button.text=prefix+"grade preview"
	button.tooltip_text=("Web/GL supports reduced film grade only, not physical focus or motion blur. Press L in-game to enable the scene overlay when it is off." if compatibility else "Native Forward+ High/Ultra can preview motion blur and selective physical focus on supported shots. L toggles the scene overlay; physical focus is separate.")+" This is a requested preference, not a guarantee of effects on every camera shot. Comfort, strength, quality and explicit launch disables remain authoritative."

func _label(text:String,pts:int,col:Color,heading:=false) -> Label:
	var label:=Label.new()
	label.text=text
	label.add_theme_font_size_override("font_size",pts)
	label.add_theme_color_override("font_color",col)
	if heading: label.add_theme_font_override("font",heading_font)
	return label
