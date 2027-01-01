extends Node3D
const DingleCrest=preload("res://scripts/irish_dingle_launch_crest.gd")
# Native campaign. The previous Tire Lab remains available as a separate scene.
@export var next_gen_career:=false
@export var exploration_mode:=false
var exploration_panel:FreeExplorePanel
var exploration_origin:=Vector2(INF,INF)
var exploration_seat:=Vector3.ZERO
var exploration_run_origin:=Vector2.ZERO
const CareerRuntimeProfile=preload("res://scripts/career_runtime.gd")
const CareerLaunch=preload("res://scripts/career_launch_profile.gd")
const NavigationClarity=preload("res://scripts/career_navigation_clarity.gd")
const CareerImpact=preload("res://scripts/career_impact_profile.gd")
const ImpactReadout=preload("res://scripts/career_impact_readout.gd")
var terrain_fx:TireTerrainFX
var last_career_prop_impact:Dictionary={}
var career:CareerRuntimeProfile
var career_panel:Control
var career_equip_menu:OptionButton
var career_equip_signature:=""
var career_hits:=CareerHitLedger.new()
var auto_return_remaining:=-1.0
var auto_return_elapsed:=0.0
const AUTO_RETURN_SECONDS:=3.0
const TRUE_SCALE_STAGE="res://scenes/everest_nextgen_stage.tscn"
const SWISS_SCALE_STAGE="res://scenes/swiss_nextgen_stage.tscn"
const SWISS_IN_RUNTIME="swiss_stage_runtime"
const EVEREST_IN_RUNTIME="everest_stage_runtime"
const EVEREST_OUT_RUNTIME="everest_return_runtime"
const EVEREST_OUT_STAGE="everest_return_stage"
var everest_handoff_pending:=false
# A geographic return deliberately loads an ordinary terrain backdrop to
# keep the garage alive. That backdrop is not the recommended next route.
var garage_route_hint:=-1
const CareerTargets=preload("res://scripts/career_stage_targets.gd")
const MAX_SHOTS:=5
const RunRest=preload("res://scripts/run_rest_detector.gd")
const REPLAY_SAMPLE_LIMIT:=3600 # latest four minutes at 15 samples/s; no cutoff of gameplay
const MULTIPLIERS:=[1.0,1.5,2.0,3.0,5.0]
var world: MountainWorld
var camera: DescentCamera
var lens_fx: CinematicLensFX
var lens_effects_enabled:=true
var lens_cli_override:=false
var tire: TireDeformableBody
var tire_visual: MeshInstance3D
var rubber: ShaderMaterial
var tire_finish:=TireFinish.new()
var tire_index:=0
var biome:=0
var speed:=8.0
var aim:=0.0
var dingle_crest_active:=false
var state:="READY"
var shots:=MAX_SHOTS
var stage_score:=0
var campaign_score:=0
var best_score:=0
var impact_count:=0
var combo:=0
var last_hit:=-99.0
var time:=0.0
var distance:=0.0
var last_x:=0.0
var slow_time:=0.0
var slow_enabled:=true
var wildlife_orbit:=WildlifeImpactOrbit.new()
var impact_cinematic:=ImpactCinematic.new()
var fixed_space_cinematic_gate:=FixedSpaceCinematicGate.new()
var fixed_camera_presentation:=FixedCameraPresentation.new()
var automatic_cinematics_used:=0
var first_career_contact_used:bool=false
const MAX_AUTO_CINEMATICS:=3
var cinematic_clock_usec:=0
var cinematic_factor:=1.0
var last_wildlife_momentum: Dictionary={}
var paused:=false
var run_rest:=RunRest.new()
var valley_seen:=false
var heat_warning:=false
var tick:=0
var run_id:=0
var trace:=LabTrace.new()
var carton_cadence_trace:CartonCadenceTrace
var carton_solver_queue:IrishCartonSolverQueue
var debris_id:=0
var event_label: Label
var heading: Label
var subheading: Label
var score_label: Label
var metrics: Label
var controls: Label
var launch_button: Button
var next_button: Button
var replay_button: Button
var tire_menu: OptionButton
var power_slider: HSlider
var power_readout: Label
var aim_readout: Label
var aim_slider: HSlider
var drag_start:=Vector2.ZERO
var dragging:=false
var drag_start_aim:=0.0
var drag_start_speed:=0.0
var replay_samples: Array[Dictionary]=[]
var replay_index:=0
var replay_accum:=0.0
var replay_end: Dictionary={}
var replaying:=false
var capture_mode:=false
var aim_preview: MeshInstance3D
var saved_velocity:=Vector3.ZERO
var saved_spin:=Vector3.ZERO
var paused_fragments: Dictionary={}
var previous_shot:=-1
var quality:=true
var foley: DescentAudio
var surface_name:=""
var heat:=0.0
var airborne:=0.0
var jumps:=0
var dust_cooldown:=0.0
var airborne_armed:=true
var in_water:=false
var active_water_site:=-1
var visited_water_sites: Dictionary={}
var water_skips:=0
var splash_awarded:=false
var water_entries:=0
var top_speed:=0.0
var unlocked: Array[int]=[0]
var practice_mode:=false
var unlock_label: Label
var speed_label: Label
var combo_label: Label
var force_label: Label
var camera_badge: Label
var heading_label: Label
var progress_meter: ProgressBar
var speed_meter: ProgressBar
var impact_card: PanelContainer
var impact_title: Label
var impact_detail: Label
var impact_clock:=0.0
var last_impulse:=0.0
var last_force_kn:=0.0
var last_impact_speed:=0.0
var last_impact_kind:="—"
var fixed_hit_count:=0
var aerial_hits:=0
var fixed_hit_clock:=-10.0
var total_path:=0.0
var last_position:=Vector3.ZERO
var furthest_stage:=0
var run_failed:=false
var newly_unlocked:=""
var garage_signature:=""
var mode_hub:TireModeHub
var powers:=TirePowers.new()
var stage_stars: Array[int]=[0,0,0,0,0,0]
var run_stars:=0
var campaign_powerups:=CampaignPowerups.new()
var challenges:=CampaignChallenges.new()
var powerup_menu:OptionButton
var powerup_button:Button
var timing_button:Button
var timing_meter:ProgressBar
var mission_status:Label
var career_objectives:Label
var objective_column:VBoxContainer
var powerup_status:Label
var power_signature:=""
var garage_button: Button
var garage_panel: TireGarage
var hud_art: DescentHUDArt
var launch_controls: PanelContainer
var career_stock_layout:CareerStockReadyLayout
var career_launch_instrument:CareerLaunchInstrument
var career_launch_original_line:HBoxContainer
var career_launch_original_index:=0
var career_launch_original_button_vflags:=Control.SIZE_FILL
var career_launch_original_grow:=Control.GROW_DIRECTION_END
var career_launch_original_help:=""
var career_launch_original_tooltip:=""
var career_launch_original_wrap:=TextServer.AUTOWRAP_OFF
var career_launch_layout_active:=false

func _ready() -> void:
	print("WORLD TOUR PROFILE active=",WorldPreviewProfile.active()," native_export=",OS.has_feature(WorldPreviewProfile.NATIVE_RELEASE_FEATURE)," flags=",WorldPreviewProfile.selected())
	if DeveloperSandboxSession.enabled:next_gen_career=true
	var capture_stage:=-1
	for arg in OS.get_cmdline_user_args():
		if arg=="--next-gen-career" and not get_tree().has_meta("legacy_return"): next_gen_career=true
		if arg=="--low-quality": quality=false
		if arg=="--capture-mode": capture_mode=true
		if arg.begins_with("--capture-stage="): capture_stage=arg.trim_prefix("--capture-stage=").to_int()
	# Use the same explicit-negative-wins startup policy as other modes.
	# Native defaults on; Compatibility defaults off; settings intensity
	# and comfort still suppress the actual pass independently.
	var lens_args:=OS.get_cmdline_user_args()
	lens_cli_override="--no-lens-effects" in lens_args or "--lens-effects" in lens_args
	lens_effects_enabled=CinematicLensFX.default_enabled(WebProfile.compatibility(),lens_args)
	if WebProfile.compatibility():quality=false
	if DisplayServer.get_name()!="headless" and not WebProfile.compatibility():
		RenderingServer.camera_attributes_set_dof_blur_bokeh_shape(RenderingServer.DOF_BOKEH_HEXAGON)
		RenderingServer.camera_attributes_set_dof_blur_quality(RenderingServer.DOF_BLUR_QUALITY_HIGH if quality else RenderingServer.DOF_BLUR_QUALITY_MEDIUM,false)
	trace.start()
	var data:=ConfigFile.new()
	var everest_returning:=false
	var everest_return_stage:=0
	var dev_return_stage:=-1
	if next_gen_career:
		if exploration_mode:
			if get_tree().has_meta(FreeExplorePlacement.RUNTIME_META):
				career=get_tree().get_meta(FreeExplorePlacement.RUNTIME_META);get_tree().remove_meta(FreeExplorePlacement.RUNTIME_META)
			else:
				career=CareerRuntimeProfile.new();career.setup_exploration()
			practice_mode=true
		elif get_tree().has_meta(EVEREST_OUT_RUNTIME):
			career=get_tree().get_meta(EVEREST_OUT_RUNTIME)
			get_tree().remove_meta(EVEREST_OUT_RUNTIME)
			everest_return_stage=clampi(int(get_tree().get_meta(EVEREST_OUT_STAGE,0)),0,4)
			if get_tree().has_meta(EVEREST_OUT_STAGE):get_tree().remove_meta(EVEREST_OUT_STAGE)
			everest_returning=true
		else:
			career=CareerRuntimeProfile.new()
			career.setup(capture_mode)
		# Restore prior eligible normal selection in memory only. Do not
		# rewrite the player's actual profile on leaving testing mode.
		if get_tree().has_meta("developer_return_context"):
			var previous:Dictionary=get_tree().get_meta("developer_return_context",{})
			get_tree().remove_meta("developer_return_context")
			if not career.progress.developer_sandbox and not previous.is_empty():
				var pm:=int(previous.get("mode",CareerRuntimeProfile.Progress.Mode.CAREER))
				var ps:=int(previous.get("stage",-1))
				var id:=str(previous.get("tire_id",career.selected_id))
				if career.set_mode(pm):
					if career.progress.select_tire(id,career.mode):career.selected_id=id
					if career.progress.stage_available(ps,career.mode):dev_return_stage=ps
					career.choose_equip(int(previous.get("equip_choice",0)))
		practice_mode=career.mode in [CareerRuntimeProfile.Progress.Mode.PRACTICE,CareerRuntimeProfile.Progress.Mode.EXPLORE]
		speed=12.0
		stage_stars=(career.progress.mastery_stars if career.mode==CareerRuntimeProfile.Progress.Mode.MASTERY else career.progress.clean_stars).duplicate()
	elif data.load("user://descent_scores.cfg")==OK:
		best_score=int(data.get_value("scores","best",0))
		if not capture_mode:
			furthest_stage=clampi(int(data.get_value("progress","furthest_stage",0)),0,MountainWorld.BIOMES.size())
			var stored: Array=data.get_value("progress","stage_stars",[])
			for j in mini(stored.size(),stage_stars.size()): stage_stars[j]=clampi(int(stored[j]),0,3)
			for i in TireSpec.SPECS.size():
				if TireSpec.UNLOCK_STAGE[i]<=furthest_stage and not unlocked.has(i): unlocked.append(i)
	camera=DescentCamera.new()
	camera.far=650.0
	camera.near=0.08
	add_child(camera)
	camera.current=true
	lens_fx=CinematicLensFX.new()
	lens_fx.allowed=lens_effects_enabled
	add_child(lens_fx)
	foley=DescentAudio.new()
	add_child(foley)
	aim_preview=MeshInstance3D.new()
	aim_preview.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(aim_preview)
	_hud()
	var initial_stage:=0 if furthest_stage>=MountainWorld.BIOMES.size() else furthest_stage
	if next_gen_career: initial_stage=career.progress.recommended_stage(career.mode)
	if capture_mode and capture_stage>=0: initial_stage=clampi(capture_stage,0,MountainWorld.BIOMES.size()-1)
	if exploration_mode:
		initial_stage=int(get_tree().get_meta(FreeExplorePlacement.STAGE_META,0))
		if get_tree().has_meta(FreeExplorePlacement.STAGE_META):get_tree().remove_meta(FreeExplorePlacement.STAGE_META)
	if everest_returning:
		garage_route_hint=career.progress.recommended_stage(career.mode)
		initial_stage=everest_return_stage
		# The geographic scene returns to the ordinary garage. Stage 4 is
		# itself a scene handoff whenever actual Swiss is enabled; immediately
		# re-entering Swiss would remove this garage before its deferred open.
		if initial_stage==4 and ResourceLoader.exists(SWISS_SCALE_STAGE) and (not capture_mode or WorldPreviewProfile.enabled("--true-scale-swiss")):
			initial_stage=3
	if dev_return_stage>=0:initial_stage=dev_return_stage
	load_stage(initial_stage,true)
	if exploration_mode and not everest_handoff_pending:
		exploration_panel=FreeExplorePanel.attach(self)
		exploration_panel.call_deferred("open")
	if everest_returning and is_instance_valid(career_panel):career_panel.call_deferred("toggle")

func _exit_tree() -> void:
	if carton_cadence_trace!=null:carton_cadence_trace.close()
	if is_instance_valid(fixed_camera_presentation.proxy) and is_instance_valid(lens_fx):lens_fx.clear()
	fixed_camera_presentation.close(camera)
	fixed_space_cinematic_gate.close_space()
	Engine.time_scale=1.0
	trace.close()

const CAREER_EFFECT_EVENTS=["launch","career_launch_loadout","career_launch_energy","career_finite_prop_impact","career_light_carton_impact","career_moving_prop_impact","career_moving_crate_release","impact_spectacle","career_target_resisted","career_hit","career_challenge_reward","trick_gate","route_ring_chain","wildlife_momentum","wildlife_startle","wildlife_downed","wildlife_inert_contact","fitting_stud_brittle_yield","career_variant_armed","career_ice_traction","powerup_used","size_mutator","cluster_launch","cluster_contact","power_time_slow_enter","power_time_slow_exit","magnet_enter","magnet_force","magnet_exit","ghost_armed","ghost_pass","ghost_restored","spring_rebound","rocket_boost","sticky_pickup","wood_ignited","wood_burned"]

func event(kind: String,data: Dictionary={}) -> void:
	if next_gen_career and career!=null and kind in CAREER_EFFECT_EVENTS:
		data=data.duplicate()
		data.merge(career.trace_context(),true)
	trace.write(kind,run_id,data)
	# Browser QA observes real emitted events only; never drives gameplay.
	if OS.has_feature("web"):
		WebStatus.capture_descent_event(kind,run_id,data)

func load_stage(index: int,reset_campaign: bool=false) -> void:
	if next_gen_career:
		if not career.progress.stage_available(index,career.mode): return
		# Legacy and existing capture-mode tests retain their old scene.
		# Actual next-generation Stage 6 uses full-scale terrain. Capture
		# bridge QA can explicitly opt in without rewriting unrelated tests.
		if index==4 and ResourceLoader.exists(SWISS_SCALE_STAGE) and WorldPreviewProfile.swiss_true_scale_route(exploration_mode,capture_mode,career.mode==CareerRuntimeProfile.Progress.Mode.CAREER):
			_enter_true_scale_swiss()
			return
		if index==5 and ResourceLoader.exists(TRUE_SCALE_STAGE) and (exploration_mode or not capture_mode or WorldPreviewProfile.enabled("--true-scale-everest")):
			_enter_true_scale_everest()
			return
		_cancel_auto_return("stage change")
		if is_instance_valid(world) and reset_campaign and (stage_score>0 or career_hits.hits.size()>0):
			event("career_stage_reset",{"stage":biome,"score":stage_score,"hits":career_hits.hits.size(),"reason":"explicit stage reset"})
		career.start_stage()
		career_hits.reset(index)
	if reset_campaign: campaign_score=0
	_release_fixed_camera()
	fixed_space_cinematic_gate.close_space()
	if is_instance_valid(world):
		remove_child(world)
		world.queue_free()
	_remove_tire()
	biome=clampi(index,0,MountainWorld.BIOMES.size()-1)
	world=MountainWorld.new()
	var meadow_profile:="web" if WebProfile.compatibility() else ("high" if quality else "low")
	var radial_meadow:=biome==0 and WorldPreviewProfile.enabled("--irish-scale")
	var meadow_path:="res://assets/irish_surface/meadow_bake_"+("regional_" if radial_meadow else "")+meadow_profile+".res"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--scatter-baked="):meadow_path=arg.trim_prefix("--scatter-baked=")
	var meadow_resource:MeadowScatterBake
	if next_gen_career and biome==0 and ExperimentalFeatures.runtime_requested(&"proton_scatter_bake") and ResourceLoader.exists(meadow_path):
		meadow_resource=load(meadow_path) as MeadowScatterBake
		world.defer_meadow_art=is_instance_valid(meadow_resource)
	world.enable_regional_caldera=next_gen_career and (not capture_mode or "--regional-caldera" in OS.get_cmdline_user_args() or "--regional-scale" in OS.get_cmdline_user_args())
	add_child(world)
	world.build(biome,quality)
	var actual_dingle_selected:=IrishDingleTargetLayout.source_world(world)
	dingle_crest_active=IrishDingleTargetLayout.crest_active(world)
	if dingle_crest_active:aim=DingleCrest.world_yaw(0.,true)
	if world.regional_profile is IrishMappedTerrain or actual_dingle_selected:world.defer_meadow_art=false
	if not world.voxel_outcrops.is_empty():
		var voxel_faces:=0
		for body in world.voxel_outcrops:
			if is_instance_valid(body):voxel_faces+=body.initial_faces
		event("voxel_family_ready",{"count":world.voxel_outcrops.size(),"static_triangles":voxel_faces,"additional_family_setup_ms":float(world.voxel_family_setup_usec)/1000.0})
	for body in world.voxel_outcrops:
		if is_instance_valid(body):
			body.edited.connect(func(info:Dictionary):event("voxel_outcrop_edit",info))
			event("voxel_outcrop_site",{"id":str(body.name),"form":body.get_meta("voxel_form",""),"backend":body.backend,"position":LabTrace.vec(body.position),"radius_m":body.radius_m,"basalt_variant":body.basalt_variant,"radial_catchment":body.get_meta("radial_catchment",-1),"elevation_band":body.get_meta("elevation_band",-1),"lava_clearance_m":body.get_meta("lava_clearance_m",0.0),"seat_normal_y":body.get_meta("seat_normal_y",0.0)})
	if _radial_launch() and world.regional_profile is CalderaRadialRegion:aim=PI
	if world.regional_profile!=null and world.regional_profile.has_method("highland_survey_snapshot"):aim=-PI*.5
	if world.regional_profile is IrishMappedTerrain:aim=IrishMappedTerrain.LAUNCH_AIM
	camera.far=8000.0 if _radial_launch() else (4500.0 if world.regional_profile and biome==1 else 650.0)
	if IrishRegionalHorizon.active(world.regional_profile):camera.far=IrishRegionalHorizon.far_plane(world.regional_profile)
	if world.regional_profile is DolomiteStrataTerrain or world.regional_profile is DolomiteSurveyTerrain:camera.far=DolomiteVisuals.far_plane(world.regional_profile)
	if world.regional_profile is DolomiteSurveyTerrain:event("dolomite_survey_source",world.regional_profile.survey_snapshot())
	if world.regional_profile!=null and world.regional_profile.has_method("highland_survey_snapshot"):
		var bounds:Rect2=world.regional_profile.call("surveyed_apron_bounds")
		camera.far=bounds.size.length()+200.
		if is_instance_valid(world.highland_survey_exterior):camera.far=15000.
		event("highland_survey_source",world.regional_profile.call("highland_survey_snapshot"))
	if is_instance_valid(aim_slider):
		aim=wrapf(aim,-PI,PI)
		aim_slider.set_block_signals(true)
		aim_slider.min_value=0.0 if _radial_launch() else DingleCrest.slider_min(dingle_crest_active,-180.)
		aim_slider.max_value=360.0 if _radial_launch() else DingleCrest.slider_max(dingle_crest_active,180.)
		aim_slider.set_value_no_signal(fposmod(rad_to_deg(aim)+90.0,360.0) if _radial_launch() else clampf(rad_to_deg(control_aim()),aim_slider.min_value,aim_slider.max_value))
		aim_slider.set_block_signals(false)
	terrain_fx=TireTerrainFX.new()
	world.add_child(terrain_fx)
	terrain_fx.initialize(WebProfile.compatibility() or not quality)
	# Exact C owns its own source-bound placement after ground-ring layout.
	# Do not create legacy CareerTargets/CareerWildlifeSites first.
	if next_gen_career and not actual_dingle_selected:
		var light_count:=world.regional_cartons.size() if world.regional_profile is IrishMappedTerrain else CareerTargets.build(world)
		event("career_light_targets",{"stage":biome,"count":light_count,"mass_kg":.18})
		if world.regional_profile is IrishMappedTerrain:
			event("career_wildlife_sites",{"count":world.wildlife.size(),"mapped_grass_seats":true,"authored_gameplay":true})
		else:event("career_wildlife_sites",CareerWildlifeSites.build(world))
		for animal in world.wildlife:animal.set_career_physical_scale()
	if world.regional_profile and biome in [0,1] and not actual_dingle_selected and not world.regional_profile.has_method("highland_survey_snapshot") and not "--no-upland-ecology" in OS.get_cmdline_user_args():
		var landscape:RegionalUplandLandscape=IrishMappedHabitat.new() if world.regional_profile is IrishMappedTerrain else RegionalUplandLandscape.new()
		world.add_child(landscape)
		if landscape.configure(world,quality):
			world.regional_upland_landscape=landscape
			event("regional_upland_layout",landscape.snapshot())
		else:landscape.queue_free()
	if world.regional_profile is DolomiteSurveyTerrain and DolomiteSurveyArt.allowed():
		var sites:=DolomiteSurveyHabitat.add_survey_sites(world)
		var habitat:=DolomiteSurveyHabitat.new();habitat.surveyed_targets=sites
		world.add_child(habitat)
		if habitat.configure(world,quality):
			world.regional_upland_landscape=habitat
			event("dolomite_survey_habitat",habitat.snapshot())
		else:habitat.queue_free()
	elif world.regional_profile is DolomiteRadialTerrain and (world.regional_profile is DolomiteStrataTerrain or "--dolomite-alpine-art" in OS.get_cmdline_user_args() or WorldPreviewProfile.enabled("--dolomite-strata")):
		var alpine:=DolomiteAlpineLandscape.new()
		world.add_child(alpine)
		if alpine.configure(world,quality):
			world.regional_upland_landscape=alpine
			event("dolomite_alpine_layout",alpine.snapshot())
		else:alpine.queue_free()
	if biome==2:
		# Observational startup proof of the actual resolved stage (including
		# failed source/fallback). No gameplay or progression state changed.
		var profile_name:="surveyed" if world.regional_profile is DolomiteSurveyTerrain else ("authored_strata" if world.regional_profile is DolomiteStrataTerrain else ("authored_radial" if world.regional_profile is DolomiteRadialTerrain else "compact"))
		var material_flags:Dictionary={}
		var mat:ShaderMaterial=world.ground_material
		if mat!=null and mat.shader!=null:
			for state in mat.shader.get_shader_uniform_list():
				var flag:=str(state.name)
				if flag.begins_with("survey_") or flag in ["alpine_art","strata_art"]:
					var value:Variant=mat.get_shader_parameter(flag)
					if value is bool:material_flags[flag]=value
		var resolved:Dictionary={"actual_profile":profile_name,"named_opt_in":WorldPreviewProfile.dolomite_geographic_named(),"requested_flags":WorldPreviewProfile.dolomite_geographic_selected(),"fallback_reason":world.dolomite_survey_fallback_status,"actual_material":mat.shader.resource_path if mat!=null and mat.shader!=null else "","material_flags":material_flags,"camera_far_m":camera.far,"terrain_stream":world.regional_stream.snapshot() if is_instance_valid(world.regional_stream) else {}}
		event("dolomite_profile_selected",resolved)
		print("DOLOMITE PROFILE ACTIVE ",JSON.stringify(resolved))
	if world.defer_meadow_art:
		var prototype:=IrishMeadowArt.new()
		world.add_child(prototype)
		var ref:=Vector3(world.START,world.height(world.START,0),0)
		if prototype.build_baked(world,meadow_resource,meadow_profile,ref):
			world.irish_meadow=prototype
			event("meadow_bake_loaded",{"profile":meadow_profile,"backend":meadow_resource.layout_backend,"count":meadow_resource.count,"cells":meadow_resource.regional_cell_count if meadow_resource.regional_mode() else meadow_resource.cells.size(),"regional_template":meadow_resource.regional_mode(),"digest":meadow_resource.placement_digest()})
		else:
			world.remove_child(prototype);prototype.queue_free()
			world.irish_meadow=IrishMeadowArt.new()
			world.add_child(world.irish_meadow)
			if radial_meadow:world.irish_meadow.build(world,quality,WebProfile.compatibility(),Rect2(Vector2(-26,-52),Vector2(185,104)))
			else:world.irish_meadow.build(world,quality,WebProfile.compatibility())
			event("meadow_bake_fallback",{"profile":meadow_profile,"reason":"incompatible resource"})
	if world.regional_profile is CalderaRadialRegion and not OS.get_cmdline_user_args().has("--no-caldera-biome"):
		var scatter:=CalderaBiomeScatter.new()
		world.add_child(scatter)
		if scatter.configure(world,quality):world.caldera_biome_scatter=scatter
		else:scatter.queue_free()
	foley.reset_wildlife_calls()
	campaign_powerups.start_stage(self)
	challenges.build(self)
	if IrishDingleTargetLayout.active(world):
		var dingle_rings:Array[Vector3]=[]
		dingle_rings.append_array(challenges.ground_centers)
		event("irish_actual_dingle_targets",IrishDingleTargetLayout.build(world,dingle_rings))
	if next_gen_career and biome==0 and not exploration_mode and career.mode==CareerRuntimeProfile.Progress.Mode.CAREER and world.regional_profile is IrishRegionalTerrain and not world.regional_profile is IrishMappedTerrain and ExperimentalFeatures.runtime_requested(&"irish_starter_playfield") and ExperimentalFeatures.unavailable_reason(&"irish_starter_playfield").is_empty():
		var protected_rings:Array[Vector3]=[]
		protected_rings.append_array(challenges.ground_centers);protected_rings.append_array(challenges.air_centers)
		event("irish_starter_playfield",IrishStarterPlayfield.build(world,protected_rings))
	if IrishWildlifePockets.active(world):
		var wildlife_rings:Array[Vector3]=[]
		wildlife_rings.append_array(challenges.ground_centers);wildlife_rings.append_array(challenges.air_centers)
		event("irish_wildlife_pockets",IrishWildlifePockets.build(world,wildlife_rings))
	shots=MAX_SHOTS
	stage_score=0
	impact_count=0
	if not _tire_available(tire_index): tire_index=0
	prepare()
	# Optional mature source woodland registers after every original world,
	# target and initial tire body; before this synchronous load returns
	# READY input to the player. Original physical source/IDs untouched.
	if is_instance_valid(world.regional_upland_landscape) and world.regional_upland_landscape is RegionalUplandLandscape and ExperimentalFeatures.runtime_requested(&"irish_physical_woodland_corridors"):
		var corridor:=IrishPhysicalWoodlandCorridors.new();corridor.name="IrishPhysicalWoodlandCorridors";world.add_child(corridor)
		if corridor.configure(world,world.regional_upland_landscape,tire.global_position):
			event("irish_physical_woodland_corridors",corridor.snapshot())
		else:world.remove_child(corridor);corridor.free()
	event("stage_loaded",{"biome":biome,"name":"KILAUEA / 2018 SURVEY" if world.regional_profile is KilaueaSurveyRegion else MountainWorld.BIOMES[biome].name,"targets":world.target_count,"birds":world.birds.size(),"grazers":world.wildlife.size()})
	if world.regional_profile is KilaueaSurveyRegion:event("kilauea_survey",world.regional_profile.survey_snapshot())
	if is_instance_valid(world.caldera_rock_landscape) and is_instance_valid(world.caldera_rock_landscape.distributed):event("caldera_geology_layout",world.caldera_rock_landscape.distributed.snapshot())

