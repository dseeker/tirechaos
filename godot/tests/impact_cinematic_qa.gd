extends SceneTree
# Actual natural starter bicycle contact; real camera/process clock. Run on
# headless fixed step or native/Web-profile GL renderer. No score/contact
# injection. Optional native screenshots come from the live game viewport.
var checks:=0
var failures:=0
var out:=""
var manual:=false
var comfort:=false
func check(ok:bool,msg:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func _initialize()->void:call_deferred("run")
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):out=arg.trim_prefix("--out=")
		if arg=="--manual":manual=true
		if arg=="--comfort":comfort=true
	var settings:=root.get_node_or_null("PlayerSettings")
	var old_reduce:bool=settings.values.reduce_motion if is_instance_valid(settings) else false
	if is_instance_valid(settings):settings.values.reduce_motion=comfort
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g)
	for i in 8:await physics_frame
	check(g.next_gen_career and absf(g.tire.mass-.36)<.001,"actual starter bicycle tire at real size/mass")
	if manual:
		var event:=InputEventKey.new();event.keycode=KEY_C;event.pressed=true
		g._unhandled_input(event)
		check(g.camera.manual==DescentCamera.Shot.CHASE,"actual C selects manual chase before launch")
	g.power_slider.value=13
	g.aim_slider.value=0.0
	g.launch()
	var hit:=false
	for i in 1600:
		await process_frame
		if g.impact_cinematic.active or ((manual or comfort) and not g.career_hits.hits.is_empty()):hit=true;break
		if g.state!="RUNNING":break
	check(hit and not g.career_hits.hits.is_empty(),"natural actual starter physical target contact")
	if manual or comfort:
		check(not g.impact_cinematic.active and is_equal_approx(Engine.time_scale,1.0),"manual or reduced-motion selection blocks automatic slowdown/cut")
		if manual:
			check(g.camera.manual==DescentCamera.Shot.CHASE and g.camera.shot==DescentCamera.Shot.CHASE and g.camera.is_position_in_frustum(g.tire.global_position),"manual chase remains selected and framed after natural impact")
		if is_instance_valid(settings):settings.values.reduce_motion=old_reduce
		print("IMPACT COMFORT QA ",checks," checks, ",failures," failures")
		quit(1 if failures>0 else 0);return
	if not hit:
		quit(1);return
	var id:String=g.impact_cinematic.trigger_id
	var start_relative:Vector3=g.camera.position-g.tire.position
	var start_camera:Vector3=g.camera.position
	var max_rel:=0.0
	var max_angle:=0.0
	var lens_min:=INF
	var lens_max:=0.0
	var min_factor:=1.0
	var min_clearance:=INF
	var framed:=0
	var paired:=0
	var pair_framed:=0
	var frames:=0
	var checkpoints:Array[float]=[.3,.9,1.6,2.4,3.2,3.85]
	var capture_index:=0
	var active:=true
	if out!="" and DisplayServer.get_name()!="headless":DirAccess.make_dir_recursive_absolute(out)
	for i in 900:
		await process_frame
		if not g.impact_cinematic.active:
			active=false
			break
		var seq:ImpactCinematic=g.impact_cinematic
		var rel:Vector3=g.camera.position-g.tire.position
		max_rel=maxf(max_rel,rel.distance_to(start_relative))
		var a:=Vector2(start_relative.x,start_relative.z)
		var b:=Vector2(rel.x,rel.z)
		if a.length()>.1 and b.length()>.1:max_angle=maxf(max_angle,absf(a.angle_to(b)))
		lens_min=minf(lens_min,g.camera.lens.focal_mm)
		lens_max=maxf(lens_max,g.camera.lens.focal_mm)
		min_factor=minf(min_factor,Engine.time_scale)
		min_clearance=minf(min_clearance,g.camera.position.y-g.world.height(g.camera.position.x,g.camera.position.z))
		frames+=1
		if g.camera.is_position_in_frustum(g.tire.position):framed+=1
		if seq.paired and seq.elapsed>.45 and seq.elapsed<2.8:
			paired+=1
			if g.camera.is_position_in_frustum(g.tire.position) and g.camera.is_position_in_frustum(seq.last_target):pair_framed+=1
		if capture_index<checkpoints.size() and seq.elapsed>=checkpoints[capture_index]:
			print("IMPACT FRAME ",JSON.stringify(seq.snapshot(g.camera,g.tire.position)))
			if out!="" and DisplayServer.get_name()!="headless":
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(out+"/impact_%02d.png"%capture_index)
			capture_index+=1
	check(not active and absf(g.impact_cinematic.elapsed-4.0)<.02,"four-second unscaled orbit completes")
	check(max_rel>1.0 and max_angle>1.0,"visible relative camera dolly and angular orbit rather than frozen chase")
	check(lens_max-lens_min>8.0,"visible focal-length transition")
	check(min_factor<=.35 and is_equal_approx(Engine.time_scale,1.0),"time slows then smoothly returns to live")
	var follow:Dictionary=g.camera.skate.snapshot()
	check(g.camera.manual==DescentCamera.Shot.DIRECTOR and g.camera.shot==DescentCamera.Shot.SKATE and follow.get("active",false) and follow.get("framed",false) and g.camera.is_position_in_frustum(g.tire.global_position),"automatic sequence restores actual default active framed Skate follow")
	check(min_clearance>.35,"camera remains above physical terrain")
	check(frames>30 and float(framed)/maxi(1,frames)>.90,"tire remains framed across shot")
	check(paired==0 or float(pair_framed)/maxi(1,paired)>.85,"nearby actual hit pair composed together")
	check(g.career_hits.hits.has(id),"camera trigger is an actual authored target hit, no fake score")
	print("IMPACT SUMMARY elapsed ",g.impact_cinematic.elapsed," position travel ",g.camera.position.distance_to(start_camera)," relative movement ",max_rel," orbit angle ",max_angle," focal mm ",lens_min,"→",lens_max," min time factor ",min_factor," tire framed ",framed,"/",frames," pair ",pair_framed,"/",paired," terrain clearance ",min_clearance," score ",g.stage_score," target ",id)
	if is_instance_valid(settings):settings.values.reduce_motion=old_reduce
	print("IMPACT QA ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
