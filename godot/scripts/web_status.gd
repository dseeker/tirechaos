extends CanvasLayer
## Local browser controls plus optional read-only QA state. No network, no
## gameplay mutation via JS, no tracking/personal data. QA is explicitly
## enabled by ?qa=1 and not active in normal player sessions.
var qa:=false
var clock:=0.0
var bar:HBoxContainer
var storm_bar:=false
# Retain a tiny read-only event snapshot so asynchronous browser screenshots
# and slow software renderers cannot miss the game's genuine result transition.
var descent_events:Dictionary={}
const QA_DESCENT_EVENTS: Array[String]=[
	"run_complete","career_auto_countdown","career_auto_return","career_auto_cancel"
]
func capture_descent_event(kind:String,run:int,data:Dictionary)->void:
	if not qa or kind not in QA_DESCENT_EVENTS:return
	descent_events[kind]={"run_id":run,"frame":Engine.get_process_frames(),"data":data.duplicate(true)}

func _ready() -> void:
	if not OS.has_feature("web"):
		set_process(false)
		return
	layer=90
	process_mode=Node.PROCESS_MODE_ALWAYS
	qa=bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('qa') === '1'"))
	bar=HBoxContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	bar.offset_left=-130
	bar.offset_right=130
	bar.offset_top=85
	bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(bar)
	var settings:=Button.new()
	settings.text="SETTINGS"
	settings.add_theme_font_size_override("font_size",15)
	settings.pressed.connect(func():
		var p:=get_node_or_null("/root/PlayerSettings")
		if is_instance_valid(p): p.toggle_menu())
	bar.add_child(settings)

func _ultra_qa_rect(c:Control)->Array:
	var rect:=c.get_global_rect()
	return [rect.position.x,rect.position.y,rect.size.x,rect.size.y]

func _ultra_qa_point(point:Vector2)->Array:
	return [point.x,point.y]

