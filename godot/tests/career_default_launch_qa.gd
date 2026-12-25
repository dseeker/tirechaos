extends SceneTree
# Fresh real career, default UI values, keyboard launch only. No injected
# coordinates, speed adjustment, unlocks, score or hit events.
var g:Node3D
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func run()->void:
	g=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g)
	for i in 5:await physics_frame
	check(g.next_gen_career and g.state=="READY" and g.career.selected_id=="child_bike","fresh explicit career starter")
	check(is_equal_approx(g.power_slider.value,g.speed) and is_equal_approx(g.aim_slider.value,0),"natural defaults visible and aimed downhill")
	var start_speed:float=g.speed
	var key:=InputEventKey.new()
	key.pressed=true
	key.keycode=KEY_SPACE
	g._unhandled_input(key)
	check(g.state=="RUNNING" and is_equal_approx(g.tire.linear_velocity.length(),start_speed),"Space launches actual default physical speed")
	for i in 5000:
		await physics_frame
		if g.career_hits.hits.size()>0 or g.state=="RESULTS":break
	check(g.career_hits.hits.size()>0 and g.impact_count>0,"default launch makes actual target hit and scores")
	var hit_id:String=String(g.career_hits.hits.keys()[0]) if not g.career_hits.hits.is_empty() else ""
	var target:DescentTarget=g.world.targets.get_node_or_null(hit_id) as DescentTarget
	check(is_instance_valid(target) and target.broken and target.career_light_mass>0.0,"actual physical starter produce tray broken from keyboard launch")
	if is_instance_valid(target):check(not target.visible and target.collision_layer==0,"struck tray actually loses collision and mesh visibility")
	print("CAREER DEFAULT QA %d assertions, %d failures; default %.2f m/s; target %s; hits %d score %d"%[checks,failures,start_speed,hit_id,g.career_hits.hits.size(),g.stage_score])
	quit(1 if failures>0 else 0)
