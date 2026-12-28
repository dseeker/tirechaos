extends SceneTree
# Actual runtime update order; real body and camera; no raster screenshot claim.
const Runtime=preload("res://scripts/career_runtime.gd")
const Route=preload("res://tests/dynamic_crate_route.gd")
const SPEED:=100./3.6
var g:Node3D
var count:=0
var failures:=0
class Observer extends Node:
	var game:Node3D
	var records:Array[Dictionary]=[]
	var enabled:=false
	func _process(_delta:float)->void:
		if not enabled:return
		var o:ImpactCinematic=game.impact_cinematic
		var cue:Dictionary=game.camera_hud_status()
		records.append({"active":o.active,"elapsed":o.elapsed,"factor":game.cinematic_factor,"time_scale":Engine.time_scale,"shot":game.camera.shot,"manual":game.camera.manual,"surface":game.surface_name,"badge":game.camera_badge.text,"title":game.impact_title.text,"draw_badge":cue.badge,"draw_cue":cue.cue,"camera":LabTrace.vec(game.camera.global_position),"tire":LabTrace.vec(game.tire.global_position),"score":game.stage_score})
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	count+=1;failures+=int(not ok)
	print(("PASS " if ok else "FAIL ")+msg)
func ticks(n:int)->void:
	for i in n:await physics_frame
func _press_c()->void:
	var e:=InputEventKey.new();e.keycode=KEY_C;e.pressed=true;g._unhandled_input(e)
func test_geometry(statuses:Array[Dictionary])->void:
	var normal:Font=ThemeDB.fallback_font;var heading:Font=load("res://assets/fonts/BebasNeue-Regular.ttf")
	var viewports:=[Vector2(960,540),Vector2(1280,720),Vector2(1680,720),Vector2(1440,540),Vector2(1024,768)]
	var failures_local:=0;var min_px:=29;var badges:=0;var centers:=0
	for viewport:Vector2 in viewports:
		var fit:=minf(viewport.x/1280.,viewport.y/720.);var w:=viewport.x/fit
		for style:int in [0,1]:
			var right:=DescentHUDArt.TOP_IDENTITY_RIGHT if style==0 else CinematicHUDArt.ID_RIGHT
			var max_badge:=right-35. if style==0 else 390.
			var max_center:=DescentHUDArt.camera_cue_center_span(w,right);var preferred:=29 if style==0 else 25
			for r:Dictionary in statuses:
				var badge:String=r.draw_badge;var cue:String=r.draw_cue
				var bpx:=DescentHUDArt.camera_cue_fit_px(normal,badge,max_badge,14);var bw:=normal.get_string_size(badge,HORIZONTAL_ALIGNMENT_LEFT,-1,bpx).x
				if bw>max_badge+.01 or bpx<9:failures_local+=1
				badges+=1;min_px=mini(min_px,bpx)
				if cue.is_empty():continue
				var cpx:=DescentHUDArt.camera_cue_fit_px(heading,cue,max_center,preferred);var cw:=heading.get_string_size(cue,HORIZONTAL_ALIGNMENT_LEFT,-1,cpx).x
				if cw>max_center+.01 or cpx<9 or (w*.5-cw*.5)*fit<0 or (w*.5+cw*.5)*fit>viewport.x:failures_local+=1
				centers+=1;min_px=mini(min_px,cpx)
	check(failures_local==0,"actual loaded font extents fit both draw adapters in five viewports")
	print("HUD_CUE_GEOMETRY ",JSON.stringify({"badge_cases":badges,"center_cases":centers,"minimum_px":min_px,"overflow":failures_local}))