func _enter_true_scale_swiss()->void:
	if everest_handoff_pending:return
	everest_handoff_pending=true
	_cancel_auto_return("Swiss Alps handoff")
	career.start_stage()
	get_tree().set_meta(SWISS_IN_RUNTIME,career)
	fixed_space_cinematic_gate.close_space()
	Engine.time_scale=1.0
	get_tree().call_deferred("change_scene_to_file",SWISS_SCALE_STAGE)

func _enter_true_scale_everest()->void:
	if everest_handoff_pending:return
	everest_handoff_pending=true
	_cancel_auto_return("Everest handoff")
	career.start_stage()
	# One authoritative RefCounted runtime moves between scenes. No file
	# copying, no re-award, no resetting mode or selected tire at transition.
	get_tree().set_meta(EVEREST_IN_RUNTIME,career)
	fixed_space_cinematic_gate.close_space()
	Engine.time_scale=1.0
	get_tree().call_deferred("change_scene_to_file",TRUE_SCALE_STAGE)

func _remove_tire() -> void:
	if is_instance_valid(tire):
		remove_child(tire)
		tire.queue_free()
		tire=null

func prepare() -> void:
	if carton_solver_queue!=null:carton_solver_queue.clear()
	fixed_camera_presentation.reset_pose()
	fixed_space_cinematic_gate.restore(true)
	auto_return_remaining=-1.0
	auto_return_elapsed=0.0
	if is_instance_valid(world) and is_instance_valid(world.scenery):
		world.scenery.freeze_motion(false)
		world.scenery.begin_attempt()
	campaign_powerups.prepare(self)
	challenges.prepare()
	_remove_tire()
	state="READY"
	_park_light_cartons(true)
	run_failed=false
	newly_unlocked=""
	run_stars=0
	powers.reset(self)
	paused=false
	wildlife_orbit.reset()
	impact_cinematic.reset()
	cinematic_clock_usec=0
	cinematic_factor=1.0
	last_wildlife_momentum.clear()
	last_career_prop_impact.clear()
	slow_time=0.0
	Engine.time_scale=1.0
	time=0.0
	distance=0.0
	combo=0
	last_hit=-99.0
	run_rest.reset()
	valley_seen=false
	heat_warning=false
	heat=0.0
	if is_instance_valid(world.caldera_vfx):world.caldera_vfx.reset_contact()
	in_water=false
	active_water_site=-1
	visited_water_sites.clear()
	water_skips=0
	splash_awarded=false
	water_entries=0
	top_speed=0.0
	last_impulse=0.0
	last_force_kn=0.0
	last_impact_speed=0.0
	last_impact_kind="—"
	fixed_hit_count=0
	aerial_hits=0
	fixed_hit_clock=-10.0
	impact_clock=0.0
	total_path=0.0
	airborne=0.0
	jumps=0
	airborne_armed=true
	surface_name=""
	dust_cooldown=0.0
	tick=0
	world.trail.reset_run()
	if is_instance_valid(terrain_fx):terrain_fx.reset_run()
	replay_samples.clear()
	replay_end={}
	replaying=false
	var spec: Dictionary=base_tire_spec()
	tire=TireDeformableBody.new()
	tire.deformation.configure(spec,tire_index)
	tire.deformation.deterministic_manifold_order=ExperimentalFeatures.runtime_requested(&"irish_deterministic_tire_deformation_review") and ExperimentalFeatures.unavailable_reason(&"irish_deterministic_tire_deformation_review").is_empty() and _fixed_space_cinematic_gate_enabled()
	tire.name="RollingTire"
	tire.carton_solver_queue_enabled=_carton_solver_queue_enabled()
	tire.freeze=true
	tire.mass=spec.mass
	if next_gen_career:
		tire.inertia=career.fitted_inertia(spec)
		var bracket:=CareerLaunch.speed_range(spec)
		power_slider.min_value=bracket.x
		power_slider.max_value=bracket.y
		speed=clampf(speed,bracket.x,bracket.y)
		power_slider.set_value_no_signal(speed)
	tire.linear_damp=0.035
	tire.angular_damp=0.035
	if next_gen_career or tire_index>=TireSpec.Type.ICE:
		tire.linear_damp=spec.linear_damp
		tire.angular_damp=spec.angular_damp
	# The audited C tire coefficients are authored absolute values, not an
	# additional project-wide .1 resistance. Never modify global physics.
	if IrishDingleTargetLayout.source_world(world) and next_gen_career and not exploration_mode and career!=null and int(career.mode)==CareerProgress.Mode.CAREER and ExperimentalFeatures.runtime_requested(&"irish_actual_dingle_tire_damping_review") and ExperimentalFeatures.unavailable_reason(&"irish_actual_dingle_tire_damping_review").is_empty():
		tire.linear_damp_mode=RigidBody3D.DAMP_MODE_REPLACE
		tire.angular_damp_mode=RigidBody3D.DAMP_MODE_REPLACE
		event("irish_dingle_tire_damping",{"linear_mode":int(tire.linear_damp_mode),"angular_mode":int(tire.angular_damp_mode),"authored_linear":tire.linear_damp,"authored_angular":tire.angular_damp,"project_linear":ProjectSettings.get_setting("physics/3d/default_linear_damp"),"project_angular":ProjectSettings.get_setting("physics/3d/default_angular_damp")})
	tire.continuous_cd=true
	tire.contact_monitor=true
	tire.max_contacts_reported=24
	tire.collision_layer=4
	tire.collision_mask=1|2|8
	var pm:=PhysicsMaterial.new()
	pm.friction=spec.friction
	pm.bounce=spec.bounce
	tire.physics_material_override=pm
	var shape:=CollisionShape3D.new()
	var cylinder:=CylinderShape3D.new()
	cylinder.radius=spec.radius
	cylinder.height=spec.width
	shape.shape=cylinder
	shape.rotation.x=PI/2
	tire.add_child(shape)
	tire_visual=MeshInstance3D.new()
	if next_gen_career:
		tire_visual.mesh=CareerRuntimeProfile.Art.build(spec,128 if WebProfile.compatibility() else (320 if not quality else 640))
		rubber=CareerRuntimeProfile.livery_material(spec,career.livery_for())
	else:
		tire_visual.mesh=TireMesh.build_hero_carcass(spec.radius,spec.width,spec.tread)
		rubber=ShaderMaterial.new()
		rubber.shader=preload("res://shaders/rubber.gdshader")
		for key in ["radius","width","tread"]: rubber.set_shader_parameter(key,spec[key])
		rubber.set_shader_parameter("carcass",true)
		rubber.set_shader_parameter("contact_deformation",true)
		rubber.set_shader_parameter("tire_style",maxi(0,tire_index-4))
		rubber.set_shader_parameter("style_color",Color(TireSpec.ACCENTS[tire_index]))
	tire_visual.extra_cull_margin=spec.radius*0.4
	tire_finish.configure(rubber,spec)
	tire_visual.material_override=rubber
	tire.add_child(tire_visual)
	var launch_xz:=exploration_origin if exploration_mode and exploration_origin.is_finite() else DingleCrest.origin(dingle_crest_active,Vector2(MountainWorld.START,0))
	world.sync_region(Vector3(launch_xz.x,world.height(launch_xz.x,launch_xz.y),launch_xz.y))
	var spawn_y:float=FreeExplorePlacement.seat_y(world,launch_xz,spec,aim) if exploration_mode and exploration_origin.is_finite() else (CareerLaunch.seated_y(world,launch_xz.x,launch_xz.y,spec,aim) if next_gen_career else world.height(launch_xz.x,launch_xz.y)+spec.radius+0.12)
	if exploration_mode and exploration_origin.is_finite():spawn_y=maxf(spawn_y,exploration_seat.y)
	tire.position=Vector3(launch_xz.x,spawn_y,launch_xz.y)
	tire.rotation.y=-aim
	add_child(tire)
	if next_gen_career:career.install_ready_fitting(tire,tire_visual,spec,world.surface_kind(tire.position.x,tire.position.z))
	tire.body_entered.connect(_tire_contact)
	if special_effect_type()==TireSpec.Type.FLAMING:
		var light:=OmniLight3D.new()
		light.light_color=Color("#ff7d39")
		light.light_energy=0.5
		light.omni_range=2.2
		light.shadow_enabled=false
		tire.add_child(light)
	last_x=tire.position.x
	last_position=tire.position
	camera.initialized=false
	camera.career_scale_framing=next_gen_career
	if next_gen_career:
		camera.subject_radius=spec.radius
		camera.near=clampf(float(spec.radius)*.13,.027,.12)
	camera.shot=DescentCamera.Shot.LAUNCH
	camera.reset_transient()
	camera.last_forward=Vector3(cos(aim),0,sin(aim))
	camera.update_camera(0.016,tire.position,Vector3.ZERO,false,world)
	if _fixed_camera_presentation_enabled():
		if not is_instance_valid(fixed_camera_presentation.proxy) and is_instance_valid(lens_fx):lens_fx.clear()
		fixed_camera_presentation.prime_ready(camera,world.exposure,trace.path,trace.session_index)
	event_label.text="LINE UP YOUR SHOT"
	if next_gen_career and biome==0 and not exploration_mode and career.mode==CareerRuntimeProfile.Progress.Mode.CAREER and world.regional_profile is IrishRegionalTerrain and not world.regional_profile is IrishMappedTerrain and ExperimentalFeatures.runtime_requested(&"irish_starter_playfield") and ExperimentalFeatures.unavailable_reason(&"irish_starter_playfield").is_empty():
		for target in world.regional_cartons:
			if is_instance_valid(target) and not target.broken and target.has_meta("irish_starter_group"):
				event_label.text="CHOOSE YOUR LINE  •  HIT TARGETS";break
	if IrishDingleTargetLayout.active(world) and world.regional_cartons.size()>0:event_label.text="CHOOSE YOUR LINE  •  HIT TARGETS"
	_draw_aim()
	_update_hud()

func control_aim()->float:
	return DingleCrest.relative_yaw(aim,dingle_crest_active)

func _radial_launch()->bool:
	return is_instance_valid(world) and world.regional_profile!=null and world.regional_profile.radial_launch

func _draw_aim() -> void:
	if not is_instance_valid(tire) or not is_instance_valid(aim_preview): return
	aim_preview.visible=state=="READY"
	if not aim_preview.visible: return
	var mesh:=ImmediateMesh.new()
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=Color("#ffd36a")
	mesh.surface_begin(Mesh.PRIMITIVE_LINES,mat)
	var p:=tire.position
	var length:=clampf(speed*0.65,3.0,11.0)
	for i in 8:
		for d in [float(i)*length/8.0,(float(i)+0.48)*length/8.0]:
			var x: float=p.x+cos(aim)*d
			var z: float=p.z+sin(aim)*d
			mesh.surface_add_vertex(Vector3(x,world.height(x,z)+0.07,z))
	mesh.surface_end()
	aim_preview.mesh=mesh

func special_effect_type() -> int:
	# Legacy scene still uses its original type. New physical classes must
	# never inherit a fictional power from their numerical catalog index.
	return career.variant_type(state=="READY") if next_gen_career else tire_index

func rebuild_scaled_career_tire(spec:Dictionary)->void:
	tire.inertia=career.fitted_inertia(spec)
	tire_visual.mesh=CareerRuntimeProfile.Art.build(spec,128 if WebProfile.compatibility() else (320 if not quality else 640))
	rubber=CareerRuntimeProfile.livery_material(spec,career.livery_for())
	tire_finish.configure(rubber,spec)
	tire_visual.material_override=rubber
	career.mount_fitting_visual(tire_visual,spec)
	camera.subject_radius=spec.radius
	camera.near=clampf(float(spec.radius)*.13,.027,.12)

func base_tire_spec() -> Dictionary:
	return career.spec() if next_gen_career else TireSpec.SPECS[tire_index]

func effective_spec() -> Dictionary:
	return campaign_powerups.effective_spec(base_tire_spec())

func launch() -> void:
	if state!="READY" or shots<=0 or (exploration_mode and is_instance_valid(exploration_panel) and exploration_panel.visible): return
	if exploration_mode and exploration_origin.is_finite():
		var reason:=FreeExplorePlacement.release_safe(self,world,exploration_origin,base_tire_spec(),aim)
		if not reason.is_empty():event_label.text=reason;return
	if next_gen_career:
		if not career.begin(biome):return
		var fit_spec:=career.spec()
		if not career.install_ready_fitting(tire,tire_visual,fit_spec,world.surface_kind(tire.position.x,tire.position.z)):
			career.cancel();event_label.text="INVALID FITTING LOADOUT";return
		event("career_mechanical_fitting_launch",{"fitting_id":career.resolved_fitting_id(),"recordless":career.fitting_recordless(),"mass_kg":tire.mass,"inertia":LabTrace.vec(tire.inertia),"bounce":tire.physics_material_override.bounce,"friction":tire.physics_material_override.friction})
	garage_route_hint=-1
	run_id+=1
	shots-=1
	state="RUNNING"
	automatic_cinematics_used=0
	first_career_contact_used=false
	if exploration_mode:exploration_run_origin=Vector2(tire.position.x,tire.position.z)
	_park_light_cartons(false)
	aim_preview.hide()
	if next_gen_career:
		career_hits.begin_launch()
		# Snapshot is now live. Passive variants are counted as powered
		# launches for the clean-roll mission, but never consume a timed stock.
		powers.reset(self)
		campaign_powerups.lock_career_loadout(self)
		event("career_launch_loadout",{"stock":campaign_powerups.stock.duplicate(),"variant":special_effect_type(),"consumable":career.active_power(),"tire_mass_kg":tire.mass,"stage_hit_count":career_hits.hits.size(),"stage_score":stage_score,"volley":career_hits.volleys})
		variant_armed()
	campaign_powerups.before_launch(self)
	tire.freeze=false
	var spec: Dictionary=effective_spec()
	if next_gen_career:
		var bracket:=CareerLaunch.speed_range(spec)
		speed=clampf(speed,bracket.x,bracket.y)
	var direction:=Vector3(cos(aim),0,sin(aim))
	direction=direction.slide(world.normal_at(tire.position.x,tire.position.z)).normalized()
	tire.linear_velocity=direction*speed
	tire.angular_velocity=tire.global_basis.z*(-CareerLaunch.launch_spin(speed,spec.radius) if next_gen_career else -speed/spec.radius)
	event("launch",{"stage":biome,"tire":spec.name,"shots_left":shots,"speed":speed,"aim":aim})
	if dingle_crest_active:event("irish_dingle_crest_launch",DingleCrest.snapshot(world.regional_profile,true,control_aim()))
	if next_gen_career:
		var energy:=CareerLaunch.motion_energy(tire.mass,tire.inertia,tire.linear_velocity,tire.global_basis.inverse()*tire.angular_velocity)
		energy.tire_id=career.selected_id
		energy.apparatus=CareerLaunch.apparatus(spec)
		event("career_launch_energy",energy)
	event_label.text="DESCENT IN PROGRESS"
	campaign_powerups.on_launch(self,direction,spec)
	challenges.on_launch(self)
	_update_hud()

func variant_armed()->void:
	if not next_gen_career:return
	var effect:=special_effect_type()
	if effect<0:return
	campaign_powerups.used_stage+=1
	event("career_variant_armed",{"variant":effect,"stage_uses":campaign_powerups.used_stage})

func _tire_contact(body: Node) -> void:
	if state!="RUNNING" or paused: return
	if is_instance_valid(campaign_powerups.ghost_passed) and body==campaign_powerups.ghost_passed:return
	event("contact",{"body":str(body.name),"speed":tire.linear_velocity.length(),"position":LabTrace.vec(tire.global_position)})
	if body==world.surface and special_effect_type()==TireSpec.Type.SPRING: powers.ground_contact.call_deferred(self)
	challenges.ramp_contact(self,body)
	if is_instance_valid(world.farm_props) and body.is_in_group("farm_breakable"):
		var farm_incoming:=pre_contact_dir*pre_contact_speed
		var farm_impulse:Vector3=tire.mass*(farm_incoming-tire.linear_velocity)
		_farm_environment_impact.call_deferred(body,farm_incoming,farm_impulse,tire.global_position)
	var fixed_contact:=body.is_in_group("terrain_obstacle") or body.is_in_group("field_wall") or body.is_in_group("farm_structure")
	if next_gen_career and (fixed_contact or body.is_in_group("farm_breakable")):
		var hit_incoming:Vector3=pre_contact_dir*pre_contact_speed
		var hit_impulse:float=tire.mass*(hit_incoming-tire.linear_velocity).length()
		if hit_incoming.length()>=1.2 and hit_impulse/tire.mass>=.25:
			if _career_hit("rigid:"+str(body.name),"RIGID SCENERY",hit_incoming.length(),hit_impulse,"solver_delta"):
				_bonus(45,"SCENERY IMPACT")
	if fixed_contact and time-fixed_hit_clock>0.35:
		fixed_hit_clock=time
		fixed_hit_count+=1
		var incoming: Vector3=pre_contact_dir*pre_contact_speed
		var impulse: float=tire.mass*(incoming-tire.linear_velocity).length()
		var impact_name:="TIMBER STRUCTURE DEFLECTION" if body.is_in_group("farm_structure") else ("STONE WALL DEFLECTION" if body.is_in_group("field_wall") else "BOULDER DEFLECTION")
		_record_impact(impact_name,incoming.length(),impulse,body.global_position)
		event("terrain_deflection",{"body":str(body.name),"speed":pre_contact_speed,"delta_v":LabTrace.vec(tire.linear_velocity-incoming),"position":LabTrace.vec(tire.global_position)})
		challenges.ricochet(self,body,incoming,tire.linear_velocity)
		if pre_contact_speed>7.5:
			_highlight(body.global_position,pre_contact_speed,body)
			_dust_cloud.call_deferred(tire.position,true)
			foley.impact.call_deferred(tire.position,2,pre_contact_speed)
	if body.is_in_group("inert_wildlife"):
		event("wildlife_inert_contact",{"body":str(body.name),"target":str(body.get_meta("wildlife_target_id","")),"position":LabTrace.vec(tire.global_position),"incoming_speed":pre_contact_speed,"tire_speed":tire.linear_velocity.length(),"animal_mass":body.mass if body is RigidBody3D else 0.0,"score":stage_score})
		return
	if body is DescentTarget:
		var v:=tire.linear_velocity
		# Use speed immediately before contact; the static collider may already have slowed the tire.
		var power:=maxf(v.length(),pre_contact_speed)
		var heading_dir:=pre_contact_dir if v.length()<2.0 else v.normalized()
		# A scored wildlife proxy is temporarily static until its joint bodies
		# are spawned. Use the actual incoming—not already rebounded—velocity
		# for the coupled impulse; retain the ordinary prop behavior.
		if body.kind>=3 and pre_contact_speed>=1.2:
			_break_target.call_deferred(body,pre_contact_dir*pre_contact_speed,true,tire.global_position)
		else:
			_break_target.call_deferred(body,heading_dir*power,true)

func _record_wildlife_down(target:DescentTarget)->void:
	if is_instance_valid(target) and is_instance_valid(target.inert_body):
		event("wildlife_downed",{"target":target.target_id,"mass_kg":target.inert_body.mass,"physical_shapes":target.inert_body.get_child_count(),"position":LabTrace.vec(target.inert_body.global_position),"collision_layer":target.inert_body.collision_layer,"score_already_awarded":not next_gen_career or career_hits.hits.has(target.target_id)})

func _farm_environment_impact(body:Node,incoming:Vector3,impulse:Vector3,contact:Vector3)->void:
	if state!="RUNNING" or not is_instance_valid(body) or not is_instance_valid(world.farm_props):return
	var released:=world.farm_props.release(body,incoming,impulse,tire.mass,contact)
	if released.is_empty():return
	for chunk in released.chunks:
		chunk.body_entered.connect(_fragment_contact.bind(chunk))
	event_label.text="DRY-STONE COLLAPSE" if released.material=="dry_stone" else "TIMBER RAIL BREAK"
	var data:=released.duplicate()
	data.erase("chunks")
	event("farm_debris_release",data)
	foley.impact(contact,2 if released.material=="dry_stone" else 0,incoming.length())
	_dust_cloud(contact,true)
	_highlight(contact,incoming.length(),body)
	impact_cinematic.attach_fragments(contact,released.chunks)


