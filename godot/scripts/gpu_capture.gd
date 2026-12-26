extends CanvasLayer
## Local desktop QA capture. No network, hardware identifiers beyond displayed
## adapter/driver, or automatic disk writes. F7 explicitly saves the current
## rendered frame and a trailing-window report.
const StandaloneLighting=preload("res://scripts/standalone_mode_lighting.gd")
const CAPTURE_DIR := "user://gpu-captures"
const WINDOW_US := 10_000_000
const MAX_FRAMES := 4096
var samples: Array[Vector2] = []
var last_us := 0
var pending := false
var toast: Label
var toast_until := 0

func _ready() -> void:
	layer = 101
	process_mode = Node.PROCESS_MODE_ALWAYS
	toast = Label.new()
	toast.position = Vector2(24, 24)
	toast.add_theme_color_override("font_color", Color.WHITE)
	toast.add_theme_color_override("font_shadow_color", Color.BLACK)
	toast.add_theme_constant_override("shadow_offset_x", 2)
	toast.add_theme_constant_override("shadow_offset_y", 2)
	toast.add_theme_font_size_override("font_size", 22)
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(toast)
	toast.hide()
	# The executable still runs normally on web; file-system capture is native only.
	set_process(DisplayServer.get_name() != "headless" and not OS.has_feature("web"))
	set_process_input(is_processing())

func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	if last_us > 0 and now > last_us:
		samples.append(Vector2(float(now), float(now - last_us) / 1000.0))
		while not samples.is_empty() and (now - int(samples[0].x) > WINDOW_US or samples.size() > MAX_FRAMES):
			samples.pop_front()
	last_us = now
	if toast.visible and now >= toast_until:
		toast.hide()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F7:
		get_viewport().set_input_as_handled()
		capture()

static func summarize_frame_times(times: Array[float]) -> Dictionary:
	var valid: Array[float] = []
	for value in times:
		if is_finite(value) and value > 0.0: valid.append(value)
	if valid.is_empty(): return {"frame_count": 0}
	valid.sort()
	var total := 0.0
	for value in valid: total += value
	var p95 := valid[clampi(ceili(float(valid.size()) * 0.95) - 1, 0, valid.size() - 1)]
	var p99 := valid[clampi(ceili(float(valid.size()) * 0.99) - 1, 0, valid.size() - 1)]
	return {"frame_count": valid.size(), "sampled_seconds": total / 1000.0,
		"mean_fps": 1000.0 * float(valid.size()) / total,
		"p95_frame_ms": p95, "p99_frame_ms": p99,
		"worst_frame_ms": valid.back()}