func run()->void:
	var requested:bool="--camera-hud-true-cue" in OS.get_cmdline_user_args() and not "--no-camera-hud-true-cue" in OS.get_cmdline_user_args()
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("reduce_motion",false,false)
	g=load("res://scenes/descent_next_gen.tscn").instantiate()
	check(g.true_camera_hud==requested,"exact reversible flag state")
	if not requested:g.free();quit(int(failures>0));return
	root.add_child(g);await ticks(6)
	g.career.read_only=true;var p:Runtime.Progress=g.career.progress
	p.clean_stars=[3,3,3,3,3,3];p.clean_scores=[2000,3000,3500,4000,4500,5000];p.mastery_stars=[3,3,3,3,3,3]
	p.records["mastery:irish_meadows:quarry_loader"]={"clears":1,"best_stars":2};p.records["mastery:irish_meadows:mining_truck"]={"clears":1,"best_stars":3}
	check(g._career_set_stage(0,Runtime.Progress.Mode.MASTERY),"actual legal career stage")
	g._select_tire(11);await ticks(6)
	var chosen:=Route.choose(g)
	if chosen.is_empty():check(false,"actual swept named route");quit(4);return
	var target:DescentTarget=chosen.target;var target_id:=target.target_id;var start:Vector3=chosen.start;var heading:=deg_to_rad(float(chosen.heading_deg));var vel:Vector3=chosen.tangent*SPEED
	g.aim_slider.value=chosen.heading_deg;g.power_slider.value=11;g.slow_enabled=true;g.launch();await ticks(2)
	check(g.state=="RUNNING" and g.stage_score==0 and g.career_hits.hits.is_empty(),"normal attempt with no phantom score")
	g.tire.freeze=true;g.tire.global_position=start;g.tire.rotation=Vector3(0,-heading,0);g.last_position=start;g.last_x=start.x
	g.camera.manual=DescentCamera.Shot.DIRECTOR;g.camera.shot=DescentCamera.Shot.CHASE;g.camera.shot_age=3.0;g.camera.initialized=false;g.camera.update_camera(.016,start,vel,true,g.world)
	g.tire.freeze=false;g.tire.linear_velocity=vel;g.tire.angular_velocity=g.tire.global_basis.z*(-CareerLaunchProfile.launch_spin(SPEED,float(g.effective_spec().radius)))
	g.pre_contact_speed=SPEED;g.pre_contact_dir=vel.normalized();g.cinematic_clock_usec=Time.get_ticks_usec()
	var observer:=Observer.new();observer.game=g;observer.process_priority=100;root.add_child(observer);observer.enabled=true
	var started:=false
	for i in 650:
		await physics_frame
		if g.impact_cinematic.active and g.impact_cinematic.trigger_id==target_id:started=true
		if started and not g.impact_cinematic.active:await ticks(8);break
	observer.enabled=false
	var orbit:Array[Dictionary]=[];var resume:Array[Dictionary]=[];var recovered:=0;var mismatches:=0
	for row in observer.records:
		if row.active and row.shot==DescentCamera.Shot.HERO:
			var recovering:bool=row.elapsed>ImpactCinematic.DURATION*.5 and row.factor>ImpactCinematic.SLOW_FACTOR+.0001
			if not recovering:orbit.append(row)
			else:resume.append(row)
			var expected:=("RESUMING" if recovering else "IMPACT ORBIT")+"  /  %.2f×"%row.factor
			if row.badge!=row.draw_badge or row.title!=row.draw_cue or row.draw_cue!=expected or not row.surface in row.badge:mismatches+=1
		elif started and row.elapsed>=4.0 and not row.active:
			if row.draw_cue.is_empty() and row.shot==DescentCamera.Shot.SKATE and row.title!="IMPACT ORBIT":recovered+=1
	check(started and orbit.size()>=30 and resume.size()>=4 and recovered>=1,"actual camera orbit, true ramp and resumed Skate observed")
	check(mismatches==0 and resume[-1].factor>.85 and resume[0].factor<.35 and orbit[0].factor>.7,"actual process-order player label & draw cue agree with real orbit and variable factor")
	# Same actual frame and exact body/eye before/after feature-off badge update.
	var pos:Vector3=g.tire.global_position;var cam:Transform3D=g.camera.global_transform;var score:int=g.stage_score
	g.true_camera_hud=false;g._update_hud()
	check(g.camera_badge.text==Runtime.MODES[g.career.mode].to_upper()+" / "+DescentCamera.LABELS[g.camera.shot],"explicit off restores exact old display")
	g.true_camera_hud=true;g._update_hud()
	check(g.tire.global_position==pos and g.camera.global_transform==cam and g.stage_score==score,"cue updates leave actual body eye and score unchanged")
	for i in 6:_press_c()
	await ticks(8)
	var manual:Dictionary=g.camera_hud_status()
	check(g.camera.manual==DescentCamera.Shot.HERO and g.camera.shot==DescentCamera.Shot.HERO and manual.cue.is_empty() and "HERO" in manual.badge and not "ORBIT" in manual.badge,"actual public manual Hero not a fake automatic orbit")
	var rows:Array[Dictionary]=orbit+resume
	rows.append({"draw_badge":manual.badge,"draw_cue":manual.cue})
	test_geometry(rows)
	print("HUD_CUE_ACTUAL ",JSON.stringify({"orbit":orbit.size(),"resume":resume.size(),"recovered":recovered,"mismatch":mismatches,"first":orbit[0],"last":resume[-1],"manual":manual,"actual_hit":g.career_hits.hits.has(target_id),"hud_class":g.hud_art.get_script().resource_path}))
	print("CAMERA HUD TRUE CUE QA ",count," checks, ",failures," failures")
	quit(int(failures>0))
