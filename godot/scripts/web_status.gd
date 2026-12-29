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
	"run_complete","career_auto_countdown","career_auto_return","career_auto_cancel","meadow_bake_loaded","meadow_bake_fallback"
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
	var ui_fonts:=get_node_or_null("/root/UIFonts")
	if is_instance_valid(ui_fonts):status["ui_glyphs"]=ui_fonts.coverage()
	# Read-only actual settings UI and viewport, available solely in ?qa=1.
	var graphics_settings:=get_node_or_null("/root/PlayerSettings")
	if is_instance_valid(graphics_settings) and is_instance_valid(graphics_settings.panel):
		status["settings_quality"]=int(graphics_settings.values["quality"])
		status["settings_visible"]=graphics_settings.panel.visible
		status["settings_tree_paused"]=get_tree().paused
		status["experimental_features"]=graphics_settings.experimental_snapshot()
		status["experimental_persistence"]=graphics_settings.experimental_persistence_snapshot()
		status["experimental_page_visible"]=graphics_settings.experimental_visible and graphics_settings.panel.visible
		status["actual_experimental_adapters"]={"surface_fx_textured":SurfaceParticleAtlas.enabled(),"material_shard_tier":MaterialShardFX.enabled(),"hud_motion_review":HUDMotionReview.active(),"real_carton_material":CartonSurfaceArt.enabled(),"stable_regional_ground_stream":ExperimentalFeatures.runtime_requested(&"stable_regional_ground_stream")}
		if "hud_art" in scene and is_instance_valid(scene.hud_art):status["actual_experimental_adapters"]["cinematic_hud_instance"]=scene.hud_art is CinematicHUDArt
		status["render_scale"]=get_viewport().scaling_3d_scale
		status["render_msaa"]=int(get_viewport().msaa_3d)
		status["render_taa"]=get_viewport().use_taa
		var vr:=get_viewport().get_visible_rect()
		if bar.visible and bar.get_child_count()>0:
			var button:Control=bar.get_child(0)
			var p:=button.get_global_rect().get_center()
			status["settings_button_center"]=[(p.x-vr.position.x)/vr.size.x,(p.y-vr.position.y)/vr.size.y]
		if graphics_settings.panel.visible:
			if not graphics_settings.experimental_visible:
				status["settings_experimental_button_center"]=_normalized_center(graphics_settings.experimental_button,vr)
			else:
				var centers:Dictionary={}
				var disabled:Dictionary={}
				for id in graphics_settings.experimental_controls:
					var control:CheckButton=graphics_settings.experimental_controls[id]
					disabled[id]=control.disabled
					if graphics_settings.experimental_scroll.get_global_rect().has_point(control.get_global_rect().get_center()):
						centers[id]=_normalized_center(control,vr)
				status["experimental_feature_centers"]=centers
				status["experimental_control_disabled"]=disabled
				status["experimental_back_center"]=_normalized_center(graphics_settings.experimental_back,vr)
				status["experimental_reset_center"]=_normalized_center(graphics_settings.experimental_reset,vr)
				# Actual current control bounds and focus for viewport QA; no inputs.
				var page_rect:Rect2=graphics_settings.experimental_column.get_global_rect()
				var list_rect:Rect2=graphics_settings.experimental_scroll.get_global_rect()
				var focus:=get_viewport().gui_get_focus_owner()
				status["experimental_layout"]={"viewport":[vr.size.x,vr.size.y],"page":[page_rect.position.x,page_rect.position.y,page_rect.size.x,page_rect.size.y],"list":[list_rect.position.x,list_rect.position.y,list_rect.size.x,list_rect.size.y],"all_in_view":vr.encloses(page_rect) and vr.encloses(list_rect) and vr.encloses(graphics_settings.experimental_back.get_global_rect()) and vr.encloses(graphics_settings.experimental_reset.get_global_rect()),"focus":str(focus.name) if is_instance_valid(focus) else "","focus_visible":is_instance_valid(focus) and vr.encloses(focus.get_global_rect()) and (not focus is CheckButton or list_rect.encloses(focus.get_global_rect())),"scroll":graphics_settings.experimental_scroll.scroll_vertical}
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
		status["actual_career_file_sha256"]=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else ""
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
		if is_instance_valid(scene.world.irish_meadow):
			var meadow=scene.world.irish_meadow
			status["actual_meadow_backend"]={"baked":meadow.baked_plan!=null,"layout_backend":meadow.baked_plan.layout_backend if meadow.baked_plan!=null else "live_placement"}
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
				# Read-only actual optional inspection controls for exported Web QA.
				# Do not synthesize UI actions, alter camera or mutate player saves.
				if "detail_view_review" in garage:
					var inspect:Dictionary={"enabled":garage.detail_view_review,"active":garage.detail_view_active,"label":garage.hero_size.text}
					var viewport_rect:Rect2=garage.get_viewport().get_visible_rect()
					if is_instance_valid(garage.true_scale_button) and garage.true_scale_button.is_visible_in_tree() and viewport_rect.encloses(garage.true_scale_button.get_global_rect()):inspect["true_center"]=_normalized_center(garage.true_scale_button,viewport_rect)
					if is_instance_valid(garage.detail_view_button) and garage.detail_view_button.is_visible_in_tree() and viewport_rect.encloses(garage.detail_view_button.get_global_rect()):inspect["detail_center"]=_normalized_center(garage.detail_view_button,viewport_rect)
					if is_instance_valid(garage.hero_studio) and is_instance_valid(garage.hero_studio.camera) and is_instance_valid(garage.hero_studio.model) and garage.hero_studio.model.mesh:
						var studio=garage.hero_studio
						var eye:Vector3=studio.camera.position;var unit_scale:Vector3=studio.model.scale
						inspect["actual_studio"]={"camera_position":[eye.x,eye.y,eye.z],"fov":studio.camera.fov,"scale":[unit_scale.x,unit_scale.y,unit_scale.z],"detail":studio.detail_view_active,"tire":studio.item_id,"viewport":[studio.view.size.x,studio.view.size.y]}
					status["garage_detail"]=inspect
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
		status["controller_menu_active"]=is_instance_valid(navigation.controller_menu)
		status["mode_hub_visible"]=navigation.hub.visible or bool(status.get("mode_hub_visible",false))
		status["mode_cards"]=navigation.hub.cards.size()
		if navigation.hub.visible and navigation.hub.cards.size()>1:
			status["qa_mode_hub_scroll_center"]=_normalized_center(navigation.hub.scroll,get_viewport().get_visible_rect())
			var card:Control=navigation.hub.cards[1]
			if navigation.hub.scroll.get_global_rect().has_point(card.get_global_rect().get_center()):
				status["qa_avalanche_card_center"]=_normalized_center(card,get_viewport().get_visible_rect())
		if navigation.hub.visible and navigation.hub.cards.size()>7:
			var ring_card:Control=navigation.hub.cards[7]
			if navigation.hub.scroll.get_global_rect().has_point(ring_card.get_global_rect().get_center()):status["qa_ring_card_center"]=_normalized_center(ring_card,get_viewport().get_visible_rect())
	if scene is AdvancedTireTrials and scene.mode==AdvancedTireTrials.Mode.RING:
		status["qa_ring_layout"]=_ring_layout(scene, navigation)
	if scene is AvalancheGame:
		status["actual_storm_summit"]={"active":scene.summit_active(),"map":scene.map_id,"launch_x":scene.launch_x(),"field_x":scene.field_x(),"course_m":scene.field_x()-scene.launch_x()}
		if is_instance_valid(scene.map_menu):
			status["storm_map_menu_center"]=_normalized_center(scene.map_menu,get_viewport().get_visible_rect())
			status["storm_map_popup"]=scene.map_menu.get_popup().visible
			status["storm_map_focus"]=scene.map_menu.get_popup().get_focused_item()
	if "lens_fx" in scene and is_instance_valid(scene.lens_fx):
		status["lens_optics"]=scene.lens_fx.snapshot()
		status["lens_toggle"]=scene.lens_fx.allowed
	if "camera" in scene and is_instance_valid(scene.camera) and scene.camera is DescentCamera:
		status["camera_skate"]=scene.camera.skate.snapshot()
		status["camera_mode_label"]=DescentCamera.LABELS[scene.camera.shot]
		status["camera_actual_fov"]=scene.camera.fov
		status["camera_ground_eye"]=scene.camera.ground_eye_last
	if "world" in scene and scene.world is MountainWorld and is_instance_valid(scene.world.regional_upland_landscape):
		var vegetation:RegionalGroundEcology=scene.world.regional_upland_landscape.ground_ecology
		if is_instance_valid(vegetation):status["regional_ground_ecology"]=vegetation.snapshot()
	if "terrain_fx" in scene and is_instance_valid(scene.terrain_fx):
		status["rolling_ground_dust"]=scene.terrain_fx.rolling_dust_snapshot()
	if "foley" in scene and is_instance_valid(scene.foley):
		status["audio_events"]=scene.foley.audio_events
	JavaScriptBridge.eval("window.__tireChaosStatus = "+JSON.stringify(status))

