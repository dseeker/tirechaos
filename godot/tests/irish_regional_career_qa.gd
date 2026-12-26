extends SceneTree
# Actual starter child tire, regular clean career scoring and physical
# stopping; no prior progression, position/velocity/score injection.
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
	var profile:RegionalTerrainScale=g.world.regional_profile
	check(profile!=null and profile.stage==0,"actual expanded first stage selected")
	if profile==null:quit(1);return
	check(profile.dimensions()==Vector2(1440,960),"1440 x 960 metre actual domain")
	check(g.career.selected_id=="child_bike" and is_equal_approx(g.tire.mass,.36),"real 360g default child bike")
	check(g.stage_score==0 and g.career_hits.hits.is_empty(),"clean score, no prior stage grants")
	check(g.world.regional_stream.fine.size()<=10,"local fine collision bounded")
	var grades:Array[float]=[]
	for x in range(0,800,20):
		grades.append(rad_to_deg(acos(clampf(profile.normal_at(x,profile.catchment(x,1)).y,-1,1))))
	grades.sort()
	check(grades[grades.size()/2]<12.0,"gentle center meadow median grade")
	print("IRISH REGIONAL grade median=",grades[grades.size()/2]," max=",grades.back()," destinations=",profile.destination_positions())
	var animals:Dictionary={}
	var cartons:=0
	for target in g.world.targets.get_children():
		if target.kind>=3:animals[target.kind]=true
		if target.career_light_mass>0:cartons+=1
	check(cartons>=20 and animals.size()>=4,"real lightweight cartons and varied living animal species")
	check(g.world.irish_rock_field.records.size()>=45,"actual scanned buried low stones and weathered outcrops")
	var walls:=get_nodes_in_group("field_wall")
	check(walls.is_empty(),"no transverse farm walls across expanded playfield")
	g.slow_enabled=false
	var far:DescentTarget
	for prop in g.world.regional_cartons:
		if prop.position.x>500.0:far=prop;break
	check(is_instance_valid(far) and far.light_body.parked,"real far carton initially parked")
	var authored:Vector3=far.light_body.global_position
	var longest:=0.0
	var max_time:=0.0
	var settled:=0
	var outcome:Dictionary={}
	for aim in [0.0,-8.0,8.0,-16.0,16.0,-30.0,30.0,-42.0,42.0]:
		if g.state!="READY":break
		g.power_slider.value=g.power_slider.max_value
		g.aim_slider.value=aim
		g.launch()
		check(g.state=="RUNNING","legal actual starter launch "+str(aim))
		if aim==0.0:
			await frames(180)
			check(far.light_body.parked and far.light_body.global_position.distance_to(authored)<.001,"far carton retains authored pose without live terrain")
		for tick in 72000:
			await physics_frame
			if g.state!="RUNNING":break
		longest=maxf(longest,g.total_path)
		max_time=maxf(max_time,g.time)
		if g.state=="RESULTS" and not g.run_failed:settled+=1
		outcome=g.career.last_result
		print("IRISH REGIONAL NATURAL ",JSON.stringify({"aim_deg":aim,"path_m":g.total_path,"duration_s":g.time,"score":g.stage_score,"hits":g.career_hits.hits.size(),"speed_mps":g.top_speed,"end":LabTrace.vec(g.tire.position),"state":g.state,"passed":outcome.get("passed",false),"valley":g.valley_seen,"rest":g.run_rest.snapshot(),"fine_peak":g.world.regional_stream.peak_fine}))
		if outcome.get("passed",false) or g.state!="RESULTS":break
		g.advance();await frames(4)
	check(settled>0 and longest>120 and max_time>20,"real starter release exceeds old short stage extent")
	check(g.world.regional_stream.peak_fine<=10,"fine tile streaming bounded across genuine launches")
	check(bool(outcome.get("passed",false)) and g.stage_score>=1100 and g.career_hits.hits.size()>=3,"unchanged real Irish career gate")
	print("IRISH REGIONAL CAREER QA ",checks," checks, ",failures," failures. outcome=",JSON.stringify(outcome))
	quit(1 if failures>0 else 0)
