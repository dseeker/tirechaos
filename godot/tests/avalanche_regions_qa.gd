extends SceneTree
# Natural regional release, no direct target hits or velocity injected.
var game:AvalancheGame
var failures:=0
var checks:=0
var region:=1
var chosen_pattern:=1
var chosen_count:=100
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
	for i in n:await physics_frame
func same_layout(a:Array,b:Array)->bool:
	if a.size()!=b.size():return false
	for i in a.size():
		if int(a[i].kind)!=int(b[i].kind):return false
		for k in ["x","z","yaw"]:
			if not is_equal_approx(float(a[i][k]),float(b[i][k])):return false
	return true

func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--storm-map="):region=arg.trim_prefix("--storm-map=").to_int()
		if arg.begins_with("--storm-pattern="):chosen_pattern=arg.trim_prefix("--storm-pattern=").to_int()
		if arg.begins_with("--storm-count="):chosen_count=arg.trim_prefix("--storm-count=").to_int()
	game=load("res://scenes/avalanche.tscn").instantiate()
	root.add_child(game)
	await ticks(3)
	var old_layout:=game.layout.duplicate(true)
	check(game.select_map(region),"regional scene selected")
	await ticks(3)
	check(game.map_id==region and game.layout!=old_layout and not game.layout.is_empty(),"regional example layout differs from factory")
	check(game.budget_used>0 and game.budget_used<=game.BUDGET,"regional budget stays bounded")
	check(is_instance_valid(game.region_node.terrain) and game.region_node.hazards.size()>0,"actual regional terrain and hazard collision bodies exist")
	if region in [2,3,4]:check(absf(game.ground_height(-15,0)-game.ground_height(-15,16))>0.15,"regional physical terrain lateral relief")
	game.tire_count=chosen_count
	game.pattern=chosen_pattern
	var saved:=game.layout.duplicate(true)
	check(game.save_layout(),"per-region layout saved")
	game.clear_plan()
	check(game.load_layout() and game.pattern==chosen_pattern and game.tire_count==chosen_count and same_layout(game.layout,saved),"layout map, pattern, count and sites restore")
	check(game.begin(),"confirm regional storm")
	if game.phase!="COUNTDOWN":quit(1);return
	for i in 12000:
		await physics_frame
		if game.phase=="RESULTS":break
	check(game.phase=="RESULTS" and game.released==chosen_count,"full planned release reaches results")
	check(game.reached_field>0 and game.hits>0 and game.score_final>0,"natural tires reach field and score")
	check(game.barrels_burst>0 and game.fragments.size()>=3,"actual impacted barrel bursts into rigid fragments")
	check(game.chains>0 and game.max_chain>0,"physical causal chain occurs")
	check(game.result.region_contacts>0 or game.result.drag_contacts>0,"actual regional hazards alter tire physics")
	if region==3:check(game.result.drag_contacts>0,"wet shoreline drag activated")
	if region==4:check(is_equal_approx(game.pool[0].gravity_scale,0.34),"cosmic gravity on actual rigid bodies")
	check(game.result.map==region and game.result.peak_active<=chosen_count,"results correctly identify region and pool bound")
	check(game.last_record_saved and game.local_record().last_result.score==game.score_final,"local result and best score persist")
	check(game.local_record().map==region and game.local_record().count==chosen_count and same_layout(game.local_record().last_layout,saved),"persistent record includes exact map, count, layout")
	var finite:=true
	for b in game.active+game.fragments:finite=finite and b.position.is_finite() and b.linear_velocity.is_finite()
	check(finite,"all retained physics states finite")
	print("REGION RESULT ",JSON.stringify(game.result))
	var pool:=game.pool.duplicate()
	game.reset_planning()
	check(game.select_map(0) and game.pool==pool,"map switching preserves reusable tire pool")
	check(game.select_map(region,false) and game.load_layout(),"return to region loads saved layout")
	check(game.local_record().best_score>=game.score_final,"local best survived map switch")
	print("REGIONAL QA %d assertions, %d failures"%[checks,failures])
	quit(1 if failures>0 else 0)
