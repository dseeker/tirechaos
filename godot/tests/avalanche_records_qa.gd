extends SceneTree
# Run only with an isolated XDG_DATA_HOME. Two genuine rounds with a fresh
# scene between: verify data survives recreation and best score is monotonic.
var game:AvalancheGame
var failures:=0
var checks:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
	for i in n:await physics_frame
func launch_storm()->bool:
	game.tire_count=100
	game.pattern=1
	if not game.begin():return false
	for i in 72000:
		await physics_frame
		if game.phase=="RESULTS":return true
	return false
func run()->void:
	game=load("res://scenes/avalanche.tscn").instantiate()
	root.add_child(game)
	await ticks(3)
	game.select_map(1)
	await ticks(3)
	var urban_size:=game.layout.size()
	check(game.save_layout(),"urban layout atomically saved")
	game.select_map(3)
	await ticks(3)
	var beach_size:=game.layout.size()
	check(game.save_layout(),"beach layout atomically saved")
	game.select_map(1,false)
	check(game.load_layout() and game.layout.size()==urban_size and urban_size!=beach_size,"region-specific layouts remain independent")
	check(await launch_storm(),"first actual urban release finishes")
	if game.phase!="RESULTS":quit(1);return
	var first_score:=game.score_final
	var first:=game.local_record()
	check(first_score>0 and first.best_score==first_score and first.runs==1,"first actual result writes best and run count")
	root.remove_child(game)
	game.queue_free()
	await ticks(4)
	game=load("res://scenes/avalanche.tscn").instantiate()
	root.add_child(game)
	await ticks(3)
	game.select_map(1,false)
	check(game.load_layout() and game.layout.size()==urban_size,"fresh scene restores saved layout")
	check(game.local_best==first_score and game.local_record().runs==1,"fresh scene restores local best and completed count")
	check(await launch_storm(),"second actual urban release finishes")
	if game.phase!="RESULTS":quit(1);return
	var second_score:=game.score_final
	var second:=game.local_record()
	check(second.runs==2 and second.last_result.score==second_score,"atomic overwrite records second completed result")
	check(second.best_score==maxi(first_score,second_score),"best result never decreases across rounds")
	game.reset_planning()
	game.select_map(3,false)
	check(game.load_layout() and game.layout.size()==beach_size,"other region saved layout preserved")
	check(game.local_record().is_empty(),"unplayed region has no fabricated record")
	print("RECORDS QA %d assertions, %d failures"%[checks,failures])
	quit(1 if failures>0 else 0)