func report() -> Dictionary:
	var times: Array[float] = []
	for sample in samples: times.append(sample.y)
	var vp := get_viewport()
	# Canvas-items stretch leaves get_visible_rect() in logical game units,
	# which is not the actual GPU framebuffer. The texture and window size
	# distinguish a low-resolution render from a 1600x900 logical layout.
	var window_size:=DisplayServer.window_get_size()
	var viewport_texture:=vp.get_texture()
	var framebuffer_size:=Vector2i(viewport_texture.get_size()) if viewport_texture!=null else window_size
	if framebuffer_size.x<=0 or framebuffer_size.y<=0: framebuffer_size=Vector2i(vp.get_visible_rect().size)
	var settings := get_node_or_null("/root/PlayerSettings")
	var scene := get_tree().current_scene
	var report_data := {
		"format": 1, "engine": Engine.get_version_info().get("string", ""),
		"gpu_adapter": RenderingServer.get_video_adapter_name(),
		"gpu_vendor": RenderingServer.get_video_adapter_vendor(),
		"graphics_api": RenderingServer.get_video_adapter_api_version(),
		"rendering_method": RenderingServer.get_current_rendering_method(),
		"platform": OS.get_name(),
		"viewport_width": int(vp.get_visible_rect().size.x),
		"viewport_height": int(vp.get_visible_rect().size.y),
		"render_scale": vp.scaling_3d_scale, "msaa_3d": int(vp.msaa_3d),
		"taa":vp.use_taa,"screen_space_aa":int(vp.screen_space_aa),"anisotropy":int(vp.anisotropic_filtering_level),
		"window_width":window_size.x,"window_height":window_size.y,
		"framebuffer_width":framebuffer_size.x,"framebuffer_height":framebuffer_size.y,
		"render_width_estimated":roundi(framebuffer_size.x*vp.scaling_3d_scale),
		"render_height_estimated":roundi(framebuffer_size.y*vp.scaling_3d_scale),
		"vsync_mode": int(DisplayServer.window_get_vsync_mode()),
		"scene": scene.scene_file_path if is_instance_valid(scene) else "",
		"paused": get_tree().paused,
		"engine_time_scale": Engine.time_scale,
		"frame_timing": summarize_frame_times(times),
		"render_objects": int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		"render_primitives": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"render_draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"video_memory_bytes": int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)),
		"physics_active_objects": int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)),
		"physics_process_ms": Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		"notes": "Local trailing real-time frame timings, including slow motion and any recent stalls; not a controlled benchmark. GPU memory counters may be zero on unsupported renderer."
	}
	if is_instance_valid(settings):
		report_data["quality_profile"] = settings.values.get("quality", -1)
		if DesktopVisualQuality.active():
			var profile:=DesktopVisualQuality.profile(report_data["quality_profile"])
			report_data["desktop_quality_requested"]=profile
			report_data["contact_shadows_requested"]=settings.values.get("contact_shadows",false)
	var lights:=get_tree().get_nodes_in_group(DesktopVisualQuality.SUN_GROUP)
	if not lights.is_empty():
		var sun:DirectionalLight3D=lights[0]
		report_data["sun_shadow_state"]={"distance":sun.directional_shadow_max_distance,"splits":[sun.directional_shadow_split_1,sun.directional_shadow_split_2,sun.directional_shadow_split_3],"blended":sun.directional_shadow_blend_splits,"contact_shadows":sun.shadow_contact_shadows_allow,"contact_blur":sun.shadow_contact_shadows_blur}
	var standalone_environments:=get_tree().get_nodes_in_group(StandaloneLighting.ENV_GROUP)
	if not standalone_environments.is_empty():
		report_data["standalone_lighting"]=StandaloneLighting.report(standalone_environments[0])
	var ordinary_environments:=get_tree().get_nodes_in_group(DesktopVisualQuality.OUTDOOR_ENV_GROUP)
	if not ordinary_environments.is_empty():
		report_data["ordinary_outdoor_budget"]=DesktopVisualQuality.outdoor_budget_report(ordinary_environments[0])
	var surveyed_environments:=get_tree().get_nodes_in_group(DesktopVisualQuality.SURVEYED_ENV_GROUP)
	if not surveyed_environments.is_empty():
		report_data["surveyed_daylight_state"]=DesktopVisualQuality.surveyed_report(surveyed_environments[0])
	if is_instance_valid(scene) and "world" in scene and scene.world is MountainWorld:
		var grass:Array=scene.world.irish_meadow.cells if is_instance_valid(scene.world.irish_meadow) else scene.world.meadow_cells
		var casters:=0
		for cell in grass:
			if cell.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: casters+=1
		report_data["grass_shadow_cells"]={"total":grass.size(),"hardware_casters":casters}
	if is_instance_valid(scene) and "biome" in scene: report_data["stage_index"] = scene.biome
	if is_instance_valid(scene) and "state" in scene: report_data["game_state"] = scene.state
	return report_data

func capture() -> void:
	if pending or not is_processing(): return
	pending = true
	toast.hide()
	# Capture metrics BEFORE the GPU readback/disk I/O so that we don't include the
	# screenshot operation itself in the report.
	var metrics := report()
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var stem := Time.get_datetime_string_from_system().replace(":", "-") + "-%d" % Time.get_ticks_msec()
	var directory := ProjectSettings.globalize_path(CAPTURE_DIR)
	var err := DirAccess.make_dir_recursive_absolute(directory)
	if err == OK and image != null and not image.is_empty():
		err = image.save_png(CAPTURE_DIR + "/" + stem + ".png")
	else:
		err = ERR_CANT_CREATE
	if err == OK:
		var file := FileAccess.open(CAPTURE_DIR + "/" + stem + ".json", FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(metrics, "\t") + "\n")
			file.close()
		else: err = FileAccess.get_open_error()
	toast.text = "GPU CAPTURE SAVED  •  F7" if err == OK else "GPU CAPTURE FAILED (%d)" % err
	toast.show()
	toast_until = Time.get_ticks_usec() + 2_500_000
	if err == OK: print("GPU capture saved in ", directory, ": ", stem)
	pending = false
