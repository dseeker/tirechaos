extends CanvasLayer
## Persistent desktop settings, separate from earned-tire and campaign saves.
## F12 works across scenes and pauses the game without changing Engine.time_scale.
const StandaloneLighting=preload("res://scripts/standalone_mode_lighting.gd")
const TouchPreference=preload("res://scripts/touch_preference_provenance.gd")
const IpadPortraitReview=preload("res://scripts/ipad_web_portrait_viewport_review.gd")
const SAVE_PATH="user://tirechaos-settings.cfg"
const DEFAULTS={"master":1.0,"impact":1.0,"rolling":1.0,"ambience":1.0,"quality":2,"contact_shadows":false,"outdoor_atmosphere":0,"lens_strength":1.0,"film_look":false,"reduce_motion":false}
const BUS_NAMES={"master":"Master","impact":"Impact","rolling":"Rolling","ambience":"Ambience"}
const QUALITY_SCALES=[0.6,0.8,1.0]
const WEB_QUALITY_SCALES=[0.6,0.7,0.8] # ordinary Web unchanged
const IPAD_FULL_QUALITY_SCALES=[0.6,0.8,1.0] # full native backing by default; only explicit lower selection
const QUALITY_MSAA=[Viewport.MSAA_DISABLED,Viewport.MSAA_2X,Viewport.MSAA_4X]
var values:Dictionary=DEFAULTS.duplicate()
var experimental_values:Dictionary=ExperimentalFeatures.defaults()
var _touch_preference:Dictionary=TouchPreference.absent()
var ipad_portrait_review:Variant
var settings_column:VBoxContainer
var touch_settings_scroll:ScrollContainer
var touch_settings_card:PanelContainer
var experimental_column:VBoxContainer
var experimental_scroll:ScrollContainer
var experimental_button:Button
var experimental_back:Button
var experimental_reset:Button
var experimental_status:Label
var experimental_controls:Dictionary={}
var touch_experimental_tabs:Array[Button]=[]
var touch_experimental_groups:Array[Array]=[[],[],[],[]]
var touch_experimental_category:=-1
var experimental_details:Dictionary={}
var experimental_visible:=false
# Browser IndexedDB synchronization is asynchronous. A small versioned
# write-ahead journal contains only the boolean feature preferences;
# the complete ConfigFile remains canonical and is reconciled on startup.
const BROWSER_EXPERIMENT_JOURNAL="tirechaos.experimental.features.v1"
var experimental_revision:=0
var browser_journal_saved:=false
var browser_journal_recovered:=false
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
	ExperimentalFeatures.begin_session(experimental_values)
	# Only the explicit dedicated touch-active Web review may change layout;
	# first possible portrait application precedes any scene/menu input.
	if IpadPortraitReview.requested_now():
		ipad_portrait_review=IpadPortraitReview.new()
		ipad_portrait_review.name="IpadPortraitViewportReview"
		add_child(ipad_portrait_review)
		ipad_portrait_review.configure(get_tree().root)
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
	experimental_values=ExperimentalFeatures.defaults()
	_touch_preference=TouchPreference.absent()
	experimental_revision=0
	browser_journal_saved=false;browser_journal_recovered=false
	var config:=ConfigFile.new()
	if config.load(SAVE_PATH)==OK and config.get_value("format","version",0)==1:
		for key in DEFAULTS:
			values[key]=_validated(key,config.get_value("settings",key,DEFAULTS[key]))
		var saved:Dictionary={}
		for key in experimental_values:saved[key]=config.get_value("experimental",key,experimental_values[key])
		experimental_values=ExperimentalFeatures.validate(saved)
		if experimental_values.has(TouchPreference.KEY):
			_touch_preference=TouchPreference.from_config(config)
			_apply_touch_preference()
		var rev:Variant=config.get_value("experimental_meta","revision",0)
		if rev is int and rev>=0:experimental_revision=rev
	if OS.has_feature("web") and OS.is_userfs_persistent():
		var journal:=_read_browser_experiment_journal()
		if not journal.is_empty():
			browser_journal_saved=true
			if int(journal.revision)>experimental_revision:
				experimental_values=ExperimentalFeatures.validate(journal.values)
				if experimental_values.has(TouchPreference.KEY):
					_touch_preference=TouchPreference.newer(_touch_preference,journal.touch_preference)
					_apply_touch_preference()
				experimental_revision=int(journal.revision)
				browser_journal_recovered=true
				# A quick reload interrupted IndexedDB before the last rename was
				# durable. Replay only these booleans into the full ConfigFile.
				save_settings()
	apply_all()