var pre_contact_speed:=0.0
var pre_contact_dir:=Vector3.RIGHT
var pre_contact_spin:=Vector3.ZERO

func _break_target(target: DescentTarget,velocity: Vector3,direct: bool,contact_point: Vector3=Vector3.INF,source_mass:float=0.0,source_actor:RigidBody3D=null,fragment_momentum:float=0.0,light_hit:Dictionary={}) -> void:
	if state!="RUNNING" or not is_instance_valid(target) or target.broken: return
	if is_instance_valid(target.moving_body):return # real solver callback only
	if is_instance_valid(target.light_body) and light_hit.is_empty():return # real solver only
	if velocity.length()<1.2 and light_hit.is_empty(): return
	if source_mass>0.0 and not is_instance_valid(source_actor):return
	var career_body:RigidBody3D=tire if direct else source_actor
	var awarded:=not next_gen_career
	var animal_solution:Dictionary={}
	var animal_contact:Dictionary={}
	var animal_witness:Dictionary={}
	if target.kind>=3 and is_instance_valid(career_body):
		if career_body is TireDeformableBody:animal_witness=career_body.wildlife_contact_witness(target)
		var incoming:Vector3=velocity
		if not animal_witness.is_empty() and animal_witness.incoming.is_finite() and animal_witness.incoming.length()>=1.2:incoming=animal_witness.incoming
		var animal_before:Vector3=target.gait_velocity
		animal_contact=WildlifeMomentum.contact(contact_point if contact_point.is_finite() else career_body.global_position,target,incoming-animal_before)
		# True solver normal/point where available. A near-zero or separating
		# normal cannot supply an artificial launch; retain explicit fallback
		# only when the callback witness is unavailable.
		if not animal_witness.is_empty() and animal_witness.normal.is_finite() and (incoming-animal_before).dot(animal_witness.normal)>.05:
			animal_contact={"normal":animal_witness.normal.normalized(),"point":animal_witness.contact,"evidence":"solver_manifold"}
			velocity=incoming
		else:animal_contact["evidence"]="scored_proxy_geometry"
		animal_solution=WildlifeMomentum.solve(career_body.mass,target.physical_animal_mass(),incoming,animal_before,animal_contact.normal,.38)
	if not light_hit.is_empty():
		awarded=_career_hit(target.target_id,"BROKEN TARGET",light_hit.relative_speed,light_hit.impulse_ns,light_hit.evidence_type)
		# A previously scored target may still fracture under genuine later
		# solver evidence. Invalid new evidence cannot trigger this branch.
		if not awarded and not career_hits.hits.has(target.target_id):return
	elif next_gen_career and (direct or source_mass>0.0) and is_instance_valid(tire):
		var incoming_speed:=maxf(pre_contact_speed,velocity.length()) if direct else velocity.length()
		var incoming_mass:=tire.mass if direct else source_mass
		var momentum:=incoming_mass*incoming_speed
		var energy:=0.5*incoming_mass*incoming_speed*incoming_speed
		# Design yield thresholds, not a validated material fracture model.
		# Light impacts do not launch huge debris or award destruction points.
		var minimum_j:float=[6.0,12.0,24.0,15.0,7.0,4.0,4.0][mini(target.kind,6)]
		var minimum_e:float=[14.0,30.0,60.0,35.0,16.0,8.0,8.0][mini(target.kind,6)]
		if target.prop_mass>0.0:
			minimum_j=clampf(sqrt(target.prop_mass)*2.1,2.0,70.0)
			minimum_e=clampf(target.prop_mass*.80,5.0,230.0)
		if target.kind>=3:
			# Weak taps visibly startle large stock; real lighter mammals
			# yield to smaller tires without inventing their mass.
			minimum_j=maxf(float([15.0,1.2,8.0,6.0,4.5,2.1][target.kind-3]),target.physical_animal_mass()*.28)
			minimum_e=[35.0,2.0,16.0,12.0,9.0,3.8][target.kind-3]
		if target.career_light_mass>0.0:
			minimum_j=target.career_light_mass*.65
			minimum_e=target.career_light_mass*2.2
		# A stud may lower only a brittle plank crate's design yield threshold,
		# and only with real recent tread manifold evidence of normal work.
		# No wildlife, boulder, generic metal, barrel, chain fragment or light
		# carton multiplier. The measured momentum/energy budget is unchanged.
		if direct and target.kind==0 and target.prop_catalog_id.is_empty() and not is_instance_valid(target.light_body) and energy<minimum_e and momentum>=minimum_j and career.resolved_fitting_id()=="ice_studs":
			var evidence:=tire.fitting_tread_evidence(target)
			var lowered:=career.brittle_fitting_yield(minimum_e,energy,evidence,"brittle_wood",momentum>=minimum_j)
			if lowered<minimum_e:
				event("fitting_stud_brittle_yield",{"target":target.target_id,"material":"brittle_wood","normal_work_j":evidence.normal_work_j,"normal_impulse_ns":evidence.impulse_ns,"original_yield_j":minimum_e,"yield_j":lowered,"tread_contact":true})
				minimum_e=lowered
		var threshold_momentum:=momentum
		if target.kind>=3 and not animal_solution.is_empty():threshold_momentum=animal_solution.impulse.length()
		if threshold_momentum<minimum_j or energy<minimum_e:
			event("career_target_resisted",{"target":target.target_id,"momentum_ns":momentum,"energy_j":energy,"minimum_j":minimum_j,"minimum_e":minimum_e,"transferred_j":threshold_momentum})
			# A solid object hit still counts even when a small tire lacks
			# sufficient kinetic energy to break it. Same target only once.
			if _career_hit(target.target_id,"RESISTED TARGET",incoming_speed,momentum,"approach_momentum"):
				_bonus(25+mini(45,roundi(momentum*6.0)),"SOLID IMPACT")
				if target.kind>=3:
					var actual_delta:float=incoming_mass*(velocity-career_body.linear_velocity).length() if is_instance_valid(career_body) else 0.0
					target.startle_from_contact(velocity,actual_delta)
					var cue:=foley.wildlife_impact(target.global_position,target.kind,incoming_speed)
					event("wildlife_startle",{"target":target.target_id,"species":DescentTarget.ANIMAL_MODELS[target.kind-3],"estimated_contact_delta_ns":actual_delta,"cue":cue,"animated_avoidance":true,"visual_only":true})
				if direct:_highlight(contact_point if contact_point.is_finite() else target.global_position,incoming_speed,target)
			return
		awarded=_career_hit(target.target_id,"BROKEN TARGET",incoming_speed,momentum,"approach_momentum")
	elif next_gen_career and fragment_momentum>0.0:
		awarded=_career_hit(target.target_id,"CHAIN TARGET",velocity.length(),fragment_momentum,"approach_momentum")
	target.broken=true
	target.hide()
	target.collision_layer=0
	target.collision_mask=0
	var hit:Vector3=target.light_body.global_position if is_instance_valid(target.light_body) else target.global_position
	if awarded:
		combo=combo+1 if time-last_hit<=2.0 else 1
		last_hit=time
		var multiplier: float=MULTIPLIERS[mini(combo-1,4)]
		var points:=int(DescentTarget.POINTS[target.kind]*multiplier)
		if not direct: points+=100
		stage_score+=points
		campaign_score+=points
		impact_count+=1
		event_label.text="%s  +%d     ×%.1f%s" % [target.display_name(),points,multiplier,"  CHAIN!" if not direct else ""]
		event("score",{"target":target.target_id,"target_type":target.display_name(),"base":DescentTarget.POINTS[target.kind],"points":points,"combo":combo,"multiplier":multiplier,"direct":direct,"score":stage_score,"position":LabTrace.vec(hit)})
		challenges.target_hit(self,target,direct)
	else:
		# No second target, base, combo or ricochet points; keep every
		# physical destruction, debris, ragdoll and tire response below.
		event_label.text="%s  •  ALREADY COUNTED"%target.display_name() if career_hits.hits.has(target.target_id) else target.display_name()
		event("career_target_fracture_no_score",{"target":target.target_id,"prior_hit":career_hits.hits.has(target.target_id),"physical_fracture":true,"direct":direct,"points":0,"score":stage_score,"position":LabTrace.vec(hit)})
	if not light_hit.is_empty():
		_release_light_carton(target,light_hit,direct,awarded)
		return
	# Apply real incoming-mass limits regardless of earned equip. Powered
	# effects are additional mechanics, not permission to bypass the finite
	# translational collision budget. Companion tires also keep their own
	# impulse; legacy fragment-chain behavior remains separate.
	var finite_prop:bool=next_gen_career and is_instance_valid(career_body) and target.kind<3
	var initial_mass:float=career_body.mass if finite_prop else 0.0
	if target.kind<3 and direct and is_instance_valid(tire) and not finite_prop:
		# Destructible targets yield rather than behaving like an unbreakable wall.
		var before: Vector3=pre_contact_dir*pre_contact_speed
		tire.linear_velocity=velocity*0.76
		var impulse: float=tire.mass*(before-tire.linear_velocity).length()
		_record_impact(DescentTarget.KINDS[target.kind],maxf(pre_contact_speed,velocity.length()),impulse,hit)
		var chaos: float=MountainWorld.BIOMES[biome].chaos
		var spin: Vector3=tire.global_basis.z*(-tire.linear_velocity.length()/effective_spec().radius)
		tire.angular_velocity=tire.angular_velocity.lerp(spin,1.0-chaos)+Vector3(0.3,1.0,0.0)*chaos*velocity.length()*0.32
		_highlight(hit,velocity.length(),target)
	if target.kind>=3:
		# Replace the infinite-mass proxy collision with the finite-mass coupled
		# result and pass its equal/opposite impulse into the actual Jolt bones.
		target.show()
		target.wildlife_downed.connect(_record_wildlife_down.bind(target),CONNECT_ONE_SHOT)
		var physical:=false
		if not animal_solution.is_empty() and is_instance_valid(career_body):
			var solution:=animal_solution
			var contact:=animal_contact
			var before:Vector3=solution.tire_before
			var animal_before:Vector3=solution.animal_before
			var transferred: Vector3=solution.impulse
			career_body.linear_velocity=solution.tire_after
			var internal_budget:=maxf(0.0,solution.energy_before_j-solution.energy_after_j)
			physical=target.begin_impact(solution.animal_after,transferred.length(),contact.point,animal_before,transferred,internal_budget)
			last_wildlife_momentum=solution.duplicate()
			last_wildlife_momentum.target=target.target_id
			last_wildlife_momentum.contact_evidence=contact.evidence
			last_wildlife_momentum.solver_impulse_ns=float(animal_witness.get("solver_impulse_ns",0.0))
			last_wildlife_momentum.solver_after=animal_witness.get("solver_after",Vector3.ZERO)
			last_wildlife_momentum.internal_energy_budget_j=internal_budget
			last_wildlife_momentum.local_impulse_energy_j=target.ragdoll.local_impulse_energy if physical else 0.0
			last_wildlife_momentum.initial_torque=target.ragdoll.initial_torque if physical else Vector3.ZERO
			last_wildlife_momentum.ragdoll_momentum_error=target.ragdoll.aggregate_momentum().distance_to(solution.animal_after*solution.animal_mass) if physical else -1.0
			if next_gen_career:last_wildlife_momentum.source_actor=str(career_body.name)
			var data:=last_wildlife_momentum.duplicate()
			for k in ["tire_before","animal_before","tire_after","animal_after","normal","impulse","solver_after","initial_torque"]: data[k]=LabTrace.vec(data[k])
			data.contact=LabTrace.vec(contact.point)
			event("wildlife_momentum",data)
			_record_impact(DescentTarget.KINDS[target.kind],before.length(),transferred.length(),contact.point)
			# The original rolling spin and actual contact torque continue; no
			# forced re-launch velocity or scripted follow-on motion.
			if direct:
				if physical: _start_wildlife_orbit(target,contact.point,before)
				else: _highlight(hit,before.length(),target)
		else:
			# Source-less legacy debris callbacks have no known actor mass.
			# Keep the visual contact but do not invent a launch impulse.
			physical=target.begin_impact(Vector3.ZERO,0.0,hit)
		var animal_cue:=foley.wildlife_impact(hit,target.kind,velocity.length())
		event("audio_cue",{"cue":animal_cue,"speed":velocity.length(),"position":LabTrace.vec(hit)})
		event("wildlife_reaction",{"target":target.target_id,"kind":DescentTarget.KINDS[target.kind],"reaction":"articulated_ragdoll" if physical else "inert_proxy","physical_bodies":target.ragdoll.bodies.size() if physical else 0,"constraints":target.ragdoll.joints.size() if physical else 0,"impulse_ns":target.ragdoll.initial_impulse.length() if physical else 0.0})
		_update_hud()
		return
	var material_kind:=target.impact_material_kind()
	foley.impact(hit,material_kind,velocity.length())
	event("audio_cue",{"cue":["wood","metal","stone"][material_kind],"speed":velocity.length(),"position":LabTrace.vec(hit)})
	var mass_before_capture:float=tire.mass if direct and is_instance_valid(tire) else 0.0
	var harvested:=direct and powers.attach_scrap(self,target,velocity)
	var catalog_capture:float=maxf(0.0,tire.mass-mass_before_capture) if harvested else 0.0
	var catalog_prop:=not target.prop_pieces.is_empty()
	var released_fragments:Array[RigidBody3D]=[]
	var cinematic_fragments:Array[RigidBody3D]=[]
	var fragment_count:=4 if target.career_light_mass>0.0 else (7 if harvested else 8)
	if catalog_prop:fragment_count=target.prop_pieces.size()
	var released_prop_mass:=0.0
	var tray_payload:float=maxf(0.0,career_body.mass-initial_mass) if finite_prop and harvested and target.career_light_mass>0.0 else 0.0
	for i in fragment_count:
		var chunk:=RigidBody3D.new()
		debris_id+=1
		chunk.name="Fragment_%d"%debris_id
		chunk.mass=0.75+0.45*target.kind
		chunk.collision_layer=8
		chunk.collision_mask=1|2|4|8
		chunk.contact_monitor=true
		chunk.max_contacts_reported=8
		var shape:=CollisionShape3D.new()
		var box:=BoxShape3D.new()
		match target.kind:
			0: box.size=Vector3(0.12+0.035*(i%3),0.48,0.16)
			1: box.size=Vector3(0.28,0.40,0.07)
			_: box.size=Vector3(0.26+0.04*(i%3),0.28,0.32)
		if target.career_light_mass>0.0:
			box.size=Vector3(.16,.035,.16)
			chunk.mass=maxf(.01,(target.career_light_mass-tray_payload)/float(fragment_count))
		shape.shape=box
		chunk.add_child(shape)
		var m:=MeshInstance3D.new()
		if target.kind==2:
			var fragment_mesh:=SphereMesh.new()
			fragment_mesh.radial_segments=5
			fragment_mesh.rings=3
			fragment_mesh.radius=0.5
			fragment_mesh.height=0.8
			m.mesh=fragment_mesh
			m.scale=box.size
		elif target.kind==1:
			m.mesh=_curved_barrel_shard(box.size)
		else:
			var cube:=BoxMesh.new()
			cube.size=box.size
			m.mesh=cube
		var fm:=target.mat.duplicate() as StandardMaterial3D
		if target.kind==0:
			fm.albedo_color=Color.WHITE
			fm.albedo_texture=preload("res://assets/models/crate_wooden_crate_02_diff_1k.jpg")
		elif target.kind==2:
			fm.albedo_color=Color.WHITE
			fm.albedo_texture=preload("res://assets/models/boulder_boulder_01_diff_1k.jpg")
		m.material_override=fm
		if biome==0 and is_instance_valid(world.farm_props) and target.career_light_mass<=0.0:
			# Actual scan/board geometry and PBR maps for farm destruction.
			# Scale mass by the modeled part rather than a toy placeholder.
			if target.kind==0:
				var timber_size:=Vector3(0.48+0.035*(i%3),0.065,0.12+0.025*(i%2))
				box.size=timber_size
				m.mesh=world.farm_props.timber_mesh(timber_size)
				m.scale=Vector3.ONE
				m.material_override=world.farm_props.wood
				chunk.mass=timber_size.x*timber_size.y*timber_size.z*550.0
			elif target.kind==1:
				m.material_override=world.farm_props.barrel_metal
				chunk.mass=1.1+0.12*(i%3)
			elif target.kind==2:
				var stone_size:=Vector3(0.24+0.035*(i%3),0.22,0.26)
				var variant:=world.farm_props.stone_fragment(i,stone_size)
				if not variant.is_empty():
					m.mesh=variant.mesh
					m.scale=variant.scale
					m.material_override=null
					shape.shape=variant.shape
					chunk.mass=stone_size.x*stone_size.y*stone_size.z*850.0
		if catalog_prop:
			var part:Dictionary=target.prop_pieces[i]
			chunk.set_meta("regional_source",target.target_id)
			shape.shape=part.shape
			m.mesh=part.mesh;m.material_override=part.material;m.scale=part.scale
			chunk.mass=part.mass*(1.0-catalog_capture/target.prop_mass)
			released_prop_mass+=chunk.mass
		chunk.add_child(m)
		chunk.position=hit+Vector3(.09*(i%2-.5),.03*(i/2-.5),.13*(i%3-1)) if target.career_light_mass>0.0 else hit+Vector3(0.28*(i%2-0.5),0.25*(i/2-1.5),0.26*(i%3-1))
		world.debris.add_child(chunk)
		if catalog_prop:chunk.global_transform=target.global_transform*target.prop_pieces[i].transform
		cinematic_fragments.append(chunk)
		if finite_prop:
			released_fragments.append(chunk)
			chunk.linear_velocity=Vector3.ZERO
			chunk.angular_velocity=Vector3.ZERO
		else:
			chunk.linear_velocity=velocity*0.65+Vector3(0,2.0+i*0.32,(i-2.5)*1.25)
			chunk.angular_velocity=Vector3(1+i,3,-2)
		if not catalog_prop:chunk.rotation=Vector3(i*0.4,i*0.7,i*0.31)
		chunk.body_entered.connect(_fragment_contact.bind(chunk))
		if target.kind==0: powers.ignite(self,chunk,hit)
		if world.debris.get_child_count()>144:
			var oldest:=world.debris.get_child(0)
			world.debris.remove_child(oldest)
			oldest.queue_free()
	if finite_prop and not released_fragments.is_empty():
		var masses:Array[float]=[]
		for chunk in released_fragments:masses.append(chunk.mass)
		var incoming:=pre_contact_dir*pre_contact_speed if direct else velocity
		# Sticky capture joins a stationary fragment to the moving carcass
		# inelastically before the remaining loose debris impulse. Scale the
		# incoming velocity by original/final mass to conserve initial
		# translational momentum instead of conjuring energy from the scrap.
		var merged_mass:float=career_body.mass
		var merged_velocity:=incoming*(initial_mass/merged_mass)
		var solution:=CareerImpact.solve(merged_mass,merged_velocity,hit-career_body.global_position,masses)
		if not solution.is_empty():
			career_body.linear_velocity=solution.tire_after
			for i in released_fragments.size():
				released_fragments[i].linear_velocity=solution.fragment_velocities[i]
			solution.source_actor=str(career_body.name)
			solution.initial_tire_mass_kg=initial_mass
			solution.captured_payload_kg=maxf(0.0,merged_mass-initial_mass)
			solution.original_tire_before=incoming
			solution.original_translation_j=.5*initial_mass*incoming.length_squared()
			solution.capture_dissipation_j=maxf(0.0,solution.original_translation_j-solution.initial_translation_j)
			last_career_prop_impact=solution.duplicate(true)
			var packed:=solution.duplicate(true)
			packed.erase("fragment_velocities")
			for k in ["tire_before","tire_after","normal","impulse","original_tire_before"]: packed[k]=LabTrace.vec(packed[k])
			packed.target=target.target_id
			event("career_finite_prop_impact",packed)
			if direct:
				_record_impact(DescentTarget.KINDS[target.kind],incoming.length(),solution.impulse.length(),hit)
				_highlight(hit,incoming.length(),target)
	if catalog_prop:
		event("regional_prop_release",{"target":target.target_id,"target_type":target.prop_catalog_id,"pieces":fragment_count,"authored_kg":target.prop_mass,"released_kg":released_prop_mass,"captured_kg":catalog_capture})
	if direct:impact_cinematic.attach_fragments(hit,cinematic_fragments)
	if finite_prop:
		var burst_energy:float=.5*initial_mass*velocity.length_squared()
		var burst_impulse:float=initial_mass*velocity.length()
		if not last_career_prop_impact.is_empty() and last_career_prop_impact.has("tire_after") and last_career_prop_impact.tire_after is Vector3:
			burst_energy=maxf(0.0,float(last_career_prop_impact.original_translation_j)-.5*career_body.mass*last_career_prop_impact.tire_after.length_squared())
			burst_impulse=last_career_prop_impact.impulse.length()
		_emit_impact_spectacle(hit,velocity,material_kind,burst_energy,burst_impulse)
	else:
		_particles(hit,target.mat.albedo_color)
		_dust_cloud(hit,true)
	_update_hud()

func _park_light_cartons(enable:bool)->void:
	if not is_instance_valid(world):return
	if world.regional_profile and not enable:
		# Shared streamed-world rule: distant actual movable cartons remain
		# seated/frozen until the real tire approaches live terrain.
		if is_instance_valid(tire):_activate_regional_cartons(tire.position,tire.linear_velocity)
		return
	for prop in world.targets.get_children():
		if is_instance_valid(prop.moving_body) and not prop.broken:
			prop.moving_body.bind_sources(tire,world.debris)
			prop.moving_body.park(enable)
		if is_instance_valid(prop.light_body) and not prop.broken:
			# Large streamed worlds must not release far movable props over
			# missing collision tiles. Park them at their actual authored
			# positions until the approaching tire is within active physics.
			prop.light_body.park(enable)

func _activate_regional_cartons(p:Vector3,v:Vector3)->void:
	if not is_instance_valid(world.regional_stream):return
	var radius:=clampf(4.5+v.length()*.35,5.0,12.0)
	for prop in world.regional_cartons:
		if not is_instance_valid(prop) or prop.broken:continue
		if is_instance_valid(prop.moving_body):
			var moving=prop.moving_body
			moving.bind_sources(tire,world.debris)
			var active_tile:bool=world.regional_stream.fine.has(world.regional_stream._key(moving.global_position))
			if active_tile and moving.parked and moving.global_position.distance_to(p)<=radius:moving.park(false)
			elif not active_tile and not moving.parked:moving.park(true)
			continue
		if not is_instance_valid(prop.light_body):continue
		var body:=prop.light_body
		var distance_m:=body.global_position.distance_to(p)
		var loaded:bool=world.regional_stream.fine.has(world.regional_stream._key(body.global_position))
		if loaded and body.parked and distance_m<=radius:
			body.park(false)
			event("regional_carton_active",{"target":prop.target_id,"position":LabTrace.vec(body.global_position),"distance":distance_m})
		elif not body.parked and not loaded:
			# Preserve a missed body's actual latest pose/velocity as its
			# local collision tile retires. Never teleport or respawn.
			body.park(true)


