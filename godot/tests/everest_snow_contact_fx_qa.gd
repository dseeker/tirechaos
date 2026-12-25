extends SceneTree
# Actual real-scale DEM scene and prior-five-clears read-only profile fixture.
# Natural earned tractor launch; no velocity/position/contact injections.
var failures:=0
var checks:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func run()->void:
	var game:Node3D=load("res://scenes/everest_nextgen_stage.tscn").instantiate()
	root.add_child(game)
	for i in 3:await physics_frame
	var p:=CareerProgress.new()
	for i in range(5):p.clean_stars[i]=2
	p.selected_tire="tractor"
	game.use_profile(p,CareerProgress.Mode.CAREER,true)
	for i in 3:await physics_frame
	check(game.state=="READY","actual Everest eligible prior-five-clears fixture")
	check(game.launch(10.0,90.0),"natural earned tractor launch")
	var fx:SnowContactFX=game.snow.contact_fx
	for i in 14400:
		await physics_frame
		if game.state!="RUNNING":break
		if game.path_length>1000 and fx.emitted_powder>100 and fx.burst_count>0:break
	var data:=fx.snapshot()
	print("SNOW TRUE SCALE EVEREST ",JSON.stringify({"surface":data,"path_m":game.path_length,"speed_mps":game.top_speed,"state":game.state,"releases":game.snow_releases,"position":LabTrace.vec(game.tire.position),"terrain_tiles":game.world.fine.size()}))
	check(game.path_length>500 and game.top_speed>20,"natural high-speed real DEM descent")
	check(fx.powder_samples>0 and fx.emitted_powder>10 and fx.rut_count>0,"actual DEM snow solver contacts drive trail and powder")
	check(fx.burst_count>0 and fx.peak_pressure>0.0,"actual landing burst and measured pressure")
	check(game.world.max_resident<=14,"unchanged bounded DEM terrain")
	check(game.snow.peak_chunks<=64,"unchanged bounded avalanche chunks")
	check(is_equal_approx(game.tire.mass,105.23),"tire physical mass unchanged")
	print("EVEREST SNOW FX QA ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
