extends SceneTree
# Tuning probe from genuine career launches. Only already-earned prior stage
# eligibility is seeded in RAM; no current hit/score/position modification.
var g:Node3D
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	g=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g);await ticks(4)
	for i in 6:g.career.progress.clean_stars[i]=2 if i<3 else 0
	print("STAGE SET ",g._career_set_stage(3,CareerProgress.Mode.CAREER))
	await ticks(4)
	print("REGION ",g.world.regional_profile.dimensions()," targets=",g.world.target_count," start=",g.tire.position)
	g._select_tire(5)
	print("TIRE ",g.career.selected_id)
	g.slow_enabled=false
	var angles:=[-8.0,8.0,-18.0,18.0,-30.0,30.0,0.0]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--probe-aim="):angles=[arg.trim_prefix("--probe-aim=").to_float()]
	for angle in angles:
		if g.state!="READY":break
		g.power_slider.value=g.power_slider.max_value
		g.aim_slider.value=angle
		g.launch()
		print("LAUNCH ",angle," pos=",g.tire.position," speed=",g.tire.linear_velocity.length())
		var max_heat:=0.0
		var lava_ticks:=0
		var initial_hits:int=g.career_hits.hits.size()
		for i in 72000:
			await physics_frame
			max_heat=maxf(max_heat,g.heat)
			if g.surface_name=="LAVA":lava_ticks+=1
			if i%2400==0:
				print("PROGRESS ",angle," t=",g.time," p=",g.tire.position," kmh=",g.tire.linear_velocity.length()*3.6," path=",g.total_path," state=",g.state," score=",g.stage_score," hits=",g.career_hits.hits.size()," heat=",g.heat)
			if g.state!="RUNNING":break
		print("CALDERA PROBE ",JSON.stringify({"aim":angle,"time":g.time,"path":g.total_path,"distance":g.distance,"top_kmh":g.top_speed*3.6,"pos":LabTrace.vec(g.tire.position),"state":g.state,"score":g.stage_score,"unique_hits":g.career_hits.hits.size(),"new_hits":g.career_hits.hits.size()-initial_hits,"max_heat":max_heat,"lava_ticks":lava_ticks,"valley":g.valley_seen,"rest":g.run_rest.snapshot(),"result":g.career.last_result,"stream":g.world.regional_stream.snapshot()}))
		if g.state!="RESULTS" or g.career.last_result.get("passed",false):break
		g.advance();await ticks(4)
	quit()
