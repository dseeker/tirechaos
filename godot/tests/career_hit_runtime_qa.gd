extends SceneTree
# Genuine starter launches for countdown/retry/score persistence. One explicit
# remaining-shot fixture probes exhaustion, one boundary approach tests failure,
# and separate real staged contacts probe ten-hit reward/combos. No score or
# hit event injection. Mini-car eligibility for the latter fixture is granted
# via the pure profile API, not claimed as a played full tour.
const R=preload("res://scripts/career_runtime.gd")
const Ledger=preload("res://scripts/career_hit_ledger.gd")
var g:Node3D
var assertions:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	assertions+=1
	print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func ticks(n:int)->void:
	for i in n:await physics_frame
func launch_natural(aim:float)->void:
	g.power_slider.value=g.power_slider.max_value
	g.aim_slider.value=aim
	g.launch()
	for i in 28800:
		await physics_frame
		if g.state=="RESULTS":break

func wait_auto()->int:
	var count:=0
	for i in 400:
		await physics_frame
		count+=1
		if g.state=="READY":break
	return count

func run()->void:
	# Bounded deterministic ledger unit behavior; physics stage follows.
	var l:=Ledger.new()
	l.reset(0)
	l.begin_launch()
	l.observe(15,70)
	var score_only:=l.claim_rewards()
	check(l.hits.is_empty() and score_only.has("SPEED TARGET") and score_only.has("DISTANCE TARGET"),"speed and distance contribute points, never a hit")
	check(l.claim_rewards().is_empty(),"identical speed/distance cannot farm PB or challenge points")
	check(l.hit("A","TARGET",3,1,.1) and not l.hit("A","TARGET",3,1,.2),"stable hit IDs deduplicate repetitive contacts")
	check(not l.hit("B","TARGET",.5,.1,.3) and not l.hit("C","TARGET",5,0,.4),"slow grazes and zero impulse evidence do not count")
	l.begin_launch()
	check(l.hits.size()==1 and l.hit_combo==0,"stage hit ledger persists while shot combo resets")
	g=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g)
	await ticks(5)
	g.slow_enabled=false
	check(g.next_gen_career and g.state=="READY" and g.speed>=12,"actual faster starter default and ready scene")
	var trays:=0
	for t in g.world.targets.get_children():
		if t.career_light_mass>0.0:trays+=1
	check(trays>=8,"sparsely distributed real small breakable trays")
	await launch_natural(-30)
	check(g.state=="RESULTS" and g.career_hits.hits.size()>=1 and g.stage_score>0,"natural child tire hits and scores")
	check(absf(g.auto_return_remaining-3.0)<.1,"actual result schedules three-second countdown")
	var hits:int=g.career_hits.hits.size()
	var score:int=g.stage_score
	var run_id:int=g.run_id
	var shots:int=g.shots
	var visible_before:Dictionary={}
	for t in g.world.targets.get_children():visible_before[t.target_id]=t.visible
	await ticks(300)
	check(g.state=="RESULTS" and g.auto_return_remaining>0.0,"no early automatic transition before three seconds")
	var remainder:=await wait_auto()
	check(g.state=="READY" and remainder>=50 and remainder<=70,"returns to ready at ~360 unscaled 120Hz frames")
	check(g.run_id==run_id and g.shots==shots and g.stage_score==score and g.career_hits.hits.size()==hits,"automatic ready never launches or erases score/hits/shots")
	check(g.world.targets.get_children().all(func(t):return t.visible==visible_before[t.target_id]),"destroyed trays stay destroyed on auto return")
	await launch_natural(-30)
	check(g.state=="RESULTS" and g.career_hits.hits.size()>=hits,"second natural release keeps hit ledger")
	g.start_replay()
	check(g.replaying and g.auto_return_remaining<0.0,"starting replay cancels countdown")
	g._play_replay(999)
	await ticks(400)
	check(g.state=="RESULTS" and not g.replaying,"result stays available after replay until manual continue")
	g.advance()
	check(g.state=="READY","manual continue returns to ready")
	# Subsequent natural routes now clear the accessible lightweight course.
	# Explicitly stage a real miss at the opposite boundary for the last-shot
	# refill probe. Do not edit the banked score, hit ledger or result.
	g.shots=1
	g.launch()
	await ticks(2)
	g.tire.position=Vector3(10,g.world.height(10,-119.8)+g.effective_spec().radius+.05,-119.8)
	g.tire.linear_velocity=Vector3(0,0,-10)
	for i in 100:
		await physics_frame
		if g.state=="RESULTS":break
	check(g.state=="RESULTS" and g.shots==0 and g.run_stars==0,"genuine failed exhausted volley")
	score=g.stage_score
	hits=g.career_hits.hits.size()
	var stage:int=g.biome
	await wait_auto()
	check(g.state=="READY" and g.biome==stage and g.shots==g.MAX_SHOTS and g.career_hits.volleys==2,"five-shot volley refills without changing stage")
	check(g.stage_score==score and g.career_hits.hits.size()==hits and g.career.stage_choice>=0,"volley preserves score, unique hits and immutable tire/equip lock")
	# Genuine solver crossing of map edge, staged only to avoid long rolls.
	g.launch()
	await ticks(2)
	g.tire.position=Vector3(10,g.world.height(10,119.8)+g.effective_spec().radius+.05,119.8)
	g.tire.linear_velocity=Vector3(0,0,10)
	for i in 100:
		await physics_frame
		if g.state=="RESULTS":break
	check(g.state=="RESULTS" and g.run_failed and not g.career.last_result.passed,"physical map-boundary crossing cannot clear stage")
	check(g.stage_score==score,"off-map failed shot earns no distance/velocity completion bonus")
	await wait_auto()
	check(g.state=="READY" and g.career_hits.hits.size()==hits,"failed boundary auto-resets safely, no score/hit loss")
	# Explicit eligibility fixture for actual ten distinct staged impacts.
	# Profile only, not score or hit state. Begin a fresh real stage.
	var p:R.Progress=g.career.progress
	for s in 3:
		if p.clean_stars[s]>0:continue
		var attempt:=p.begin_attempt(s,"child_bike",R.Progress.Mode.CAREER)
		p.finish_attempt(attempt.serial,ceili(R.Progress.target_for(s)*1.15),true,"RUN COMPLETE",Ledger.hit_goal_for(s))
	check(g._career_set_stage(0,R.Progress.Mode.CAREER),"new earned-tier challenge fixture stage")
	g._select_tire(4)
	check(g.career.selected_id=="mini_car","earned mini-car fixture, actual body")
	g.power_slider.value=14
	g.aim_slider.value=0
	g.launch()
	await ticks(2)
	var struck:int=0
	for t in g.world.targets.get_children():
		if struck>=10 or g.state!="RUNNING":break
		if t.broken or t.career_light_mass<=0.0:continue
		# Movable cartons can shift after prior contacts/terrain settling.
		# Aim each explicitly staged real approach at its current solver pose.
		for degrees in [0.0,18.0,-20.0]:
			if t.broken or g.state!="RUNNING":break
			var h:=deg_to_rad(degrees)
			var forward:=Vector3(cos(h),0,sin(h))
			var center:Vector3=t.light_body.global_position
			var p0:=center-forward*1.25
			p0.y=CareerLaunchProfile.seated_y(g.world,p0.x,p0.z,g.effective_spec(),h)
			g.tire.global_position=p0
			g.tire.rotation=Vector3(0,-h,0)
			g.tire.linear_velocity=forward.slide(g.world.normal_at(p0.x,p0.z)).normalized()*12
			g.tire.angular_velocity=g.tire.global_basis.z*(-12.0/g.effective_spec().radius)
			g.pre_contact_speed=12
			g.pre_contact_dir=g.tire.linear_velocity.normalized()
			for i in 55:
				await physics_frame
				if t.broken or g.state!="RUNNING":break
		if t.broken:struck+=1
	check(struck>=10 and g.career_hits.hits.size()>=10,"ten distinct physically broken trays, no fabricated hit events")
	check(g.career_hits.rewards.has("TEN HITS") and g.career_hits.rewards.has("COMBO TRIPLE"),"10-hit and combo milestones awarded from actual contacts")
	check(not g.career_hits.claim_rewards().has("TEN HITS"),"ten-hit reward cannot be claimed again")
	var final_hits:int=g.career_hits.hits.size()
	if g.state=="RUNNING":g._finish("RUN COMPLETE")
	check(g.career.last_result.hits==final_hits and g.career.last_result.passed and g.career.last_result.challenge_metrics.ten_hit_badge,"real scored terminal record includes 10-hit badge and hits")
	var record:Dictionary=p.records.get("clean:irish_meadows:mini_car",{})
	check(record.get("ten_hit_badge",false) and int(record.get("best_hits",0))>=10,"10-hit badge and best hit count persisted in clean record")
	var completed_total:int=g.campaign_score
	var completed_run:int=g.run_id
	# The explicit eligibility fixture already cleared stages 0,1,2. A
	# successful replay of Irish must continue to first uncleared stage,
	# not rewind to Highland merely because current biome is 0.
	var recommended:int=p.recommended_stage(R.Progress.Mode.CAREER)
	check(recommended==3 and p.clean_stars[1]>0 and p.clean_stars[2]>0 and p.clean_stars[3]==0,"fixture's first uncleared mountain is Caldera")
	await wait_auto()
	check(g.state=="READY" and g.biome==recommended and g.campaign_score==completed_total and g.run_id==completed_run,"successful result auto-advances to recommended uncleared summit READY, never launches or loses campaign score")
	print("CAREER HIT RUNTIME QA %d assertions, %d failures"%[assertions,failures])
	quit(1 if failures>0 else 0)
