extends SceneTree
# Bounded real Jolt contact fixture using the production Descent subclass.
# Only scene/HUD/camera construction is skipped. Actual target collider,
# tire contact callback, physical break, momentum/debris code and ledger
# are unchanged. Two staged legal local approaches, not a natural level run.
const Dev=preload("res://scripts/developer_sandbox_session.gd")
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func ticks(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	Dev.enabled=true
	var script:Script=load("res://tests/career_static_duplicate_score_stage.gd")
	if not script.can_instantiate():check(false,"actual production stage subclass compiled");quit(2);return
	var g:Node3D=script.new();root.add_child(g);await ticks(4)
	check(g.career.read_only and g.tire.mass>5.0 and g.target.kind==2 and not g.target.broken,"actual read-only eligible mini car and static stone collider")
	g.start_approach(2.0)
	for i in 200:
		await physics_frame
		if g.career_hits.hits.size()>0:break
	var before:int=g.stage_score
	var pre:Dictionary={}
	for row in g.observed:
		if row.kind=="career_target_resisted":pre=row.data
	check(g.career_hits.hits.size()==1 and not g.target.broken and before>0 and not pre.is_empty(),"actual low-energy Jolt contact resisted: first unique score")
	print("RESISTED ACTUAL ",pre," score ",before," hit ",g.career_hits.hits)
	g.state="READY";g.tire.freeze=true;g.tire.position=Vector3(-3,1,0);await ticks(5)
	g.start_approach(12.0)
	for i in 200:
		await physics_frame
		if g.target.broken:break
	await ticks(2)
	var fracture:Dictionary={}
	var physical:Dictionary={}
	for row in g.observed:
		if row.kind=="career_target_fracture_no_score":fracture=row.data
		if row.kind=="career_finite_prop_impact":physical=row.data
	var moving:=0
	for body in g.world.debris.get_children():
		if body is RigidBody3D and body.linear_velocity.length()>.01:moving+=1
	check(g.target.broken and g.world.debris.get_child_count()>0 and moving>0 and not physical.is_empty(),"actual second high-energy collision fractures cairn and moves genuine rigid debris")
	check(float(physical.get("original_translation_j",0.0))>float(pre.get("minimum_e",INF)) and sqrt(2.0*float(physical.get("original_translation_j",0.0))*float(physical.get("tire_mass_kg",0.0)))>float(pre.get("minimum_j",INF)),"actual second release crosses both existing material energy and momentum thresholds")
	check(g.stage_score==before and g.campaign_score==before and g.career_hits.hits.size()==1 and g.combo==0 and g.impact_count==0,"repeat fracture contributes no second hit, base, combo or target points")
	check(fracture.get("prior_hit",false) and fracture.get("points",-1)==0 and fracture.get("physical_fracture",false),"actual duplicate score suppression event records genuine fracture")
	print("FRACTURE ACTUAL ",fracture," physical ",physical," moving debris ",moving," final score ",g.stage_score)
	g.queue_free();await process_frame
	var rest:Node3D=script.new();rest.rest_only=true;root.add_child(rest);await ticks(4)
	var finishes:Array[Dictionary]=[]
	for speed in [4.0,4.0,7.0]:
		rest.start_rest_run(speed)
		for frame in 2000:
			await physics_frame
			if rest.state=="RESULTS":break
		check(rest.state=="RESULTS" and rest.run_rest.duration>=2.0,"actual bounded run reaches supported physical rest at %.1f m/s initial release"%speed)
		if rest.state!="RESULTS":break
		var terminal:Dictionary={}
		for row in rest.observed:
			if row.kind=="run_complete":terminal=row.data
		finishes.append(terminal)
		print("REST ACTUAL initial=",speed," distance=",terminal.get("distance")," bonus=",terminal.get("bonus")," stage_score=",terminal.get("stage_score")," motion=",terminal.get("final_motion"))
		var countdown:Dictionary={}
		for row in rest.observed:
			if row.kind=="career_auto_countdown":countdown=row.data
		print("REST TERMINAL JSON ",JSON.stringify({"terminal":terminal,"countdown":countdown}))
		check(not rest.career.last_result.get("passed",true) and rest.career_hits.hits.is_empty() and not rest.career.last_result.get("recorded",true),"real no-hit rest never qualifies or persists progress")
	if finishes.size()==3:
		check(int(finishes[0].bonus)>0 and int(finishes[1].bonus)==0 and int(finishes[2].bonus)>0,"real repeated rested path awards zero, improved path awards only delta")
		check(finishes[1].stage_score==finishes[0].stage_score and int(finishes[2].final_motion.distance_pb_before_points)==int(finishes[0].bonus) and int(finishes[2].bonus)==int(finishes[2].final_motion.distance_pb_after_points)-int(finishes[0].bonus),"actual terminal event and score conserve stage PB")
	rest.queue_free();await process_frame
	Dev.enabled=false
	print("STATIC DUPLICATE SCORE QA %d/%d (%d failed)"%[checks-failures,checks,failures])
	quit(1 if failures>0 else 0)