func _normalized_center(control:Control,vr:Rect2)->Array[float]:
	var p:=control.get_global_rect().get_center()
	return [(p.x-vr.position.x)/vr.size.x,(p.y-vr.position.y)/vr.size.y]

# Explicit ?qa=1 only; no input, setters, scheduling or scene mutation.
func _ring_layout(game:AdvancedTireTrials,navigation:Node)->Dictionary:
	var h:=game.timing_hud as GolfTimingHUD
	if not is_instance_valid(h) or not is_instance_valid(navigation):return {}
	var vr:=get_viewport().get_visible_rect()
	var dock:=game.trial_controls.get_global_rect()
	var controls:Dictionary={}
	var inside:=vr.grow(1.).encloses(dock)
	var overlap:=false
	var all_rects:Array[Rect2]=[]
	var items:Dictionary={"aim":h.aim_dial,"power":h.power_meter,"offset_minus":h.offset_minus,"offset_plus":h.offset_plus,"loft_input":h.loft_input,"loft_minus":h.loft_minus,"loft_plus":h.loft_plus,"charge":h.charge_button,"manual_launch":h.set_button}
	if game.state==AdvancedTireTrials.State.AIM:
		for key in items:
			var c:Control=items[key]
			var box:=c.get_global_rect()
			var fits:=c.is_visible_in_tree() and vr.grow(1.).encloses(box) and dock.grow(1.).encloses(box)
			inside=inside and fits
			for r in all_rects:overlap=overlap or box.grow(-.5).intersects(r.grow(-.5))
			all_rects.append(box)
			controls[key]={"rect":[box.position.x,box.position.y,box.size.x,box.size.y],"center":_normalized_center(c,vr),"fits":fits}
	var focus:=get_viewport().gui_get_focus_owner()
	var focus_key:=""
	for key in items:
		if focus==items[key]:focus_key=key
	var nav:Control=navigation.main_menu_button
	var stage_panel:=game.top_label.get_parent().get_parent() as Control
	var score_panel:=game.score_label.get_parent().get_parent() as Control
	return {"viewport":[vr.size.x,vr.size.y],"dock":[dock.position.x,dock.position.y,dock.size.x,dock.size.y],"controls":controls,"inside":inside,"no_overlap":not overlap,"menu_clear":nav.is_visible_in_tree() and vr.encloses(nav.get_global_rect()) and not nav.get_global_rect().intersects(dock),"header_clear":not stage_panel.get_global_rect().intersects(dock) and not score_panel.get_global_rect().intersects(dock),"reflow":h.ring_compact_reflow,"focus":focus_key,"state":game.state,"shot":game.shot,"score":game.score,"power":game.power,"power_min":h.power_min,"power_max":h.power_max,"aim":game.aim,"offset":game.offset,"loft":game.pitch,"result":game.last_result.duplicate(true),"next_visible":game.launch_button.is_visible_in_tree() and vr.encloses(game.launch_button.get_global_rect()),"career_save_sha256":FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"}
