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
# QA-only actual physical samples, no gameplay or camera mutation.
var optics_motion:Array[Dictionary]=[]
var optics_run:=-1
var optics_ready_history:Array[Dictionary]=[]
const OPTICS_TICKS:=[1,2,3,6,12,30,60,90,120,150,180,210,240,300,360]
func optics_basis_row(t:Transform3D)->Array:
	return [t.origin.x,t.origin.y,t.origin.z,t.basis.x.x,t.basis.x.y,t.basis.x.z,t.basis.y.x,t.basis.y.y,t.basis.y.z,t.basis.z.x,t.basis.z.y,t.basis.z.z]
func optics_body_row(t:RigidBody3D)->Dictionary:
	var server_transform:Transform3D=PhysicsServer3D.body_get_state(t.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM)
	return {"node":optics_basis_row(t.global_transform),"server":optics_basis_row(server_transform),"mass":t.mass,"freeze":t.freeze,"time_scale":Engine.time_scale,"physics_frame":Engine.get_physics_frames()}
func _physics_process(_delta:float)->void:
	if not qa:return
	var scene:=get_tree().current_scene
	if scene==null or not "world" in scene or not scene.world is MountainWorld or scene.world.biome!=0 or not "exploration_mode" in scene or not scene.exploration_mode :return
	if scene.state=="READY":
		var row:=optics_body_row(scene.tire)
		optics_ready_history.append(row)
		if optics_ready_history.size()>12:optics_ready_history.pop_front()
		return
	if scene.state!="RUNNING":return
	if scene.run_id!=optics_run:optics_run=scene.run_id;optics_motion.clear()
	var k:int=scene.tick
	if k not in OPTICS_TICKS or (not optics_motion.is_empty() and int(optics_motion[-1].tick)==k):return
	var p:Vector3=scene.tire.position;var v:Vector3=scene.tire.linear_velocity
	optics_motion.append({"tick":k,"p":[p.x,p.y,p.z],"v":[v.x,v.y,v.z],"wet":scene.in_water,"surface":scene.surface_name,"site":scene.active_water_site,"entries":scene.water_entries,"state":scene.state,"body":optics_body_row(scene.tire)})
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
				var qa_actual_checks:Dictionary={}
				var qa_rects=preload("res://scripts/web_desktop_p0_observer_qa.gd")
				for id in graphics_settings.experimental_controls:
					qa_actual_checks[id]=qa_rects.control(graphics_settings.experimental_controls[id],vr)
				status["qa_desktop_p0_experimental_controls"]=qa_actual_checks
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
		var paths:=["res://assets/skies/kloppenheim_05_puresky.hdr","res://assets/skies/rustig_koppie_puresky.hdr"]
		for model in ["enamel-tin-cup","football","green-plastic-watering-can","takeaway-coffee-cup"]:
			for lod in [1,2]:paths.append("res://assets/models/irish_starter_source_props/%s/%s_lod%d.glb"%[model,model,lod])
		var absent:Array=[]
		for path in paths:absent.append({"path":path,"exists":ResourceLoader.exists(path)})
		status["excluded_payload_actual"]={"absent":absent,"starter_source_enabled":preload("res://scripts/irish_starter_source_props.gd").enabled(),"yielding_enabled":IrishYieldingProp.enabled()}
		if scene.world.biome==0 and scene.world.regional_landcover_art!=null:
			var art:RegionalLandcoverArt=scene.world.regional_landcover_art
			var mat:ShaderMaterial=scene.world.ground_material
			var texs:Array=[]
			if art.wetbed_active:
				for key in ["color","normal","orm"]:
					var tex:Texture2D=mat.get_shader_parameter("wetbed_"+key)
					texs.append({"key":key,"path":tex.resource_path if tex!=null else "","size":[tex.get_width(),tex.get_height()] if tex!=null else []})
			var water:Array=[]
			for material in scene.world.lake_materials:
				var sky:Texture2D=material.get_shader_parameter("sky_panorama")
				var direct:Vector3=material.get_shader_parameter("sun_direction")
				water.append({"shader":material.shader.resource_path,"sky":sky.resource_path if sky!=null else "","direction":[direct.x,direct.y,direct.z]})
			var profile:IrishRegionalTerrain=scene.world.regional_profile as IrishRegionalTerrain
			var camera_row:Dictionary={}
			if is_instance_valid(scene.camera):
				var eye:Vector3=scene.camera.global_position;var direction:Vector3=-scene.camera.global_basis.z
				camera_row={"eye":[eye.x,eye.y,eye.z],"direction":[direction.x,direction.y,direction.z],"fov":scene.camera.fov}
			status["optics_qa_actual"]={"active":scene.world._irish_water_optics_active(),"wetbed":art.wetbed_active,"ground_shader":mat.shader.resource_path,"textures":texs,"water":water,"natural":profile.natural_banks_active if profile!=null else false,"pool":profile.pool_riffle_active if profile!=null else false,"motion":optics_motion,"ready_body":optics_body_row(scene.tire),"ready_history":optics_ready_history,"camera":camera_row}
		if "exploration_panel" in scene and is_instance_valid(scene.exploration_panel):
			var panel:FreeExplorePanel=scene.exploration_panel;var vr:=get_viewport().get_visible_rect();var obs=preload("res://scripts/web_desktop_p0_observer_qa.gd")
			status["optics_qa_map"]={"visible":panel.visible,"busy":panel.busy,"selected":[panel.map.selected.x,panel.map.selected.y] if panel.map.selected.is_finite() else [],"x":obs.control(panel.x_spin.get_line_edit(),vr),"z":obs.control(panel.z_spin.get_line_edit(),vr),"scroll":obs.control(panel.controls_scroll,vr),"confirm":obs.control(panel.confirm_button,vr),"status":panel.status.text}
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
			var qa_cards:Dictionary={}
			var qa_observer=preload("res://scripts/web_desktop_p0_observer_qa.gd")
			for i in navigation.hub.cards.size():
				qa_cards[str(i)]=qa_observer.control(navigation.hub.cards[i],get_viewport().get_visible_rect())
			status["qa_desktop_p0_mode_cards"]=qa_cards
			var card:Control=navigation.hub.cards[1]
			if navigation.hub.scroll.get_global_rect().has_point(card.get_global_rect().get_center()):
				status["qa_avalanche_card_center"]=_normalized_center(card,get_viewport().get_visible_rect())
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
	# Read-only actual original P0 Controls, only inside existing explicit QA gate.
	var p0_observer=preload("res://scripts/web_desktop_p0_observer_qa.gd")
	status["qa_desktop_p0"]=p0_observer.snapshot(scene,get_viewport())
	var p0_settings:Dictionary={}
	if is_instance_valid(bar) and bar.get_child_count()>0:p0_settings["entry"]=p0_observer.control(bar.get_child(0),get_viewport().get_visible_rect())
	if is_instance_valid(graphics_settings) and is_instance_valid(graphics_settings.panel):
		p0_settings["experimental"]=p0_observer.control(graphics_settings.experimental_button,get_viewport().get_visible_rect())
	status["qa_desktop_p0_settings"]=p0_settings
	JavaScriptBridge.eval("window.__tireChaosStatus = "+JSON.stringify(status))

func _normalized_center(control:Control,vr:Rect2)->Array[float]:
	var p:=control.get_global_rect().get_center()
	return [(p.x-vr.position.x)/vr.size.x,(p.y-vr.position.y)/vr.size.y]