func _moving_prop_contact(data:Dictionary,target:DescentTarget)->void:
	if state!="RUNNING" or paused or not is_instance_valid(target) or target.broken or not is_instance_valid(target.moving_body):return
	var body=target.moving_body
	var irish_yielding:bool=body is IrishYieldingProp
	var actor:RigidBody3D=data.actor
	if not is_instance_valid(actor) or (data.direct and actor!=tire):return
	var gate:Dictionary=body.fracture_gate(data,career)
	var fractured:bool=gate.fractured
	# A stud-assisted-only fracture changes the physical panel release, not
	# the reward classification or immediate score of the same solver hit.
	var scored_fracture:bool=gate.stock_qualified
	var point:Vector3=data.contact
	var new_hit:=_career_hit(target.target_id,"BROKEN TARGET" if scored_fracture else "DISPLACED TARGET",data.relative_speed,data.impulse_ns,data.evidence_type)
	if new_hit:
		combo=combo+1 if time-last_hit<=2.0 else 1
		last_hit=time
		var multiplier:float=MULTIPLIERS[mini(combo-1,4)]
		# Only the first actual physical contact may award target score;
		# later dent/fracture continues visually/physically but cannot farm it.
		var points:=int(DescentTarget.POINTS[target.kind]*multiplier) if scored_fracture else 25+mini(45,roundi(data.impulse_ns*6.0))
		if not data.direct and scored_fracture:points+=100
		stage_score+=points;campaign_score+=points;impact_count+=1
		event_label.text="%s  +%d"%[target.display_name(),points]
		event("score",{"target":target.target_id,"target_type":target.display_name(),"points":points,"combo":combo,"multiplier":multiplier,"direct":data.direct,"score":stage_score,"position":LabTrace.vec(point)})
		challenges.target_hit(self,target,data.direct)
	var measured:Dictionary={"target":target.target_id,"kind":"steel_barrel" if body.is_barrel else "timber_crate","direct":data.direct,"first_scored_hit":new_hit,"source_mass_kg":actor.mass,"body_mass_kg":body.mass,"impulse_ns":data.impulse_ns,"relative_energy_estimate_j":data.relative_energy_j,"body_before":LabTrace.vec(data.body_before),"body_after":LabTrace.vec(data.body_after),"body_spin":LabTrace.vec(data.body_spin),"dent_depth_m":data.get("dent_depth_m",0.0),"evidence_type":data.evidence_type,"position":LabTrace.vec(point),"visual_dent_rigid_collider":body.is_barrel}
	if irish_yielding:
		measured.kind=body.recipe_id;measured.material_role=body.material_role;measured.actual_shape=data.get("shape_index",-1);measured.actual_other_shape=data.get("other_shape_index",-1);measured.actual_physics_frame=data.get("actual_physics_frame",-1);measured.signed_gap_m=data.get("signed_gap_m",1.0);measured.physical_intact=true
		if data.has("actual_simulation_step"):measured.actual_simulation_step=data.actual_simulation_step
	measured.fracture_gate=gate
	event("career_moving_prop_impact",measured)
	if gate.stud_assisted:event("fitting_stud_moving_crate_yield",{"target":target.target_id,"original_yield_j":24.0,"yield_j":gate.threshold_j,"relative_energy_j":gate.relative_energy_j,"impulse_ns":gate.impulse_ns,"measured_tread_work_j":gate.measured_tread_work_j,"score_boost":false})
	var cinematic_fragments:Array[RigidBody3D]=[]
	if fractured:
		var result:Dictionary=body.fracture(data,world.debris,career)
		if not result.is_empty():
			target.broken=true
			var fragments:Array[RigidBody3D]=result.fragments
			for chunk in fragments:
				chunk.body_entered.connect(_fragment_contact.bind(chunk))
				powers.ignite(self,chunk,point)
			var report:=result.duplicate();report.erase("fragments");report.target=target.target_id;report.pieces=fragments.size()
			event("career_moving_crate_release",report)
			if data.direct:cinematic_fragments=fragments
			while world.debris.get_child_count()>144:
				var oldest:=world.debris.get_child(0);world.debris.remove_child(oldest);oldest.queue_free()
	var material_kind:int=body.foley_kind if irish_yielding else (1 if body.is_barrel else 0)
	var first_cue:bool=_first_career_prop_feedback(body,target.target_id,point,data,new_hit,.55)
	foley.impact(point,material_kind,data.relative_speed,FirstCareerImpactFeedback.AUDIO_ATTENTION_DB if first_cue else 0.)
	if irish_yielding:event("audio_cue",{"cue":["wood","metal","stone"][material_kind],"actual_prop_role":body.material_role,"speed":data.relative_speed,"position":LabTrace.vec(point)})
	if data.direct:
		_record_impact(target.display_name() if irish_yielding else DescentTarget.KINDS[target.kind],data.relative_speed,data.impulse_ns,point)
		if new_hit and not first_cue:_highlight(point,data.relative_speed,body,target.target_id)
		# Begin the newly accepted shot before registering its actual panels.
		# Its physical shell is retired; no unrelated nearby hit may steal focus.
		if not cinematic_fragments.is_empty() and impact_cinematic.active and impact_cinematic.trigger_id==target.target_id:
			impact_cinematic.attach_fragments(point,cinematic_fragments)
	_emit_impact_spectacle(point,data.body_after,material_kind,data.relative_energy_j,data.impulse_ns,first_cue)
	_update_hud()

func _carton_solver_queue_enabled()->bool:
	return ExperimentalFeatures.runtime_requested(&"irish_carton_solver_queue_review") and ExperimentalFeatures.unavailable_reason(&"irish_carton_solver_queue_review").is_empty() and _fixed_space_cinematic_gate_enabled()

func _offer_carton_solver_record(body:CareerLightCarton,record:Dictionary)->void:
	if not body.solver_queue_enabled or not _carton_solver_queue_enabled() or state!="RUNNING" or paused or not is_instance_valid(body.target):return
	var target:=body.target as DescentTarget
	# Source registration and actual actor identity: never score a guessed
	# target or an approach proxy. All original game carton IDs stay intact.
	if target==null or target.broken or target.light_body!=body or target.get_parent()!=world.targets:return
	var actor:=record.get("actor") as RigidBody3D
	if not is_instance_valid(actor):return
	if bool(record.get("direct",false)):
		if actor!=tire:return
	elif actor.get_parent()!=world.debris:return
	if carton_solver_queue==null:carton_solver_queue=IrishCartonSolverQueue.new()
	var step:=fixed_space_cinematic_gate.active_step
	carton_solver_queue.offer(step,body,record)
	if body.cadence_forensic:
		var receipt:Dictionary={"source":record.source,"kind":record.kind,"direct":record.direct,"source_active_step":step,"actor":str(actor.name),"incoming":LabTrace.vec(record.incoming)}
		if record.kind=="manifold":
			receipt["point"]=LabTrace.vec(record.point);receipt["other_contact"]=LabTrace.vec(record.other_contact);receipt["normal"]=LabTrace.vec(record.normal);receipt["impulse"]=LabTrace.vec(record.impulse)
		else:
			receipt["before"]=LabTrace.vec(record.before);receipt["before_spin"]=LabTrace.vec(record.before_spin)
		_carton_cadence_event(target,"queue_actual_offer",receipt)

func _schedule_carton_solver_queue()->void:
	if carton_solver_queue==null:return
	for step in carton_solver_queue.schedule_due(fixed_space_cinematic_gate.active_step):
		# Exactly one drain request per actual source active step from the
		# fixed physics owner, after solver callbacks and before the next
		# real step. No render/wall clock, no per-body deferred winner.
		_drain_carton_solver_queue.call_deferred(step)

func _drain_carton_solver_queue(step:int)->void:
	if carton_solver_queue==null:return
	var batch:Dictionary=carton_solver_queue.take(step)
	if not _carton_solver_queue_enabled() or state!="RUNNING" or paused or replaying:return
	var ids:Array=batch.keys()
	ids.sort()
	for id in ids:
		var entry:Dictionary=batch[id]
		var body:=entry.body as CareerLightCarton
		if not is_instance_valid(body) or body.reported or not is_instance_valid(body.target):continue
		var target:=body.target as DescentTarget
		if target==null or target.broken or target.light_body!=body or target.get_parent()!=world.targets:continue
		var selected:Dictionary=IrishCartonSolverQueue.select(body,step,entry.records)
		if not selected.is_empty():
			var data:Dictionary=selected.data
			body.reported=true
			var receipt:Dictionary={"target":target.target_id,"source_active_step":step,"actual_body_snapshot_step":body.solver_snapshot_step,"actual_body_transform":[LabTrace.vec(data.transform.basis.x),LabTrace.vec(data.transform.basis.y),LabTrace.vec(data.transform.basis.z),LabTrace.vec(data.transform.origin)],"source_side":selected.source,"direct":data.direct,"evidence_type":"solver_manifold","impulse_ns":data.impulse_ns,"relative_speed_mps":data.relative_speed,"relative_energy_j":data.relative_energy_j,"contact":LabTrace.vec(data.contact),"other_contact":LabTrace.vec(selected.other_contact),"normal":LabTrace.vec(selected.raw_normal),"impulse":LabTrace.vec(selected.raw_impulse),"body_before":LabTrace.vec(data.body_before),"body_after":LabTrace.vec(data.body_velocity),"body_spin_before":LabTrace.vec(data.body_spin_before),"body_spin_after":LabTrace.vec(data.body_spin)}
			# Canonical selected real evidence, not raw callback arrival order.
			# Raw offers remain in the independent optional source sidecar.
			event("irish_carton_solver_queue",receipt)
			if body.cadence_forensic:_carton_cadence_event(target,"queue_actual_selected",receipt)
			_light_carton_contact(target,data)
		else:
			var legacy:Dictionary=IrishCartonSolverQueue.fallback(entry.records)
			if not legacy.is_empty():
				# Original genuine body-enter fallback, still a separate
				# solver_body_delta (never relabel as a solver manifold).
				if body.cadence_forensic:_carton_cadence_event(target,"queue_actual_original_fallback",{"source_active_step":step,"direct":legacy.direct,"actor":str(legacy.actor.name)})
				body._contact_fallback(legacy.actor,legacy.incoming,bool(legacy.direct),legacy.before,legacy.before_spin)

func _carton_cadence_event(target:Node3D,kind:String,data:Dictionary)->void:
	if not OS.get_cmdline_user_args().has("--irish-carton-cadence-forensic") or not is_instance_valid(target):return
	if carton_cadence_trace==null:carton_cadence_trace=CartonCadenceTrace.new()
	carton_cadence_trace.record(trace.path,trace.session_index,str(target.get("target_id")),kind,data,fixed_space_cinematic_gate.active_step)

func _light_carton_contact(target:DescentTarget,data:Dictionary)->void:
	if OS.get_cmdline_user_args().has("--irish-carton-cadence-forensic") and is_instance_valid(target):
		var source_actor:Variant=data.get("actor")
		_carton_cadence_event(target,"actual_game_delivery",{"game_state":state,"paused":paused,"target_broken":target.broken,"actor_valid":is_instance_valid(source_actor),"direct":bool(data.get("direct",false)),"actor_is_actual_tire":source_actor==tire,"evidence_type":data.get("evidence_type",""),"impulse_ns":float(data.get("impulse_ns",0.)),"relative_speed_mps":float(data.get("relative_speed",0.)),"relative_energy_j":float(data.get("relative_energy_j",0.))})
	if state!="RUNNING" or paused or not is_instance_valid(target) or target.broken:return
	var actor:RigidBody3D=data.actor
	if not is_instance_valid(actor):return
	if data.direct and actor!=tire:return
	_break_target(target,data.incoming,data.direct,data.contact,actor.mass,actor,0.0,data)

func _release_light_carton(target:DescentTarget,data:Dictionary,direct:bool,new_hit:bool=false)->void:
	var body:CareerLightCarton=target.light_body
	var pose:Transform3D=data.transform
	var v:Vector3=data.body_velocity
	var spin:Vector3=data.body_spin
	var local_spin:=pose.basis.inverse()*spin
	var flat_pack:bool=body.physical_recipe=="starter_flat_pack"
	var parent_i:=CareerLightCarton.shell_inertia(CareerLightCarton.STARTER_PACK_SIZE,CareerLightCarton.STARTER_PACK_MASS) if flat_pack else CareerLightCarton.shell_inertia()
	var energy_before:=.5*body.mass*v.length_squared()+.5*local_spin.dot(parent_i*local_spin)
	var total_momentum:=Vector3.ZERO
	var total_energy:=0.0
	var fragment_mass:=0.0
	var cinematic_carton_panels:Array[RigidBody3D]=[]
	body.retire()
	var panels:=CareerLightCarton.panels(CareerLightCarton.STARTER_PACK_SIZE,CareerLightCarton.STARTER_PACK_MASS) if flat_pack else CareerLightCarton.panels()
	for panel in panels:
		var chunk:=RigidBody3D.new()
		debris_id+=1
		chunk.name="Fragment_%d"%debris_id
		chunk.mass=panel.mass
		chunk.inertia=CareerLightCarton.box_inertia(chunk.mass,panel.size)
		chunk.collision_layer=8
		chunk.collision_mask=1|2|4|8
		chunk.contact_monitor=true
		chunk.max_contacts_reported=8
		chunk.continuous_cd=true
		chunk.physics_material_override=body.physics_material_override
		var collider:=CollisionShape3D.new()
		var shape:=BoxShape3D.new()
		# Solver thickness floor prevents paper-thin shapes becoming
		# numerically invalid; physical envelope is only 3mm thicker.
		shape.size=Vector3(maxf(.006,panel.size.x-.001),maxf(.006,panel.size.y-.001),maxf(.006,panel.size.z-.001))
		collider.shape=shape
		chunk.add_child(collider)
		CareerLightCarton.add_panel_visual(chunk,panel.size,Vector3.ZERO,body.board,panel.offset,true)
		world.debris.add_child(chunk)
		cinematic_carton_panels.append(chunk)
		var r:=pose.basis*Vector3(panel.offset)
		chunk.global_transform=Transform3D(pose.basis,pose.origin+r)
		chunk.linear_velocity=v+spin.cross(r)
		chunk.angular_velocity=spin
		chunk.body_entered.connect(_fragment_contact.bind(chunk))
		fragment_mass+=chunk.mass
		total_momentum+=chunk.mass*chunk.linear_velocity
		total_energy+=.5*chunk.mass*chunk.linear_velocity.length_squared()+.5*local_spin.dot(chunk.inertia*local_spin)
		if world.debris.get_child_count()>144:
			var oldest:=world.debris.get_child(0)
			world.debris.remove_child(oldest)
			oldest.queue_free()
	var measured:Dictionary={"target":target.target_id,"source_actor":str(data.actor.name),"direct":direct,"source_mass_kg":data.actor.mass,"body_mass_kg":body.mass,"fragment_mass_kg":fragment_mass,
		"impact_impulse_ns":data.impulse_ns,"evidence_type":data.evidence_type,"relative_speed_mps":data.relative_speed,"relative_energy_j":data.relative_energy_j,"tire_before":LabTrace.vec(data.incoming),"tire_after":LabTrace.vec(data.actor.linear_velocity),"tire_spin_before":LabTrace.vec(data.get("tire_spin_before",Vector3.ZERO)),"tire_spin":LabTrace.vec(data.actor.angular_velocity),
		"carton_before":LabTrace.vec(data.body_before),"carton_after":LabTrace.vec(v),"carton_spin_before":LabTrace.vec(data.body_spin_before),"carton_spin_after":LabTrace.vec(spin),
		"fragment_momentum_error_ns":(total_momentum-body.mass*v).length(),"body_post_energy_j":energy_before,"fragment_release_energy_j":total_energy,"position":LabTrace.vec(pose.origin)}
	if flat_pack:
		measured["carton_physical_recipe"]=body.physical_recipe
		measured["carton_dimensions_m"]=LabTrace.vec(body.physical_dimensions)
	last_career_prop_impact=measured.duplicate(true)
	event("career_light_carton_impact",measured)
	var first_cue:bool=_first_career_prop_feedback(target,target.target_id,data.contact,data,new_hit,.22)
	foley.impact(pose.origin,0,data.relative_speed,FirstCareerImpactFeedback.AUDIO_ATTENTION_DB if first_cue else 0.)
	event("audio_cue",{"cue":"wood","speed":data.relative_speed,"position":LabTrace.vec(pose.origin)})
	if direct:
		_record_impact("LIGHT PRODUCE CARTON",data.relative_speed,data.impulse_ns,data.contact)
		if not first_cue:_highlight(data.contact,data.relative_speed,target)
		impact_cinematic.attach_fragments(data.contact,cinematic_carton_panels)
	_emit_impact_spectacle(pose.origin,data.incoming,0,data.relative_energy_j,data.impulse_ns,first_cue)
	_update_hud()

func _emit_impact_spectacle(point:Vector3,direction:Vector3,material_kind:int,energy:float,impulse:float,first_cue:bool=false)->void:
	var fx:=ImpactSpectacle.profile(energy,impulse,WebProfile.compatibility() or not quality,float(effective_spec().radius),material_kind)
	fx.energy_j=energy
	fx.impulse_ns=impulse
	fx.material_kind=material_kind
	fx.position=LabTrace.vec(point)
	# Existing genuine source burst only; the close first-hit camera makes
	# it readable, no additional fake particles or enlarged legacy blocks.
	if first_cue:fx["first_career_feedback"]=true
	if ImpactContactAtlas.enabled() or "--legacy-impact-flecks" in OS.get_cmdline_user_args():
		var actual:=ImpactSpectacle.create(world,point,direction,material_kind,fx)
		if not actual.is_empty():fx.actual_bound_chip_mesh=actual
		event("impact_spectacle",fx)
	else:
		event("impact_spectacle",fx)
		ImpactSpectacle.create(world,point,direction,material_kind,fx)

func _curved_barrel_shard(size: Vector3) -> ArrayMesh:
	# Two curved surfaces with dark cut edges, matching the painted cylinder
	# silhouette instead of disconnected orange boxes. The physics box is unchanged.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for band in 5:
		var s0:=float(band)/5.0-0.5
		var s1:=float(band+1)/5.0-0.5
		var x0:=s0*size.x
		var x1:=s1*size.x
		var z0: float=-0.08*s0*s0*4.0
		var z1: float=-0.08*s1*s1*4.0
		for side in [-1.0,1.0]:
			var thick: float=side*0.026
			var a:=Vector3(x0,-size.y*0.5,z0+thick)
			var b:=Vector3(x1,-size.y*0.5,z1+thick)
			var c:=Vector3(x1,size.y*0.5,z1+thick)
			var d:=Vector3(x0,size.y*0.5,z0+thick)
			var vs: Array=[a,b,c,a,c,d] if side>0.0 else [a,c,b,a,d,c]
			for v in vs:
				st.set_uv(Vector2(v.x/size.x+0.5,v.y/size.y+0.5))
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()

func _fragment_contact(body: Node,fragment: RigidBody3D) -> void:
	if body is DescentTarget and state=="RUNNING":
		if next_gen_career:
			_break_target.call_deferred(body,fragment.linear_velocity,false,Vector3.INF,0.0,null,fragment.mass*fragment.linear_velocity.length())
		else:_break_target.call_deferred(body,fragment.linear_velocity,false)

func _particles(p: Vector3,c: Color) -> void:
	# Bounded short-lived dust/debris particles (no effect on scoring).
	if DisplayServer.get_name()=="headless": return
	var fx:=CPUParticles3D.new()
	fx.amount=44
	fx.lifetime=0.7
	fx.one_shot=true
	fx.explosiveness=1.0
	fx.direction=Vector3(1,0.8,0)
	fx.spread=75.0
	fx.gravity=Vector3(0,-5,0)
	fx.initial_velocity_min=1.0
	fx.initial_velocity_max=5.0
	fx.scale_amount_min=0.4
	fx.scale_amount_max=1.4
	if ImpactContactAtlas.enabled():
		fx.mesh=ImpactContactAtlas.quad(ImpactContactAtlas.MINERAL,.035,.026,c.lightened(.12),.9)
		fx.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		var mesh:=SphereMesh.new()
		mesh.radius=0.062
		mesh.height=0.124
		mesh.radial_segments=5
		mesh.rings=3
		mesh.material=LabArena.material(c.lightened(0.25),0,1)
		fx.mesh=mesh
	world.add_child(fx)
	fx.position=p
	fx.emitting=true
	get_tree().create_timer(1.6).timeout.connect(fx.queue_free)

func _dust_cloud(p: Vector3,impact: bool) -> void:
	if DisplayServer.get_name()=="headless": return
	var fx:=CPUParticles3D.new()
	fx.amount=22 if impact else 5
	fx.one_shot=true
	fx.lifetime=0.92 if impact else 0.48
	fx.explosiveness=1.0
	fx.direction=Vector3(0,1,0)
	fx.spread=78.0
	fx.gravity=Vector3(0,0.55,0)
	fx.initial_velocity_min=0.6
	fx.initial_velocity_max=3.0 if impact else 1.0
	fx.scale_amount_min=0.35
	fx.scale_amount_max=1.3 if impact else 0.75
	var ramp:=Gradient.new()
	ramp.set_color(0,Color(1,1,1,0.9))
	ramp.set_color(1,Color(1,1,1,0))
	fx.color_ramp=ramp
	var quad:=QuadMesh.new()
	quad.size=Vector2(0.65,0.65)
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://shaders/impact_dust.gdshader")
	mat.set_shader_parameter("tint",[Color(0.65,0.52,0.34,0.38),Color(0.85,0.92,1,0.48),Color(0.42,0.25,0.17,0.50)][1 if world.theme==3 else world.theme])
	quad.material=mat
	fx.mesh=quad
	world.add_child(fx)
	fx.position=p
	fx.emitting=true
	get_tree().create_timer(1.8).timeout.connect(fx.queue_free)

func _splash(p: Vector3,skip: bool) -> void:
	var v:=tire.linear_velocity
	foley.effect(p,"water",v.length())
	event("audio_cue",{"cue":"water","speed":v.length(),"position":LabTrace.vec(p)})
	world.add_lake_impulse(p,v,effective_spec().radius,skip)
	if not wildlife_orbit.active and not impact_cinematic.active: camera.water_contact(p,v.length(),skip)
	# Capture the first meaningful water hit in the existing real-time slow
	# motion director, without repeating a slow-mo on every subsequent skip.
	if camera.manual==0 and not camera.reduce_motion and not impact_cinematic.active and water_entries==1 and v.length()>6.5 and slow_enabled and slow_time<=0.0:
		slow_time=0.53
		event("slow_motion_enter",{"factor":0.30,"impact_speed":v.length(),"kind":"WATER"})
	event("water_spray",{"speed":v.length(),"vertical_speed":absf(v.y),"skip":skip,"pond":active_water_site,"position":LabTrace.vec(p)})

func _record_impact(kind: String,impact_speed: float,impulse: float,where: Vector3) -> void:
	last_impact_kind=kind
	last_impact_speed=impact_speed*3.6
	last_impulse=impulse
	# Average load estimate over one physics timestep, not the solver's peak force.
	last_force_kn=impulse*Engine.physics_ticks_per_second/1000.0
	impact_clock=2.2
	event("impact_metrics",{"kind":kind,"speed_kmh":last_impact_speed,"impulse_ns":impulse,"estimated_force_kn":last_force_kn,"position":LabTrace.vec(where)})
	if is_instance_valid(terrain_fx) and ("STONE" in kind or "BOULDER" in kind or "ROCK" in kind):
		var flecks:=terrain_fx.rock_hit(where,pre_contact_dir*impact_speed,impulse,tire.mass,effective_spec().radius,time)
		if not flecks.is_empty():event("rubber_fleck_burst",flecks)

func _start_wildlife_orbit(target: DescentTarget,point: Vector3,incoming: Vector3) -> void:
	if camera.manual!=0 or camera.reduce_motion or not slow_enabled or wildlife_orbit.active or impact_cinematic.active or impact_cinematic.cooldown>0.0 or automatic_cinematics_used>=MAX_AUTO_CINEMATICS or incoming.length()<4.0:return
	wildlife_orbit.start(target,point,camera,incoming)
	if wildlife_orbit.active:automatic_cinematics_used+=1
	if slow_time<=0.0: event("slow_motion_enter",{"factor":WildlifeImpactOrbit.SLOW_FACTOR,"impact_speed":incoming.length()})
	slow_time=WildlifeImpactOrbit.DURATION
	if not _physics_cinematic_clock_enabled():Engine.time_scale=WildlifeImpactOrbit.SLOW_FACTOR
	event("wildlife_orbit_enter",{"target":target.target_id,"duration_real_s":WildlifeImpactOrbit.DURATION,"factor":WildlifeImpactOrbit.SLOW_FACTOR,"contact":LabTrace.vec(point)})

