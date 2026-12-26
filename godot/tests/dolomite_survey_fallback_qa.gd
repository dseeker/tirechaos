extends SceneTree
## Run with --dolomite-survey and asset absent, as in current Web export.
func _initialize()->void:call_deferred("run")
func run()->void:
	var g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	for i in 2:g.career.progress.clean_stars[i]=2;g.career.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	if not g._career_set_stage(2,CareerProgress.Mode.CAREER):quit(2);return
	for i in 4:await physics_frame
	var p:=g.world.regional_profile as DolomiteRadialTerrain
	var passed:bool=p!=null and not p is DolomiteSurveyTerrain and absf(p.height(-12,0)-832.0)<.01 and g.aim_slider.min_value==0 and g.aim_slider.max_value==360 and g.world.ground_material.get_shader_parameter("survey_terrain")==false
	print(("PASS " if passed else "FAIL ")+"actual missing source asset falls back to original fictional radial stage and original material; no zero terrain or invisible survey")
	quit(0 if passed else 1)