func _process(delta:float) -> void:
	var scene:=get_tree().current_scene
	if scene==null: return
	if is_instance_valid(bar):
		# Avalanche keeps its central upper field clear. Other modes retain
		# the existing settings-button position unchanged.
		var avalanche:=scene is AvalancheGame
		if avalanche!=storm_bar:
			storm_bar=avalanche
			bar.set_anchors_preset(Control.PRESET_TOP_RIGHT if avalanche else Control.PRESET_CENTER_TOP)
			bar.offset_left=-117.0 if avalanche else -130.0
			bar.offset_right=-14.0 if avalanche else 130.0
			bar.offset_top=82.0 if avalanche else 85.0
			bar.offset_bottom=112.0 if avalanche else 115.0
		var settings:=get_node_or_null("/root/PlayerSettings")
		bar.visible=not (is_instance_valid(settings) and is_instance_valid(settings.panel) and settings.panel.visible)
	if not qa: return
	clock+=delta
	if clock<0.25: return
	clock=0.0
	var status:Dictionary={
		"ready":true, "scene":scene.scene_file_path,
		"renderer":RenderingServer.get_current_rendering_method(),
		"physics_engine":ProjectSettings.get_setting("physics/3d/physics_engine"),
		"physical_units":ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units"),
		"physics_hz":Engine.physics_ticks_per_second,
		"frame":Engine.get_process_frames(), "fps":Engine.get_frames_per_second(),
		"paused":get_tree().paused,
		"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives":Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		"qa_descent_events":descent_events,
		"world_preview_active":WorldPreviewProfile.active(),
		"world_preview_flags":WorldPreviewProfile.selected()
	}
	# Additional read-only instrumentation on this isolated QA commit only.
	var uv:=get_viewport().get_visible_rect().size
	var win:=get_tree().root
	status["ultra_active"]=win.get_node("UltrawideReview").active
	status["ultra_viewport"]=[uv.x,uv.y]
	status["ultra_window"]=[win.size.x,win.size.y]
	var cam:=get_viewport().get_camera_3d()
	if is_instance_valid(cam):
		var mid:=cam.project_ray_normal(uv*.5)
		var upper:=cam.project_ray_normal(uv*.5+Vector2(0,-90))
		status["ultra_projection"]={"vertical_sample_deg":rad_to_deg(mid.angle_to(upper)),"fov":cam.fov,"keep_aspect":cam.keep_aspect}
	if "launch_controls" in scene and is_instance_valid(scene.launch_controls):
		status["ultra_launch_rect"]=_ultra_qa_rect(scene.launch_controls)
		status["ultra_objective_rect"]=_ultra_qa_rect(scene.objective_column)
		status["ultra_power_rect"]=_ultra_qa_rect(scene.power_slider)
		status["ultra_aim_rect"]=_ultra_qa_rect(scene.aim_slider)
		status["ultra_fire_rect"]=_ultra_qa_rect(scene.launch_button)
		status["ultra_power"]=scene.power_slider.value
		status["ultra_aim"]=scene.aim_slider.value
		status["ultra_radial"]=scene._radial_launch()
		status["ultra_dragging"]=scene.dragging
		status["ultra_drag_start"]=_ultra_qa_point(scene.drag_start)
		status["ultra_focus"]="power" if scene.power_slider.has_focus() else ("aim" if scene.aim_slider.has_focus() else "other")
		if is_instance_valid(scene.career_panel) and scene.career_panel.visible:
			var gar=scene.career_panel
			status["ultra_garage_columns"]=gar.tire_grid.columns
			status["ultra_garage_focus"]=gar.rows.find(get_viewport().gui_get_focus_owner())
			status["ultra_garage_catalog"]=_ultra_qa_rect(gar.catalog_scroll)
			status["ultra_garage_hero"]=_ultra_qa_rect(gar.hero_scroll)
			status["ultra_garage_footer"]=_ultra_qa_rect(gar.footer_controls)
	if scene is AvalancheGame:
		var storm:AvalancheGame=scene
		status["ultra_storm_title"]=_ultra_qa_rect(storm.title_card)
		status["ultra_storm_score"]=_ultra_qa_rect(storm.score_card)
		status["ultra_storm_dock"]=_ultra_qa_rect(storm.control_dock)
		status["ultra_storm_center_clear"]=not storm._hud_covers(uv*Vector2(.5,.32))
		status["ultra_storm_layout"]=storm.layout.duplicate(true)
		status["ultra_storm_preview"]=storm.preview_mode
		status["ultra_storm_released"]=storm.released
		status["ultra_storm_camera"]=storm.camera_mode
		for b in storm.planning_actions.get_children():
			if b is Button and b.text=="CLEAR":status["ultra_clear"]=_ultra_qa_point(b.get_global_rect().get_center())
			if b is Button and b.text=="EXAMPLE":status["ultra_example"]=_ultra_qa_point(b.get_global_rect().get_center())
			if b is Button and b.text=="PREVIEW 5":status["ultra_preview"]=_ultra_qa_point(b.get_global_rect().get_center())
		if storm.phase=="PLANNING" and storm.layout.is_empty():
			var found:=false
			for dy in [-150.,-90.,0.,90.,150.]:
				for dx in [0.,-180.,180.,-300.,300.]:
					var point:=uv*.5+Vector2(dx,dy)
					if storm._hud_covers(point):continue
					var site:=storm._pointer_site(point)
					if site.is_finite() and storm._valid_site(site,storm.brush):
						status["ultra_storm_pick"]=_ultra_qa_point(point)
						status["ultra_storm_site"]=_ultra_qa_point(site)
						found=true;break
				if found:break
	var ui_fonts:=get_node_or_null("/root/UIFonts")
	if is_instance_valid(ui_fonts):status["ui_glyphs"]=ui_fonts.coverage()
	# Read-only actual settings UI and viewport, available solely in ?qa=1.
	var graphics_settings:=get_node_or_null("/root/PlayerSettings")
	if is_instance_valid(graphics_settings) and is_instance_valid(graphics_settings.panel):
		status["settings_quality"]=int(graphics_settings.values["quality"])
		status["settings_visible"]=graphics_settings.panel.visible
		status["settings_tree_paused"]=get_tree().paused
		status["render_scale"]=get_viewport().scaling_3d_scale
		status["render_msaa"]=int(get_viewport().msaa_3d)
		status["render_taa"]=get_viewport().use_taa
		var vr:=get_viewport().get_visible_rect()
		if bar.visible and bar.get_child_count()>0:
			var button:Control=bar.get_child(0)
			var p:=button.get_global_rect().get_center()
			status["settings_button_center"]=[(p.x-vr.position.x)/vr.size.x,(p.y-vr.position.y)/vr.size.y]
		if graphics_settings.panel.visible:
			var option:OptionButton=graphics_settings.controls["quality"]
			var p:=option.get_global_rect().get_center()
			status["settings_quality_center"]=[(p.x-vr.position.x)/vr.size.x,(p.y-vr.position.y)/vr.size.y]
			status["settings_quality_popup"]=option.get_popup().visible
			status["settings_quality_focus"]=option.get_popup().get_focused_item()
			if graphics_settings.controls.has("film_look"):
				var film:Control=graphics_settings.controls["film_look"]
				var fp:=film.get_global_rect().get_center()
				status["settings_film_center"]=[(fp.x-vr.position.x)/vr.size.x,(fp.y-vr.position.y)/vr.size.y]
		status["settings_film_value"]=bool(graphics_settings.values.get("film_look",false))
	for key in ["state","phase","biome","stage","shot","stage_score","campaign_score","bowling_score","score","distance","top_speed","run_id","shots","running","launches","hits","paused","time","tick","rest_time","auto_return_remaining"]:
		if key in scene: status[key]=scene.get(key)
	if "next_gen_career" in scene and scene.next_gen_career and "career_hits" in scene:
		status["career_unique_hits"]=scene.career_hits.hits.size()
		status["career_hit_goal"]=CareerHitLedger.HIT_GOALS[scene.biome]
		status["career_active"]=true
		status["developer_mode"]=DeveloperSandboxSession.enabled
		status["career_mode"]=scene.career.mode
		status["career_selected_tire"]=scene.career.selected_id
		status["career_available_tires"]=scene.career.progress.available_tires_for_mode(scene.career.mode).size()
		var available_stages:=0
		for i in CareerProgress.STAGE_IDS.size():
			available_stages+=int(scene.career.progress.stage_available(i,scene.career.mode))
		status["career_available_stages"]=available_stages
		status["career_garage_visible"]=is_instance_valid(scene.career_panel) and scene.career_panel.visible
	if "tire" in scene and is_instance_valid(scene.tire) and scene.tire is RigidBody3D:
		status["tire_position"]=[scene.tire.position.x,scene.tire.position.y,scene.tire.position.z]
		status["tire_speed"]=scene.tire.linear_velocity.length()
	# Read-only actual backend and budget witness, only in explicit browser QA.
	for projector in get_tree().get_nodes_in_group("web_projected_ground_shadows"):
		if scene.is_ancestor_of(projector) and projector is WebStableGroundShadows:
			status["shadow_projection"]=projector.snapshot();break
	if not status.has("shadow_projection"):
		var mapped:=false
		for light in scene.find_children("*","DirectionalLight3D",true,false):
			if light.shadow_enabled:mapped=true;break
		status["shadow_projection"]={"backend":"directional_shadow_map","shadow_map_enabled":mapped}
	if "world" in scene and is_instance_valid(scene.world) and scene.world is MountainWorld:
		status["world_targets"]=scene.world.target_count
		status["terrain_shader"]=scene.world.ground_material.shader.resource_path
		# Read-only current active map, independently matched against terminal
		# event captured before auto-ready. Never use hardcoded compact extents.
		status["physical_bounds"]=scene.world.physical_bounds()
		status["regional_map"]=scene.world.regional_profile!=null
		status["world_instance_id"]=scene.world.get_instance_id()
		status["terrain_variant"]=scene.world.regional_profile.get_script().resource_path if scene.world.regional_profile!=null else "legacy"
		if is_instance_valid(scene.camera):status["camera_far_m"]=scene.camera.far
		if is_instance_valid(scene.career_panel):
			var garage=scene.career_panel
			status["garage_visible"]=garage.visible
			if garage.visible and is_instance_valid(garage.stage_picker):
				status["garage_selected_stage"]=garage.stage_picker.selected
				var choices:Array[bool]=[]
				for i in garage.stage_picker.item_count:choices.append(not garage.stage_picker.is_item_disabled(i))
				status["garage_available_stages"]=choices
				for button in garage.find_children("*","Button",true,false):
					if button.text.begins_with("LOAD MOUNTAIN"):
						var rect:Rect2=button.get_global_rect()
						var visible_rect:Rect2=garage.get_viewport().get_visible_rect()
						status["garage_load_center_normalized"]=[(rect.get_center().x-visible_rect.position.x)/visible_rect.size.x,(rect.get_center().y-visible_rect.position.y)/visible_rect.size.y]
						break
		status["map_boundary_policy"]=scene.world.map_boundary_policy()
	if "mode_hub" in scene and is_instance_valid(scene.mode_hub):
		status["mode_hub_visible"]=scene.mode_hub.visible
		status["mode_cards"]=scene.mode_hub.cards.size()
	var navigation:=get_node_or_null("/root/ModeNavigation")
	if is_instance_valid(navigation) and is_instance_valid(navigation.hub):
		status["mode_hub_visible"]=navigation.hub.visible or bool(status.get("mode_hub_visible",false))
		status["mode_cards"]=navigation.hub.cards.size()
		status["ultra_mode_focus"]=-1
		if navigation.hub.visible:
			for i in navigation.hub.cards.size():
				if navigation.hub.cards[i].has_focus():status["ultra_mode_focus"]=i;break
	if "lens_fx" in scene and is_instance_valid(scene.lens_fx):
		status["lens_optics"]=scene.lens_fx.snapshot()
		status["lens_toggle"]=scene.lens_fx.allowed
	if "camera" in scene and is_instance_valid(scene.camera) and scene.camera is DescentCamera:
		status["camera_skate"]=scene.camera.skate.snapshot()
		status["camera_mode_label"]=DescentCamera.LABELS[scene.camera.shot]
		status["camera_actual_fov"]=scene.camera.fov
		status["camera_ground_eye"]=scene.camera.ground_eye_last
	if "terrain_fx" in scene and is_instance_valid(scene.terrain_fx):
		status["rolling_ground_dust"]=scene.terrain_fx.rolling_dust_snapshot()
	if "foley" in scene and is_instance_valid(scene.foley):
		status["audio_events"]=scene.foley.audio_events
	JavaScriptBridge.eval("window.__tireChaosStatus = "+JSON.stringify(status))
