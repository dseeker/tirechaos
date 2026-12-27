extends SceneTree
# Actual selected source tire, legal launch from ordinary Irish start. Earned
# eligibility fixture only; no target/tire/velocity/score manipulation.
const Runtime=preload("res://scripts/career_runtime.gd")
var g:Node3D
var output:=""
var index:=3
var failures:=0
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func snap(name:String)->void:
	RenderingServer.render_loop_enabled=true
	await process_frame
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	var rc:=im.save_png(output.path_join(name+".png"))
	print("FOUR SOURCE VIEW ",name," size=",im.get_size()," err=",rc)
	RenderingServer.render_loop_enabled=false
	if rc!=OK:failures+=1
func check(ok:bool,label:String)->void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
		if a.begins_with("--tire-index="):index=int(a.trim_prefix("--tire-index="))
	if output.is_empty() or DisplayServer.get_name()=="headless" or index not in [3,4,5,9]:quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	await ticks(6)
	g.career.read_only=true
	var progress:Runtime.Progress=g.career.progress
	progress.clean_stars=[3,3,3,3,3,3]
	progress.mastery_stars=[3,3,3,3,3,3]
	check(g._career_set_stage(0,Runtime.Progress.Mode.MASTERY),"actual eligible Irish mastery")
	g._select_tire(index)
	var id:String=Runtime.Progress.TIRE_IDS[index]
	check(g.career.selected_id==id,"actual selected "+id)
	g.aim_slider.value=0.0;g.power_slider.value=g.power_slider.max_value
	g.slow_enabled=true
	await ticks(6)
	check(g.career_hits.hits.is_empty() and g.stage_score==0,"fresh ordinary launch has untouched score and ledger")
	await snap(id+"-ready")
	var start:Vector3=g.tire.global_position
	g.launch()
	await ticks(30)
	check(g.state=="RUNNING" and g.tire.global_position.distance_to(start)>.05 and g.tire.linear_velocity.length()>.05,"actual legal natural launch rolling")
	await snap(id+"-rolling")
	var contact:=false
	for i in 1800:
		if not g.career_hits.hits.is_empty() and g.stage_score>0:
			contact=true;break
		if g.state!="RUNNING":break
		await physics_frame
	check(contact,"actual natural accepted target contact and score")
	if contact:
		if g.impact_cinematic.active:
			for i in 120:
				if not g.impact_cinematic.active or g.impact_cinematic.elapsed>=.9:break
				await physics_frame
		await snap(id+"-contact")
	print("FOUR SOURCE GAMEPLAY ",JSON.stringify({"id":id,"mass":g.tire.mass,"radius":g.effective_spec().radius,"width":g.effective_spec().width,"distance_m":g.tire.global_position.distance_to(start),"speed_mps":g.tire.linear_velocity.length(),"score":g.stage_score,"actual_hits":g.career_hits.hits.size(),"contact":contact,"camera":DescentCamera.LABELS[g.camera.shot],"camera_skate":g.camera.skate.snapshot(),"impact_active":g.impact_cinematic.active,"impact_elapsed_real_s":g.impact_cinematic.elapsed}))
	quit(int(failures>0))
