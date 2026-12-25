extends SceneTree
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:bad+=1
	print(("PASS " if ok else "FAIL ")+msg)
func run()->void:
	var start:=Time.get_ticks_msec()
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g)
	var ms:=Time.get_ticks_msec()-start
	var art:IrishMeadowArt=g.world.irish_meadow
	var expected_live:=OS.get_cmdline_user_args().has("--scatter-live")
	check(is_instance_valid(art) and (art.baked_plan==null)==expected_live,"actual default career runtime selects correct baked/fallback path")
	if not expected_live:
		check(art.baked_plan.layout_backend.begins_with("protonscatter@") and art.baked_live_instances>0,"official layout resource consumed without plugin runtime")
		check(art.baked_live_instances<art.baked_plan.count,"camera-local instance residency")
		check(art.baked_plan.is_valid_for(g.world,art.baked_plan.profile,art.baked_catalog),"actual terrain/clearance fingerprint matches")
	print("RUNTIME ART baked=",not expected_live," setup_ms=",ms," total=",art.instances," resident=",art.baked_live_instances," active triangles=",art.baked_live_triangles," batches=",art.cells.size()," targets=",g.world.target_count," physical bodies=",g.world.scenery.fixed.size()+g.world.scenery.loose.size())
	for i in 5:await physics_frame
	var key:=InputEventKey.new();key.keycode=KEY_SPACE;key.pressed=true
	g._unhandled_input(key)
	for i in 5000:
		await physics_frame
		if g.career_hits.hits.size()>0 or g.state=="RESULTS":break
	check(g.career_hits.hits.size()>0 and g.impact_count>0,"natural default career launch still physically hits target")
	print("SCATTER RUNTIME QA ",checks," checks, ",bad," failures; score=",g.stage_score)
	quit(1 if bad>0 else 0)
