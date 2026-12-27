extends SceneTree
# Actual career selection of all 15 stock physical tire classes and
# ordinary legal rolling on the existing Irish stage. Capture optional
# same-ground launch views, without staging tire transforms or resizing.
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
func projected()->Dictionary:
	var s:Dictionary=g.effective_spec()
	var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF)
	for i in 36:
		var theta:=TAU*float(i)/36.0
		for z in [-.5,.5]:
			var p:Vector3=g.tire.global_transform*Vector3(cos(theta)*float(s.radius),sin(theta)*float(s.radius),z*float(s.width))
			if g.camera.is_position_behind(p):return {"inside":false,"height":-1.0}
			var pix:Vector2=g.camera.unproject_position(p);lo=lo.min(pix);hi=hi.max(pix)
	var vp:Vector2=g.get_viewport().get_visible_rect().size
	var center:Vector2=g.camera.unproject_position(g.tire.global_position)
	return {"inside":lo.x>=0 and lo.y>=0 and hi.x<=vp.x and hi.y<=vp.y,"height":hi.y-lo.y,"center_error":center.distance_to(vp*.5),"lo":[lo.x,lo.y],"hi":[hi.x,hi.y]}
func snap(name:String)->void:
	if output.is_empty():return
	RenderingServer.render_loop_enabled=true
	await process_frame
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	check(im!=null and not im.is_empty() and im.save_png(output.path_join(name+".png"))==OK,"actual native "+name)
	RenderingServer.render_loop_enabled=false
func configure()->bool:
	g.career.read_only=true
	var p:R.Progress=g.career.progress
	p.clean_stars=[3,3,3,3,3,3];p.mastery_stars=[3,3,3,3,3,3]
	p.records["mastery:irish_meadows:quarry_loader"]={"clears":1,"best_stars":2}
	p.records["mastery:irish_meadows:mining_truck"]={"clears":1,"best_stars":3}
	return g._career_set_stage(0,R.Progress.Mode.MASTERY)
func record(id:int,phase:String)->Dictionary:
	var info:Dictionary=g.camera.ground_eye_last.duplicate()
	var spec:Dictionary=g.effective_spec();var proj:=projected()
	var row:Dictionary={"index":id,"id":g.career.selected_id,"phase":phase,"radius":spec.radius,"mass":g.tire.mass,"eye":LabTrace.vec(g.camera.global_position),"subject":LabTrace.vec(g.tire.global_position),"ground":info,"fov":g.camera.fov,"focal_mm":g.camera.lens.focal_mm,"projection":proj,"score":g.stage_score,"time":g.time,"velocity":LabTrace.vec(g.tire.linear_velocity)}
	rows.append(row);print("GROUND EYE ",JSON.stringify(row));return row
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
	if DisplayServer.get_name()=="headless":output=""
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(10)
	check(configure(),"eligibility-only Irish actual mastery")
	var first_eye:=Vector3.ZERO
	var small:Dictionary={};var large:Dictionary={}
	for i in 15:
		g.aim_slider.value=0.0;g._select_tire(i);await ticks(80)
		var row:=record(i,"READY")
		check(g.career.selected_id==CareerProgress.TIRE_IDS[i],"real stock selected "+str(i))
		check(not row.ground.is_empty() and row.ground.clear and absf(float(row.ground.eye_m)-GroundEyeCamera.EYE_M)<.025 and absf(float(row.ground.horizontal_m)-GroundEyeCamera.DISTANCE_M)<.025,"fixed real ground eye and range "+str(i))
		check(absf(float(row.focal_mm)-24.0)<.01 and bool(row.projection.inside) and float(row.projection.center_error)<2.0,"one focal length, full visible tire, center pitch "+str(i))
		if i==0:first_eye=g.camera.global_position;small=row
		else:check(first_eye.distance_to(g.camera.global_position)<.03,"same world eye "+str(i))
		if i==14:large=row
		if i in [0,5,9,14]:await snap("ready-%02d"%i)
	check(float(small.ground.aim_pitch_deg)<0 and float(large.ground.aim_pitch_deg)>0.0 and float(large.ground.aim_pitch_deg)>float(small.ground.aim_pitch_deg)+8.0,"same eye tilts upward progressively for actual big tire")
	check(float(large.projection.height)/float(small.projection.height)>7.5,"actual visual size contrast retained")
	for i in [0,14]:
		if g.state=="RUNNING":
			g.career.cancel();g.tire.freeze=true;g.state="READY"
		g._cancel_auto_return("independent test run")
		check(configure(),"independent actual launch setup")
		g._select_tire(i);g.aim_slider.value=0.0;g.power_slider.value=6.0;g.slow_enabled=false
		await ticks(6);g.launch()
		# Explicit normal CHASE selection; no body mutation after launch.
		for tries in 8:
			if g.camera.manual==DescentCamera.Shot.CHASE:break
			var key:=InputEventKey.new();key.keycode=KEY_C;key.pressed=true;g._unhandled_input(key)
		var initial:Vector3=g.tire.global_position
		await ticks(120)
		var row:=record(i,"CHASE")
		check(g.state=="RUNNING" and g.tire.global_position.distance_to(initial)>.5,"real rolling selected tire "+str(i))
		check(g.camera.shot==DescentCamera.Shot.CHASE and not row.ground.is_empty() and row.ground.clear,"actual normal chase selected "+str(i))
		check(absf(float(row.ground.eye_m)-GroundEyeCamera.EYE_M)<.05 and absf(float(row.ground.horizontal_m)-GroundEyeCamera.DISTANCE_M)<.05 and absf(float(row.focal_mm)-24.0)<.05,"same fixed range and eye while rolling "+str(i))
		check(bool(row.projection.inside),"actual rolling tire entirely framed "+str(i))
		await snap("chase-%02d"%i)
	if not output.is_empty():
		var f:=FileAccess.open(output.path_join("ground-eye-trace.json"),FileAccess.WRITE)
		f.store_string(JSON.stringify({"actual_career_selection":true,"physical_no_scale_injection":true,"rows":rows,"checks":checks,"failures":failures},"  "))
	print("GROUND EYE QA ",checks," checks, ",failures," failures")
	quit(int(failures>0))
