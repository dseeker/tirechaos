extends SceneTree
const Settings=preload("res://scripts/player_settings.gd")
const Review=preload("res://scripts/web_native_sampling_review.gd")
var checks:=0
var failures:=0
func _initialize()->void: call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func run()->void:
	var settings:=root.get_node("PlayerSettings")
	check(settings.values==settings.DEFAULTS,"fresh settings unchanged")
	check(not Review.enabled(),"native cannot activate Web sampling")
	for mask in 16:
		var args:=PackedStringArray()
		if mask&1:args.append(Review.FLAG)
		if mask&2:args.append(Review.NEGATIVE)
		var expected:=bool((mask&1 or mask&4) and not (mask&2 or mask&8))
		check(Review.requested(args,bool(mask&4),bool(mask&8))==expected,"positive/negative launch and URL precedence %d"%mask)
	var probe:=SubViewport.new();root.add_child(probe)
	for web in [false,true]:
		for review in [false,true]:
			for tier in 3:
				Settings.apply_compatibility_viewport(probe,tier,web,review)
				var expected_scale:float=([.6,.7,1.0 if review else .8] if web else [.6,.8,1.0])[tier]
				check(is_equal_approx(probe.scaling_3d_scale,expected_scale) and probe.msaa_3d==(0 if web else tier) and not probe.use_taa and probe.screen_space_aa==Viewport.SCREEN_SPACE_AA_DISABLED and probe.scaling_3d_mode==Viewport.SCALING_3D_MODE_BILINEAR,"actual viewport config web=%s review=%s tier=%d"%[web,review,tier])
	for tier in [-100,100]:
		check(Settings.compatibility_quality(tier,true,true).scale==[.6,1.0][int(tier>0)],"review clamps invalid tier %d"%tier)
	settings.set_value("quality",1)
	var before:=FileAccess.get_file_as_bytes(settings.SAVE_PATH)
	Settings.apply_compatibility_viewport(probe,2,true,true)
	check(settings.values["quality"]==1 and before==FileAccess.get_file_as_bytes(settings.SAVE_PATH),"review is no preference mutation")
	settings.load_settings()
	check(settings.values["quality"]==1,"saved tier stays balanced after reload")
	probe.queue_free()
	await process_frame
	print("WEB NATIVE SAMPLING QA %d assertions, %d failures"%[checks,failures])
	quit(1 if failures>0 else 0)
