extends SceneTree
# Actual natural Summit Avalanche (100 real tires) and ordinary Bowling
# strike. Offline renderer starts recording after genuine mid-run motion.
# C is ordinary manual operator input; no body/score/event injection.
var storm:AvalancheGame
var bowl:TireTrials
var take_mode:=""
var output:=""
var source_sha:=""
var rows:Array[Dictionary]=[]
var camera_stage:Dictionary={}
var planned_window:Dictionary={}
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func hide_hud()->void:
	for layer in root.find_children("*","CanvasLayer",true,false):
		if layer is CanvasLayer and not layer is CinematicLensFX:layer.visible=false
func camera_key_storm()->void:
	var e:=InputEventKey.new()
	e.keycode=KEY_C;e.pressed=true
	storm._unhandled_input(e)
func frame_file(path:String,i:int)->String:return path.path_join("frame_%04d.png"%i)
func actual_image(path:String,i:int)->bool:
	var im:=root.get_texture().get_image()
	if im==null or im.is_empty() or im.get_size()!=Vector2i(1280,720):
		printerr("Actual native framebuffer invalid");return false
	return im.save_png(frame_file(path,i))==OK
func storm_capture(label:String,change_view_at:int)->bool:
	var path:=output.path_join(label)
	DirAccess.make_dir_recursive_absolute(path)
	rows.clear()
	var start_hits:=storm.hits
	var start_score:=storm.score_base
	var start_fragments:=storm.fragments.size()
	var start_time:=storm.elapsed
	RenderingServer.render_loop_enabled=true
	for i in 120:
		if i==change_view_at:camera_key_storm()
		await process_frame
		await RenderingServer.frame_post_draw
		if not actual_image(path,i):return false
		var framed:=0
		var max_speed:=0.0
		var moving:=0
		for tire in storm.active:
			if not is_instance_valid(tire):continue
			if storm.camera.is_position_in_frustum(tire.global_position):framed+=1
			var speed:=tire.linear_velocity.length()
			max_speed=maxf(max_speed,speed)
			if speed>2.0:moving+=1
		var row:Dictionary={"frame":i,"simulation_s":storm.elapsed,"released":storm.released,"active":storm.active.size(),"framed_active":framed,"moving":moving,"max_speed_mps":max_speed,"airborne_witnesses":storm.summit_airborne.size(),"tumbled_witnesses":storm.summit_tumbled.size(),"peak_clearance_m":storm.summit_peak_clearance,"peak_speed_sections":storm.summit_speed_peaks.duplicate(),"furthest_x":storm.furthest_x,"hits":storm.hits,"chains":storm.chains,"score":storm.score_base,"fragments":storm.fragments.size(),"camera":LabTrace.vec(storm.camera.global_position),"camera_view":storm.camera_view,"camera_mode":storm.camera_mode,"formation":storm.formation.snapshot(),"time_factor":Engine.time_scale,"sha256":FileAccess.get_sha256(frame_file(path,i))}
		rows.append(row)
		if i%10==0:print("ACTUAL STORM TRAILER ",JSON.stringify(row))
		if storm.phase!="RELEASE":printerr("Actual storm ended early");return false
	var f:=FileAccess.open(path.path_join("take.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"source_sha":source_sha,"take":label,"normal_legal_storm":true,"staged":false,"actual_source":"SUMMIT AVALANCHE 1560m exact visible/Jolt terrain","planned_tires":storm.tire_count,"released_tires":storm.released,"start_hits":start_hits,"start_score":start_score,"start_fragments":start_fragments,"start_sim_time":start_time,"operator_camera_C_frame":change_view_at,"camera_operator_stage":camera_stage,"actual_preflight_contact_window":planned_window,"game_camera":true,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"fps":30,"physics_hz":Engine.physics_ticks_per_second,"rows":rows},"\t")+"\n")
	f.close()
	RenderingServer.render_loop_enabled=false
	return true
func new_storm()->bool:
	if is_instance_valid(storm):
		storm.trace.close();root.remove_child(storm);storm.queue_free()
		await process_frame
	storm=load("res://scenes/avalanche.tscn").instantiate();root.add_child(storm)
	await ticks(5)
	if not StormRegion.Summit.enabled() or not storm.select_map(2):return false
	await ticks(5)
	storm.tire_count=100;storm.pattern=1
	hide_hud()
	return storm.begin(false)
func nearby_real_cluster()->RigidBody3D:
	var best:RigidBody3D
	var grade:float=-INF
	for tire in storm.active:
		if not is_instance_valid(tire) or tire.linear_velocity.length()<18.0:continue
		var p:=tire.global_position
		var neighbors:=0
		for other in storm.active:
			if other!=tire and other.global_position.distance_to(p)<16.0:neighbors+=1
		var value:=float(neighbors)*2.0+tire.linear_velocity.length()*.05+clampf(p.y-storm.ground_height(p.x,p.z),0.0,5.0)*.20
		if value>grade:grade=value;best=tire
	return best
func stage_storm_camera(body:RigidBody3D,reason:String)->bool:
	if not is_instance_valid(body):return false
	while storm.camera_view!=1:camera_key_storm()
	storm.formation.stop()
	storm.formation_subject=body
	var p:=body.global_position
	var v:=body.linear_velocity
	var forward:=Vector3(v.x,0,v.z).normalized()
	if forward.length_squared()<.3:forward=Vector3.RIGHT
	var side:=forward.cross(Vector3.UP)
	# Camera-only operator pre-take placement, then the original production
	# formation path follows this actual live rigid tire. No body movement.
	var eye:=p-forward*2.7+side*7.0+Vector3.UP*3.4
	eye.y=maxf(eye.y,storm.ground_height(eye.x,eye.z)+1.2)
	storm.camera.global_position=eye
	storm.camera.look_at(p)
	storm.camera_focus=p
	camera_stage={"reason":reason,"actual_subject":str(body.name),"camera_start":LabTrace.vec(eye),"subject_start":LabTrace.vec(p),"no_body_staging":true,"actual_formation_mode":true}
	return true
func observed_demolition_window()->Dictionary:
	var observed:Array[Dictionary]=[]
	var seen:Dictionary={}
	for i in 32000:
		await physics_frame
		if storm.hits>seen.size():
			for body in storm.targets:
				if not is_instance_valid(body):continue
				var m:Dictionary=storm.target_meta.get(body,{})
				if bool(m.get("hit",false)) and not seen.has(m.id):
					seen[m.id]=true
					observed.append({"time":storm.elapsed,"target_id":m.id,"kind":m.kind,"position":LabTrace.vec(body.position),"hits":storm.hits,"fragments":storm.fragments.size()})
		if storm.phase=="RESULTS" or (observed.size()>=10 and storm.elapsed>float(observed[0].time)+5.0):break
	if observed.is_empty():return {}
	var best:Dictionary={}
	var greatest:float=-INF
	for event in observed:
		var count:=0
		var material_bonus:=0.0
		for other in observed:
			if float(other.time)>=float(event.time)-.001 and float(other.time)<=float(event.time)+3.25:
				count+=1
				if int(other.kind) in [1,2]:material_bonus+=.4
		var value:=float(count)+material_bonus
		if value>greatest:
			greatest=value;best=event.duplicate()
			best["planned_hits_in_window"]=count
			best["start_time"]=maxf(0.0,float(event.time)-.60)
	best["actual_observed_natural_events"]=observed
	print("ACTUAL STORM PREFLIGHT CONTACT WINDOW ",JSON.stringify(best))
	return best
func predicted_actor(target_id:int)->RigidBody3D:
	var target:RigidBody3D
	for body in storm.targets:
		if int(storm.target_meta.get(body,{}).get("id",-1))==target_id:target=body;break
	if not is_instance_valid(target):return null
	var best:RigidBody3D
	var distance:float=INF
	for tire in storm.active:
		if tire.linear_velocity.length()<3.0:continue
		for t:float in [0.0,.25,.5,.75,1.0]:
			var predicted:=tire.global_position+tire.linear_velocity*t
			var d:=predicted.distance_squared_to(target.global_position)
			if d<distance:distance=d;best=tire
	return best
func run_storm()->bool:
	if not await new_storm():return false
	var ready:=false
	for i in 25000:
		await physics_frame
		if storm.phase=="RESULTS":break
		if storm.phase=="RELEASE" and storm.released==100 and storm.summit_speed_peaks[1]>27.78 and storm.summit_airborne.size()>0 and storm.summit_tumbled.size()>0:
			ready=true;break
	if not ready or not stage_storm_camera(nearby_real_cluster(),"real fast dense rough-slope cluster"):return false
	if not await storm_capture("summit-tumble",-1):return false
	# First actual natural run establishes a real scored-contact time/window.
	# Restart the exact same legal 100-tire dump from the same deterministic
	# game seed, not a velocity injection or fabricated score timeline.
	planned_window=await observed_demolition_window()
	if planned_window.is_empty():printerr("No actual preflight target contacts");return false
	if not await new_storm():return false
	for i in 32000:
		await physics_frame
		if storm.phase=="RESULTS":return false
		if storm.phase=="RELEASE" and storm.elapsed>=float(planned_window.start_time):break
	var body:=predicted_actor(int(planned_window.target_id))
	if not stage_storm_camera(body,"predicted incoming actual tire at previously observed real demolition site"):return false
	if not await storm_capture("summit-demolition",-1):return false
	storm.trace.close()
	return true
func run_bowl()->bool:
	bowl=load("res://scenes/tire_bowling.tscn").instantiate();root.add_child(bowl)
	await ticks(4)
	if bowl.pins.size()!=10 or bowl.state!=TireTrials.State.AIM:return false
	bowl.power_slider.value=12.0;bowl.angle_slider.value=0.0;bowl.offset_slider.value=0.0
	hide_hud()
	if not bowl.launch():return false
	var initial:Dictionary={"position":LabTrace.vec(bowl.active_tire.global_position),"velocity":LabTrace.vec(bowl.active_tire.linear_velocity),"tire_id":bowl.choice.selected_id,"mass_kg":bowl.active_tire.mass,"actual_power_mps":bowl.power,"aim_deg":bowl.aim,"offset":bowl.offset}
	var approached:=false
	for i in 1800:
		await physics_frame
		if bowl.state!=TireTrials.State.ROLLING:break
		if bowl.active_tire.position.x>3.5:approached=true;break
	if not approached:return false
	var path:=output.path_join("bowling-strike")
	DirAccess.make_dir_recursive_absolute(path)
	rows.clear()
	# Media operator uses the same game's FormationDrone controller with
	# actual live pin/tire centre, rather than distant fixed rack overview.
	# Only presentation is disabled/replaced; physical and score loops run.
	bowl.set_process(false)
	bowl.formation.stop()
	bowl.camera.fov=58.0
	var first_focus:Vector3=bowl.active_tire.global_position.lerp(Vector3(7.9,.4,0),.40)
	bowl.camera.global_position=first_focus+Vector3(-1.6,1.65,3.8)
	bowl.camera.look_at(first_focus)
	RenderingServer.render_loop_enabled=true
	for i in 90:
		await process_frame
		var pin_center:=Vector3.ZERO
		var pin_velocity:=Vector3.ZERO
		var count:=0.0
		for pin in bowl.pins:
			if not is_instance_valid(pin):continue
			pin_center+=pin.global_position;pin_velocity+=pin.linear_velocity;count+=1.0
		pin_center/=maxf(count,1.0);pin_velocity/=maxf(count,1.0)
		var pin_weight:=lerpf(.40,.85,smoothstep(.35,1.15,float(i)/30.0))
		var focus:=bowl.active_tire.global_position.lerp(pin_center,pin_weight)
		var camera_v:=bowl.active_tire.linear_velocity.lerp(pin_velocity,pin_weight)
		bowl.formation.step(bowl.camera,focus,camera_v,.5,1.0/30.0,Callable(),.95)
		# Indoor practical operator clearance avoids decorative overhead beams.
		# This changes only the actual filming camera, not any live body.
		if bowl.camera.global_position.y>3.5:
			bowl.camera.global_position.y=3.5
			bowl.camera.look_at(focus)
		bowl._update_trial_optics(1.0/30.0)
		await RenderingServer.frame_post_draw
		if not actual_image(path,i):return false
		var pins:Array=[]
		var down:=0
		var framed:=0
		for j in bowl.pins.size():
			var pin:=bowl.pins[j]
			if not is_instance_valid(pin):continue
			var moved:=Vector2(pin.position.x-bowl.pin_sites[j].x,pin.position.z-bowl.pin_sites[j].z).length()
			var tipped:=pin.global_basis.y.dot(Vector3.UP)<.63
			if tipped or moved>1.3 or pin.position.y<.1 or absf(pin.position.z)>2.7:down+=1
			if bowl.camera.is_position_in_frustum(pin.global_position):framed+=1
			pins.append({"p":LabTrace.vec(pin.position),"v":LabTrace.vec(pin.linear_velocity),"moved_m":moved,"tipped":tipped})
		var p:Vector3=bowl.active_tire.global_position
		var row:Dictionary={"frame":i,"simulation_s":bowl.shot_clock,"tire":LabTrace.vec(p),"velocity":LabTrace.vec(bowl.active_tire.linear_velocity),"camera":LabTrace.vec(bowl.camera.global_position),"tire_framed":bowl.camera.is_position_in_frustum(p),"actual_pin_bodies":pins,"down_physical":down,"framed_pins":framed,"actual_score":bowl.bowling_score,"state":bowl.state,"sha256":FileAccess.get_sha256(frame_file(path,i))}
		rows.append(row)
		if i%10==0:print("ACTUAL BOWLING TRAILER ",JSON.stringify(row))
	RenderingServer.render_loop_enabled=false
	for i in 4200:
		if bowl.state==TireTrials.State.RESULT:break
		await physics_frame
	if bowl.state!=TireTrials.State.RESULT or not bowl.last_result.get("strike",false) or bowl.last_result.get("pins",0)!=10:printerr("No actual ordinary ten-pin strike ",bowl.last_result);return false
	var f:=FileAccess.open(path.path_join("take.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"source_sha":source_sha,"take":"bowling-strike","initial":initial,"normal_legal_bowling":true,"staged":false,"final_actual_result":bowl.last_result,"game_camera":true,"camera_operator_stage":"existing FormationDrone camera-only path using actual live pin and tire weighted centres with low 3.5m practical indoor camera cap; no physical simulation or score changes","renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"fps":30,"physics_hz":Engine.physics_ticks_per_second,"rows":rows},"\t")+"\n")
	f.close();bowl.trace.close()
	return true
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
		if a.begins_with("--capture-source-sha="):source_sha=a.trim_prefix("--capture-source-sha=")
		if a.begins_with("--take-mode="):take_mode=a.trim_prefix("--take-mode=")
	if output.is_empty() or source_sha.length()!=40 or not take_mode in ["avalanche","bowling"] or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus":quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings")
	settings.set_value("quality",2,false);settings.set_value("reduce_motion",false,false);settings.set_value("contact_shadows",false,false)
	var ok:=false
	if take_mode=="avalanche":ok=await run_storm()
	else:ok=await run_bowl()
	quit(0 if ok else 3)
