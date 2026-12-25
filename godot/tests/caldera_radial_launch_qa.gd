extends SceneTree
# Actual compass UI directions in the full career game; short diagnostic
# segments are restarted through the real level-reset method, not counted
# as completed runs. The optional natural mode waits for actual rest.
var checks:=0
var failures:=0
var g:Node3D
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	g=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g);await ticks(4)
	for i in 6:g.career.progress.clean_stars[i]=2 if i<3 else 0
	check(g._career_set_stage(3,CareerProgress.Mode.CAREER),"legal earned Caldera stage loaded")
	await ticks(4)
	check(g.world.regional_profile is CalderaRadialRegion,"actual radial scene selected")
	check(g.aim_slider.min_value==0.0 and g.aim_slider.max_value==360.0,"full compass control available")
	g._select_tire(5);g.slow_enabled=false
	var chosen:=270.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--bearing="):chosen=arg.trim_prefix("--bearing=").to_float()
	var natural:bool="--natural-radial" in OS.get_cmdline_user_args()
	var bearings:=[chosen] if natural else [0.0,90.0,180.0,270.0]
	for b in bearings:
		var origin:Vector3=g.tire.position
		g.aim_slider.value=b
		g.power_slider.value=g.power_slider.max_value
		g.launch()
		check(g.state=="RUNNING","actual legal launch at bearing "+str(b))
		var a:=deg_to_rad(float(b));var desired:=Vector2(sin(a),-cos(a))
		var v:Vector3=g.tire.linear_velocity
		check(Vector2(v.x,v.z).normalized().dot(desired)>.96,"real launch vector follows compass")
		await ticks(30)
		var d:Vector3=g.tire.position-origin
		check(Vector2(d.x,d.z).dot(desired)>.15,"actual physical motion in chosen bearing")
		print("RADIAL RELEASE ",b," position=",LabTrace.vec(g.tire.position)," displacement=",LabTrace.vec(d)," progress_m=",g.distance)
		if natural:
			var peak_heat:=0.0
			for i in 72000:
				await physics_frame
				peak_heat=maxf(peak_heat,g.heat)
				if i%2400==0:print("RADIAL NATURAL ",g.time," path=",g.total_path," p=",g.tire.position," speed=",g.top_speed," heat=",g.heat)
				if g.state!="RUNNING":break
			check(g.state=="RESULTS","natural radial run terminates")
			if "--expect-crater" in OS.get_cmdline_user_args():check(peak_heat>0.0,"actual inward crater hazard contact")
			else:check(g.total_path>=1000.0,"actual radial route exceeds one kilometre")
			print("RADIAL NATURAL END ",JSON.stringify({"bearing":b,"duration":g.time,"path":g.total_path,"progress":g.distance,"heat":peak_heat,"rest":g.run_rest.snapshot(),"hits":g.career_hits.hits.size(),"score":g.stage_score,"stream":g.world.regional_stream.snapshot()}))
		else:
			g.load_stage(3,true)
			await ticks(4)
	print("CALDERA RADIAL LAUNCH QA %d assertions, %d failures"%[checks,failures])
	quit(1 if failures else 0)