func _apply_touch_preference()->void:
	if not experimental_values.has(TouchPreference.KEY):return
	experimental_values[TouchPreference.KEY]=TouchPreference.effective(_touch_preference,bool(ExperimentalFeatures.defaults()[TouchPreference.KEY]))

func save_settings() -> Error:
	var config:=ConfigFile.new()
	config.set_value("format","version",1)
	for key in DEFAULTS:
		config.set_value("settings",key,values[key])
	var serialized:=TouchPreference.serializable(experimental_values,_touch_preference)
	var saved:Dictionary=serialized.values
	for key in saved:
		config.set_value("experimental",key,saved[key])
	if serialized.has(TouchPreference.META):config.set_value("experimental_meta",TouchPreference.META,serialized[TouchPreference.META])
	var next_revision:=experimental_revision+1
	config.set_value("experimental_meta","revision",next_revision)
	# Write a complete config before replacing the old version.
	var err:=config.save(SAVE_PATH+".tmp")
	if err!=OK: return err
	err=DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE_PATH+".tmp"),ProjectSettings.globalize_path(SAVE_PATH))
	if err!=OK:return err
	experimental_revision=next_revision
	if OS.has_feature("web") and OS.is_userfs_persistent():
		var journal_payload:Dictionary={"version":1,"revision":experimental_revision,"values":saved}
		if serialized.has(TouchPreference.META):journal_payload[TouchPreference.META]=serialized[TouchPreference.META]
		var payload:=JSON.stringify(journal_payload)
		# localStorage is origin-local and synchronous. No career/volume data
		# is included; the journal only protects explicit experimental toggles.
		var js:="(()=>{try{localStorage.setItem("+JSON.stringify(BROWSER_EXPERIMENT_JOURNAL)+","+JSON.stringify(payload)+");return true;}catch(e){return false;}})()"
		browser_journal_saved=bool(JavaScriptBridge.eval(js))
		# The final directory rename is not a FileAccess write. Explicitly
		# request Godot's supported persistent filesystem synchronization.
		JavaScriptBridge.force_fs_sync()
	return OK

func _read_browser_experiment_journal()->Dictionary:
	if not OS.has_feature("web") or not OS.is_userfs_persistent():return {}
	var js:="(()=>{try{return localStorage.getItem("+JSON.stringify(BROWSER_EXPERIMENT_JOURNAL)+");}catch(e){return null;}})()"
	var raw:Variant=JavaScriptBridge.eval(js)
	if not raw is String:return {}
	var row:Variant=JSON.parse_string(raw)
	if not row is Dictionary or row.get("version")!=1 or not row.get("values") is Dictionary:return {}
	var r:Variant=row.get("revision",null)
	if not (r is float or r is int) or not is_finite(float(r)) or float(r)<0. or float(r)>2147483647. or floorf(float(r))!=float(r):return {}
	return {"revision":int(r),"values":ExperimentalFeatures.validate(row.values),"touch_preference":TouchPreference.decode(row.values,row.has(TouchPreference.META),row.get(TouchPreference.META))}

func experimental_persistence_snapshot()->Dictionary:
	# Read-only actual ConfigFile verification for browser QA. The journal
	# content is never exposed beyond this game's boolean feature snapshot.
	var c:=ConfigFile.new();var matches:=c.load(SAVE_PATH)==OK
	if matches:
		for key in experimental_values:
			if c.get_value("experimental",key,ExperimentalFeatures.defaults()[key])!=experimental_values[key]:matches=false;break
	var result:Dictionary={"revision":experimental_revision,"config_matches_preferences":matches,"browser_journal_saved":browser_journal_saved,"browser_journal_recovered":browser_journal_recovered}
	if experimental_values.has(TouchPreference.KEY):
		var stored:=TouchPreference.from_config(c)
		result["touch_preference"]={"mode":_touch_preference.mode,"explicit_value":_touch_preference.get("value",null),"config_mode":stored.mode,"config_explicit_value":stored.get("value",null),"config_provenance_matches":matches and stored==_touch_preference}
	return result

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
	if save:
		var err:=save_settings()
		if is_instance_valid(status): status.text=("SAVED  •  Applies when next Irish/Caldera/Everest map loads" if key=="outdoor_atmosphere" else "SAVED  •  Applies immediately") if err==OK else "Could not save settings."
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

