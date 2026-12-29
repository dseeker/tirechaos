extends SceneTree
# Independent fresh exact source world-profile ordinary launch through actual
# public viewport Space after actual UI power/aim. No injected target, state,
# movement, score or timer. Native source witness only, not Web raster proof.
var g:Node3D
var checks:=0
var bad:=0
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:bad+=1
func _initialize()->void:call_deferred("run")
func v(p:Vector3)->Array:return [p.x,p.y,p.z]
func key(down:bool)->InputEventKey:
	var e:=InputEventKey.new();e.pressed=down;e.keycode=KEY_SPACE;e.physical_keycode=KEY_SPACE
	return e
func run()->void:
	var requested:=INF
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--proof-aim="):requested=arg.trim_prefix("--proof-aim=").to_float()
	check(is_finite(requested) and requested in [-28.0,-16.0,-8.0,0.0,8.0,16.0,28.0],"predeclared UI aim")
	if bad:quit(1);return
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 5:await physics_frame
	var profile:RegionalTerrainScale=g.world.regional_profile
	check(WorldPreviewProfile.active() and profile!=null and profile.stage==0 and profile.dimensions()==Vector2(1440,960),"actual same official current world-profile physical map")
	check(g.state=="READY" and g.next_gen_career and g.career.selected_id=="child_bike" and is_equal_approx(g.tire.mass,.36) and g.shots==5 and g.run_id==0 and g.stage_score==0 and g.career_hits.hits.is_empty(),"fresh actual clean child-bike career")
	var spawn:Vector3=g.tire.position
	check(spawn.distance_to(Vector3(-12,144.323715209961,0))<.001,"actual same official initial map and spawn")
	check(g.power_slider.max_value==13.0,"actual legal child-bike maximum UI power")
	g.power_slider.value=g.power_slider.max_value
	g.aim_slider.value=requested
	check(g.power_slider.value==13.0 and g.aim_slider.value==requested,"actual requested UI values")
	var before={"source_flags":Array(WorldPreviewProfile.selected()),"spawn":v(spawn),"aim":g.aim_slider.value,"power":g.power_slider.value,"slow_enabled":g.slow_enabled,"time_scale":Engine.time_scale}
	# Actual public viewport event delivery, no direct state mutation.
	root.push_input(key(true),true)
	root.push_input(key(false),true)
	check(g.state=="RUNNING" and g.run_id==1 and g.shots==4 and not g.tire.freeze and is_equal_approx(g.tire.linear_velocity.length(),13.0),"actual public Space launch once")
	var launch:Dictionary={"position":v(g.tire.position),"velocity":v(g.tire.linear_velocity),"tick":g.tick,"run":g.run_id,"time_scale":Engine.time_scale}
	var first_hit:Dictionary={}
	var prefix:Dictionary={"all_1x":true,"max_tick":0,"min_distance_56_528":INF,"distance_528":null,"moving_count":0}
	for i in 30000:
		await physics_frame
		if g.tick>=56 and g.tick<=528 and g.tick%8==0:
			prefix["all_1x"]=prefix["all_1x"] and Engine.time_scale==1.0
			prefix["max_tick"]=int(g.tick)
			prefix["min_distance_56_528"]=minf(prefix["min_distance_56_528"],g.distance)
			prefix["moving_count"]+=1
			if g.tick==528:prefix["distance_528"]=g.distance
		if first_hit.is_empty() and not g.career_hits.hits.is_empty():
			var first_id:=str(g.career_hits.hits.keys()[0])
			first_hit={"tick":int(g.tick),"time":g.time,"distance":g.distance,"position":v(g.tire.position),"velocity":v(g.tire.linear_velocity),"id":first_id,"ledger":g.career_hits.hits.duplicate(true),"score":g.stage_score,"impact_count":g.impact_count,"audio_events":g.foley.audio_events,"fixed_hits":g.fixed_hit_count,"time_scale":Engine.time_scale}
		if g.state!="RUNNING":break
	check(not first_hit.is_empty() and g.career_hits.hits.size()>0 and g.stage_score>0 and g.foley.audio_events>0,"actual genuine physical target ledger hit and score")
	check(g.state=="RESULTS","actual bounded natural terminal")
	var final={"state":g.state,"tick":g.tick,"time":g.time,"distance":g.distance,"path":g.total_path,"score":g.stage_score,"hits":g.career_hits.hits.duplicate(true),"audio_events":g.foley.audio_events,"position":v(g.tire.position),"velocity":v(g.tire.linear_velocity),"rest":g.run_rest.snapshot(),"last_result":g.career.last_result}
	if not is_finite(prefix["min_distance_56_528"]):prefix["min_distance_56_528"]=null
	print("FRESH LEGAL HIT ",JSON.stringify({"before":before,"launch":launch,"first_hit":first_hit,"moving_prefix":prefix,"final":final,"checks":checks,"failures":bad}))
	quit(int(bad>0))
