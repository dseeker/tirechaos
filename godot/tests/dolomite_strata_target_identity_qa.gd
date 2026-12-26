extends SceneTree
## Actual scene roster for opt-in strata versus original field. Separate
## processes compare sorted IDs/types and original horizontal foundations.
func _initialize()->void:call_deferred("run")
func run()->void:
	var g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	for i in 2:g.career.progress.clean_stars[i]=2;g.career.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	if not g._career_set_stage(2,CareerProgress.Mode.CAREER):quit(2);return
	for i in 4:await physics_frame
	var w:MountainWorld=g.world
	var targets:Dictionary={};var fixed:Dictionary={}
	for t in w.targets.get_children():
		if t is DescentTarget:
			# Wildlife anchors are authored; live animation positions vary.
			var p:Vector3=t.position
			if t.kind>=3:p=t.graze_origin
			targets[t.target_id]={"kind":t.kind,"catalog":t.prop_catalog_id,"xy":[p.x,p.z],"mass":t.career_light_mass}
	for body in w.get_children():
		if body is StaticBody3D and str(body.name).begins_with("FixedBoulder_"):fixed[str(body.name)]=[body.position.x,body.position.z]
	print("TARGET IDENTITY ",JSON.stringify({"targets":targets,"fixed":fixed,"parked":w.regional_cartons.size(),"hazard_count":w.hazard_count}))
	quit()
