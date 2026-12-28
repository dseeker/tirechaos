extends SceneTree
# Diagnostic only: true authored moving crate, actual Jolt swept shape, real
# staged mid-run momentum then untouched normal game physics and scoring.
const Runtime=preload("res://scripts/career_runtime.gd")
const SPEED:=100./3.6
const Route=preload("res://tests/dynamic_crate_route.gd")
const Fit=preload("res://scripts/impact_framing.gd")
var g:Node3D
var trace_path:=""
var failures:=0
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func need(ok:bool,msg:String)->void:
	if not ok:failures+=1;printerr(msg)
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--trace="):trace_path=a.trim_prefix("--trace=")
	if trace_path.is_empty() or not CareerMovableProp.enabled():quit(2);return
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("reduce_motion",false,false)
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(6)
	g.career.read_only=true;var p:Runtime.Progress=g.career.progress
	p.clean_stars=[3,3,3,3,3,3];p.clean_scores=[2000,3000,3500,4000,4500,5000];p.mastery_stars=[3,3,3,3,3,3]
	p.records["mastery:irish_meadows:quarry_loader"]={"clears":1,"best_stars":2};p.records["mastery:irish_meadows:mining_truck"]={"clears":1,"best_stars":3}
	need(g._career_set_stage(0,Runtime.Progress.Mode.MASTERY),"actual mastery stage")
	g._select_tire(11);await ticks(6)
	need(g.career.selected_id==Runtime.Progress.TIRE_IDS[11] and g.tire.mass>=200. and g.state=="READY","actual legal Monster Truck")
	var route:=Route.choose(g)
	if route.is_empty() or failures>0:g.trace.close();quit(4);return
	var target:DescentTarget=route.target;var target_id:=target.target_id;var direction:Vector3=route.direction;var heading:=deg_to_rad(float(route.heading_deg));var start:Vector3=route.start
	var staged_v:Vector3=route.tangent*SPEED
	g.aim_slider.value=route.heading_deg;g.power_slider.value=11;g.slow_enabled=true;g.launch();await ticks(2)
	need(g.state=="RUNNING" and g.stage_score==0 and g.career_hits.hits.is_empty(),"normal attempt with no phantom score")
	g.tire.freeze=true;g.tire.global_position=start;g.tire.rotation=Vector3(0,-heading,0);g.last_position=start;g.last_x=start.x
	g.camera.manual=DescentCamera.Shot.DIRECTOR;g.camera.shot=DescentCamera.Shot.CHASE;g.camera.shot_age=3.0;g.camera.initialized=false;g.camera.update_camera(.016,start,staged_v,true,g.world)
	g.tire.freeze=false;g.tire.linear_velocity=staged_v;g.tire.angular_velocity=g.tire.global_basis.z*(-CareerLaunchProfile.launch_spin(SPEED,float(g.effective_spec().radius)))
	g.pre_contact_speed=SPEED;g.pre_contact_dir=staged_v.normalized();g.cinematic_clock_usec=Time.get_ticks_usec()
	var panels:Dictionary={};var initial:Dictionary={};var started_tick:=Engine.get_physics_frames();var post_path:=0.;var lens_samples:=0;var close_samples:=0;var full_samples:=0;var narrow_samples:=0
	for i in 520:
		await physics_frame
		if not g.impact_cinematic.active or g.impact_cinematic.trigger_id!=target_id:
			if not panels.is_empty() and not g.impact_cinematic.active:break
			continue
		var lens:Dictionary=g.camera.lens_snapshot()
		var fit:=Fit.projected(g.camera,g.tire.global_position,g.tire.global_basis,float(g.effective_spec().radius),float(g.effective_spec().width))
		if fit.full:full_samples+=1
		var box:Rect2=fit.bounds
		if box.size.y>=.18 and box.size.y<=.90 and g.camera.global_position.distance_to(g.tire.global_position)<=12.:narrow_samples+=1
		if lens.profile=="IMPACT_MOVING_ORBIT":lens_samples+=1
		if lens.profile=="IMPACT_MOVING_ORBIT" and not lens.deep and lens.focal_mm>=40. and lens.aperture_f<=4.5:close_samples+=1
		for body in g.impact_cinematic.bodies:
			if not is_instance_valid(body) or not body is RigidBody3D or body.get_parent()!=g.world.debris:continue
			var id:int=body.get_instance_id()
			if not initial.has(id):initial[id]=body.global_position;panels[id]={"max_displacement_m":0.,"max_speed_mps":0.}
			panels[id].max_displacement_m=maxf(panels[id].max_displacement_m,body.global_position.distance_to(initial[id]))
			panels[id].max_speed_mps=maxf(panels[id].max_speed_mps,body.linear_velocity.length())
		post_path=g.total_path
	g.trace.close()
	var hit:Dictionary={};var impact:Dictionary={};var release:Dictionary={}
	for l in FileAccess.get_file_as_string(trace_path).split("\n",false):
		var e=JSON.parse_string(l)
		if not e is Dictionary or str(e.get("data",{}).get("target",""))!=target_id:continue
		if e.event=="career_hit":hit=e.data
		if e.event=="career_moving_prop_impact" and e.data.direct and impact.is_empty():impact=e.data
		if e.event=="career_moving_crate_release":release=e.data
	var moved:=0
	for w in panels.values():
		if w.max_displacement_m>=.40 and w.max_speed_mps>=2.:moved+=1
	need(not hit.is_empty() and float(hit.get("speed_mps",0.))>=25. and float(hit.get("evidence_ns",0.))>0. and hit.get("evidence_type","") in ["solver_manifold","solver_body_delta"],"actual named solver contact >=90km/h")
	need(not impact.is_empty() and impact.direct and float(impact.impulse_ns)>0. and not release.is_empty() and int(release.pieces)>=3 and moved>=3,"actual direct physical panels displaced")
	need(close_samples>=3 and lens_samples>0,"actual selective lens focus telemetry")
	need(lens_samples>100 and full_samples>=lens_samples*.85 and narrow_samples>=lens_samples*.70 and not g.impact_cinematic.active and absf(g.impact_cinematic.elapsed-4.)<.05 and is_equal_approx(Engine.time_scale,1.),"actual close whole tire camera and complete time recovery")
	print("CRATE_STAGE_WITNESS ",JSON.stringify({"id":target_id,"hit":hit,"impact":impact,"release":release,"panels":panels,"moved":moved,"lens_samples":lens_samples,"close_lens_samples":close_samples,"full_samples":full_samples,"narrow_samples":narrow_samples,"elapsed_real":g.impact_cinematic.elapsed,"restored_time":Engine.time_scale,"physical_ticks":Engine.get_physics_frames()-started_tick,"path_m":post_path,"score":g.stage_score,"state":g.state,"errors":failures}))
	quit(int(failures>0))