func _first_career_prop_feedback(target:Node3D,id:String,point:Vector3,data:Dictionary,new_hit:bool,span:float)->bool:
	# Presentation-only: called solely after the actual source scored direct
	# moving body/carton solver callback, never from approach/ground/chain.
	if not FirstCareerImpactFeedback.enabled() or not next_gen_career or not is_instance_valid(target) or id.is_empty() or not is_instance_valid(tire):return false
	var settings:=get_node_or_null("/root/PlayerSettings")
	var comfort:bool=camera.reduce_motion or (is_instance_valid(settings) and bool(settings.get("values").get("reduce_motion",false)))
	if not FirstCareerImpactFeedback.context(true,biome,career.mode==0 and not exploration_mode and not practice_mode,career.selected_id,state=="RUNNING",paused,first_career_contact_used,camera.manual,comfort,slow_enabled,wildlife_orbit.active or impact_cinematic.active or slow_time>0.,impact_cinematic.cooldown,automatic_cinematics_used):return false
	var incoming:Vector3=data.get("incoming",pre_contact_dir*pre_contact_speed)
	var contact_speed:float=float(data.get("relative_speed",0.))
	var impulse:float=float(data.get("impulse_ns",0.))
	var energy:float=float(data.get("relative_energy_j",0.))
	var evidence:String=String(data.get("evidence_type",""))
	if not FirstCareerImpactFeedback.accepted_contact(new_hit,bool(data.get("direct",false)),data.get("actor")==tire,evidence,contact_speed,impulse,energy,tire.mass,point,incoming):return false
	if not impact_cinematic.begin(camera,tire.global_position,point,incoming,target,span,id,true):return false
	first_career_contact_used=true
	automatic_cinematics_used+=1
	camera.water_shot=false
	camera.hit_time=0.0
	slow_time=impact_cinematic.sequence_duration
	cinematic_factor=1.0
	event("slow_motion_enter",{"factor":impact_cinematic.sequence_factor,"impact_speed":contact_speed,"kind":"FIRST_CAREER_IMPACT_ORBIT"})
	event("impact_cinematic_enter",{"id":id,"contact":LabTrace.vec(point),"duration_real_s":impact_cinematic.sequence_duration,"tire_mass_kg":tire.mass,"first_career_contact":true})
	event("first_career_impact_feedback",{"target":id,"evidence_type":evidence,"direct":true,"new_scored_hit":true,"relative_speed_mps":contact_speed,"impulse_ns":impulse,"relative_energy_j":energy,"actual_tire_mass_kg":tire.mass,"contact":LabTrace.vec(point),"duration_real_s":impact_cinematic.sequence_duration,"factor":impact_cinematic.sequence_factor,"existing_material_audio_boost_limit_db":FirstCareerImpactFeedback.AUDIO_ATTENTION_DB,"audio_muted":foley.muted,"uses_existing_material_particle_path":true,"presentation_only":true})
	return true

func _highlight(hit: Vector3,impact_speed: float,target:Node3D=null,id_override:String="") -> void:
	if state!="RUNNING" or wildlife_orbit.active or camera.manual!=0 or camera.reduce_motion or not slow_enabled or automatic_cinematics_used>=MAX_AUTO_CINEMATICS:return
	# Strong accepted hits merit spectacle regardless of tire mass. A
	# cooldown prevents repeated contacts or fragment chains cutting rapidly.
	var specific_impulse:=last_impulse/maxf(.05,tire.mass)
	if not (impact_speed>=6.5 or (impact_speed>=4.0 and specific_impulse>=1.1)):return
	var span:=.55
	var id:=""
	if is_instance_valid(target):
		id=str(target.name)
		if target is DescentTarget:
			id=target.target_id
			span=.22 if target.career_light_mass>0 else (DescentTarget.ANIMAL_SIZES[target.kind-3].length()*.45 if target.kind>=3 else .55)
	if not id_override.is_empty():id=id_override
	if impact_cinematic.begin(camera,tire.global_position,hit,pre_contact_dir*impact_speed,target,span,id):
		automatic_cinematics_used+=1
		camera.water_shot=false
		camera.hit_time=0.0
		slow_time=ImpactCinematic.DURATION
		cinematic_factor=1.0
		event("slow_motion_enter",{"factor":ImpactCinematic.SLOW_FACTOR,"impact_speed":impact_speed,"kind":"MOVING_IMPACT_ORBIT"})
		event("impact_cinematic_enter",{"id":id,"contact":LabTrace.vec(hit),"duration_real_s":ImpactCinematic.DURATION,"tire_mass_kg":tire.mass})

func _cancel_impact_cinematic(reason:String)->void:
	if not impact_cinematic.active:return
	event("impact_cinematic_exit",{"reason":reason,"elapsed_real_s":impact_cinematic.elapsed,"position":LabTrace.vec(camera.position)})
	event("slow_motion_exit",{"reason":reason})
	impact_cinematic.stop()
	camera.finish_impact_cinematic()
	slow_time=0.0
	cinematic_factor=1.0

func _career_hit(id:String,category:String,contact_speed:float,evidence_ns:float,evidence_type:String)->bool:
	if not next_gen_career or state!="RUNNING" or not career_hits.hit(id,category,contact_speed,evidence_ns,time):return false
	event("career_hit",{"target":id,"category":category,"speed_mps":contact_speed,"evidence_ns":evidence_ns,"evidence_type":evidence_type,"unique_hits":career_hits.hits.size(),"hit_combo":career_hits.hit_combo,"hit_goal":CareerHitLedger.HIT_GOALS[biome]})
	_career_claim_rewards()
	return true

func _career_claim_rewards()->void:
	if not next_gen_career:return
	var earned:=career_hits.claim_rewards()
	for reward in earned:
		var points:int=earned[reward]
		if points>0:
			_bonus(points,reward)
			event("career_challenge_reward",{"reward":reward,"points":points,"stage_hits":career_hits.hits.size()})

func _bonus(points: int, kind: String) -> void:
	stage_score+=points
	campaign_score+=points
	event("style_bonus",{"kind":kind,"points":points,"score":stage_score,"stage":biome})
	event_label.text="%s  +%d"%[kind,points]

func _terrain_gameplay(p: Vector3,v: Vector3,delta: float) -> void:
	var surface:=world.surface_kind(p.x,p.z)
	if surface!=surface_name:
		surface_name=surface
		event("surface_changed",{"surface":surface,"position":LabTrace.vec(p),"traction":world.traction(p.x,p.z)})
		tire.physics_material_override.friction=base_tire_spec().friction*TireSpec.traction_multiplier(special_effect_type(),surface,world.traction(p.x,p.z))*(career.fitting_grip(surface) if next_gen_career else 1.0)
		if next_gen_career and special_effect_type()==TireSpec.Type.ICE and surface in ["ICE","POWDER"]:
			event("career_ice_traction",{"surface":surface,"friction":tire.physics_material_override.friction,"multiplier":TireSpec.traction_multiplier(TireSpec.Type.ICE,surface,world.traction(p.x,p.z))})
	var radius: float=effective_spec().radius
	var clearance:=p.y-world.height(p.x,p.z)-radius
	if clearance>0.45:
		airborne+=delta
	elif airborne>0.0:
		if airborne>=0.50 and airborne_armed:
			jumps+=1
			_bonus(100+mini(200,int(airborne*70)),"AIRTIME")
			foley.effect(p,"landing",v.length())
			event("audio_cue",{"cue":"landing","speed":v.length()})
			airborne_armed=false
		airborne=0.0
	elif clearance<0.10:
		airborne_armed=true
	var water_site:=world.water_site_at(p.x,p.z)
	var water_level:=world.water_surface_at(p.x,p.z) if water_site>=0 else -999.0
	var above:=p.y-radius-water_level
	var wet:=water_site>=0 and above<0.0
	if is_instance_valid(terrain_fx):terrain_fx.note_water_contact(wet,delta)
	if in_water and (water_site!=active_water_site or above>0.15):
		in_water=false
		event("water_exit",{"pond":active_water_site,"position":LabTrace.vec(p)})
		active_water_site=-1
	if wet:
		var penetration:=clampf(water_level-(p.y-radius),0.0,radius*2.0)
		if not in_water:
			in_water=true
			active_water_site=water_site
			visited_water_sites[water_site]=true
			var horizontal:=Vector2(v.x,v.z).length()
			var skip:=horizontal>5.5 and v.y<1.0 and absf(v.y)<horizontal*0.75
			water_entries+=1
			event("water_entry",{"speed":v.length(),"skip":skip,"pond":water_site,"water_level":water_level,"position":LabTrace.vec(p)})
			_splash(Vector3(p.x,water_level,p.z),skip)
			if skip:
				water_skips+=1
				_bonus(200,"LAKE SKIP")
				tire.linear_velocity.y=maxf(2.0,horizontal*0.30)
			else:
				# Steeper contact loses normal velocity to water rather than
				# tunneling through the shallow basin. This is a resisted
				# splashdown, not an extra scored skip or tire teleport.
				if v.y < -4.0: tire.linear_velocity.y=v.y*.32
				if not splash_awarded: _bonus(75,"SPLASHDOWN")
			splash_awarded=true
			var response_impulse:=tire.mass*(tire.linear_velocity-v).length()
			_record_impact("LAKE SKIP" if skip else "SPLASHDOWN",v.length(),response_impulse,Vector3(p.x,water_level,p.z))
		else:
			tire.apply_central_force(Vector3.UP*tire.mass*clampf(penetration*45.0-v.y*8.0,0.0,35.0))
		var drag:=lerpf(0.25,0.65,penetration/(radius*2.0))
		tire.linear_velocity.x*=maxf(0.0,1.0-delta*drag)
		tire.linear_velocity.z*=maxf(0.0,1.0-delta*drag)

	if surface=="LAVA" and clearance<0.28:
		heat+=delta
		tire.linear_velocity*=maxf(0.0,1.0-delta*1.35)
		if is_instance_valid(world.caldera_vfx):
			if SurfaceParticleAtlas.enabled():
				var verified_lava:=Vector3.INF;var largest:=0.
				for m in tire.surface_manifolds:
					if not is_instance_valid(m.collider) or m.collider!=world.surface or float(m.impulse)<=largest or not m.point.is_finite():continue
					if world.surface_kind(m.point.x,m.point.z)!="LAVA":continue
					verified_lava=m.point;largest=float(m.impulse)
				world.caldera_vfx.observe_tire(p,radius,v.length(),heat,true,delta,rubber,verified_lava)
			else:world.caldera_vfx.observe_tire(p,radius,v.length(),heat,true,delta,rubber)
		if heat>0.9 and not heat_warning:
			heat_warning=true
			event("lava_overheat",{"seconds":heat,"position":LabTrace.vec(p)})
		# The real drag remains, but heat cannot freeze a moving tire.
		event_label.text="LAVA  •  OVERHEATING"
	else:
		heat=maxf(0.0,heat-delta*0.35)
		if heat<=0.0:heat_warning=false
		if is_instance_valid(world.caldera_vfx):world.caldera_vfx.observe_tire(p,radius,v.length(),heat,false,delta,rubber)
	dust_cooldown=maxf(0.0,dust_cooldown-delta)
	if v.length()>4.0 and clearance<0.16 and dust_cooldown<=0:
		dust_cooldown=0.25
		if (not SurfaceParticleAtlas.enabled() or not is_instance_valid(terrain_fx)) and (not is_instance_valid(terrain_fx) or surface not in ["GRASS","DIRT"]):
			_dust_cloud(Vector3(p.x,world.height(p.x,p.z)+0.18,p.z),false)

func _scenery_impacts(after:Vector3)->void:
	if not is_instance_valid(world.scenery):return
	for hit in world.scenery.contacts(tire,time):
		var body:PhysicsBody3D=hit.body
		var kind:String=body.get_meta("scenery_kind","rock")
		var incoming:=pre_contact_dir*pre_contact_speed
		var point:Vector3=hit.point
		var impulse:float=hit.impulse
		var title:="TREE TRUNK IMPACT" if kind=="tree" else ("TIMBER IMPACT" if kind=="timber" else "STONE IMPACT")
		_record_impact(title,incoming.length(),impulse,point)
		fixed_hit_count+=1
		event("scenery_contact",{"body":str(body.name),"kind":kind,"impulse_ns":impulse,"position":LabTrace.vec(point),"delta_v":LabTrace.vec(after-incoming),"loose":body is RigidBody3D})
		foley.impact(point,0 if kind in ["tree","timber"] else 2,incoming.length())
		if incoming.length()>5.5:
			_dust_cloud(point,true)
			if incoming.length()>7.5:_highlight(point,incoming.length(),body)

# Optional clean-career cinematic clock: actual solver tick owns the
# unscaled envelope, never a render-frame or wall-clock callback.
# Clean career has no active enhanced power-up clock. Other modes keep
# their existing behavior until separately qualified.
func _fixed_space_irish_profile_eligible()->bool:
	if not is_instance_valid(world):return false
	if world.regional_profile is IrishRegionalTerrain and not world.regional_profile is IrishMappedTerrain:return true
	return ExperimentalFeatures.runtime_requested(&"irish_dingle_c_fixed_camera_review") and world.has_actual_dingle_c()

func _fixed_space_cinematic_gate_enabled()->bool:
	return ExperimentalFeatures.runtime_requested(&"impact_fixed_space_gate_review") and next_gen_career and career!=null and int(career.mode)==CareerProgress.Mode.CAREER and not exploration_mode and not practice_mode and biome==0 and _fixed_space_irish_profile_eligible() and not OS.has_feature("web") and ProjectSettings.get_setting("physics/3d/physics_engine","")=="Jolt Physics" and not bool(ProjectSettings.get_setting("physics/3d/run_on_separate_thread",false))

func _physics_cinematic_clock_enabled()->bool:
	return _fixed_space_cinematic_gate_enabled() or (ExperimentalFeatures.runtime_requested(&"impact_physics_clock_review") and next_gen_career and career!=null and int(career.mode)==CareerProgress.Mode.CAREER and not exploration_mode and not practice_mode)

func _advance_cinematic_physics_clock(solver_delta:float)->bool:
	var real_step:=1.0/float(Engine.physics_ticks_per_second)
	var settings:=get_node_or_null("/root/PlayerSettings")
	var comfort:bool=bool(settings.get("values").get("reduce_motion",false)) if is_instance_valid(settings) else camera.reduce_motion
	camera.reduce_motion=comfort
	if camera.manual!=0 or comfort or not slow_enabled:
		_cancel_impact_cinematic("manual_or_comfort")
		if wildlife_orbit.active:
			event("wildlife_orbit_exit",{"duration_real_s":wildlife_orbit.elapsed,"reason":"manual_or_comfort"})
			wildlife_orbit.finish(camera)
			impact_cinematic.cooldown=ImpactCinematic.COOLDOWN
		if slow_time>0.:
			slow_time=0.
			event("slow_motion_exit",{"reason":"manual_or_comfort"})
		cinematic_factor=1.
	var kind:=""
	var identity:=""
	var elapsed:=0.
	var duration:=0.
	var completed:=false
	impact_cinematic.step_physics_clock(real_step)
	if impact_cinematic.active:
		kind="impact"
		identity=impact_cinematic.trigger_id
		elapsed=impact_cinematic.elapsed;duration=impact_cinematic.sequence_duration
		slow_time=maxf(0.,duration-elapsed)
		cinematic_factor=impact_cinematic.time_factor()
		if elapsed>=duration:
			completed=true
			_cancel_impact_cinematic("complete")
	elif wildlife_orbit.active:
		kind="wildlife"
		identity=wildlife_orbit.target.target_id if is_instance_valid(wildlife_orbit.target) else ""
		wildlife_orbit.step_physics_clock(real_step)
		elapsed=wildlife_orbit.elapsed;duration=WildlifeImpactOrbit.DURATION
		slow_time=maxf(0.,duration-elapsed)
		cinematic_factor=lerpf(.30,1.,smoothstep(3.30,4.0,elapsed))
		if elapsed>=duration:
			completed=true
			event("wildlife_orbit_exit",{"duration_real_s":elapsed,"tire_position":LabTrace.vec(tire.global_position)})
			event("slow_motion_exit",{"reason":"wildlife_complete"})
			wildlife_orbit.finish(camera)
			slow_time=0.;cinematic_factor=1.
			impact_cinematic.cooldown=ImpactCinematic.COOLDOWN
			if next_gen_career and camera.manual==0:camera.finish_impact_cinematic()
	else:
		if slow_time>0.:
			kind="legacy"
			slow_time=maxf(0.,slow_time-real_step)
			if slow_time==0.:
				completed=true
				event("slow_motion_exit")
		cinematic_factor=.30 if slow_time>0. else 1.
	var prior_scale:=Engine.time_scale
	# This is the sole ordinary clock-owner write in flagged clean career.
	# The current tick's actual delta and previous/new factors are retained
	# for independent gameplay verification; no score or tire force here.
	var gated:=_fixed_space_cinematic_gate_enabled()
	var allow:=true
	if gated:
		# Pinned Godot samples Engine.time_scale once per outer frame;
		# changing it here cannot independently control batched substeps.
		# Instead permit only full-size fixed steps in the current space.
		Engine.time_scale=1.
		fixed_space_cinematic_gate.bind(get_world_3d())
		allow=fixed_space_cinematic_gate.permit_step(cinematic_factor)
		if allow:tire.set_meta("irish_fixed_space_active_step",fixed_space_cinematic_gate.active_step)
	else:
		if is_instance_valid(tire) and tire.has_meta("irish_fixed_space_active_step"):tire.remove_meta("irish_fixed_space_active_step")
		Engine.time_scale=minf(cinematic_factor,campaign_powerups.time_factor())
	if not kind.is_empty():
		var detail:Dictionary={"kind":kind,"id":identity,"real_step_s":real_step,"solver_delta_s":solver_delta,"elapsed_real_s":elapsed,"duration_real_s":duration,
			"remaining_real_s":slow_time,"prior_scale":prior_scale,"factor":cinematic_factor,"next_engine_scale":Engine.time_scale,"completed":completed,"clock_owner":"physics_tick"}
		if gated:
			detail["clock_owner"]="fixed_space_gate"
			detail["actual_space_active"]=PhysicsServer3D.space_is_active(get_world_3d().space)
			detail["actual_active_step"]=fixed_space_cinematic_gate.active_step
			detail["actual_skipped_steps"]=fixed_space_cinematic_gate.skipped_steps
			detail["allow_solver_step"]=allow
		event("cinematic_physics_clock_sample",detail)
	return allow

func _fixed_camera_presentation_enabled()->bool:
	return ExperimentalFeatures.runtime_requested(&"irish_fixed_camera_presentation_review") and _fixed_space_cinematic_gate_enabled() and not replaying

func _release_fixed_camera()->void:
	if is_instance_valid(fixed_camera_presentation.proxy) and is_instance_valid(lens_fx):lens_fx.clear()
	fixed_camera_presentation.release(camera)

func _step_fixed_camera()->void:
	# Canonical camera uses actual current physics state, not the previously
	# interpolated render view. Real-time 120Hz even during withheld Jolt
	# steps, so cinematic orbit/lens/handheld lag do not freeze with the tire.
	var real_step:=1./float(Engine.physics_ticks_per_second)
	var settings:=get_node_or_null("/root/PlayerSettings")
	if is_instance_valid(settings):
		var values:Variant=settings.get("values")
		if values is Dictionary:
			camera.reduce_motion=bool(values.get("reduce_motion",false))
			camera.lens_effect_strength=clampf(float(values.get("lens_strength",1.)),0.,1.)
	if state=="READY":camera.last_forward=Vector3(cos(aim),0,sin(aim))
	if impact_cinematic.active:
		camera.update_impact_cinematic(impact_cinematic,real_step,tire.position,tire.linear_velocity,world,tire.global_basis,float(effective_spec().width),impact_cinematic.elapsed)
		impact_cinematic.marker_clock-=real_step
		if impact_cinematic.marker_clock<=0.:
			impact_cinematic.marker_clock=.20
			event("impact_cinematic_sample",impact_cinematic.snapshot(camera,tire.position))
	elif wildlife_orbit.active:
		wildlife_orbit.render_physics_pose(real_step,camera,tire.global_position,world,1.)
	else:
		camera.update_camera(real_step,tire.position,tire.linear_velocity,state=="RUNNING",world)
	if int(camera.shot)!=previous_shot:
		previous_shot=int(camera.shot)
		event("camera_cut",{"shot":camera.shot,"position":LabTrace.vec(camera.position),"fov":camera.fov,"lens":camera.lens_snapshot(),"director":camera.director_snapshot()})
	if not is_instance_valid(fixed_camera_presentation.proxy) and is_instance_valid(lens_fx):lens_fx.clear()
	fixed_camera_presentation.capture_tick(camera,world.exposure,trace.path,trace.session_index)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(tire) or not is_instance_valid(world) or paused or replaying:
		if carton_solver_queue!=null:carton_solver_queue.clear()
		fixed_space_cinematic_gate.restore()
		return
	if _carton_solver_queue_enabled():_schedule_carton_solver_queue()
	var allow_step:=true
	if _physics_cinematic_clock_enabled():
		# On withheld ticks the entire ordinary gameplay, AI, water,
		# force/score/rest/time and regional streaming step is skipped.
		# A callback already flushed from a prior permitted solver step is
		# genuine and remains attributed to its actual active-step index.
		allow_step=_advance_cinematic_physics_clock(delta)
	else:
		fixed_space_cinematic_gate.restore(true)
		if tire.has_meta("irish_fixed_space_active_step"):tire.remove_meta("irish_fixed_space_active_step")
	if _fixed_camera_presentation_enabled():_step_fixed_camera()
	elif is_instance_valid(fixed_camera_presentation.proxy):_release_fixed_camera()
	if not allow_step:return
	var motion:=clampf(tire.linear_velocity.length()/8.0,0.0,1.0) if state=="RUNNING" else 0.0
	if is_instance_valid(world.caldera_lava_geometry):
		var lava_spec:=effective_spec();world.caldera_lava_geometry.set_subject(tire.position,float(lava_spec.radius),float(lava_spec.width))
	world.step_life(delta,tire.position,motion)
	var wildlife_cue:=foley.wildlife_ambient(world,camera.global_position)
	if not wildlife_cue.is_empty(): event("wildlife_audio",{"target":wildlife_cue.id,"cue":wildlife_cue.cue,"position":LabTrace.vec(wildlife_cue.position),"distance":wildlife_cue.distance})
	if state!="RUNNING": return
	tick+=1
	time+=delta
	var p:=tire.global_position
	var v:=tire.linear_velocity
	if not p.is_finite() or not v.is_finite() or not tire.angular_velocity.is_finite():
		_finish("UNSTABLE")
		return
	if world.outside_map(p):
		_finish("OUT OF MAP")
		return
	world.sync_region(p,v)
	if world.regional_profile and tick%6==0:_activate_regional_cartons(p,v)
	_scenery_impacts(v)
	for body in world.voxel_outcrops:
		if is_instance_valid(body) and p.distance_squared_to(body.global_position)<pow(body.radius_m*2.0+2.0,2.0):body.observe_manifolds(tire)
	top_speed=maxf(top_speed,v.length())
	pre_contact_speed=v.length()
	if DescentTarget.MovingProp.enabled() or IrishYieldingProp.enabled():tire.set_meta("career_pre_impact_v",v)
	pre_contact_spin=tire.angular_velocity
	if v.length()>0.4: pre_contact_dir=v.normalized()
	if exploration_mode:distance=maxf(distance,Vector2(p.x,p.z).distance_to(exploration_run_origin))
	elif world.regional_profile and world.regional_profile.radial_launch:
		distance=maxf(distance,world.regional_profile.progress_distance(p))
	else:distance+=maxf(0.0,p.x-last_x)
	total_path+=p.distance_to(last_position)
	if next_gen_career:career_hits.observe(top_speed,distance)
	# Swept relative movement closes the tunneling gap at high airborne speeds.
	# Treat body and feather envelope as a simple sphere, then transfer a
	# bounded impulse using the mass of the bird and tire (not a fake wall).
	if last_position.distance_to(p)<10.0:
		_airborne_contacts(last_position,p,v)
	campaign_powerups.step(self,last_position,p,v,delta)
	challenges.step(self,last_position,p,v)
	last_position=p
	last_x=p.x
	tire.deformation.apply(rubber)
	if is_instance_valid(terrain_fx):
		var spray:=terrain_fx.step(world,tire,effective_spec(),delta)
		if not spray.is_empty():event("terrain_spray",spray)
	tire_finish.step_contact(tire,tire.get_colliding_bodies().has(world.surface),world.surface_kind(p.x,p.z),world.normal_at(p.x,p.z),delta)
	var wear_event:=tire_finish.trace_sample()
	if not wear_event.is_empty(): event("tire_surface_transfer",wear_event)
	var deform_event:=tire.deformation.trace_sample(time)
	if not deform_event.is_empty(): event("tire_deformation",deform_event)
	var mark: Dictionary=world.trail.step_contact(world,tire,effective_spec())
	if not mark.is_empty() and (mark.count==1 or mark.impact_impulse>30.0):
		event("tire_track",mark)
	powers.step(self,p,v,delta)
	_terrain_gameplay(p,v,delta)
	if state!="RUNNING": return
	if tick%8==0:
		_record_sample()
	if trace.file!=null and tick%trace.stride==0:
		event("sample",{"position":LabTrace.vec(p),"velocity":LabTrace.vec(v),"distance":distance,"time":time,"score":stage_score,"combo":combo,"shot":camera.shot,"lens":camera.lens_snapshot(),"director":camera.director_snapshot()})
	# A valley crossing is merely a once-per-launch milestone; physics,
	# collision scoring and camera continue on the entire playable mesh.
	if not valley_seen and world.reached_valley(p):
		valley_seen=true
		var milestone_points:=250 if not next_gen_career or career_hits.claim_stage_style("VALLEY MILESTONE") else 0
		if milestone_points>0:_bonus(milestone_points,"VALLEY MILESTONE")
		event("valley_milestone",{"position":LabTrace.vec(p),"speed_mps":tire.linear_velocity.length(),"points":milestone_points,"score":stage_score,"path_length":total_path})
	if run_rest.observe(tire,effective_spec().radius,delta,in_water):
		_finish("RUN COMPLETE")

