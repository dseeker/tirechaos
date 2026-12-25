extends SceneTree
# Explicit prior-stage eligibility only. Ordinary full-power radial release;
# no repositioning, score injection, fake sleep, steering or forced velocity.
const Runtime=preload("res://scripts/career_runtime.gd")
const Ledger=preload("res://scripts/career_hit_ledger.gd")
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func frames(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g)
	await frames(5)
	var progress:Runtime.Progress=g.career.progress
	for stage in 2:
		var result:=progress.begin_attempt(stage,"child_bike",Runtime.Progress.Mode.CAREER)
		progress.finish_attempt(result.serial,ceili(Runtime.Progress.target_for(stage)*1.15),true,"RUN COMPLETE",Ledger.hit_goal_for(stage))
	check(g._career_set_stage(2,Runtime.Progress.Mode.CAREER),"actual unlocked Dolomite fixture")
	g._select_tire(3)
	await frames(5)
	check(g.world.regional_profile.dense_geometry and g.world.regional_profile.fine_spacing_m==1,"actual 1m terrain selected")
	g.slow_enabled=false
	var longest:=0.0
	for angle in [0.0,90.0,180.0]:
		g.aim_slider.value=angle
		g.power_slider.value=g.power_slider.max_value
		g.launch()
		check(g.state=="RUNNING","ordinary natural compass launch "+str(angle))
		for tick in 60000:
			await physics_frame
			if tick%2400==0:print("DENSE SAMPLE ",JSON.stringify({"t":g.time,"path_m":g.total_path,"pos":LabTrace.vec(g.tire.position),"stream":g.world.regional_stream.snapshot()}))
			if g.state!="RUNNING":break
		longest=maxf(longest,g.total_path)
		print("DENSE NATURAL ",JSON.stringify({"bearing":angle,"path_m":g.total_path,"time_s":g.time,"state":g.state,"valley":g.valley_seen,"rest":g.run_rest.snapshot(),"score":g.stage_score,"hits":g.career_hits.hits.size(),"position":LabTrace.vec(g.tire.position),"stream":g.world.regional_stream.snapshot()}))
		check(g.world.regional_stream.peak_fine<=6 and g.world.regional_stream.peak_collision_triangles<=307200,"natural active collision budget")
		check(g.world.regional_stream.peak_array_cache<=8,"bounded background arrays")
		if g.total_path>1000 and g.state=="RESULTS":break
		if g.state!="RESULTS":break
		g.advance();await frames(5)
	check(longest>1000 and g.valley_seen and g.state=="RESULTS" and g.run_rest.snapshot().supported,"natural multi-kilometre-capable route and supported real rest")
	print("DENSE NATURAL QA ",checks," checks, ",failures," failures.")
	quit(1 if failures>0 else 0)
