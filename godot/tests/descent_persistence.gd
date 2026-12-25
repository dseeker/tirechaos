extends SceneTree
# Run with a fresh XDG_DATA_HOME and without --capture-mode. Real standard
# launches clear Ireland, then a new scene must recover earned progression.
var checks:=0
var failures:=0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label:String) -> void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures+=1
func run() -> void:
	var game: Node3D=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	for i in 5:await physics_frame
	check(not game.capture_mode and game.unlocked==[0],"fresh isolated save starts with Standard")
	for attempt in 5:
		# Use the same legal Standard tire selection and preparation
		# cadence as the verified campaign playtest. This matters because
		# moving wildlife and physical scenery evolve between launches.
		game._select_tire(0)
		game.power_slider.value=8.0 if attempt==0 else 12.0
		game.aim_slider.value=0.0 if attempt<=1 else (-6.0 if attempt%2==0 else 6.0)
		if game.stage_score>=1100:
			game.power_slider.value=game.power_slider.min_value
			game.aim_slider.value=180.0
		game.launch()
		for i in 28800:
			await physics_frame
			if game.state=="RESULTS": break
		print("PERSISTENCE attempt %d score %d / %d, rest=%s, failure=%s"%[attempt+1,game.stage_score,int(MountainWorld.BIOMES[0].target),str(game.run_rest.snapshot()),game.run_failed])
		if game.unlocked.has(4):
			check(not game.run_failed and game.run_rest.snapshot().rest_seconds>=2.0,"earned unlock follows actual physical settlement")
			break
		if game.state!="RESULTS":break
		game.advance()
		for i in 3:await physics_frame
	check(game.unlocked.has(4) and game.furthest_stage==1,"real Ireland clear earns Spare")
	var earned_stars:int=game.stage_stars[0]
	check(earned_stars>0,"clear earns stars")
	var first_trace: String=game.trace.path
	game.queue_free()
	await process_frame
	await physics_frame
	game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	check(game.biome==1,"fresh scene resumes Highlands")
	check(game.unlocked.has(4) and not game.unlocked.has(1),"earned Spare persists; Monster remains locked")
	check(game.stage_stars[0]==earned_stars,"earned stars persist across scenes")
	if not first_trace.is_empty(): check(game.trace.path!=first_trace and FileAccess.file_exists(first_trace),"scene resume preserves earlier event trace")
	print("PERSISTENCE QA %d assertions, %d failures"%[checks,failures])
	quit(1 if failures>0 else 0)