func _airborne_contacts(previous: Vector3,current: Vector3,v: Vector3) -> void:
	var r: float=effective_spec().radius
	if current.y-world.height(current.x,current.z)<r+0.22 or v.length()<2.8: return
	for bird in world.birds:
		if bird.struck or not bird.visible: continue
		var rel0:=previous-bird.previous_position
		var rel1:=current-bird.position
		var direction:=rel1-rel0
		var t:=clampf(-rel0.dot(direction)/maxf(direction.length_squared(),0.000001),0.0,1.0)
		var separation:=rel0+direction*t
		var envelope:=r+bird.wing_span*0.58
		if separation.length_squared()>envelope*envelope: continue
		var relative_velocity:=tire.linear_velocity-bird.velocity
		var normal:=separation.normalized()
		if normal.length_squared()<0.5: normal=-relative_velocity.normalized()
		var approaching:=maxf(0.0,-relative_velocity.dot(normal))
		if approaching<0.7: continue
		var impulse_magnitude:=minf((1.0+0.28)*approaching/(1.0/tire.mass+1.0/bird.bird_mass),tire.mass*2.6)
		var impulse:=normal*impulse_magnitude
		tire.linear_velocity+=impulse/tire.mass
		# Off-centre hit gives a small physically scaled wobble.
		tire.angular_velocity+=normal.cross(relative_velocity).limit_length(10.0)*bird.bird_mass/tire.mass
		var hit:=bird.previous_position.lerp(bird.position,t)
		bird.recover(-normal,-impulse)
		aerial_hits+=1
		var scored:=not next_gen_career or _career_hit(bird.bird_id,"AERIAL TARGET",relative_velocity.length(),impulse_magnitude,"coupled_impulse")
		if scored:
			impact_count+=1
			combo=combo+1 if time-last_hit<=2.0 else 1
			last_hit=time
			var multiplier: float=MULTIPLIERS[mini(combo-1,4)]
			var points:=int(LivingBird.POINTS*multiplier)
			stage_score+=points
			campaign_score+=points
			event_label.text="AERIAL ENCOUNTER  +%d   ×%.1f"%[points,multiplier]
			event("score",{"target":bird.bird_id,"base":LivingBird.POINTS,"points":points,"combo":combo,"multiplier":multiplier,"direct":true,"score":stage_score,"position":LabTrace.vec(hit)})
		event("wildlife_aerial_contact",{"target":bird.bird_id,"separation":separation.length(),"envelope":envelope,"relative_speed":relative_velocity.length(),"impulse_ns":impulse_magnitude,"bird_velocity":LabTrace.vec(bird.velocity),"position":LabTrace.vec(hit)})
		_record_impact("AERIAL ENCOUNTER",relative_velocity.length(),impulse_magnitude,hit)
		_highlight(hit,relative_velocity.length(),bird)
		_feathers(hit,bird.palette,relative_velocity)
		foley.effect(hit,"wing",relative_velocity.length())
		event("audio_cue",{"cue":"wing","speed":relative_velocity.length()})
		_update_hud()

func _feathers(p: Vector3,palette: int,v: Vector3) -> void:
	if DisplayServer.get_name()=="headless": return
	var fx:=CPUParticles3D.new()
	fx.amount=22
	fx.lifetime=1.5
	fx.one_shot=true
	fx.explosiveness=1.0
	fx.direction=v.normalized()+Vector3.UP*0.5
	fx.spread=75.0
	fx.gravity=Vector3(0,-0.9,0)
	fx.initial_velocity_min=0.7
	fx.initial_velocity_max=3.0
	fx.angular_velocity_min=-165
	fx.angular_velocity_max=165
	fx.scale_amount_min=0.65
	fx.scale_amount_max=1.4
	var feather_tint:Color=[Color("#78818a"),Color("#3c3e42"),Color("#8b7256")][palette]
	if ImpactContactAtlas.enabled():
		fx.mesh=ImpactContactAtlas.quad(ImpactContactAtlas.FEATHER,.11,.045,feather_tint,.93)
		fx.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		var mesh:=BoxMesh.new()
		mesh.size=Vector3(0.014,0.11,0.042)
		mesh.material=LabArena.material(feather_tint,0.0,0.95)
		fx.mesh=mesh
	world.add_child(fx)
	fx.position=p
	fx.emitting=true
	get_tree().create_timer(2.2).timeout.connect(fx.queue_free)

func _process(delta: float) -> void:
	if not is_instance_valid(tire): return
	var unscaled:=delta/maxf(Engine.time_scale,0.01)
	var clock_step:=ImpactCinematic.frame_dt(delta,cinematic_clock_usec)
	cinematic_clock_usec=clock_step.now
	var cinematic_dt:float=clock_step.dt
	var tick_owned:=_physics_cinematic_clock_enabled()
	impact_clock=maxf(0.0,impact_clock-unscaled)
	if replaying:
		if is_instance_valid(fixed_camera_presentation.proxy):_release_fixed_camera()
		foley.update_roll(0.0,false,biome)
		_play_replay(unscaled)
		_update_lens_fx(unscaled)
		return
	foley.update_roll(tire.linear_velocity.length(),state=="RUNNING" and not paused,biome,surface_name,tire.position,airborne>0.0,slow_time>0.0)
	if is_instance_valid(hud_art): hud_art.refresh(unscaled)
	if paused: return
	if next_gen_career and state=="RESULTS" and auto_return_remaining>=0.0:
		var countdown_step:=minf(unscaled,auto_return_remaining)
		auto_return_elapsed+=countdown_step
		auto_return_remaining=maxf(0.0,auto_return_remaining-countdown_step)
		if auto_return_remaining<=0.0:
			auto_return_remaining=-1.0
			event("career_auto_return",{"stage":biome,"score":stage_score,"hits":career_hits.hits.size(),"shots_left":shots,"passed":run_stars>0,"delay_real_s":auto_return_elapsed})
			advance(true)
			return
	if state=="RUNNING": campaign_powerups.step_real(self,unscaled)
	# Read comfort preference before the automatic director advances.
	var settings:=get_node_or_null("/root/PlayerSettings")
	if is_instance_valid(settings) and not _fixed_camera_presentation_enabled():camera.reduce_motion=bool(settings.get("values").get("reduce_motion",false))
	if not tick_owned and (camera.manual!=0 or camera.reduce_motion or not slow_enabled):
		_cancel_impact_cinematic("manual_or_comfort")
		if wildlife_orbit.active:
			event("wildlife_orbit_exit",{"duration_real_s":wildlife_orbit.elapsed,"reason":"manual_or_comfort"})
			wildlife_orbit.finish(camera)
			impact_cinematic.cooldown=ImpactCinematic.COOLDOWN
		if slow_time>0.0:
			slow_time=0.0
			event("slow_motion_exit",{"reason":"manual_or_comfort"})
	if state=="READY":
		if not _fixed_camera_presentation_enabled():camera.last_forward=Vector3(cos(aim),0,sin(aim))
		challenges.update_ready(unscaled)
	if _fixed_camera_presentation_enabled():
		fixed_camera_presentation.render(Engine.get_physics_interpolation_fraction(),world,tire.global_position)
		_update_lens_fx(unscaled)
		_update_hud()
		return
	if not tick_owned:impact_cinematic.step_clock(cinematic_dt)
	if impact_cinematic.active:
		var visual_elapsed:float=impact_cinematic.interpolated_elapsed(Engine.get_physics_interpolation_fraction()) if tick_owned else -1.
		camera.update_impact_cinematic(impact_cinematic,cinematic_dt,tire.position,tire.linear_velocity,world,tire.global_basis,float(effective_spec().width),visual_elapsed)
		if not tick_owned:
			slow_time=maxf(0.0,impact_cinematic.sequence_duration-impact_cinematic.elapsed)
			cinematic_factor=impact_cinematic.time_factor()
		impact_cinematic.marker_clock-=cinematic_dt
		if impact_cinematic.marker_clock<=0.0:
			impact_cinematic.marker_clock=.20
			event("impact_cinematic_sample",impact_cinematic.snapshot(camera,tire.position))
		if not tick_owned and impact_cinematic.elapsed>=impact_cinematic.sequence_duration:
			_cancel_impact_cinematic("complete")
	elif wildlife_orbit.active:
		if tick_owned:wildlife_orbit.render_physics_pose(cinematic_dt,camera,tire.global_position,world,Engine.get_physics_interpolation_fraction())
		elif not wildlife_orbit.update(cinematic_dt,camera,tire.global_position,world):
			event("wildlife_orbit_exit",{"duration_real_s":wildlife_orbit.elapsed,"tire_position":LabTrace.vec(tire.global_position)})
			event("slow_motion_exit",{"reason":"wildlife_complete"})
			slow_time=0.0
			cinematic_factor=1.0
			impact_cinematic.cooldown=ImpactCinematic.COOLDOWN
			if next_gen_career and camera.manual==0:camera.finish_impact_cinematic()
			camera.update_camera(unscaled,tire.position,tire.linear_velocity,state=="RUNNING",world)
		else:
			slow_time=maxf(0.0,WildlifeImpactOrbit.DURATION-wildlife_orbit.elapsed)
			cinematic_factor=lerpf(.30,1.0,smoothstep(3.30,4.0,wildlife_orbit.elapsed))
	else:
		if not tick_owned:
			if slow_time>0.0:
				slow_time=maxf(0.0,slow_time-unscaled)
				if slow_time==0.0:event("slow_motion_exit")
			cinematic_factor=.30 if slow_time>0.0 else 1.0
		camera.update_camera(unscaled,tire.position,tire.linear_velocity,state=="RUNNING",world)
	if not tick_owned:Engine.time_scale=minf(cinematic_factor,campaign_powerups.time_factor())
	if int(camera.shot)!=previous_shot:
		previous_shot=int(camera.shot)
		event("camera_cut",{"shot":camera.shot,"position":LabTrace.vec(camera.position),"fov":camera.fov,"lens":camera.lens_snapshot(),"director":camera.director_snapshot()})
	_update_lens_fx(unscaled)
	_update_hud()

func _update_lens_fx(dt: float) -> void:
	if not is_instance_valid(lens_fx): return
	var compatibility:=WebProfile.compatibility()
	var enabled:=lens_effects_enabled and DisplayServer.get_name()!="headless"
	var tier:=2 if quality or compatibility else 0
	var intensity:=1.0
	var settings:=get_node_or_null("/root/PlayerSettings")
	if is_instance_valid(settings):
		var values: Variant=settings.get("values")
		if values is Dictionary:
			intensity=clampf(float(values.get("lens_strength",1.0)),0.0,1.0)
			tier=mini(tier if not quality and not compatibility else 3,int(values.get("quality",2)))
			var comfort:=bool(values.get("reduce_motion",false))
			if not _fixed_camera_presentation_enabled():
				camera.lens_effect_strength=intensity
				camera.reduce_motion=comfort
			enabled=enabled and not comfort
	var render_camera:Camera3D=fixed_camera_presentation.proxy if is_instance_valid(fixed_camera_presentation.proxy) else camera
	lens_fx.refresh(dt,camera.lens.profile,enabled,intensity,render_camera,world,tier,compatibility)

func _finish(reason: String) -> void:
	if state!="RUNNING": return
	if carton_solver_queue!=null:carton_solver_queue.clear()
	fixed_space_cinematic_gate.restore(true)
	var final_motion:=run_rest.snapshot()
	final_motion["linear_mps"]=tire.linear_velocity.length()
	final_motion["rim_mps"]=tire.angular_velocity.length()*float(effective_spec().radius)
	# Read-only terminal position/active physical bounds, before freeze and
	# auto-ready relocate the tire. Regional and legacy boundary policies
	# differ; never assume the old compact map extents in QA.
	if tire.global_position.is_finite():
		final_motion["position"]=LabTrace.vec(tire.global_position)
		final_motion["ground_y"]=world.height(tire.global_position.x,tire.global_position.z)
		final_motion["physical_bounds"]=world.physical_bounds()
		final_motion["regional_map"]=world.regional_profile!=null
		final_motion["map_boundary_policy"]=world.map_boundary_policy()
		final_motion["outside_map"]=world.outside_map(tire.global_position)
	tire.freeze=true
	campaign_powerups.finish(self)
	_cancel_impact_cinematic("run_ended")
	if wildlife_orbit.active:
		event("wildlife_orbit_exit",{"duration_real_s":wildlife_orbit.elapsed,"reason":"run_ended"})
		wildlife_orbit.finish(camera)
	Engine.time_scale=1.0
	slow_time=0.0
	if next_gen_career and reason=="RUN COMPLETE":
		career_hits.observe(top_speed,distance)
		_career_claim_rewards()
	var score_distance:float=minf(distance,float(MountainWorld.BIOMES[biome].finish)-MountainWorld.START) if world.regional_profile else distance
	# Preserve the existing regional cap, but only pay a new rested PB delta
	# in next-gen. Legacy score behavior stays unchanged.
	final_motion["distance_bonus_cap_m"]=float(MountainWorld.BIOMES[biome].finish)-MountainWorld.START if world.regional_profile else null
	final_motion["score_distance_m"]=score_distance
	var bonus:=int(score_distance*2.0) if reason=="RUN COMPLETE" else 0
	if next_gen_career:
		final_motion["distance_bonus_policy"]="stage_rested_pb"
		final_motion["distance_pb_before_points"]=career_hits.rest_distance_points
		bonus=career_hits.claim_rest_distance(score_distance,reason)
		final_motion["distance_pb_after_points"]=career_hits.rest_distance_points
	stage_score+=bonus
	campaign_score+=bonus
	event("run_complete",{"reason":reason,"valley_seen":valley_seen,"final_motion":final_motion,"distance":distance,"bonus":bonus,"stage_score":stage_score,"campaign_score":campaign_score,"top_speed":top_speed,"jumps":jumps,"water_skips":water_skips,"water_entries":water_entries,"ponds_visited":visited_water_sites.size(),"path_length":total_path,"fixed_hits":fixed_hit_count,"aerial_hits":aerial_hits,"track_count":world.trail.run_count,"track_peak":world.trail.run_peak,"deformation_peak_squash":tire.deformation.peak_squash,"deformation_peak_stretch":tire.deformation.peak_stretch})
	if is_instance_valid(world.caldera_rock_landscape) and is_instance_valid(world.caldera_rock_landscape.distributed):event("caldera_geology_stream",world.caldera_rock_landscape.distributed.snapshot())
	if is_instance_valid(world.regional_upland_landscape):event("regional_upland_stream",world.regional_upland_landscape.snapshot())
	if reason!="UNSTABLE":_record_sample()
	state="RESULTS"
	if is_instance_valid(terrain_fx):terrain_fx.stop()
	_park_light_cartons(true)
	if is_instance_valid(world.scenery):world.scenery.freeze_motion(true)
	for body in world.debris.get_children(): body.freeze=true
	var passed:=stage_score>=int(MountainWorld.BIOMES[biome].target) and reason=="RUN COMPLETE"
	run_failed=reason!="RUN COMPLETE"
	var objective_met:=challenges.finish_attempt(self)
	if next_gen_career:
		var result:=career.finish(stage_score,objective_met,reason,campaign_powerups.active!=CampaignPowerups.Power.NONE or special_effect_type()>=0,career_hits.snapshot())
		passed=result.get("passed",false)
		run_stars=result.get("stars",0)
		var awarded:Array=result.get("tires",[])
		newly_unlocked=" + ".join(awarded)
		stage_stars=(career.progress.mastery_stars if career.mode==CareerRuntimeProfile.Progress.Mode.MASTERY else career.progress.clean_stars).duplicate()
		event("career_attempt_result",result)
		# Invalid solver state ends as a technical failure, with manual retry.
		if not exploration_mode and reason in ["RUN COMPLETE","OUT OF MAP"]:
			auto_return_remaining=AUTO_RETURN_SECONDS
			auto_return_elapsed=0.0
			event("career_auto_countdown",{"duration_real_s":AUTO_RETURN_SECONDS,"stage":biome,"score":stage_score,"hits":career_hits.hits.size(),"shots_left":shots,"passed":passed})
	elif passed:
		run_stars=mini(2,rating_for(stage_score,int(MountainWorld.BIOMES[biome].target),shots))
		if run_stars==2 and objective_met: run_stars=3
		if not practice_mode:
			stage_stars[biome]=maxi(stage_stars[biome],run_stars)
			_award_stage_unlock()
		event("stage_rating",{"stage":biome,"stars":run_stars,"shots_left":shots,"stage_score":stage_score,"target":int(MountainWorld.BIOMES[biome].target),"practice":practice_mode,"mission_complete":objective_met})
	event_label.text="%s  •  +%d DISTANCE%s%s" % [reason,bonus,"  •  STAGE CLEARED" if passed else "", "  •  UNLOCKED "+newly_unlocked.to_upper() if not newly_unlocked.is_empty() else ""]
	if exploration_mode:
		event_label.text="EXPLORATION  •  "+reason+"  •  NO CAREER RECORD  •  CONTINUE TO READY"
	elif next_gen_career:
		event_label.text+="  •  %d/%d HITS"%[career_hits.hits.size(),CareerHitLedger.HIT_GOALS[biome]]
		if not career.last_result.get("liveries",[]).is_empty():event_label.text+="  •  NEW LIVERY EARNED"
		if not passed and stage_score>=int(MountainWorld.BIOMES[biome].target) and career_hits.hits.size()<CareerHitLedger.HIT_GOALS[biome]:event_label.text+="  •  HIT MORE TARGETS"
		if CareerMissionReadout.enabled():
			event_label.text=CareerMissionReadout.result_line(career.last_result,biome,reason,bonus)
			if not newly_unlocked.is_empty():event_label.text+="  •  UNLOCKED "+newly_unlocked.to_upper()
			if not career.last_result.get("liveries",[]).is_empty():event_label.text+="  •  NEW LIVERY EARNED"
	if not next_gen_career and not capture_mode and not practice_mode:
		best_score=maxi(best_score,campaign_score)
		_save_progress()
	_update_hud()

func _cancel_auto_return(reason:String)->void:
	if auto_return_remaining>=0.0:
		auto_return_remaining=-1.0
		event("career_auto_cancel",{"reason":reason,"stage":biome,"score":stage_score,"hits":career_hits.hits.size(),"elapsed_real_s":auto_return_elapsed})

func advance(automatic:bool=false) -> void:
	if replaying: return
	if not automatic:_cancel_auto_return("manual continue")
	if state=="READY":
		if not automatic:launch()
	elif state=="RESULTS":
		if exploration_mode:
			explore_ready();return
		if next_gen_career and run_stars>0:
			var unlock_message:=newly_unlocked
			var mastery_earned:bool=career.last_result.get("mastery_unlocked",false)
			var next_stage:=career.progress.recommended_stage(career.mode)
			# Career/mastery follows the actual progression recommendation,
			# including weaker medals after the tour is complete. Practice
			# retains casual sequential mountain traversal.
			if career.mode==CareerRuntimeProfile.Progress.Mode.PRACTICE and career.progress.stage_available(biome+1,career.mode):next_stage=biome+1
			load_stage(next_stage,false)
			if mastery_earned:event_label.text="MASTERY UNLOCKED  •  CHOOSE TOUR IN GARAGE"
			elif not unlock_message.is_empty():event_label.text="UNLOCKED  "+unlock_message.to_upper().replace("_"," ")+"  •  NEXT MOUNTAIN READY"
		elif not next_gen_career and stage_score>=int(MountainWorld.BIOMES[biome].target) and not run_failed:
			load_stage(biome+1 if biome<MountainWorld.BIOMES.size()-1 else 0,biome==MountainWorld.BIOMES.size()-1)
		elif shots>0 or next_gen_career:
			# A new volley replenishes launches, not targets/equipment/score.
			# This eliminates silent score loss after the fifth missed shot.
			var refilled:=next_gen_career and shots<=0
			if refilled:
				shots=MAX_SHOTS
				career_hits.refill()
				event("career_volley_refill",{"volley":career_hits.volleys,"shots":shots,"score":stage_score,"hits":career_hits.hits.size()})
			prepare()
			if refilled:event_label.text="VOLLEY %d READY  •  %d POINTS / %d HITS RETAINED"%[career_hits.volleys,stage_score,career_hits.hits.size()]
			for frag in world.debris.get_children():
				if frag.visible: frag.freeze=false
		else: load_stage(biome,true)

func _record_sample() -> void:
	var sample: Dictionary={"tire":tire.transform,"camera":camera.transform,"fov":camera.fov,"lens":camera.lens_snapshot(),"shot":camera.shot,"targets":{},"light_cartons":{},"fragments":{},"birds":{},"animals":{},"payload_count":powers.scraps.size(),"deformation":tire.deformation.snapshot(),"surface_transfer":tire_finish.snapshot()}
	sample["route_rings"]=challenges.snapshot()
	if is_instance_valid(world.scenery):sample["scenery"]=world.scenery.snapshot()
	if biome==4 or world.has_irish_meadow_water() or (world.has_method("has_actual_dingle_pond_water") and bool(world.call("has_actual_dingle_pond_water"))): sample["lake"]=world.lake_snapshot()
	if is_instance_valid(world.caldera_vfx):sample["thermal"]=[world.caldera_vfx.char_damage,world.caldera_vfx.heat_level]
	if is_instance_valid(world.farm_props): sample["farm_sections"]=world.farm_props.snapshot()
	for target in world.targets.get_children():
		sample.targets[str(target.name)]=target.visible
		if is_instance_valid(target.light_body):sample.light_cartons[str(target.name)]=target.light_body.transform
		if is_instance_valid(target.moving_body):sample.light_cartons[str(target.name)]=target.moving_body.transform
		if target.kind>=3: sample.animals[str(target.name)]=target.animal_pose()
	for bird in world.birds: sample.birds[bird.bird_id]=bird.snapshot()
	for chunk in world.debris.get_children():
		if chunk.visible: sample.fragments[str(chunk.name)]=chunk.transform
	replay_samples.append(sample)
	if replay_samples.size()>REPLAY_SAMPLE_LIMIT:replay_samples.pop_front()

func start_replay() -> void:
	if state!="RESULTS" or replaying or replay_samples.size()<2: return
	_cancel_auto_return("replay")
	challenges.settle_visuals()
	_record_sample()
	replay_end=replay_samples.back()
	replay_index=0
	replay_accum=0
	world.freeze_wildlife_impacts(true)
	if is_instance_valid(terrain_fx):terrain_fx.stop();terrain_fx.hide()
	replaying=true
	event("replay_start",{"frames":replay_samples.size()})
	event_label.text="RECENT HIGHLIGHT REPLAY" if replay_samples.size()>=REPLAY_SAMPLE_LIMIT else "HIGHLIGHT REPLAY"
	_update_hud()