static func compatibility_quality(index:int,web:bool,ipad_full:bool=false)->Dictionary:
	var tier:=clampi(index,0,QUALITY_SCALES.size()-1)
	return {"scale":(IPAD_FULL_QUALITY_SCALES[tier] if ipad_full else WEB_QUALITY_SCALES[tier]) if web else QUALITY_SCALES[tier],"msaa":Viewport.MSAA_DISABLED if web else QUALITY_MSAA[tier]}

static func apply_compatibility_viewport(viewport:Viewport,index:int,web:bool)->void:
	var p:=compatibility_quality(index,web,web and WebProfile.ipad_full_quality_active())
	viewport.scaling_3d_mode=Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale=p.scale
	viewport.msaa_3d=p.msaa
	viewport.use_taa=false
	viewport.screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED

func restore_defaults() -> void:
	values=DEFAULTS.duplicate()
	experimental_values=ExperimentalFeatures.defaults()
	apply_all()
	for key in values: settings_changed.emit(key,values[key])
	_sync_controls()
	_sync_experimental_controls()
	var err:=save_settings()
	if is_instance_valid(status): status.text="DEFAULTS RESTORED • Experimental backends apply after restart" if err==OK else "Could not save restored defaults."

func _input(event:InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	if event.keycode==KEY_F12 or (is_instance_valid(panel) and panel.visible and event.keycode==KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		if event.keycode==KEY_ESCAPE and _close_dropdowns():return
		if event.keycode==KEY_ESCAPE and experimental_visible:
			_show_experimental(false);return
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
		_show_experimental(false,false)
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
		_show_experimental(false,false)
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
	var legacy_tablet:=LegacyTabletSettingsLayout.active()
	var touch_layout:=ExperimentalFeatures.runtime_requested(&"touch_first_controls") or legacy_tablet
	var card:=PanelContainer.new()
	var center:CenterContainer
	if touch_layout:
		var margin:=MarginContainer.new()
		margin.name="TouchSettingsSafeArea"
		panel.add_child(margin)
		margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for edge in ["left","right","top","bottom"]:margin.add_theme_constant_override("margin_"+edge,16)
		card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		card.size_flags_vertical=Control.SIZE_EXPAND_FILL
		margin.add_child(card)
		touch_settings_card=card
	else:
		center=CenterContainer.new()
		panel.add_child(center)
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		card.custom_minimum_size=Vector2(760,0)
	var box:=StyleBoxFlat.new()
	box.bg_color=Color("#14282e")
	box.border_color=Color("#667d7c")
	box.set_border_width_all(1)
	box.border_width_top=4
	box.set_corner_radius_all(14)
	box.content_margin_left=24 if touch_layout else 32
	box.content_margin_right=24 if touch_layout else 32
	box.content_margin_top=14 if touch_layout else 20
	box.content_margin_bottom=14 if touch_layout else 24
	card.add_theme_stylebox_override("panel",box)
	if not touch_layout:center.add_child(card)
	var col:=VBoxContainer.new()
	settings_column=col
	col.add_theme_constant_override("separation",10)
	card.add_child(col)
	var title:=_label("TIRE CHAOS  /  SETTINGS",34 if touch_layout else 46,Color("#f5f8ee"),true)
	if touch_layout:title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	col.add_child(title)
	col.add_child(_label(("SWIPE TO BROWSE  •  RETURN TO GAME" if touch_layout else ("WEB EDITION    •    RETURN TO GAME" if OS.has_feature("web") else "DESKTOP EDITION    •    F12 / ESC TO RETURN")),17,Color("#7fd0bb"),true))
	if touch_layout:
		touch_settings_scroll=ScrollContainer.new()
		touch_settings_scroll.name="TouchSettingsBody"
		touch_settings_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		touch_settings_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
		touch_settings_scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		touch_settings_scroll.follow_focus=true
		col.add_child(touch_settings_scroll)
		col=VBoxContainer.new()
		col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation",10)
		touch_settings_scroll.add_child(col)
	col.add_child(_label("AUDIO MIX",25,Color("#ffac75"),true))
	for item in [["master","Master volume"],["impact","Impacts & effects"],["rolling","Tire rolling"],["ambience","World ambience"]]:
		_slider_row(col,item[0],item[1])
	col.add_child(_label("DISPLAY & CINEMATIC COMFORT",25,Color("#ffac75"),true))
	var q:=_row(col,"3D render quality")
	var options:=OptionButton.new()
	if touch_layout:options.fit_to_longest_item=false
	options.add_theme_font_size_override("font_size",19)
	var quality_labels:Array=["Performance • 75% / SMAA","Balanced • 90% / TAA","High • native / TAA + 2× MSAA","Ultra • TAA + 4× MSAA / up to 115%"] if DesktopVisualQuality.active() else (["Performance • 60%","Balanced • 70%","High • 80% (WebGL)"] if OS.has_feature("web") else ["Performance • 60% / AA off","Balanced • 80% / 2× MSAA","High • native / 4× MSAA"])
	if WebProfile.ipad_full_quality_active():quality_labels=["Performance • 60%","Balanced • 80%","Full quality • 100% (WebGL)"]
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
	controls["lens_strength"].tooltip_text="Optical distortion, edge dispersion and direct-sun flare. L toggles the scene pass; the browser default is off. Performance tier and Reduce cinematic motion disable it."
	var film_row:=_row(col,"Film camera • preview")
	var film_toggle:=CheckButton.new()
	film_toggle.text="Grade / focus / motion" if not WebProfile.compatibility() else "Reduced film grade"
	film_toggle.tooltip_text="Opt-in review. Native High/Ultra uses actual motion-vector blur and selective physical focus; Web only reduced grade. Lens strength and comfort settings remain effective."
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
	if touch_layout:
		status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		settings_column.add_child(status)
	else:col.add_child(status)
	var actions:=HBoxContainer.new()
	actions.add_theme_constant_override("separation",12 if touch_layout else 18)
	col.add_child(actions)
	var legacy_footer:HBoxContainer
	if legacy_tablet:
		legacy_footer=HBoxContainer.new()
		legacy_footer.name="LegacyTabletSettingsFooter"
		legacy_footer.add_theme_constant_override("separation",12)
		settings_column.add_child(legacy_footer)
	var reset:=Button.new()
	reset.text="RESTORE DEFAULTS"
	experimental_button=Button.new()
	experimental_button.name="ExperimentalFeaturesButton"
	experimental_button.text="EXPERIMENTAL FEATURES"
	var back:=Button.new()
	return_button=back
	back.text="RETURN TO GAME"
	for b in [reset,experimental_button,back]:
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.custom_minimum_size=Vector2(0,48)
		b.add_theme_font_override("font",heading_font)
		b.add_theme_font_size_override("font_size",21 if b==experimental_button else 23)
		var skin:=StyleBoxFlat.new()
		skin.bg_color=Color("#dc6d36") if b==back else Color("#29454a")
		skin.set_corner_radius_all(7)
		b.add_theme_stylebox_override("normal",skin)
		if legacy_tablet and (b==experimental_button or b==back):legacy_footer.add_child(b)
		elif touch_layout and b==back:settings_column.add_child(b)
		else:actions.add_child(b)
	reset.pressed.connect(restore_defaults)
	experimental_button.pressed.connect(func():_show_experimental(true))
	back.pressed.connect(toggle_menu)
	# Tab and vertical focus cannot escape into the paused mode or Hub.
	# Left/right remain native for sliders and dropdowns.
	var items:Array[Control]=[]
	for control in controls.values():
		if control is Control and control.focus_mode!=Control.FOCUS_NONE:items.append(control)
	items.append(reset);items.append(experimental_button);items.append(back)
	_link_focus(items)
	_build_experimental_menu(card)
	panel.hide()
	_sync_controls()
	if legacy_tablet:refresh_legacy_tablet_settings(float(LegacyTabletSettingsLayout.actual(self).minimum_logical))

func refresh_legacy_tablet_settings(minimum:float)->void:
	# Presentation-only: never enables the direct adapter, changes input
	# emulation, invokes a preference callback or touches the renderer.
	if LegacyTabletSettingsLayout.active() and is_instance_valid(panel):
		LegacyTabletSettingsLayout.apply_tree(panel,minimum)

func _link_focus(items:Array[Control])->void:
	for i in items.size():
		var item:=items[i]
		item.focus_next=item.get_path_to(items[(i+1)%items.size()])
		item.focus_previous=item.get_path_to(items[posmod(i-1,items.size())])
		item.focus_neighbor_top=item.focus_previous
		item.focus_neighbor_bottom=item.focus_next
		if not item is Slider and not item is OptionButton:
			item.focus_neighbor_left=item.get_path_to(item)
			item.focus_neighbor_right=item.get_path_to(item)

func _build_experimental_menu(card:PanelContainer)->void:
	experimental_column=VBoxContainer.new()
	experimental_column.name="ExperimentalFeaturesPage"
	experimental_column.add_theme_constant_override("separation",10)
	card.add_child(experimental_column)
	var touch_layout:=ExperimentalFeatures.runtime_requested(&"touch_first_controls") or LegacyTabletSettingsLayout.active()
	var heading:=_label("TIRE CHAOS  /  EXPERIMENTAL FEATURES",26 if touch_layout else 44,Color("#f5f8ee"),true)
	if touch_layout:heading.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	experimental_column.add_child(heading)
	var note:=_label("Optional backends • Changes apply after restart (Web: reload). Your run and career stay unchanged." if touch_layout else "Compare real optional backends. Restart the game to apply changes; on Web, reload this tab. The current run and career save are not changed.",16 if touch_layout else 19,Color("#7fd0bb"))
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x=0 if touch_layout else 970
	experimental_column.add_child(note)
	if touch_layout:
		var categories:=HBoxContainer.new()
		categories.name="TouchExperimentalCategories"
		categories.add_theme_constant_override("separation",6)
		experimental_column.add_child(categories)
		var captions:=["WORLD","LIGHTING","FX / HUD","TOUCH"]
		var group_tips:=["World and terrain backends","Lighting and camera experiments","Surfaces, impacts and HUD","Touch-first controls"]
		for i in captions.size():
			var chip:=Button.new()
			chip.name="TouchExperimentCategory"+str(i)
			chip.text=captions[i]
			chip.tooltip_text=group_tips[i]
			chip.toggle_mode=true
			chip.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			chip.custom_minimum_size=Vector2(44,44)
			chip.add_theme_font_override("font",heading_font)
			chip.add_theme_font_size_override("font_size",18)
			var active_skin:=StyleBoxFlat.new()
			active_skin.bg_color=Color("#b75e37");active_skin.set_corner_radius_all(7)
			chip.add_theme_stylebox_override("pressed",active_skin)
			categories.add_child(chip)
			touch_experimental_tabs.append(chip)
			chip.pressed.connect(_touch_show_experimental_category.bind(i))
	experimental_scroll=ScrollContainer.new()
	experimental_scroll.name="FeatureListScroll"
	experimental_scroll.custom_minimum_size=Vector2(0,0) if touch_layout else Vector2(990,480)
	if touch_layout:
		experimental_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
		experimental_scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		experimental_scroll.follow_focus=true
	experimental_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	experimental_column.add_child(experimental_scroll)
	var list:=VBoxContainer.new()
	list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",8)
	experimental_scroll.add_child(list)
	var category:=0
	for spec in ExperimentalFeatures.definitions():
		var key:=String(spec.id)
		if key=="proton_scatter_bake":
			category=0
			if not touch_layout:list.add_child(_label("WORLD & EXPERIENCE BACKENDS",23,Color("#ffac75"),true))
		if key=="surveyed_cinema_lighting":
			category=1
			if not touch_layout:list.add_child(_label("LIGHTING & CINEMA EXPERIMENTS",23,Color("#ffac75"),true))
		if key=="surface_fx_textured":
			category=2
			if not touch_layout:list.add_child(_label("SURFACES, IMPACTS & HUD",23,Color("#ffac75"),true))
		var row:=PanelContainer.new()
		var row_skin:=StyleBoxFlat.new()
		row_skin.bg_color=Color("#1c3539");row_skin.border_color=Color("#3a5557")
		row_skin.set_border_width_all(1);row_skin.border_width_left=3;row_skin.set_corner_radius_all(9)
		row_skin.content_margin_left=16;row_skin.content_margin_right=16
		row_skin.content_margin_top=10;row_skin.content_margin_bottom=10
		row.add_theme_stylebox_override("panel",row_skin)
		list.add_child(row)
		if touch_layout:touch_experimental_groups[3 if key=="touch_first_controls" else category].append(row)
		var body:=VBoxContainer.new();body.add_theme_constant_override("separation",3);row.add_child(body)
		var header:=HBoxContainer.new();body.add_child(header)
		var title:=_label(spec.title,26,Color("#f5f8ee"),true)
		title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;header.add_child(title)
		if touch_layout:title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		var toggle:=CheckButton.new();toggle.name="Feature_"+key
		toggle.text="OFF";toggle.custom_minimum_size=Vector2(140,46)
		toggle.add_theme_font_size_override("font_size",21);header.add_child(toggle)
		var detail:=_label(spec.detail,20,Color("#c1d5ce"))
		detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;body.add_child(detail)
		var label:=_label("",18,Color("#7fd0bb"))
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;body.add_child(label)
		experimental_controls[key]=toggle;experimental_details[key]=label
		toggle.toggled.connect(func(on:bool):set_experimental_value(key,on))
		toggle.focus_entered.connect(_reveal_experimental_toggle.bind(toggle))
	experimental_status=_label("Safe defaults preserved. Unsupported backends are disabled.",16 if touch_layout else 19,Color("#b1cac6"))
	if touch_layout:experimental_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	experimental_column.add_child(experimental_status)
	var footer:=HBoxContainer.new();footer.add_theme_constant_override("separation",12);experimental_column.add_child(footer)
	experimental_reset=Button.new();experimental_reset.name="ResetExperimentalFeatures";experimental_reset.text="RESET EXPERIMENTS"
	experimental_back=Button.new();experimental_back.name="BackFromExperimentalFeatures";experimental_back.text="BACK TO SETTINGS"
	for b in [experimental_reset,experimental_back]:
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;b.custom_minimum_size.y=54
		b.add_theme_font_override("font",heading_font);b.add_theme_font_size_override("font_size",24)
		var skin:=StyleBoxFlat.new();skin.bg_color=Color("#dc6d36") if b==experimental_back else Color("#29454a")
		skin.set_corner_radius_all(7);b.add_theme_stylebox_override("normal",skin);footer.add_child(b)
	experimental_reset.pressed.connect(restore_experimental_defaults)
	experimental_back.pressed.connect(func():_show_experimental(false))
	if touch_layout:_touch_show_experimental_category(0)
	experimental_column.hide()
	_sync_experimental_controls()

func _touch_show_experimental_category(index:int)->void:
	if index<0 or index>=touch_experimental_tabs.size():return
	# These are the same original feature nodes and original toggle callbacks.
	# Show a single category, never set preferences or synthesize a click.
	touch_experimental_category=index
	for i in touch_experimental_groups.size():
		for row in touch_experimental_groups[i]:row.visible=i==index
		touch_experimental_tabs[i].set_pressed_no_signal(i==index)
	experimental_scroll.scroll_vertical=0
	if is_instance_valid(experimental_reset):_touch_link_experimental_focus()

func _touch_link_experimental_focus()->void:
	var items:Array[Control]=[]
	for chip in touch_experimental_tabs:items.append(chip)
	for spec in ExperimentalFeatures.definitions():
		var item:CheckButton=experimental_controls[String(spec.id)]
		if not item.disabled and item.is_visible_in_tree():items.append(item)
	items.append(experimental_reset);items.append(experimental_back)
	_link_focus(items)
	# The horizontal chip strip is a real directional navigation row.
	for i in touch_experimental_tabs.size():
		var chip:=touch_experimental_tabs[i]
		chip.focus_neighbor_left=chip.get_path_to(touch_experimental_tabs[posmod(i-1,touch_experimental_tabs.size())])
		chip.focus_neighbor_right=chip.get_path_to(touch_experimental_tabs[(i+1)%touch_experimental_tabs.size()])

func _reveal_experimental_toggle(toggle:Control)->void:
	# Ensure the actual focused toggle, not a row captured on an earlier layout.
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(toggle) or not toggle.has_focus():return
	experimental_scroll.ensure_control_visible(toggle)

func _show_experimental(open:bool,focus:=true)->void:
	if not is_instance_valid(experimental_column):return
	experimental_visible=open
	settings_column.visible=not open;experimental_column.visible=open
	if open:
		_sync_experimental_controls()
		if not touch_experimental_tabs.is_empty():_touch_show_experimental_category(0)
		experimental_scroll.scroll_vertical=0
		if focus:
			for item in experimental_controls.values():
				if not item.disabled and item.is_visible_in_tree():item.grab_focus();return
			experimental_back.grab_focus()
	elif focus:experimental_button.grab_focus()

func _sync_experimental_controls()->void:
	if not is_instance_valid(experimental_column):return
	var items:Array[Control]=[]
	for spec in ExperimentalFeatures.definitions():
		var key:=String(spec.id)
		var d:=ExperimentalFeatures.status(spec.id,experimental_values)
		var toggle:CheckButton=experimental_controls[key]
		var label:Label=experimental_details[key]
		var available:bool=d.available
		var locked:bool=d.cli_locked
		var on:bool=d.saved if (available or d.dependency_blocked) and not locked else d.session_requested
		toggle.set_pressed_no_signal(on)
		toggle.disabled=not available or locked
		toggle.focus_mode=Control.FOCUS_NONE if toggle.disabled else Control.FOCUS_ALL
		toggle.text="ON" if on else "OFF"
		if not available:
			label.text=d.reason
			if d.dependency_blocked:
				label.text+=" • saved "+("ON" if d.saved else "OFF")+" • current "+("ON" if d.runtime_effective else "OFF")
				if d.pending_restart:label.text+=" • RESTART REQUIRED"
		elif locked:label.text="Locked by the current launch / QA arguments • current "+("ON" if d.runtime_effective else "OFF")
		elif d.pending_restart:label.text="RESTART REQUIRED • current request: "+("ON" if d.runtime_effective else "OFF")+" • next: "+("ON" if d.next_effective else "OFF")
		else:label.text="Available • current session request: "+("ON" if d.runtime_effective else "OFF")+" • default "+("ON" if d.default_on else "OFF")
		if key==TouchPreference.KEY:
			label.text+=(" • Explicit saved choice" if _touch_preference.mode=="explicit" else " • Uses profile default")
		label.add_theme_color_override("font_color",Color("#ffbc8f") if not available or locked or d.pending_restart else Color("#9fe4cf"))
		if not toggle.disabled:items.append(toggle)
	items.append(experimental_reset);items.append(experimental_back)
	if touch_experimental_tabs.is_empty():_link_focus(items)
	else:_touch_link_experimental_focus()

func set_experimental_value(key:String,value:bool)->bool:
	if not experimental_values.has(key):return false
	var d:=ExperimentalFeatures.status(StringName(key),experimental_values)
	if not d.available or d.cli_locked:_sync_experimental_controls();return false
	var prior:bool=experimental_values[key]
	var prior_touch:=_touch_preference.duplicate()
	experimental_values[key]=value
	if key==TouchPreference.KEY:_touch_preference=TouchPreference.explicit(value)
	var err:=save_settings()
	if err!=OK:
		experimental_values[key]=prior
		_touch_preference=prior_touch
	_sync_experimental_controls()
	if is_instance_valid(experimental_status):
		if err!=OK:experimental_status.text="Could not save experimental preference."
		elif OS.has_feature("web") and not browser_journal_saved:experimental_status.text="Saved to game storage • wait before reloading browser."
		else:experimental_status.text="SAVED • Restart game / reload tab to apply."
	return err==OK

func restore_experimental_defaults()->void:
	var prior:=experimental_values.duplicate()
	var prior_touch:=_touch_preference.duplicate()
	experimental_values=ExperimentalFeatures.defaults()
	if experimental_values.has(TouchPreference.KEY):_touch_preference=TouchPreference.inherited()
	var err:=save_settings()
	if err!=OK:
		experimental_values=prior
		_touch_preference=prior_touch
	_sync_experimental_controls()
	if is_instance_valid(experimental_status):
		if err!=OK:experimental_status.text="Could not restore experimental defaults."
		elif OS.has_feature("web") and not browser_journal_saved:experimental_status.text="Reset saved to game storage • wait before reloading browser."
		else:experimental_status.text="EXPERIMENTS RESET • Restart game / reload tab to apply."

func experimental_snapshot()->Dictionary:return ExperimentalFeatures.snapshot(experimental_values)

func _row(col:VBoxContainer,text:String) -> HBoxContainer:
	var row:=HBoxContainer.new()
	row.custom_minimum_size=Vector2(0,39)
	col.add_child(row)
	var title:=_label(text,19,Color("#eef4f1"))
	if ExperimentalFeatures.runtime_requested(&"touch_first_controls") or LegacyTabletSettingsLayout.active():title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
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

func _label(text:String,pts:int,col:Color,heading:=false) -> Label:
	var label:=Label.new()
	label.text=text
	label.add_theme_font_size_override("font_size",pts)
	label.add_theme_color_override("font_color",col)
	if heading: label.add_theme_font_override("font",heading_font)
	return label
