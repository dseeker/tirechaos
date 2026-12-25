extends SceneTree
# Explicit eligibility fixture only; all launch poses/energy/contacts and
# observed radial paths use the actual game. No steering or forced movement.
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
	check(g._career_set_stage(2,Runtime.Progress.Mode.CAREER),"actual unlocked Dolomite selected (eligibility fixture)")
	g._select_tire(3)
	await frames(5)
	var p:DolomiteRadialTerrain=g.world.regional_profile as DolomiteRadialTerrain
	check(p!=null and p.radial_launch and p.dimensions()==Vector2(5120,5120),"radial 5.12km square, no corridor")
	if p==null:quit(1);return
	check(g.aim_slider.min_value==0 and g.aim_slider.max_value==360,"actual compass spans all bearings")
	var summit:=p.height(-12,0)
	var destinations:=p.destination_positions()
	check(destinations.size()==8,"eight distinct real valley basins")
	for a in 16:
		var angle:=TAU*float(a)/16.0
		var q:=p.radial_site(angle,100)
		var lower:=p.radial_site(angle,p.radius_at(angle)*.97)
		check(p.height(q.x,q.y)<summit-20 and p.height(lower.x,lower.y)<summit-650,"measured slope and 650m descent bearing "+str(a*22.5))
	for sector in destinations.size():
		check(p.destination(destinations[sector]+Vector3.UP*.1)==sector,"geographic destination "+str(sector))
	var far:=0
	var longest:=0.0
	var bearings:Dictionary={}
	for angle in [0.0,90.0,180.0,270.0,45.0,135.0,225.0,315.0]:
		g._cancel_auto_return("fixture next route")
		g._career_set_stage(2,Runtime.Progress.Mode.CAREER)
		g._select_tire(3)
		await frames(5)
		g.slow_enabled=false
		g.aim_slider.value=angle
		g.power_slider.value=g.power_slider.max_value
		g.launch()
		check(g.state=="RUNNING","actual ordinary release compass "+str(angle))
		await frames(120)
		var v:Vector3=g.tire.linear_velocity
		var observed:=fposmod(rad_to_deg(atan2(v.x,-v.z)),360.0)
		bearings[int(angle)]=observed
		check(absf(wrapf(observed-angle,-180,180))<55.0,"actual initial velocity follows compass "+str(angle))
		for tick in 72000:
			await physics_frame
			if g.state!="RUNNING":break
		longest=maxf(longest,g.total_path)
		if g.total_path>1000:far+=1
		print("DOLOMITE RADIAL NATURAL ",JSON.stringify({"bearing":angle,"initial_bearing":observed,"tire":g.career.selected_id,"path_m":g.total_path,"radial_m":g.distance,"time_s":g.time,"speed_mps":g.top_speed,"end":LabTrace.vec(g.tire.position),"valley":g.valley_seen,"destination":p.destination(g.tire.position),"state":g.state,"rest":g.run_rest.snapshot(),"fine_peak":g.world.regional_stream.peak_fine}))
		check(g.world.regional_stream.peak_fine<=10,"local collision bounded "+str(angle))
		if g.state=="RUNNING":break
	check(bearings.size()==8,"all eight independent actual headings")
	check(far>=2 and longest>1500,"multiple real kilometre-scale runs")
	print("DOLOMITE RADIAL QA ",checks," checks, ",failures," failures.")
	quit(1 if failures>0 else 0)
