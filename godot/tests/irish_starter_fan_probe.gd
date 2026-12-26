extends SceneTree
# Diagnostic only: ordinary actual launches through the upper fan, sample
# genuine tire positions and hit IDs. No score/position/velocity injection.
var g:Node3D
func _initialize()->void:call_deferred("run")
func run()->void:
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 5:await physics_frame
	var targets:Array=[]
	for t:DescentTarget in g.world.regional_cartons:
		if t.position.x<160:targets.append({"id":t.target_id,"p":LabTrace.vec(t.position)})
	print("FAN TARGETS ",JSON.stringify(targets))
	var aims:Array=[-28.0,-16.0,-8.0,0.0,8.0,16.0,28.0]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--probe-aims="):
			aims=[]
			for a in arg.trim_prefix("--probe-aims=").split(","):aims.append(a.to_float())
	for idx in aims.size():
		if idx>0:
			g.load_stage(0,true)
			for i in 5:await physics_frame
		g.slow_enabled=false;g.aim_slider.value=aims[idx];g.power_slider.value=g.power_slider.max_value
		g.launch()
		var points:Array=[]
		var delta:=4.0
		var last:Vector3=g.tire.position
		for i in 2400:
			await physics_frame
			if g.state!="RUNNING":break
			var p:Vector3=g.tire.position
			if p.distance_to(last)>=delta:
				points.append(LabTrace.vec(p));last=p
			if p.x>155.0:break
		print("FAN PROBE ",JSON.stringify({"aim":aims[idx],"points":points,"hits":g.career_hits.hits,"time":g.time,"score":g.stage_score,"end":LabTrace.vec(g.tire.position)}))
	quit()
