extends SceneTree
# Actual selected stock smallest and largest rollers, ordinary legal
# ground release, no body staging. Check real full carcass silhouette.
const R=preload("res://scripts/career_runtime.gd")
var g:Node3D
var output:=""
var failures:=0
var checks:=0
var rows:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func check(ok:bool,msg:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func configure()->bool:
	g.career.read_only=true
	var p:R.Progress=g.career.progress
	p.clean_stars=[3,3,3,3,3,3];p.mastery_stars=[3,3,3,3,3,3]
	p.records["mastery:irish_meadows:quarry_loader"]={"clears":1,"best_stars":2}
	p.records["mastery:irish_meadows:mining_truck"]={"clears":1,"best_stars":3}
	return g._career_set_stage(0,R.Progress.Mode.MASTERY)
func full_projection()->Dictionary:
	var s:Dictionary=g.effective_spec()
	var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF)
	for i in 36:
		var theta:=TAU*float(i)/36.0
		for z in [-.5,.5]:
			var p:Vector3=g.tire.global_transform*Vector3(cos(theta)*float(s.radius),sin(theta)*float(s.radius),z*float(s.width))
			if g.camera.is_position_behind(p):return {"inside":false,"height":-1.0,"margin":-1.0}
			var pix:Vector2=g.camera.unproject_position(p);lo=lo.min(pix);hi=hi.max(pix)
	var vp:Vector2=g.get_viewport().get_visible_rect().size
	var margin:=minf(minf(lo.x/vp.x,lo.y/vp.y),minf((vp.x-hi.x)/vp.x,(vp.y-hi.y)/vp.y))
	return {"inside":margin>=0.0,"height":hi.y-lo.y,"margin":margin}
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
	if DisplayServer.get_name()=="headless":output=""
	if not output.is_empty():DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(8)
	for i in [0,14]:
		if g.state=="RUNNING":
			g.career.cancel();g.tire.freeze=true;g.state="READY"
		g._cancel_auto_return("independent test run")
		check(configure(),"actual independent ordinary career launch")
		g._select_tire(i);g.aim_slider.value=0.0;g.power_slider.value=6.0;g.slow_enabled=false;await ticks(8)
		var init:Vector3=g.tire.global_position
		g.launch()
		var sampled:=0;var framed:=0;var near_ground:=0;var safe:=0;var margin_safe:=0
		var min_margin:=INF;var max_height:=0.0
		for tick in 160:
			await physics_frame
			if tick<35 or not g.camera.skate.active:continue
			var r:Dictionary=g.camera.skate.snapshot();var pr:=full_projection()
			if r.is_empty():continue
			sampled+=1;framed+=int(bool(pr.inside));safe+=int(bool(r.camera_sphere_clear));margin_safe+=int(float(pr.margin)>=.02)
			near_ground+=int(float(r.ground_eye_m)>=.27 and float(r.ground_eye_m)<1.3)
			min_margin=minf(min_margin,float(pr.margin));max_height=maxf(max_height,float(pr.height))
		var summary:Dictionary={"index":i,"id":g.career.selected_id,"radius":g.effective_spec().radius,"mass":g.tire.mass,"actual_path_m":g.tire.global_position.distance_to(init),"samples":sampled,"full_carcass_framed":framed,"margin_safe_2pct":margin_safe,"sphere_safe":safe,"near_ground":near_ground,"minimum_margin":min_margin,"projected_max_height":max_height,"actual_camera":g.camera.skate.snapshot(),"fov":g.camera.fov}
		rows.append(summary);print("ACTUAL CLOSE SKATE ",JSON.stringify(summary))
		check(g.camera.shot==DescentCamera.Shot.SKATE and g.state=="RUNNING" and summary.actual_path_m>.5,"genuine ordinary default Skate "+str(i))
		check(g.camera.skate.mount_distance==3.45 and sampled>=100 and framed>=sampled*.98 and margin_safe>=sampled*.95 and safe==sampled and near_ground>=sampled*.90 and g.camera.fov>73.0,"fixed 3.45m/16mm mount, real entire carcass framed with margin, near actual ground "+str(i))
		if not output.is_empty():
			RenderingServer.render_loop_enabled=true
			await process_frame;await RenderingServer.frame_post_draw
			var im:=root.get_texture().get_image();check(im!=null and not im.is_empty() and im.save_png(output.path_join("actual-close-skate-%02d.png"%i))==OK,"actual native stock tire")
			RenderingServer.render_loop_enabled=false
	if not output.is_empty():
		var f:=FileAccess.open(output.path_join("close-skate-trace.json"),FileAccess.WRITE);f.store_string(JSON.stringify({"actual_legal":true,"rows":rows,"checks":checks,"failures":failures},"  "))
	print("CLOSE SKATE QA ",checks," checks, ",failures," failures")
	quit(int(failures>0))
