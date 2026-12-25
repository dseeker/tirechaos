extends SceneTree
## One real normal launch from actual campaign scene under both visual modes.
## No forced states except eligible prior stars. Compare actual terminal JSON.
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(4)
	for i in 3:g.career.progress.clean_stars[i]=2
	if not g._career_set_stage(3,CareerProgress.Mode.CAREER):quit(2);return
	await ticks(4);g._select_tire(5);g.slow_enabled=false
	var w:MountainWorld=g.world
	var candidate:=CalderaLithofacies.active(w.regional_profile)
	if bool(w.ground_material.get_shader_parameter("caldera_lithofacies"))!=candidate:quit(3);return
	var site:=w.targets.get_node_or_null("B3-EXP-00-02") as DescentTarget
	if site==null:quit(4);return
	var aim:=Vector2(site.position.x,site.position.z)-CalderaRadialRegion.START_RIM
	g.aim_slider.value=fposmod(rad_to_deg(aim.angle())+90.,360.)
	g.power_slider.value=g.power_slider.max_value;g.launch()
	for i in 24000:
		await physics_frame
		if g.state!="RUNNING":break
	var result:Dictionary={"state":g.state,"path":g.total_path,"distance":g.distance,"duration":g.time,"score":g.stage_score,"hits":g.career_hits.hits.keys(),"position":LabTrace.vec(g.tire.position),"rest":g.run_rest.snapshot()}
	print("LITHOFACIES_MOTION ",JSON.stringify(result))
	var ok:bool=g.state=="RESULTS" and g.career_hits.hits.has(site.target_id) and g.run_rest.snapshot().rest_seconds>=1.99
	print(("PASS " if ok else "FAIL ")+"actual legal shot reached physical rest and contacted existing expedition equipment, visual mode="+str(candidate))
	quit(int(not ok))
