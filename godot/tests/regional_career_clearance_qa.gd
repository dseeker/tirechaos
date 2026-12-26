extends SceneTree
# Genuine gameplay scoring through the normal earned career scene/ledger.
# Prior stage eligibility is read-only RAM fixture; no seeded current-stage
# scores or hit IDs. Natural launches only, score/distance/targets unchanged.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func frames(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	var stage:=1
	for arg in OS.get_cmdline_user_args():
		if arg=="--stage=2":stage=2
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g)
	await frames(4)
	for i in 6:g.career.progress.clean_stars[i]=2 if i<stage else 0
	check(g._career_set_stage(stage,CareerProgress.Mode.CAREER),"actual unlocked clean career stage")
	await frames(4)
	check(g.world.regional_profile!=null,"regional geography active")
	check(g.world.regional_profile.dimensions()==Vector2(2880,2240),"actual Highland 2.88 x 2.24km geometry")
	check(g.world.regional_cartons.size()>20,"actual streamed finite mass cartons tracked for proximity parking")
	g._select_tire(2 if stage==1 else 3)
	check(g.career.selected_id==("wheelbarrow" if stage==1 else "motorcycle"),"actual eligible progression tire selected")
	g.slow_enabled=false
	var initial_score:int=g.stage_score
	check(initial_score==0 and g.career_hits.hits.is_empty(),"zero actual stage score and hits before launch")
	var history:Array[Dictionary]=[]
	var seen:Dictionary={}
	for aim in [0.0,-5.0,5.0,-12.0,12.0,-20.0,20.0,-28.0,28.0,-40.0,40.0]:
		if g.state!="READY":break
		g.power_slider.value=g.power_slider.max_value
		g.aim_slider.value=aim
		g.launch()
		check(g.state=="RUNNING","legal actual launch "+str(aim))
		for tick in 72000:
			await physics_frame
			if g.state!="RUNNING":break
		var ending:bool=g.state=="RESULTS"
		var result:Dictionary=g.career.last_result
		var ids:Array=g.career_hits.hits.keys()
		var before:=seen.size()
		for id in ids:seen[id]=true
		var sample:Dictionary={"stage":stage,"aim_deg":aim,"tire":g.career.selected_id,"duration_s":g.time,"path_m":g.total_path,"top_mps":g.top_speed,"score":g.stage_score,"unique_hits":ids.size(),"new_hits":seen.size()-before,"reason":g.event_label.text.split("  •")[0],"passed":result.get("passed",false),"rest":g.run_rest.snapshot(),"valley_seen":g.valley_seen,"fine_peak":g.world.regional_stream.peak_fine}
		history.append(sample)
		print("REGIONAL CAREER NATURAL ",JSON.stringify(sample))
		check(ending,"real run terminates "+str(aim))
		check(ids.size()==seen.size(),"distinct hit ledger no duplicate inflation")
		if result.get("passed",false):break
		if not ending:break
		g.advance()
		await frames(4)
	var outcome:Dictionary=g.career.last_result
	check(bool(outcome.get("passed",false)),"genuine earned clean stage cleared")
	check(g.stage_score>=CareerProgress.STAGE_GOALS[stage] and seen.size()>=CareerHitLedger.HIT_GOALS[stage],"unchanged actual point and unique hit goals reached")
	print("REGIONAL CAREER CLEARANCE QA ",checks," checks, ",failures," failures. outcome=",JSON.stringify(outcome))
	quit(1 if failures>0 else 0)
