extends SceneTree
## Actual natural career throw with no repositioning, velocity override or steering.
func _initialize()->void:call_deferred("run")
func run()->void:
	var game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game)
	for i in 4:await physics_frame
	for i in 2:game.career.progress.clean_stars[i]=2;game.career.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	if not game._career_set_stage(2,CareerProgress.Mode.CAREER):quit(2);return
	for i in 4:await physics_frame
	var w:MountainWorld=game.world;var geo:=w.regional_upland_landscape as DolomiteAlpineLandscape
	if geo==null:quit(3);return
	game._select_tire(3);game.slow_enabled=false
	var bearing:=45.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--bearing="):bearing=arg.trim_prefix("--bearing=").to_float()
	game.aim_slider.value=bearing;game.power_slider.value=game.power_slider.max_value;game.launch()
	if game.state!="RUNNING":quit(4);return
	for i in 72000:
		await physics_frame
		if i%2400==0:print("NATURAL SAMPLE ",bearing," time=",game.time," path=",game.total_path," speed=",game.tire.linear_velocity.length()," pos=",game.tire.position)
		if game.state!="RUNNING":break
	var new_hits:Array[Dictionary]=[]
	for id in game.career_hits.hits:
		if str(id).begins_with("rigid:DolomiteGeo_"):new_hits.append({"id":id,"evidence":game.career_hits.hits[id]})
	print("DOLOMITE NATURAL END ",JSON.stringify({"bearing":bearing,"duration":game.time,"path":game.total_path,"radial":game.distance,"top_speed":game.top_speed,"tire":game.career.selected_id,"hits":game.career_hits.hits.size(),"new_alpine_hits":new_hits,"score":game.stage_score,"state":game.state,"end":LabTrace.vec(game.tire.position),"rest":game.run_rest.snapshot(),"field":geo.snapshot()}))
	quit(0 if game.state=="RESULTS" and game.total_path>20.0 else 1)
