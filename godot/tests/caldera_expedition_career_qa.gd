extends SceneTree
## Actual clean opt-in expedition career gate. Aim at real fixed visible equipment
## using normal slider controls; placement never reads the test or tire path.
## Eligibility is scoped to prior stages. All current points/contact/rest are
## earned by legal normal launch controls, including any valid failed runs.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1
	failures+=int(not ok)
	print(("PASS " if ok else "FAIL ")+msg)
func frames(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g)
	await frames(4)
	for i in 6:g.career.progress.clean_stars[i]=2 if i<3 else 0
	check(g._career_set_stage(3,CareerProgress.Mode.CAREER),"eligible actual clean Caldera stage")
	await frames(4)
	check(g.world.regional_profile is CalderaErodedRegion,"actual eroded 4.48km world")
	g._select_tire(5)
	check(g.career.selected_id=="luxury_car","legal earned performance car tire")
	g.slow_enabled=false
	check(g.stage_score==0 and g.career_hits.hits.is_empty(),"zero current stage score and hits before launch")
	var seen:Dictionary={}
	var launch_sites:Array[Dictionary]=[]
	for d in g.world.caldera_expedition_sites:
		if d.near and d.band<=1:launch_sites.append(d)
	check(launch_sites.size()>=10,"actual sparse near equipment choices")
	# Visible signs and expedition equipment are fixed geometry. Aiming at
	# their actual bearing is a user's normal observable choice; try normal
	# maximum and 80% launch speed without inspecting any tire trajectory.
	var attempts:Array[Dictionary]=[]
	for fraction in [1.0,.8]:
		for d in launch_sites:
			var delta:Vector2=d.position-CalderaRadialRegion.START_RIM
			attempts.append({"bearing":fposmod(rad_to_deg(delta.angle())+90.0,360.0),"fraction":fraction,"id":d.id})
	for attempt in attempts:
		var bearing:float=attempt.bearing
		if seen.has(attempt.id):continue
		if g.state!="READY":break
		g.aim_slider.value=bearing
		g.power_slider.value=lerpf(g.power_slider.min_value,g.power_slider.max_value,attempt.fraction)
		print("EXPEDITION AIM ",attempt.id," bearing=",g.aim_slider.value," speed=",g.power_slider.value)
		g.launch()
		check(g.state=="RUNNING","legal actual normal launch "+str(bearing))
		for tick in 72000:
			await physics_frame
			if tick%12000==11999:
				print("CALDERA CAREER LIVE bearing=",bearing," elapsed=",g.time," path=",g.total_path," score=",g.stage_score," hits=",g.career_hits.hits.size())
			if g.state!="RUNNING":break
		var ending:bool=g.state=="RESULTS"
		var result:Dictionary=g.career.last_result
		var ids:Array=g.career_hits.hits.keys()
		var before:=seen.size()
		for id in ids:seen[id]=true
		print("CALDERA CAREER NATURAL ",JSON.stringify({"bearing_deg":bearing,"intended_equipment":attempt.id,"power_fraction":attempt.fraction,"duration_s":g.time,"path_m":g.total_path,"top_mps":g.top_speed,"score":g.stage_score,"unique_hits":ids.size(),"new_hits":seen.size()-before,"state":g.state,"reason":g.event_label.text.split("  •")[0],"passed":result.get("passed",false),"rest":g.run_rest.snapshot(),"valley_seen":g.valley_seen,"position":LabTrace.vec(g.tire.position),"shots":g.shots}))
		check(ending,"ordinary physical run reached actual result "+str(bearing))
		check(ids.size()==seen.size(),"distinct actual hit ledger retained")
		if result.get("passed",false) or not ending:break
		g.advance()
		await frames(4)
	var outcome:Dictionary=g.career.last_result
	check(bool(outcome.get("passed",false)),"genuine earned clean Caldera cleared")
	check(g.stage_score>=CareerProgress.STAGE_GOALS[3] and seen.size()>=CareerHitLedger.HIT_GOALS[3],"unchanged actual point and unique hit goals reached")
	print("CALDERA EXPEDITION CLEAN CAREER QA ",checks," checks, ",failures," failures. outcome=",JSON.stringify(outcome))
	quit(1 if failures>0 else 0)