func _apply_frame(frame: Dictionary) -> void:
	tire.transform=frame.tire
	if is_instance_valid(world.caldera_lava_geometry):
		var lava_spec:=effective_spec();world.caldera_lava_geometry.set_subject(tire.position,float(lava_spec.radius),float(lava_spec.width))
	world.sync_region(tire.position)
	if frame.has("deformation"): tire.deformation.apply(rubber,frame.deformation)
	if frame.has("surface_transfer"): tire_finish.apply_snapshot(frame.surface_transfer)
	if frame.has("thermal"):
		rubber.set_shader_parameter("thermal_char",float(frame.thermal[0]))
		rubber.set_shader_parameter("thermal_heat",float(frame.thermal[1]))
	camera.transform=frame.camera
	camera.fov=frame.fov
	if frame.has("shot"): camera.shot=int(frame.shot) as DescentCamera.Shot
	if frame.has("lens"): camera.restore_lens(frame.lens,world)
	for i in powers.scraps.size():
		if is_instance_valid(powers.scraps[i]): powers.scraps[i].visible=i<int(frame.get("payload_count",0))
	if frame.has("route_rings"):challenges.restore_visuals(frame.route_rings)
	if frame.has("scenery") and is_instance_valid(world.scenery):world.scenery.restore(frame.scenery)
	if frame.has("lake"): world.apply_lake_snapshot(frame.lake)
	if frame.has("farm_sections") and is_instance_valid(world.farm_props): world.farm_props.apply_snapshot(frame.farm_sections)
	for target in world.targets.get_children():
		target.visible=frame.targets.get(str(target.name),false)
		if is_instance_valid(target.light_body) and frame.get("light_cartons",{}).has(str(target.name)):target.light_body.transform=frame.light_cartons[str(target.name)]
		if is_instance_valid(target.moving_body) and frame.get("light_cartons",{}).has(str(target.name)):target.moving_body.transform=frame.light_cartons[str(target.name)]
		if frame.animals.has(str(target.name)): target.apply_animal_pose(frame.animals[str(target.name)])
	for bird in world.birds:
		if frame.birds.has(bird.bird_id): bird.apply_snapshot(frame.birds[bird.bird_id])
	for chunk in world.debris.get_children():
		chunk.visible=frame.fragments.has(str(chunk.name))
		if chunk.visible: chunk.transform=frame.fragments[str(chunk.name)]

func _play_replay(delta: float) -> void:
	# A replay can start only after a genuine result. Never transform a
	# still-live tire from an empty replay end frame if called too early.
	if not replaying or replay_end.is_empty():return
	replay_accum+=delta*12.0
	while replay_accum>=1.0:
		replay_accum-=1.0
		replay_index+=1
	if replay_index>=replay_samples.size():
		_apply_frame(replay_end)
		world.freeze_wildlife_impacts(false)
		if is_instance_valid(terrain_fx):terrain_fx.show()
		replaying=false
		camera.initialized=false
		event_label.text="REPLAY COMPLETE"
		event("replay_end")
		_update_hud()
	else:
		var old_shot:=camera.shot
		_apply_frame(replay_samples[replay_index])
		if camera.shot!=old_shot: _update_hud()

func _unhandled_input(e: InputEvent) -> void:
	if exploration_mode and is_instance_valid(exploration_panel):
		if exploration_panel.visible:
			if e is InputEventKey and e.pressed and not e.echo and (e.keycode==KEY_ESCAPE or (e.keycode==KEY_G if NavigationClarity.enabled_for(self) else e.keycode==KEY_F7)):exploration_panel.close()
			get_viewport().set_input_as_handled();return
		if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_F7 and not NavigationClarity.enabled_for(self):
			exploration_panel.open();get_viewport().set_input_as_handled();return
	if next_gen_career and is_instance_valid(career_panel) and career_panel.visible:
		if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_G,KEY_F8,KEY_ESCAPE]: career_panel.hide()
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(mode_hub) and mode_hub.visible:
		if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_F8,KEY_ESCAPE]: mode_hub.hide()
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(garage_panel) and garage_panel.visible:
		if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_G,KEY_ESCAPE]: garage_panel.hide()
		get_viewport().set_input_as_handled()
		return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_SPACE: advance()
			KEY_R:
				if exploration_mode:
					if state!="RUNNING":explore_switch_stage(biome)
				else:load_stage(biome,true)
			KEY_C:
				if state=="RESULTS":_cancel_auto_return("camera inspect")
				camera.cycle()
				event("camera_manual",{"mode":camera.manual})
			KEY_P:
				if state=="RUNNING":
					_toggle_pause()
				elif state=="RESULTS":_cancel_auto_return("hold result")
			KEY_F11:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8,KEY_9: _select_tire(e.keycode-KEY_1)
			KEY_0: _select_tire(9)
			KEY_B: powers.boost(self)
			KEY_Q: _activate_selected_ability()
			KEY_T:
				if state=="READY":challenges.start_timing()
			KEY_G:
				if state=="READY": _toggle_garage()
			KEY_F1,KEY_F2,KEY_F3,KEY_F4,KEY_F5,KEY_F6:
				# Explicit stage practice shortcuts, reset campaign.
				if exploration_mode:explore_switch_stage(e.keycode-KEY_F1)
				elif next_gen_career: _career_set_stage(e.keycode-KEY_F1,CareerRuntimeProfile.Progress.Mode.PRACTICE)
				else:
					practice_mode=true
					load_stage(e.keycode-KEY_F1,true)
			KEY_V: start_replay()
			KEY_F8:
				if state=="RUNNING" and not paused: _toggle_pause()
				_toggle_modes()
			KEY_F9:
				if exploration_mode:explore_switch_stage(0)
				elif next_gen_career: _career_set_stage(0,CareerRuntimeProfile.Progress.Mode.CAREER)
				else:
					practice_mode=false
					load_stage(0,true)
			KEY_F10:
				get_viewport().set_input_as_handled()
				get_tree().change_scene_to_file("res://scenes/tire_lab.tscn")
				return
			KEY_L:
				lens_effects_enabled=not lens_effects_enabled
				if is_instance_valid(lens_fx):
					lens_fx.allowed=lens_effects_enabled
					if not lens_effects_enabled:lens_fx.clear()
				event("lens_effects",{"enabled":lens_effects_enabled})
			KEY_M:
				foley.muted=not foley.muted
				event("mute",{"muted":foley.muted})
		get_viewport().set_input_as_handled()
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and state=="READY":
		if e.pressed:
			dragging=true
			drag_start=e.position
			drag_start_aim=control_aim()
			drag_start_speed=speed
		elif dragging:
			dragging=false
			launch()
	if e is InputEventMouseMotion and dragging:
		if _radial_launch():
			aim_slider.value=fposmod(rad_to_deg(drag_start_aim)+90.0+(e.position.x-drag_start.x)*.20,360.0)
		else:aim_slider.value=clampf(rad_to_deg(drag_start_aim)+(e.position.x-drag_start.x)*0.20,aim_slider.min_value,aim_slider.max_value)
		power_slider.value=clampf(drag_start_speed+(drag_start.y-e.position.y)*0.045,power_slider.min_value,power_slider.max_value)

func _toggle_pause() -> void:
	paused=not paused
	# User pause freezes the clock. Restore the exact previous authoritative
	# factor on resume; UI is not left at a stale slow-motion scale.
	if _fixed_space_cinematic_gate_enabled():
		fixed_space_cinematic_gate.restore();Engine.time_scale=1.
	elif _physics_cinematic_clock_enabled():Engine.time_scale=1. if paused else minf(cinematic_factor,campaign_powerups.time_factor())
	world.freeze_wildlife_impacts(paused)
	if paused and is_instance_valid(terrain_fx):terrain_fx.stop()
	_park_light_cartons(paused)
	if is_instance_valid(world.scenery):world.scenery.freeze_motion(paused)
	foley.pause_wildlife(paused)
	if paused:
		saved_velocity=tire.linear_velocity
		saved_spin=tire.angular_velocity
		tire.freeze=true
		paused_fragments.clear()
		for b in world.debris.get_children():
			paused_fragments[b.name]=[b.linear_velocity,b.angular_velocity]
			b.freeze=true
		event_label.text="PAUSED  •  PRESS P TO RESUME"
	else:
		tire.freeze=false
		tire.linear_velocity=saved_velocity
		tire.angular_velocity=saved_spin
		for b in world.debris.get_children():
			if b.visible: b.freeze=false
			if paused_fragments.has(b.name):
				b.linear_velocity=paused_fragments[b.name][0]
				b.angular_velocity=paused_fragments[b.name][1]
		event_label.text="DESCENT IN PROGRESS"
	event("pause",{"paused":paused})

func _tire_available(index: int) -> bool:
	return index>=0 and index<TireSpec.SPECS.size() and (practice_mode or unlocked.has(index))

func _award_stage_unlock() -> void:
	furthest_stage=maxi(furthest_stage,biome+1)
	for index in TireSpec.UNLOCK_ORDER:
		if TireSpec.UNLOCK_STAGE[index]<=furthest_stage and not unlocked.has(index):
			unlocked.append(index)
			var earned: String=TireSpec.SPECS[index].name
			newly_unlocked+=(" + " if not newly_unlocked.is_empty() else "")+earned
			event("tire_unlocked",{"tire":earned,"index":index,"cleared_stage":biome})

func _save_progress() -> void:
	if DeveloperSandboxSession.enabled:return
	var data:=ConfigFile.new()
	data.set_value("scores","best",best_score)
	data.set_value("progress","furthest_stage",furthest_stage)
	data.set_value("progress","stage_stars",stage_stars)
	data.save("user://descent_scores.cfg")

static func rating_for(score: int,goal: int,remaining: int) -> int:
	if score<goal: return 0
	if score>=ceili(goal*1.15):
		return 3 if remaining>=3 else 2
	return 1

# Cosmetic changes swap only shader parameters. No body rebuild, launch
# reset, score mutation or collision/traction changes.
func _apply_career_fitting()->void:
	if not next_gen_career or state!="READY" or not is_instance_valid(tire):return
	var s:=career.spec()
	if career.install_ready_fitting(tire,tire_visual,s,world.surface_kind(tire.position.x,tire.position.z)):
		tire.deformation.configure(s,tire_index)
		event("career_mechanical_fitting_ready",{"fitting_id":career.resolved_fitting_id(),"mass_kg":tire.mass,"inertia":LabTrace.vec(tire.inertia),"bounce":tire.physics_material_override.bounce,"friction":tire.physics_material_override.friction})
		_draw_aim();_update_hud()

func _apply_career_livery()->void:
	if not next_gen_career or state!="READY" or not is_instance_valid(tire_visual):return
	CareerRuntimeProfile.apply_livery_material(rubber,career.selected_id,career.livery_for())
	event("career_livery_equipped",{"tire_id":career.selected_id,"design_id":career.livery_for(),"cosmetic_only":true})

func _select_tire(index: int) -> void:
	if exploration_mode:
		if is_instance_valid(exploration_panel):exploration_panel.open()
		return
	if next_gen_career:
		if state!="READY" or shots<MAX_SHOTS or not career.select(index):
			tire_menu.select(CareerRuntimeProfile.Progress.TIRE_IDS.find(career.selected_id))
			return
		campaign_powerups.configure_career(self)
		prepare()
		if is_instance_valid(career_panel):career_panel.refresh(career_panel.visible)
		return
	if state!="READY" or index<0 or index>=TireSpec.SPECS.size(): return
	if not _tire_available(index):
		event_label.text="LOCKED  •  CLEAR STAGE %d TO EARN %s"%[TireSpec.UNLOCK_STAGE[index],TireSpec.SPECS[index].name.to_upper()]
		tire_menu.select(tire_index)
		event("tire_locked",{"index":index,"requires":TireSpec.UNLOCK_STAGE[index]})
		return
	tire_index=index
	tire_menu.select(index)
	prepare()
	if is_instance_valid(garage_panel): garage_panel.refresh()

func _hud() -> void:
	var layer:=CanvasLayer.new()
	add_child(layer)
	var root:=Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter=Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	# Left identity card, right score card; the middle remains an unobstructed view.
	var identity:=PanelContainer.new()
	identity.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	identity.offset_left=24
	identity.offset_top=19
	identity.offset_right=680
	identity.add_theme_stylebox_override("panel",_card_style(Color("#15202b"),0.88,Color("#d79b45")))
	identity.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.add_child(identity)
	var left:=VBoxContainer.new()
	left.mouse_filter=Control.MOUSE_FILTER_IGNORE
	identity.add_child(left)
	var brand:=_label("TIRE CHAOS    /    REFORGED",18,Color("#ffbc57"))
	left.add_child(brand)
	heading=_label("",31,Color("#ffffff"))
	left.add_child(heading)
	subheading=_label("",16,Color("#c1d5e0"))
	left.add_child(subheading)
	camera_badge=_label("",15,Color("#a3e4ff"))
	left.add_child(camera_badge)
	unlock_label=_label("",16,Color("#f8ce81"))
	left.add_child(unlock_label)
	var score_card:=PanelContainer.new()
	score_card.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	score_card.offset_left=-390
	score_card.offset_right=-24
	score_card.offset_top=19
	score_card.add_theme_stylebox_override("panel",_card_style(Color("#15202b"),0.91,Color("#d79b45")))
	score_card.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.add_child(score_card)
	var right:=VBoxContainer.new()
	right.mouse_filter=Control.MOUSE_FILTER_IGNORE
	score_card.add_child(right)
	right.add_child(_label("STAGE SCORE",16,Color("#a7c8d6")))
	score_label=_label("",35,Color("#fff4d5"))
	right.add_child(score_label)
	progress_meter=_meter(100.0)
	right.add_child(progress_meter)
	metrics=_label("",16,Color("#eaf3f8"))
	right.add_child(metrics)
	var mid:=CenterContainer.new()
	mid.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	mid.offset_top=190
	mid.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.add_child(mid)
	event_label=_label("",23,Color("#ffd77c"))
	mid.add_child(event_label)

	var motion:=PanelContainer.new()
	motion.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	motion.offset_left=24
	motion.offset_right=322
	motion.offset_top=-320
	motion.offset_bottom=-145
	motion.add_theme_stylebox_override("panel",_card_style(Color("#14202a"),0.88,Color("#429fcc")))
	motion.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.add_child(motion)
	var motion_col:=VBoxContainer.new()
	motion_col.mouse_filter=Control.MOUSE_FILTER_IGNORE
	motion.add_child(motion_col)
	motion_col.add_child(_label("LIVE TELEMETRY",15,Color("#8ed8f7")))
	speed_label=_label("000 km/h",42,Color("#ffffff"))
	motion_col.add_child(speed_label)
	speed_meter=_meter(200.0)
	motion_col.add_child(speed_meter)
	heading_label=_label("",16,Color("#c5dbe6"))
	motion_col.add_child(heading_label)

	impact_card=PanelContainer.new()
	impact_card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	impact_card.offset_left=-418
	impact_card.offset_right=-24
	impact_card.offset_top=-347
	impact_card.offset_bottom=-145
	impact_card.add_theme_stylebox_override("panel",_card_style(Color("#251e1a"),0.90,Color("#d79b45")))
	impact_card.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.add_child(impact_card)
	var hits:=VBoxContainer.new()
	hits.mouse_filter=Control.MOUSE_FILTER_IGNORE
	impact_card.add_child(hits)
	impact_title=_label("IMPACT ANALYTICS",15,Color("#f6cc82"))
	hits.add_child(impact_title)
	combo_label=_label("×1.0   COMBO 0",32,Color("#fff5d8"))
	hits.add_child(combo_label)
	force_label=_label("— kN   EST. LOAD",26,Color("#ffcf83"))
	hits.add_child(force_label)
	impact_detail=_label("Awaiting first impact",16,Color("#c6d9e3"))
	hits.add_child(impact_detail)
	# The new vector HUD takes over the visual presentation. The labels above
	# retain the game state/accessibility data without creating debug panels.
	identity.hide()
	score_card.hide()
	mid.hide()
	motion.hide()
	impact_card.hide()
	hud_art=CinematicHUDArt.new() if HUDMotionReview.active() else DescentHUDArt.new()
	hud_art.game=self
	root.add_child(hud_art)
	hud_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bottom:=PanelContainer.new()
	launch_controls=bottom
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top=-126
	bottom.offset_left=24
	bottom.offset_right=-24
	bottom.offset_bottom=-18
	var style:=StyleBoxFlat.new()
	style.bg_color=Color(0.026,0.039,0.055,0.91)
	style.corner_radius_top_left=12
	style.corner_radius_top_right=12
	style.corner_radius_bottom_left=12
	style.corner_radius_bottom_right=12
	style.content_margin_left=18
	style.content_margin_right=18
	style.content_margin_top=12
	style.content_margin_bottom=10
	if HUDMotionReview.active():
		style=HUDMotionReview.panel_style(HUDMotionReview.ACCENT,.77)
		bottom.theme=HUDMotionReview.control_theme()
	bottom.add_theme_stylebox_override("panel",style)
	root.add_child(bottom)
	var col:=VBoxContainer.new()
	bottom.add_child(col)
	var line:=HBoxContainer.new()
	line.add_theme_constant_override("separation",16)
	col.add_child(line)
	tire_menu=OptionButton.new()
	if next_gen_career:
		for name in CareerRuntimeProfile.Progress.TIRE_LABELS: tire_menu.add_item(name)
	else:
		for spec in TireSpec.SPECS: tire_menu.add_item(spec.name)
	tire_menu.item_selected.connect(_select_tire)
	line.add_child(tire_menu)
	garage_button=Button.new()
	garage_button.text="GARAGE  ▦"
	garage_button.custom_minimum_size=Vector2(105,42)
	garage_button.pressed.connect(_toggle_garage)
	line.add_child(garage_button)
	var modes_button:=Button.new()
	modes_button.text="MODES"
	modes_button.custom_minimum_size=Vector2(72,42)
	modes_button.pressed.connect(_toggle_modes)
	if NavigationClarity.enabled_for(self):
		modes_button.name="CareerModesButton"
		modes_button.tooltip_text="Open Main Menu / choose game mode (F8)"
		garage_button.tooltip_text="Open Exploration Map (G)" if exploration_mode else "Open Career Garage (G)"
	line.add_child(modes_button)
	power_slider=_slider(line,"LAUNCH POWER",2,14,speed)
	power_readout=power_slider.get_parent().get_child(0)
	if HUDMotionReview.active():HUDMotionReview.decorate_slider(power_slider,HUDMotionReview.ACCENT)
	power_slider.value_changed.connect(func(v: float):
		speed=v
		_draw_aim())
	aim_slider=_slider(line,"DIRECTION °",-180,180,0)
	aim_readout=aim_slider.get_parent().get_child(0)
	if HUDMotionReview.active():HUDMotionReview.decorate_slider(aim_slider,HUDMotionReview.CYAN)
	aim_slider.value_changed.connect(func(v: float):
		aim=deg_to_rad(v-90.) if _radial_launch() else DingleCrest.world_yaw(deg_to_rad(v),dingle_crest_active)
		if state=="READY":
			tire.rotation.y=-aim
			if next_gen_career:
				tire.position.y=FreeExplorePlacement.seat_y(world,Vector2(tire.position.x,tire.position.z),base_tire_spec(),aim) if exploration_mode and exploration_origin.is_finite() else CareerLaunch.seated_y(world,tire.position.x,tire.position.z,base_tire_spec(),aim)
				last_position=tire.position
			_draw_aim())
	launch_button=Button.new()
	launch_button.text="LAUNCH  ▶"
	launch_button.custom_minimum_size=Vector2(125,52)
	launch_button.add_theme_font_size_override("font_size",19)
	for state_name in ["normal","hover","pressed"]:
		var bs:=StyleBoxFlat.new()
		bs.bg_color=Color("#ff793e") if state_name=="normal" else Color("#ffb061") if state_name=="hover" else Color("#da5a25")
		bs.corner_radius_top_left=6
		bs.corner_radius_top_right=6
		bs.corner_radius_bottom_left=6
		bs.corner_radius_bottom_right=6
		launch_button.add_theme_stylebox_override(state_name,bs)
	launch_button.add_theme_color_override("font_color",Color("#111c26"))
	launch_button.add_theme_color_override("font_hover_color",Color("#111c26"))
	launch_button.pressed.connect(launch)
	line.add_child(launch_button)
	next_button=Button.new()
	next_button.pressed.connect(advance)
	line.add_child(next_button)
	replay_button=Button.new()
	replay_button.text="REPLAY"
	replay_button.pressed.connect(start_replay)
	line.add_child(replay_button)
	if next_gen_career and ExperimentalFeatures.runtime_requested(&"career_launch_instrument"):
		career_launch_instrument=CareerLaunchInstrument.new()
		career_launch_instrument.configure(aim_slider,power_slider)
		col.add_child(career_launch_instrument)
		career_launch_instrument.hide()
		career_launch_original_line=line
		career_launch_original_index=launch_button.get_index()
		career_launch_original_button_vflags=launch_button.size_flags_vertical
		career_launch_original_grow=bottom.grow_vertical
	controls=_label("DRAG / RELEASE   ·   SPACE Launch / Continue   ·   C Camera   ·   P Pause / Hold Result   ·   R RESET STAGE/SCORE   ·   F8 Garage   ·   V Replay   ·   M Sound   ·   F12 Settings" if next_gen_career else "DRAG / RELEASE   ·   SPACE Launch / Continue   ·   C Camera   ·   P Pause   ·   R Restart   ·   F1–F6 Practice   ·   F8 Modes   ·   F9 Campaign   ·   V Replay   ·   G Garage   ·   M Sound   ·   F10 Tutorial   ·   F12 Settings",13,Color("#cddbe7"))
	if exploration_mode:controls.text="DRAG / RELEASE  ·  SPACE Release / Continue  ·  F7 Explore Map  ·  C Camera  ·  P Pause  ·  V Replay  ·  F12 Settings  ·  NO CAREER RECORDS"
	if HUDMotionReview.active():controls.add_theme_constant_override("outline_size",2)
	if NavigationClarity.enabled_for(self):
		controls.text=NavigationClarity.short_help(exploration_mode)
		controls.tooltip_text=NavigationClarity.full_help(exploration_mode)
		controls.add_theme_font_size_override("font_size",15)
		controls.add_theme_constant_override("outline_size",2)
		launch_button.tooltip_text=NavigationClarity.full_help(exploration_mode)
	col.add_child(controls)
	if is_instance_valid(career_launch_instrument):
		career_launch_original_help=controls.text
		career_launch_original_tooltip=controls.tooltip_text
		career_launch_original_wrap=controls.autowrap_mode
	var special_row:=HBoxContainer.new()
	special_row.add_theme_constant_override("separation",10)
	col.add_child(special_row)
	powerup_menu=OptionButton.new()
	powerup_menu.custom_minimum_size.x=204
	for label in CampaignPowerups.LABELS:powerup_menu.add_item(label)
	powerup_menu.item_selected.connect(func(index:int):
		campaign_powerups.choose(self,index)
		_update_hud())
	special_row.add_child(powerup_menu)
	if next_gen_career:
		powerup_menu.hide()
		career_equip_menu=OptionButton.new()
		career_equip_menu.custom_minimum_size.x=204
		for label in CareerRuntimeProfile.CHOICE_LABELS:career_equip_menu.add_item(label)
		career_equip_menu.item_selected.connect(_career_equip)
		special_row.add_child(career_equip_menu)
	timing_button=Button.new()
	timing_button.text="T  •  TIME RELEASE"
	timing_button.pressed.connect(func():challenges.start_timing())
	special_row.add_child(timing_button)
	timing_meter=_meter(1.0)
	timing_meter.custom_minimum_size=Vector2(95,18)
	special_row.add_child(timing_meter)
	var special_hint:=_label("ONE EARNED EQUIP  •  Q ACTION / B BOOST" if next_gen_career else "PERFECT AT CENTER  •  Q ACTIVATES TIMED POWER",14,Color("#cddbe7"))
	if HUDMotionReview.active():special_hint.add_theme_constant_override("outline_size",2)
	special_row.add_child(special_hint)
	if exploration_mode:
		career_equip_menu.hide();timing_button.hide();timing_meter.hide();special_hint.hide()
		if not OS.has_feature("web"):special_row.hide()
	if OS.has_feature("web"):
		special_hint.hide()
		for item in [["POWER UP",func():_activate_selected_ability()],["CAMERA",func():camera.cycle()],["PAUSE",func():
			if state=="RUNNING": _toggle_pause()],["RESTART",func():load_stage(biome,true)]]:
			if exploration_mode and item[0]=="POWER UP":continue
			var action:=Button.new()
			action.text=item[0]
			action.pressed.connect(item[1])
			special_row.add_child(action)
	bottom.offset_top=-174
	if is_instance_valid(career_launch_instrument):
		career_launch_instrument.configure_compact_actions(col,line,special_row,controls,special_hint)
	if next_gen_career and not exploration_mode and ExperimentalFeatures.runtime_requested(&"career_stock_compact_ready"):
		career_stock_layout=CareerStockReadyLayout.new()
		career_stock_layout.configure(bottom,col,line,special_row,controls,special_hint,aim_slider,power_slider,launch_button)
	# One responsive layout owns every objective/equip line. Never position
	# two independently anchored labels on top of a multiline mission.
	objective_column=VBoxContainer.new()
	objective_column.name="CareerObjectiveStack"
	objective_column.mouse_filter=Control.MOUSE_FILTER_IGNORE
	objective_column.add_theme_constant_override("separation",2)
	root.add_child(objective_column)
	mission_status=_objective_label(15,Color("#ffe09b"))
	objective_column.add_child(mission_status)
	career_objectives=_objective_label(14,Color("#f5d89d"))
	career_objectives.visible=next_gen_career
	objective_column.add_child(career_objectives)
	powerup_status=_objective_label(14,Color("#a3e4ff"))
	objective_column.add_child(powerup_status)
	root.resized.connect(func():_layout_objectives(root.size))
	_layout_objectives(root.size)
	garage_panel=TireGarage.new()
	garage_panel.game=self
	root.add_child(garage_panel)
	garage_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mode_hub=TireModeHub.new()
	mode_hub.game=self
	root.add_child(mode_hub)
	mode_hub.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if next_gen_career:
		career_panel=preload("res://scripts/career_garage.gd").new()
		career_panel.game=self
		root.add_child(career_panel)
		career_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _objective_label(px:int,tint:Color)->Label:
	var label:=_label("",px,tint)
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_shadow_color",Color(0,0,0,0.92))
	label.add_theme_constant_override("shadow_offset_x",2)
	label.add_theme_constant_override("shadow_offset_y",2)
	if HUDMotionReview.active():label.add_theme_constant_override("outline_size",2)
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	return label

