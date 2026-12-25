extends SceneTree
# Same tire and power, varied release headings, genuine untampered full runs.
var game: Node3D
var failures:=0
var checks:=0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label:String) -> void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures+=1
func run() -> void:
	game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	game.practice_mode=true
	var endpoints: Array[Vector3]=[]
	var scores: Array[int]=[]
	var side_travel:=false
	for a in [-45.0,-12.0,0.0,12.0,45.0]:
		game.load_stage(1,true)
		await physics_frame
		await physics_frame
		game._select_tire(0)
		game.power_slider.value=14
		game.aim_slider.value=a
		game.launch()
		var max_side:=0.0
		for i in 10000:
			await physics_frame
			max_side=maxf(max_side,absf(game.tire.position.z))
			if game.state=="RESULTS": break
		endpoints.append(game.tire.position)
		scores.append(game.stage_score)
		side_travel=side_travel or max_side>21.0
		print("ROUTE heading=%.0f end=%s sideways=%.1fm score=%d impact=%d fixed=%d"%[a,game.tire.position,max_side,game.stage_score,game.impact_count,game.fixed_hit_count])
		check(game.state=="RESULTS","heading %.0f bounded result"%a)
	var max_sep:=0.0
	for p in endpoints:
		for q in endpoints: max_sep=maxf(max_sep,p.distance_to(q))
	check(max_sep>25.0,"launch choices produce genuinely divergent endpoints")
	check(side_travel,"natural launch travels outside former side limit")
	check(scores.min()!=scores.max(),"different paths have different scores")
	print("ROUTE QA %d assertions, %d failures"%[checks,failures])
	quit(1 if failures>0 else 0)
