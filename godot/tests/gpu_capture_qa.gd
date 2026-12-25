extends SceneTree
var checks := 0
var failures := 0
const Capture = preload("res://scripts/gpu_capture.gd")
func _initialize() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures += 1
func run() -> void:
	var capture := root.get_node_or_null("GPUCapture")
	check(capture != null, "GPU capture helper installed")
	if capture == null: quit(1); return
	check(not capture.is_processing(), "native capture disabled on headless, cannot pretend to measure GPU")
	var empty: Array[float] = [NAN, INF, -1.0, 0.0]
	check(Capture.summarize_frame_times(empty) == {"frame_count": 0}, "invalid timings excluded")
	var fps60: Array[float] = []
	for i in 60: fps60.append(1000.0/60.0)
	var report := Capture.summarize_frame_times(fps60)
	check(report.frame_count == 60 and absf(report.mean_fps - 60.0) < 0.01, "FPS computed from aggregate real elapsed time")
	check(absf(report.sampled_seconds - 1.0) < 0.001, "sample duration correct")
	var stutter: Array[float] = []
	for i in 95: stutter.append(16.0)
	for i in 4: stutter.append(50.0)
	stutter.append(80.0)
	report = Capture.summarize_frame_times(stutter)
	check(report.p95_frame_ms == 16.0 and report.p99_frame_ms == 50.0 and report.worst_frame_ms == 80.0, "tail frame duration percentiles")
	check(absf(report.mean_fps - 100000.0/1800.0) < 0.01, "stutters included in mean")
	check(not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(capture.CAPTURE_DIR)), "no disk capture before player request")
	var event := InputEventKey.new()
	event.keycode=KEY_F7
	event.pressed=true
	capture._input(event)
	check(not capture.pending, "F7 headless does not fabricate image")
	print("GPU CAPTURE QA %d assertions, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)