func _layout_objectives(viewport_size:Vector2)->void:
	if not is_instance_valid(objective_column) or viewport_size.x<=0.0 or viewport_size.y<=0.0:return
	var span:=DescentHUDArt.objective_span(viewport_size)
	objective_column.position=Vector2(span.x,20.0)
	objective_column.size.x=maxf(120.0,span.y-span.x)

func _toggle_garage()->void:
	if exploration_mode:
		if is_instance_valid(exploration_panel):exploration_panel.open()
		return
	if next_gen_career:
		if state=="READY" or state=="RESULTS":
			_cancel_auto_return("garage")
			career_panel.toggle()
	else: garage_panel.toggle()

func _toggle_modes()->void:
	if NavigationClarity.enabled_for(self):
		var nav:=get_node_or_null("/root/ModeNavigation")
		if is_instance_valid(nav):nav.open_modes();return
		mode_hub.toggle();return
	if next_gen_career:
		if state=="READY" or state=="RESULTS":
			_cancel_auto_return("garage")
			career_panel.toggle()
	else: mode_hub.toggle()

func _activate_selected_ability()->bool:
	if next_gen_career and special_effect_type()==TireSpec.Type.ROCKET:return powers.boost(self)
	return campaign_powerups.activate(self)

func _career_equip(index:int)->bool:
	if not next_gen_career:return false
	if state!="READY" or shots<MAX_SHOTS or not career.choose_equip(index):
		if is_instance_valid(career_equip_menu):career_equip_menu.select(career.selected_choice)
		return false
	campaign_powerups.configure_career(self)
	event("career_equip_selected",{"career_mode":career.mode,"career_tire_id":career.selected_id,"career_ability_id":CareerRuntimeProfile.CHOICE_IDS[index],"career_equip_choice":index,"stock":campaign_powerups.stock.duplicate()})
	prepare()
	return true

func garage_route_selection()->int:
	if next_gen_career and career.progress.stage_available(garage_route_hint,career.mode):return garage_route_hint
	return biome

func _career_set_stage(stage:int,mode:int)->bool:
	if exploration_mode:return false
	if not next_gen_career or state=="RUNNING" or not career.progress.stage_available(stage,mode):return false
	if not career.set_mode(mode):return false
	garage_route_hint=-1
	practice_mode=mode==CareerRuntimeProfile.Progress.Mode.PRACTICE
	stage_stars=(career.progress.mastery_stars if mode==CareerRuntimeProfile.Progress.Mode.MASTERY else career.progress.clean_stars).duplicate()
	load_stage(stage,true)
	return true

func _card_style(base: Color,opacity: float,accent: Color) -> StyleBoxFlat:
	var style:=StyleBoxFlat.new()
	style.bg_color=Color(base.r,base.g,base.b,opacity)
	style.border_color=accent
	style.border_width_left=3
	style.border_width_bottom=1
	style.border_width_top=1
	style.border_width_right=1
	style.corner_radius_top_left=10
	style.corner_radius_top_right=10
	style.corner_radius_bottom_left=10
	style.corner_radius_bottom_right=10
	style.content_margin_left=15
	style.content_margin_right=15
	style.content_margin_top=10
	style.content_margin_bottom=10
	return style

func _meter(maximum: float) -> ProgressBar:
	var bar:=ProgressBar.new()
	bar.max_value=maximum
	bar.show_percentage=false
	bar.custom_minimum_size.y=8.0
	bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var bg:=StyleBoxFlat.new()
	bg.bg_color=Color("#354754")
	bg.corner_radius_top_left=4
	bg.corner_radius_bottom_left=4
	bg.corner_radius_top_right=4
	bg.corner_radius_bottom_right=4
	var fill:=bg.duplicate() as StyleBoxFlat
	fill.bg_color=Color("#f0ba60")
	bar.add_theme_stylebox_override("background",bg)
	bar.add_theme_stylebox_override("fill",fill)
	return bar

func _slider(parent: Node,label: String,lo: float,hi: float,val: float) -> HSlider:
	var col:=VBoxContainer.new()
	col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(col)
	col.add_child(_label(label,13,Color("#cddbe7")))
	var s:=HSlider.new()
	s.min_value=lo
	s.max_value=hi
	s.step=0.1
	s.value=val
	s.custom_minimum_size=Vector2(95,18)
	col.add_child(s)
	return s

func _label(s: String,size: int,color: Color) -> Label:
	var l:=Label.new()
	l.text=s
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",color)
	l.add_theme_color_override("font_outline_color",Color(0.015,0.02,0.025,0.95))
	l.add_theme_constant_override("outline_size",6)
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return l

func _update_hud() -> void:
	if not is_instance_valid(heading) or not is_instance_valid(tire): return
	var profile: Dictionary=MountainWorld.BIOMES[biome]
	heading.text="%02d / %02d   %s" % [biome+1,MountainWorld.BIOMES.size(),"KILAUEA / 2018" if world.regional_profile is KilaueaSurveyRegion else profile.name]
	subheading.text="Historical survey • fictional lava hazards" if world.regional_profile is KilaueaSurveyRegion else profile.subtitle
	camera_badge.text=("EXPLORE  /  NO RECORDS  /  " if exploration_mode else ("PRACTICE  /  " if practice_mode else "CAMPAIGN  /  "))+DescentCamera.LABELS[camera.shot]+("  ·  "+surface_name if state=="RUNNING" else "")+("  ·  SLOW MOTION %.1f×"%cinematic_factor if slow_time>0 else "")
	if next_gen_career:
		camera_badge.text=CareerRuntimeProfile.MODES[career.mode].to_upper()+" / "+DescentCamera.LABELS[camera.shot]
		var available:=career.progress.available_tires_for_mode(career.mode)
		var next:=career.progress.next_tire()
		unlock_label.text="DEV SANDBOX  ·  ALL 15 TIRES" if career.progress.developer_sandbox else ("EXPLORE  •  ALL 15 TIRES  •  F7 MAP" if exploration_mode else "GARAGE  %d/15  ·  %s"%[career.progress.available_tires().size(),"ALL TIRES EARNED" if next.is_empty() else career.progress.tire_gate_text(next)])
		var signature:=str(available)+career.selected_id+str(career.mode)
		if signature!=garage_signature:
			garage_signature=signature
			for i in CareerRuntimeProfile.Progress.TIRE_IDS.size():
				var id:String=CareerRuntimeProfile.Progress.TIRE_IDS[i]
				var enabled:=id in available
				tire_menu.set_item_text(i,CareerRuntimeProfile.Progress.TIRE_LABELS[i] if enabled else "LOCKED  "+CareerRuntimeProfile.Progress.TIRE_LABELS[i])
				tire_menu.set_item_disabled(i,not enabled)
			tire_menu.select(CareerRuntimeProfile.Progress.TIRE_IDS.find(career.selected_id))
	else:
		var next_tire: String="ALL TIRES EARNED"
		for index in TireSpec.UNLOCK_ORDER:
			if not unlocked.has(index):
				next_tire="NEXT  "+TireSpec.SPECS[index].name.to_upper()+"  /  CLEAR "+str(TireSpec.UNLOCK_STAGE[index])
				break
		unlock_label.text="GARAGE  %d/10  ·  %s"%[unlocked.size(),next_tire] if not practice_mode else "PRACTICE GARAGE  ·  ALL 10 TIRES AVAILABLE"
		var signature: String=str(unlocked)+":"+str(practice_mode)+":"+str(tire_index)
		if signature!=garage_signature:
			garage_signature=signature
			for index in TireSpec.SPECS.size():
				var available:=_tire_available(index)
				var title: String=TireSpec.SPECS[index].name if available else "LOCKED  "+TireSpec.SPECS[index].name+"  /  "+str(TireSpec.UNLOCK_STAGE[index])
				tire_menu.set_item_text(index,title)
				tire_menu.set_item_disabled(index,not available)
			tire_menu.select(tire_index)
	var v: Vector3=tire.linear_velocity
	var kmh:=v.length()*3.6
	power_readout.text="LAUNCH / %.1f m/s"%speed+" · "+CareerLaunch.displayed_energy(base_tire_spec(),tire.inertia,speed) if next_gen_career else "LAUNCH POWER  /  %.1f m/s"%speed
	aim_readout.text="COMPASS  /  %03.0f°"%fposmod(rad_to_deg(aim)+90.0,360.0) if _radial_launch() else "DIRECTION  /  %+.1f°"%rad_to_deg(control_aim())
	speed_label.text="%03d km/h"%roundi(kmh)
	speed_meter.value=clampf(kmh,0.0,200.0)
	var direction_deg:=rad_to_deg(aim) if state=="READY" else rad_to_deg(atan2(v.z,v.x))
	if _radial_launch():direction_deg=fposmod(direction_deg+90.0,360.0)
	var heading_text:=("%03.0f°"%direction_deg) if _radial_launch() else ("%+.0f°"%direction_deg)
	heading_label.text="HEADING  %s  ·  %d RPM
PATH  %dm   /   TOP  %d km/h"%[heading_text,roundi(tire.angular_velocity.length()*60.0/TAU),roundi(total_path),roundi(top_speed*3.6)]
	var active_combo:=combo if time-last_hit<=2.0 else 0
	combo_label.text="×%.1f   COMBO %02d"%[MULTIPLIERS[clampi(active_combo-1,0,4)],active_combo]
	force_label.text=ImpactReadout.load(last_force_kn,last_impulse>0.0) if ImpactReadout.active() else ("%.1f kN   EST. LOAD"%last_force_kn if last_impulse>0.0 else "— kN   EST. LOAD")
	impact_detail.text=("LAST: "+last_impact_kind+"
%0.0f km/h  ·  %0.0f N·s"%[last_impact_speed,last_impulse]) if last_impact_kind!="—" else "Awaiting first impact"
	impact_title.text=("CINEMATIC IMPACT  /  %.1f×"%cinematic_factor) if slow_time>0 else ("CONTACT  /  LIVE" if impact_clock>0 else "IMPACT ANALYTICS")
	progress_meter.value=100.0*float(stage_score)/float(profile.target)
	score_label.text="%06d / %d" % [stage_score,profile.target]
	metrics.text="TIRES %d  ·  %d TARGETS  ·  BEST %d"%[shots,impact_count,best_score]
	if next_gen_career:
		metrics.text="FREE THROWS  •  HITS %d  •  NO RECORDS"%career_hits.hits.size() if exploration_mode else "SHOTS %d  · VOLLEY %d  · HITS %d/%d"%[shots,career_hits.volleys,career_hits.hits.size(),CareerHitLedger.HIT_GOALS[biome]]
		if exploration_mode:score_label.text="%06d  SESSION"%stage_score;progress_meter.value=0.0
	if is_instance_valid(launch_controls): launch_controls.visible=state!="RUNNING" or paused
	if is_instance_valid(hud_art): hud_art.queue_redraw()
	launch_button.disabled=state!="READY"
	tire_menu.disabled=state!="READY" or (next_gen_career and career.stage_choice>=0)
	garage_button.disabled=state!="READY"
	if exploration_mode:garage_button.text="MAP [G]" if NavigationClarity.enabled_for(self) else "MAP [F7]"
	if is_instance_valid(powerup_menu):
		var sign_key:=str(campaign_powerups.stock)+":"+str(campaign_powerups.selected)+":"+state
		if sign_key!=power_signature:
			power_signature=sign_key
			for i in CampaignPowerups.LABELS.size():
				var available:=campaign_powerups.available(i)
				powerup_menu.set_item_disabled(i,not available)
				powerup_menu.set_item_text(i,CampaignPowerups.LABELS[i] if i==0 else CampaignPowerups.LABELS[i]+"  ×"+str(int(campaign_powerups.stock.get(campaign_powerups.stock_key(i),0))))
			powerup_menu.select(campaign_powerups.selected)
		powerup_menu.disabled=state!="READY"
		timing_button.disabled=state!="READY"
		timing_meter.value=challenges.release_phase() if challenges.timing_armed else 0.0
		mission_status.text=challenges.status(self)+("  |  "+challenges.route_status() if not challenges.route_status().is_empty() else "")
		mission_status.visible=not exploration_mode
		if next_gen_career and not exploration_mode and CareerMissionReadout.enabled():
			var mission_score:int=int(career.last_result.get("score",stage_score)) if state=="RESULTS" else stage_score
			var mission_hits:int=int(career.last_result.get("hits",0)) if state=="RESULTS" else career_hits.hits.size()
			mission_status.text=CareerMissionReadout.stage_line(biome,mission_score,mission_hits)+"\n"+CareerMissionReadout.bonus_line(challenges.status(self),challenges.route_status())
		if next_gen_career:career_objectives.text="FREE EXPLORATION  •  F7 MAP  •  NO CAREER AWARDS" if exploration_mode else career_hits.status()
		powerup_status.text=campaign_powerups.status() if campaign_powerups.selected!=CampaignPowerups.Power.NONE or campaign_powerups.active!=CampaignPowerups.Power.NONE else ""
	if next_gen_career and is_instance_valid(career_equip_menu):
		var equip_signature:=str(career.mode)+career.selected_id+str(career.progress.earned_abilities())+str(career.selected_choice)+str(state)+str(shots)+str(campaign_powerups.stock)
		if equip_signature!=career_equip_signature:
			career_equip_signature=equip_signature
			for i in CareerRuntimeProfile.CHOICE_IDS.size():
				var available:=career.choice_available(i)
				career_equip_menu.set_item_disabled(i,not available)
				career_equip_menu.set_item_text(i,CareerRuntimeProfile.CHOICE_LABELS[i] if available else "LOCKED  "+CareerRuntimeProfile.CHOICE_LABELS[i])
				if i>0:
					var tip:=career.progress.ability_gate_text(CareerRuntimeProfile.CHOICE_IDS[i])
					if career.mode==CareerRuntimeProfile.Progress.Mode.CAREER:tip="Clean career is always power-free."
					elif CareerRuntimeProfile.Progress.TIRE_IDS.find(career.selected_id)<CareerRuntimeProfile.Progress.CAR_RANK:tip="Earned equips are for car tires and larger only."
					career_equip_menu.get_popup().set_item_tooltip(i,tip)
			career_equip_menu.select(career.selected_choice)
			career_equip_menu.disabled=state!="READY" or career.stage_choice>=0 or not career.choice_available(1)
		var variant:=special_effect_type() if state=="RUNNING" else career.variant_type(true)
		if variant>=0:powerup_status.text=powers.status(variant)
		elif career.selected_choice!=0 and campaign_powerups.selected==CampaignPowerups.Power.NONE and campaign_powerups.active==CampaignPowerups.Power.NONE:
			powerup_status.text="EQUIP SPENT THIS STAGE"
		elif career.selected_choice==0:
			powerup_status.text="CLEAN PHYSICS" if career.mode==CareerRuntimeProfile.Progress.Mode.CAREER else "NO EQUIP SELECTED"
	if is_instance_valid(powerup_status):powerup_status.visible=not exploration_mode and not powerup_status.text.is_empty()
	if state!="READY" and is_instance_valid(garage_panel): garage_panel.hide()
	power_slider.editable=state=="READY"
	aim_slider.editable=state=="READY"
	next_button.visible=state=="RESULTS" and not replaying
	next_button.text=("NEXT STAGE" if run_stars>0 else ("NEXT TIRE" if shots>0 else "NEW VOLLEY")) if next_gen_career else ("NEW CAMPAIGN" if biome==MountainWorld.BIOMES.size()-1 else "NEXT STAGE") if stage_score>=int(profile.target) and not run_failed else ("NEXT TIRE" if shots>0 else "RETRY")
	if exploration_mode:next_button.text="CONTINUE EXPLORING"
	if next_gen_career and auto_return_remaining>=0.0 and state=="RESULTS":next_button.text+="  •  %ds"%ceili(auto_return_remaining)
	replay_button.visible=state=="RESULTS" and not replaying
	_sync_career_ready_control_owners()

# The optional presentations must never own the same real Range/Launch
# nodes at once. Startup requests stay distinct; actual instrument wins.
# Restore a leaving instrument first, release stock before mounting a
# requesting instrument, then update the real active layout.
func _sync_career_ready_control_owners()->void:
	var ready:=state=="READY" and not replaying
	var instrument_wants:=ready and is_instance_valid(career_launch_instrument)
	if career_launch_layout_active and not instrument_wants:
		_sync_career_launch_instrument()
	if is_instance_valid(career_stock_layout):
		career_stock_layout.update(ready,get_viewport().get_visible_rect().size,instrument_wants)
	_sync_career_launch_instrument()

# Presentation is latched at startup and only changes actual READY controls.
# The hidden authoritative Range nodes retain all original signals and
# values; one real Launch button is moved, not copied or reconnected.
func career_launch_review_active()->bool:
	return career_launch_layout_active and is_instance_valid(career_launch_instrument) and career_launch_instrument.is_visible_in_tree()
func _sync_career_launch_instrument()->void:
	if not is_instance_valid(career_launch_instrument):return
	var ready:=state=="READY" and not replaying
	var view:=get_viewport().get_visible_rect().size
	var window:=Vector2(get_window().size)
	if ready!=career_launch_layout_active:
		# Release either instrument action owner before stock can take the row.
		if not ready:
			career_launch_instrument.desktop_wide_dock.update(career_launch_instrument,launch_controls,false,view,window)
			career_launch_instrument.sync_compact_actions(false,view)
		career_launch_layout_active=ready
		power_slider.get_parent().visible=not ready
		aim_slider.get_parent().visible=not ready
		if ready:
			launch_button.reparent(career_launch_instrument,false)
			launch_button.size_flags_vertical=Control.SIZE_SHRINK_CENTER
			launch_controls.grow_vertical=Control.GROW_DIRECTION_BEGIN
			launch_controls.offset_top=-254.
			controls.text=NavigationClarity.short_help(exploration_mode,true) if NavigationClarity.enabled_for(self) else (career_launch_original_help if exploration_mode else "DRAG / RELEASE  ·  SPACE Launch  ·  T Timing  ·  C Camera  ·  P Pause  ·  R Reset stage/score  ·  F8 Garage  ·  V Replay  ·  M Audio  ·  F12 Settings")
			controls.tooltip_text=NavigationClarity.full_help(exploration_mode) if NavigationClarity.enabled_for(self) else career_launch_original_help
			controls.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			career_launch_instrument.show()
		else:
			career_launch_instrument.hide()
			launch_button.reparent(career_launch_original_line,false)
			career_launch_original_line.move_child(launch_button,career_launch_original_index)
			launch_button.size_flags_vertical=career_launch_original_button_vflags
			launch_controls.grow_vertical=career_launch_original_grow
			launch_controls.offset_top=-174.
			controls.text=career_launch_original_help
			controls.tooltip_text=career_launch_original_tooltip
			controls.autowrap_mode=career_launch_original_wrap
	if ready:
		var wide:=CareerDesktopWideDock.wanted(not exploration_mode,view,window)
		if wide:
			career_launch_instrument.sync_compact_actions(false,view)
			career_launch_instrument.desktop_wide_dock.update(career_launch_instrument,launch_controls,true,view,window)
		else:
			career_launch_instrument.desktop_wide_dock.update(career_launch_instrument,launch_controls,false,view,window)
			career_launch_instrument.sync_compact_actions(true,view)
		if not career_launch_instrument.desktop_wide_dock.active:
			launch_controls.offset_top=-minf(254.,view.y*.54+18.) if career_launch_instrument.compact_short_active else -254.
	var nav:=get_node_or_null("/root/ModeNavigation")
	var settings:=get_node_or_null("/root/PlayerSettings")
	var blocked:bool=(is_instance_valid(exploration_panel) and exploration_panel.visible) or (is_instance_valid(career_panel) and career_panel.visible) or (is_instance_valid(garage_panel) and garage_panel.visible) or (is_instance_valid(mode_hub) and mode_hub.visible) or (is_instance_valid(nav) and nav.menu_open) or (is_instance_valid(settings) and is_instance_valid(settings.panel) and settings.panel.visible)
	career_launch_instrument.synchronize(_radial_launch(),power_readout.text,ready and not blocked)

# Free exploration is an isolated profile, not a way to move a career start.
func explore_stage_index()->int:return biome
func explore_ready()->bool:
	if not exploration_mode or state=="RUNNING" or replaying:return false
	if state=="RESULTS":
		career.start_stage();career_hits.reset(biome);stage_score=0;campaign_score=0;shots=MAX_SHOTS;prepare()
	return state=="READY"
func explore_switch_stage(index:int)->void:
	if not exploration_mode or state=="RUNNING" or not career.progress.stage_available(index,career.mode):return
	exploration_origin=Vector2(INF,INF);exploration_seat=Vector3.ZERO;load_stage(index,true)
	if not everest_handoff_pending and is_instance_valid(exploration_panel):exploration_panel.call_deferred("open")
func explore_place(point:Vector2,id:String)->Dictionary:
	if not exploration_mode or state!="READY" or not career.exploring() or not career.progress.can_select_tire_for_mode(id,career.mode):return {"ok":false,"reason":"Exploration placement unavailable."}
	var selected_spec:=CareerRuntimeProfile.Art.lookup(id)
	var checked:=await FreeExplorePlacement.validate(self,world,point,selected_spec,aim)
	if not checked.get("ok",false):return checked
	if not career.select(CareerRuntimeProfile.Progress.TIRE_IDS.find(id)):return {"ok":false,"reason":"Unable to select this tire."}
	exploration_origin=point;exploration_seat=checked.position;prepare()
	event("exploration_placement",{"stage":biome,"position":LabTrace.vec(tire.position),"ground_y":checked.ground_y,"normal_y":checked.normal_y,"tire_id":id,"career_recorded":false})
	return checked

