extends SceneTree
# Real next-generation scene, no score/target/position injection.
const Runtime=preload("res://scripts/career_runtime.gd")
var failures:=0
func check(ok:bool,msg:String)->void:
	print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func _initialize()->void:call_deferred("run")
func run()->void:
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g)
	for i in 12:await physics_frame
	check(g.next_gen_career and g.state=="READY","explicit next generation scene")
	check(is_equal_approx(g.tire.mass,.36),"real 360 g child tire")
	var spec:Dictionary=g.base_tire_spec()
	check(is_equal_approx(spec.radius,.2075) and is_equal_approx(spec.width,.055),"real inflated section")
	var shape: CylinderShape3D=g.tire.get_child(0).shape
	check(is_equal_approx(shape.radius,.2075) and is_equal_approx(shape.height,.055),"true collision proxy dimensions")
	check(g.tire.inertia.is_equal_approx(Runtime.ring_inertia(spec)),"annular mass inertia")
	check(is_equal_approx(g.power_slider.max_value,13),"class-specific velocity limit")
	g._select_tire(14)
	check(g.career.selected_id=="child_bike","locked legendary tire cannot be selected")
	check(not g._career_set_stage(5,Runtime.Progress.Mode.PRACTICE),"locked practice stage cannot bypass ladder")
	check(not g._career_set_stage(0,Runtime.Progress.Mode.MASTERY),"mastery mode locked")
	g._toggle_garage()
	check(g.career_panel.visible and g.career_panel.rows.size()==15,"garage shows all fifteen types")
	g.career_panel.hide()
	check(g.campaign_powerups.stock.is_empty(),"no legacy clean powers")
	g.slow_enabled=false
	# Physical rest replaced the old valley/clock stop. Allow natural settling
	# and varied legal headings across repeated volleys; never force a result.
	var started=false
	var headings:=[0.0,-30.0,30.0,-6.0,6.0,-45.0,45.0,15.0,-15.0,0.0]
	for i in headings.size():
		if g.state!="READY":break
		g.power_slider.value=13
		g.aim_slider.value=headings[i]
		g.launch()
		if g.state=="RUNNING":started=true
		for j in 28800:
			await physics_frame
			if g.state=="RESULTS":break
		check(g.state=="RESULTS","real run terminates")
		print("CAREER REAL attempt ",i," score ",g.stage_score," distance ",g.distance," cause ",g.career.last_result.get("stars",0)," path ",g.total_path," shots ",g.shots," unique hits ",g.career_hits.hits.size())
		if g.state!="RESULTS" or g.run_stars>0:break
		g.advance()
		for j in 3:await physics_frame
	check(started,"real physics launch")
	check(g.career.attempt_serial==-1,"live finish consumed correct attempt token")
	check(g.career.progress.records.size()>0,"real completed run recorded")
	check(g.run_stars>0 and g.career.progress.can_select_tire("adult_bike"),"real first mountain clear unlocks adult bike")
	check(g.career_hits.hits.size()>=CareerHitLedger.HIT_GOALS[0],"natural starter unlock includes genuine unique physical hit quota")
	var total:int=g.campaign_score
	g.advance()
	for i in 3:await physics_frame
	check(g.biome==1 and g.campaign_score==total,"new stage and score conserved")
	g._select_tire(1)
	check(g.career.selected_id=="adult_bike" and is_equal_approx(g.tire.mass,1.1),"earned adult bike physically spawns")
	print("CAREER RUNTIME QA failures=",failures," final result=",g.career.last_result)
	quit(1 if failures>0 else 0)
