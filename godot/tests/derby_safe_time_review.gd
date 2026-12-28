extends SceneTree
## Actual game HUD, legal rigid launch, natural result, real advancement.
var g:AdvancedTireTrials
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func open(path:String)->void:
	if is_instance_valid(g):root.remove_child(g);g.queue_free();await process_frame
	g=load("res://scenes/"+path+".tscn").instantiate();root.add_child(g);await ticks(4)
func shot(label:String,power:float)->Dictionary:
	var h:=g.timing_hud as GolfTimingHUD
	var before:=g.shot
	check(g.state==AdvancedTireTrials.State.AIM and h.power_value==2. and h.angle_value==0. and h.offset_value==0.,label+" true minimum and neutral ready")
	if power!=2.:
		h.power_meter.selected.emit((power-h.power_min)/(h.power_max-h.power_min))
	check(is_equal_approx(g.power,power),label+" actual selected power")
	h.set_button.pressed.emit()
	check(g.state==AdvancedTireTrials.State.RUNNING and g.shot==before+1 and is_equal_approx(g.tire.linear_velocity.length(),power),label+" actual legal rigid launch")
	var seen_past_deadline:=false
	for i in ceili(g.course_limit*120.)+1200:
		await physics_frame
		if g.state!=AdvancedTireTrials.State.RUNNING:break
		if g.elapsed>DerbySafeTime.target(g.stage)+.1:seen_past_deadline=true
	check(g.state==AdvancedTireTrials.State.RESULT,label+" natural terminal")
	var r:=g.last_result.duplicate(true)
	check(r.points==r.spins*100+(100 if r.success and not r.safety_stop else 0),label+" original physical scoring unchanged")
	check(r.qualification_target_s==DerbySafeTime.target(g.stage),label+" stage authored target")
	check(r.qualified==DerbySafeTime.qualified(g.stage,r.success,r.safety_stop,r.duration_s),label+" physical result qualification")
	print("DERBY_TIME_ACTUAL ",JSON.stringify({"stage":g.stage+1,"label":label,"input":power,"past_deadline_still_running":seen_past_deadline,"result":r,"button":g.launch_button.text,"status":g.status_label.text}))
	if label=="untouched_minimum":check(seen_past_deadline and r.success and not r.safety_stop and not r.qualified and r.duration_s>r.qualification_target_s and r.reached_section==g.course_sections.size(),label+" full natural physical finish but time missed")
	if label=="over_power":check(r.safety_stop and not r.success and not r.qualified,label+" real safety stop")
	if label=="deliberate_safe":check(r.success and not r.safety_stop and r.qualified and r.reached_section==g.course_sections.size() and r.distance_m>=[650.,1050.,1500.][g.stage],label+" genuine full qualified completion")
	var stage:=g.stage;var score:=g.score
	check(g.launch_button.text==("CONTINUE ▶" if r.qualified else "RETRY COURSE"),label+" clear actual result action")
	g.advance();await ticks(4)
	check(g.stage==stage+(1 if r.qualified else 0) and g.score==score,label+" correct advance/retry retains earned points")
	return r
func run()->void:
	check(DerbySafeTime.requested(PackedStringArray([DerbySafeTime.FLAG])) and not DerbySafeTime.requested(PackedStringArray([DerbySafeTime.FLAG,DerbySafeTime.NEGATIVE])) and not DerbySafeTime.requested(PackedStringArray(),false,false),"native default and negative precedence")
	check(DerbySafeTime.requested(PackedStringArray(),true,false) and not DerbySafeTime.requested(PackedStringArray([DerbySafeTime.FLAG]),true,true),"web default and negative preference")
	check(DerbySafeTime.qualified(0,true,false,172.) and not DerbySafeTime.qualified(0,true,false,172.01),"inclusive exact authored time boundary")
	var path:=AdvancedTireTrials.RECORD_PATH
	var f:=FileAccess.open(path,FileAccess.WRITE);f.store_string("[sentinel]\nscore=123\n");f.close()
	await open("dizzy_derby")
	check(g.derby_time_review and g.choice.recordless(),"active review recordless")
	for stage in 3:
		check(g.stage==stage,"natural progression stage "+str(stage+1))
		check(g.record_label.text.contains("SAFE TIME") and g.record_label.text.contains(str(roundi(DerbySafeTime.target(stage)))),"clear target before shot "+str(stage+1))
		await shot("untouched_minimum",2.)
		if stage==0:await shot("over_power",13.)
		await shot("deliberate_safe",9.)
	check(g.state==AdvancedTireTrials.State.COMPLETE,"all three genuine time-qualified courses complete")
	check(FileAccess.get_file_as_string(path)=="[sentinel]\nscore=123\n","prior record byte unchanged")
	await open("speed_demon")
	check(not g.derby_time_review and not g.record_label.text.contains("SAFE TIME"),"other mode unaffected")
	print("DERBY TIME QA %d assertions, %d failures"%[checks,failures]);quit(1 if failures else 0)
