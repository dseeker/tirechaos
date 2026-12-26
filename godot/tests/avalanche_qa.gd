extends SceneTree
# Automated real physics playtest, no score or velocity injection.
# --storm-count=100/300/500 chooses the population, --storm-pattern=0/1/2
var assertions:=0
var failures:=0
var game:AvalancheGame
var count:=100
var release_pattern:=1
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	assertions+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--storm-count="):count=arg.trim_prefix("--storm-count=").to_int()
		if arg.begins_with("--storm-pattern="):release_pattern=arg.trim_prefix("--storm-pattern=").to_int()
	game=load("res://scenes/avalanche.tscn").instantiate()
	root.add_child(game)
	await ticks(3)
	check(game.phase=="PLANNING" and game.layout.size()>20,"planning scene and actual example layout")
	check(game.budget_used<=game.BUDGET,"example under real budget cap")
	var original_cost:=game.budget_used
	check(not game.place(0,3,-15),"overlapping site rejected")
	check(not game.place(0,game.FIELD_X+3,0),"off-grid site rejected")
	check(game.remove_near(Vector2(3,-15)),"remove placed prop")
	check(game.place(0,3,-15),"place prop with returned budget")
	check(game.budget_used==original_cost,"placement and removal preserve budget")
	check(game.save_layout(),"layout saved")
	game.clear_plan()
	check(game.layout.is_empty(),"clear layout")
	check(game.load_layout() and game.budget_used==original_cost,"validated local layout reload")
	check(not game.place(2,22,18),"budget rejects over-cap purchase")
	game.tire_count=count
	game.pattern=release_pattern
	if count==100:
		var old_layout:=game.layout.duplicate(true)
		check(game.begin(true),"five tire preview begins")
		for i in 72000:
			await physics_frame
			if game.phase=="PLANNING":break
		check(game.phase=="PLANNING" and game.released==5,"preview releases exactly five and returns to plan")
		check(game.preview_score>0,"preview hits physical targets")
		check(game.layout==old_layout and game.budget_used==original_cost,"preview resets layout, not budget")
	check(game.begin(),"confirm actual storm")
	var expected:=count
	for i in 72000:
		await physics_frame
		if game.phase=="RESULTS":break
	check(game.phase=="RESULTS","natural storm reaches results")
	check(game.released==expected,"all planned tires physically released")
	check(game.pool.size()==expected,"reusable bounded tire pool")
	check(game.peak_active>0 and game.peak_active<=expected,"bounded peak active bodies")
	check(game.reached_field>0,"real tires reach target field")
	check(game.hits>0 and game.hits<=game.layout.size(),"score only real targets and no more than layout size")
	check(game.score_final>0 and game.score_base>0,"physical scoring has positive result")
	check(game.chains>0,"physical chain reaction occurred")
	check(game.foley.recorded_bank_count==19 and game.foley.audio_events>=game.hits*2,"actual scoring contacts dispatch bounded recorded material foley")
	check(game.fragments.size()>0,"impact creates real rigid crate fragments")
	check(game.score_final==roundi(game.score_base*game.result.coverage_multiplier*game.result.efficiency)+game.result.style,"final coverage/efficiency arithmetic")
	check(game.result.coverage>=0 and game.result.coverage<=1,"coverage bounded")
	var count_hit:=0
	for m in game.target_meta.values():
		if m.hit:count_hit+=1
	check(count_hit==game.hits,"target hit flags match score count")
	var finite:=true
	for tire in game.active:finite=finite and tire.position.is_finite() and tire.linear_velocity.is_finite()
	for target in game.targets:finite=finite and target.position.is_finite()
	for fragment in game.fragments:finite=finite and fragment.position.is_finite()
	check(finite,"all active rigid states finite")
	print("STORM RESULT ",JSON.stringify(game.result))
	var old_pool:=game.pool.duplicate()
	game.reset_planning()
	check(game.phase=="PLANNING" and game.active.is_empty(),"full reset returns to planning")
	check(game.pool==old_pool,"pool nodes reused across attempts")
	print("AVALANCHE QA %d assertions, %d failures"%[assertions,failures])
	quit(1 if failures>0 else 0)
