extends SceneTree
## Genuine player-like release smoke on both actual region scenes. No tire
## reposition, injected score, altered collision or artificial hit.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+msg)
func run()->void:
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g)
	for k in 5:await physics_frame
	g.career.progress.clean_stars[0]=2 # prior eligibility only for second-map fixture
	for stage in 2:
		if stage!=g.biome:
			check(g._career_set_stage(stage,CareerProgress.Mode.PRACTICE),"actual second stage prior-clear fixture")
			for k in 5:await physics_frame
		g.slow_enabled=false
		var start:Vector3=g.tire.position
		var field:RegionalLandcoverArt=g.world.regional_landcover_art
		check(field!=null and field.profile==g.world.regional_profile,"actual shared habitat mask stage %d"%stage)
		g.aim_slider.value=0.0;g.power_slider.value=g.power_slider.max_value;g.launch()
		check(g.state=="RUNNING","normal allowed release stage %d"%stage)
		for i in 1200:
			await physics_frame
			if g.state!="RUNNING":break
		check(g.tire.position.is_finite() and g.tire.position.distance_to(start)>5.0 and g.total_path>5.0,"actual physical motion with material enabled stage %d"%stage)
		print("LANDCOVER RELEASE ",JSON.stringify({"stage":stage,"time_s":g.time,"path_m":g.total_path,"score":g.stage_score,"hit_ids":g.career_hits.hits.keys(),"position":LabTrace.vec(g.tire.position),"physical_tiles":g.world.regional_stream.fine.size(),"status":g.state}))
		if g.state=="RUNNING":g.prepare() # ordinary reset after smoke; no completion claim.
	print("LANDCOVER RELEASE QA checks=",checks," failures=",failures)
	quit(failures)
