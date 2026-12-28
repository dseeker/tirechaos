extends SceneTree
## Source-only native actual Bowling moving late-rack trailer take.
## Requires separate held coherent rack candidate 4bb1a72 (positive explicit, negative veto). Real preceding throws, no staged body poses/score/contact.
const Fit=preload("res://scripts/impact_framing.gd")
const FPS:=30
const N:=150
const RACK_INDEX:=3 # actual fourth rack, reached by legal prior throws and advances.
var g:TireTrials
var output:=""
var source_sha:=""
var trace_path:=""
var rows:Array[Dictionary]=[]
var errors:Array[String]=[]
var pin_initial:Dictionary={}
var pin_motion:Dictionary={}
var actual_contacts:Array[Dictionary]=[]
var prior_results:Array[Dictionary]=[]
var phase_witness:Dictionary={}
var capture_first_frame:=0
var capture_trigger_tick:=0
var capture_first_tick:=0
var launch_tick:=0
var capture_start_score:=0
var capture_start_audio:=0
var capture_launch:Dictionary={}
var camera_switches:Array[Dictionary]=[]
var capture_result:Dictionary={}
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func require(ok:bool,msg:String)->void:
	if not ok:errors.append(msg);printerr(msg)
func finish(code:int)->void:
	ImpactCinematic.developer_fixed_capture_clock=false;Engine.time_scale=1.0
	if is_instance_valid(g):g.trace.close()
	quit(code)
func _head()->RigidBody3D:
	var head:RigidBody3D
	for pin in g.pins:
		if is_instance_valid(pin) and (not is_instance_valid(head) or pin.global_position.x<head.global_position.x):head=pin
	return head
func _normal_input()->bool:
	var head:=_head()
	if not is_instance_valid(head):return false
	g.power_slider.value=12.0;g.angle_slider.value=0.0;g.offset_slider.value=clampf(head.position.z,g.offset_slider.min_value,g.offset_slider.max_value)
	return g.launch()
func _wait_result()->bool:
	# Actual existing Bowling physical result horizon, no scene state or score injection.
	for i in 2000:
		await physics_frame
		if g.state==TireTrials.State.RESULT:return true
	return false
func _reach_late_rack()->bool:
	for i in 6:
		if g.state==TireTrials.State.AIM and g.round_index==RACK_INDEX and g.roll_index==0:return true
		if g.state!=TireTrials.State.AIM or g.round_index>=RACK_INDEX:return false
		if not _normal_input() or not await _wait_result():return false
		prior_results.append(g.last_result.duplicate(true));g.advance();await ticks(4)
	return g.state==TireTrials.State.AIM and g.round_index==RACK_INDEX and g.roll_index==0
func _rack_geometry()->Dictionary:
	var minimum:=INF;var translation_error:=0.0;var head:=_head();var shift:=Vector3.ZERO
	if g.pins.size()!=10 or g.pin_sites.size()!=10 or not is_instance_valid(head):return {"gap":0.0,"error":1.0,"head_z":0.0}
	shift=g.pins[0].position-g.pin_sites[0]
	for i in g.pins.size():
		translation_error=maxf(translation_error,(g.pins[i].position-g.pin_sites[i]-shift).length())
		for j in range(i+1,g.pins.size()):minimum=minf(minimum,g.pins[i].position.distance_to(g.pins[j].position))
	return {"gap":minimum,"error":translation_error,"head_z":head.position.z}
func _wait_positive_coherent_phase()->bool:
	var min_z:=INF;var max_z:=-INF;var min_gap:=INF;var max_error:=0.0;var samples:=0
	for i in 120*8:
		await physics_frame
		var r:=_rack_geometry();samples+=1;min_z=minf(min_z,r.head_z);max_z=maxf(max_z,r.head_z);min_gap=minf(min_gap,r.gap);max_error=maxf(max_error,r.error)
		if r.head_z>.65 and max_z-min_z>=.15:
			phase_witness={"samples":samples,"head_min_z":min_z,"head_max_z":max_z,"minimum_center_gap_m":min_gap,"max_shared_translation_error_m":max_error,"head_at_release_z":r.head_z,"actual_clock":g.clock}
			return min_gap>=.52 and max_error<=.001
	phase_witness={"samples":samples,"head_min_z":min_z,"head_max_z":max_z,"minimum_center_gap_m":min_gap,"max_shared_translation_error_m":max_error}
	return false
func _press_c()->void:
	var e:=InputEventKey.new();e.keycode=KEY_C;e.pressed=true;g._unhandled_key_input(e)
	camera_switches.append({"physics_tick":Engine.get_physics_frames(),"shot_clock":g.shot_clock,"camera_choice":g.camera_choice,"formation":g.drone_enabled})
func _contact(other:Node,pin:RigidBody3D)->void:
	# Observer only, on genuine Jolt body_entered. No call to game scoring, velocity, force or pin behavior.
	if g.state!=TireTrials.State.ROLLING or not other is RigidBody3D:return
	var direct:bool=is_instance_valid(g.active_tire) and other==g.active_tire
	if not direct and not other in g.pins:return
	actual_contacts.append({"physics_tick":Engine.get_physics_frames(),"shot_clock":g.shot_clock,"pin":str(pin.name),"other":str(other.name),"direct_tire":direct,"pin_position":LabTrace.vec(pin.global_position),"pin_velocity":LabTrace.vec(pin.linear_velocity),"relative_speed_mps":(pin.linear_velocity-other.linear_velocity).length(),"tire_x":g.active_tire.global_position.x if is_instance_valid(g.active_tire) else -999.0})
func _pin_hull(cam:Camera3D,pin:RigidBody3D)->Dictionary:
	var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF);var lowest:=INF;var visible_points:=0
	for child in pin.get_children():
		if child is CollisionShape3D and child.shape is ConvexPolygonShape3D:
			for local in child.shape.points:
				var p:Vector3=child.global_transform*local;lowest=minf(lowest,p.y)
				if cam.is_position_behind(p):continue
				var uv:=cam.unproject_position(p);lo=lo.min(uv);hi=hi.max(uv);visible_points+=1
	var size:=hi-lo if is_finite(lo.x) and is_finite(hi.x) else Vector2.ZERO
	var rect:=Rect2(lo,size) if visible_points>0 else Rect2()
	var floor_y:=g._camera_ground(pin.global_position.x,pin.global_position.z)
	return {"height_px":size.y,"rect":[rect.position.x,rect.position.y,rect.size.x,rect.size.y],"actual_lowest_hull_clearance_m":lowest-floor_y if is_finite(lowest) else -1.0,"center_framed":cam.is_position_in_frustum(pin.global_position)}
func _pins(cam:Camera3D)->Dictionary:
	var visible:=0;var moving:=0;var flying:=0;var result:Array=[]
	for pin in g.pins:
		if not is_instance_valid(pin):continue
		var id:=str(pin.get_instance_id())
		if not pin_initial.has(id):continue
		var initial:Vector3=pin_initial[id];var displacement:=pin.global_position.distance_to(initial);var speed:=pin.linear_velocity.length();var spin:=pin.angular_velocity.length()
		var hull:=_pin_hull(cam,pin);var up_dot:=pin.global_basis.y.dot(Vector3.UP)
		var projected:bool=hull.center_framed and hull.height_px>=8.0
		var floor_contact:=false
		if pin.contact_monitor:
			for body in pin.get_colliding_bodies():
				if body is StaticBody3D:floor_contact=true
		var airborne:bool=pin.contact_monitor and not floor_contact and hull.actual_lowest_hull_clearance_m>.06
		var witness:Dictionary=pin_motion.get(id,{"pin":str(pin.name),"max_displacement_m":0.0,"max_speed_mps":0.0,"max_angular_radps":0.0,"min_up_dot":1.0,"max_actual_hull_air_gap_m":0.0,"visible_moving_frames":0,"visible_air_frames":0,"peak_projected_height_px":0.0})
		witness.max_displacement_m=maxf(witness.max_displacement_m,displacement);witness.max_speed_mps=maxf(witness.max_speed_mps,speed);witness.max_angular_radps=maxf(witness.max_angular_radps,spin);witness.min_up_dot=minf(witness.min_up_dot,up_dot)
		if projected:
			visible+=1;witness.peak_projected_height_px=maxf(witness.peak_projected_height_px,hull.height_px)
			if displacement>.12 and speed>.6:moving+=1;witness.visible_moving_frames+=1
			if airborne:flying+=1;witness.visible_air_frames+=1;witness.max_actual_hull_air_gap_m=maxf(witness.max_actual_hull_air_gap_m,hull.actual_lowest_hull_clearance_m)
		pin_motion[id]=witness
		result.append({"pin":str(pin.name),"position":LabTrace.vec(pin.global_position),"velocity":LabTrace.vec(pin.linear_velocity),"angular_velocity":LabTrace.vec(pin.angular_velocity),"displacement_m":displacement,"up_dot":up_dot,"airborne":airborne,"hull":hull})
	return {"visible_pins":visible,"visible_moving_pins":moving,"visible_airborne_pins":flying,"bodies":result}
func _snap(i:int)->void:
	var cam:=g.camera
	var im:=root.get_texture().get_image();var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME);var primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	if im==null or im.is_empty() or im.get_size()!=Vector2i(1280,720) or draws<=0 or primitives<=0:require(false,"Missing real 720p frame %d"%i);return
	var file:=output.path_join("frame_%04d.png"%i)
	if im.save_png(file)!=OK:require(false,"PNG write failed %d"%i);return
	var tire:=g.active_tire;var fit:=Fit.projected(cam,tire.global_position,tire.global_basis,g.selected_radius(),g.selected_width());var relative:=cam.global_position-tire.global_position
	rows.append({"frame":i,"logical_seconds":float(i)/FPS,"engine_process_frame":Engine.get_process_frames(),"physics_tick":Engine.get_physics_frames(),"shot_clock":g.shot_clock,"time_factor":Engine.time_scale,"state":g.state,"rack":g.round_index+1,"tire":LabTrace.vec(tire.global_position),"velocity":LabTrace.vec(tire.linear_velocity),"speed_mps":tire.linear_velocity.length(),"angular_velocity":LabTrace.vec(tire.angular_velocity),"tire_full":fit.full,"tire_height_ratio":fit.bounds.size.y,"camera":LabTrace.vec(cam.global_position),"camera_distance_m":relative.length(),"camera_ground_clearance_m":cam.global_position.y-g._camera_ground(cam.global_position.x,cam.global_position.z),"camera_choice":g.camera_choice,"formation":g.drone_enabled,"camera_relative":LabTrace.vec(relative),"actual_score":g.bowling_score,"actual_pins":_pins(cam),"actual_contact_records":actual_contacts.size(),"draw_calls":draws,"primitives":primitives,"sha256":FileAccess.get_sha256(file)})
func _events()->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	if not FileAccess.file_exists(trace_path):return result
	for line in FileAccess.get_file_as_string(trace_path).split("\n",false):
		var row=JSON.parse_string(line)
		if row is Dictionary:result.append(row)
	return result
func _manifest(events:Array[Dictionary])->void:
	var rd:=RenderingServer.get_rendering_device()
	var doc:Dictionary={"source_sha":source_sha,"required_coherent_rack_candidate":"4bb1a72b362aadfc6f802c2d72f7c719c7d3b88f","required_flag":"--bowling-rack-coherence-review","renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"device":rd.get_device_name() if rd else RenderingServer.get_video_adapter_name(),"natural_legal_launch":true,"staged_body_transforms":false,"actual_mid_run_capture":true,"rack":RACK_INDEX+1,"prior_natural_results":prior_results,"actual_coherent_phase":phase_witness,"actual_launch":capture_launch,"audio_events_before":capture_start_audio,"audio_events_after":g.foley.audio_events if is_instance_valid(g) else 0,"fps":FPS,"capture_start_engine_frame":capture_first_frame,"capture_trigger_physics_tick":capture_trigger_tick,"capture_start_physics_tick":capture_first_tick,"movie_writer_path":Engine.get_write_movie_path(),"frame_size":[1280,720],"runtime_game_director_after_release":true,"public_camera_switches":camera_switches,"actual_body_entered_contacts":actual_contacts,"actual_pin_displacement":pin_motion,"actual_runtime_events":events,"actual_final_result":capture_result,"rows":rows,"errors":errors,"verdict":"PASS" if errors.is_empty() else "REJECT"}
	var file:=FileAccess.open(output.path_join("take.json"),FileAccess.WRITE)
	if file==null:require(false,"Manifest write failed");return
	file.store_string(JSON.stringify(doc,"\t")+"\n");file.close()
func run()->void:
	var args:=OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
		if a.begins_with("--capture-source-sha="):source_sha=a.trim_prefix("--capture-source-sha=")
		if a.begins_with("--trace="):trace_path=a.trim_prefix("--trace=")
	if output.is_empty() or source_sha.length()!=40 or trace_path!=output.path_join("runtime.jsonl") or not OS.has_feature("editor") or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan":finish(2);return
	if DirAccess.dir_exists_absolute(output) or DirAccess.make_dir_recursive_absolute(output)!=OK:finish(2);return
	# Refuse to film incoherent shipping default or override negative; the separate held source must really be present and active.
	if not "--bowling-rack-coherence-review" in args or "--no-bowling-rack-coherence-review" in args or not ResourceLoader.exists("res://scripts/bowling_rack_coherence.gd"):require(false,"Exact held coherent rack dependency and explicit positive flag required");_manifest([]);finish(3);return
	ImpactCinematic.developer_fixed_capture_clock=true;Engine.time_scale=1.0;RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("reduce_motion",false,false)
	g=load("res://scenes/tire_bowling.tscn").instantiate();root.add_child(g);current_scene=g;await ticks(3)
	if g.mode!=TireTrials.Mode.BOWLING or not bool(g.get("bowling_coherence_review")) or not g.choice.recordless() or g.trace.file==null or g.trace.stride!=1:require(false,"Actual coherent Bowling review active, recordless, mandatory per-tick trace required");_manifest(_events());finish(3);return
	if not await _reach_late_rack():require(false,"Actual prior legal throws did not reach fourth rack");_manifest(_events());finish(4);return
	if not await _wait_positive_coherent_phase():require(false,"Actual late moving rack phase/coherent spacing unsuitable");_manifest(_events());finish(4);return
	var head:=_head();capture_start_score=g.bowling_score;capture_start_audio=g.foley.audio_events
	for pin in g.pins:
		pin_initial[str(pin.get_instance_id())]=pin.global_position;pin.body_entered.connect(_contact.bind(pin))
	# Existing public C chooses Formation before actual launch; later one public C chooses the existing rack-facing Chase path.
	if g.camera_choice==0:_press_c()
	if g.camera_choice!=1 or not g.drone_enabled:require(false,"Public Formation camera selection unavailable");_manifest(_events());finish(4);return
	g.power_slider.value=12.0;g.angle_slider.value=0.0;g.offset_slider.value=head.position.z
	capture_launch={"rack":RACK_INDEX+1,"power":g.power_slider.value,"aim":g.angle_slider.value,"offset":g.offset_slider.value,"head_position":LabTrace.vec(head.position)}
	launch_tick=Engine.get_physics_frames()
	if not g.launch():require(false,"Actual legal aligned late-rack throw rejected");_manifest(_events());finish(4);return
	var ready:=false
	for i in 180:
		await process_frame
		if g.state!=TireTrials.State.ROLLING:break
		if g.active_tire.position.x>=0.0:ready=true;break
	if not ready or not actual_contacts.is_empty():require(false,"Actual real approach did not reach pre-impact capture window without free pin contacts");_manifest(_events());finish(4);return
	require(absf(g.get_process_delta_time()-1.0/FPS)<.002,"Run with actual --fixed-fps 30 game process delta")
	if not errors.is_empty():_manifest(_events());finish(4);return
	for c in g.find_children("*","CanvasLayer",true,false):
		if not c is CinematicLensFX:c.visible=false
	capture_trigger_tick=Engine.get_physics_frames();RenderingServer.render_loop_enabled=true
	var switched:=false
	for i in N:
		await process_frame
		if i==0:capture_first_frame=Engine.get_process_frames();capture_first_tick=Engine.get_physics_frames()
		if not switched and g.state==TireTrials.State.ROLLING and g.active_tire.position.x>=3.5:
			_press_c();switched=true
			if g.camera_choice!=2 or g.drone_enabled:require(false,"Public Chase selection failed");break
		await RenderingServer.frame_post_draw;_snap(i)
		if not errors.is_empty():break
	RenderingServer.render_loop_enabled=false
	if g.state==TireTrials.State.ROLLING:require(await _wait_result(),"Actual natural result not reached after footage")
	if g.state==TireTrials.State.RESULT:capture_result=g.last_result.duplicate(true)
	g.trace.close();var events:=_events();var direct:Dictionary={};var direct_ticks:Array[int]=[];var first_direct_tick:=2147483647;var pin_pairs:Dictionary={};var early_free:=0;var premature_pairs:=0
	var last_capture_tick:int=rows.back().physics_tick if not rows.is_empty() else -1
	for contact in actual_contacts:
		if int(contact.physics_tick)<=capture_trigger_tick:early_free+=1;continue
		if int(contact.physics_tick)>last_capture_tick:continue
		if contact.direct_tire:
			direct[contact.pin]=true;direct_ticks.append(int(contact.physics_tick));first_direct_tick=mini(first_direct_tick,int(contact.physics_tick))
		else:
			var a:String=contact.pin;var b:String=contact.other;var pair:=a+":"+b if a<b else b+":"+a;pin_pairs[pair]=true
	for contact in actual_contacts:
		if not contact.direct_tire and int(contact.physics_tick)<first_direct_tick:premature_pairs+=1
	var unique:Dictionary={};var first_frame:=-1;var last_tick:=-1;var advanced:=0;var full:=0;var rack_frames:=0;var moving_frames:=0;var flying_frames:=0;var paired_contact_frames:=0;var stable:=0;var formation_frames:=0;var chase_frames:=0;var peak_speed:=0.0
	for row in rows:
		if first_frame<0:first_frame=row.engine_process_frame
		require(row.engine_process_frame==first_frame+row.frame,"Every process frame captured exactly once")
		if last_tick>=0 and row.physics_tick>last_tick:advanced+=1
		last_tick=row.physics_tick;unique[row.sha256]=true;peak_speed=maxf(peak_speed,row.speed_mps)
		if row.tire_full:full+=1
		if row.actual_pins.visible_pins>=6:rack_frames+=1
		if row.actual_pins.visible_moving_pins>=3:moving_frames+=1
		if row.actual_pins.visible_airborne_pins>=1:flying_frames+=1
		var near_direct:=false
		for direct_tick in direct_ticks:
			if absi(int(row.physics_tick)-direct_tick)<=12:near_direct=true;break
		if near_direct and row.tire_full and row.actual_pins.visible_pins>=5 and row.actual_pins.visible_moving_pins>=1:paired_contact_frames+=1
		if row.camera_choice==1 and row.formation:formation_frames+=1
		if row.camera_choice==2 and not row.formation:chase_frames+=1
		if row.camera_choice in [1,2] and row.camera_ground_clearance_m>.25 and is_equal_approx(row.time_factor,1.0):stable+=1
	var real_displaced:=0;var real_flying:=0;var highest_airborne:=0.0
	for witness:Dictionary in pin_motion.values():
		if witness.max_displacement_m>=.45 and witness.max_speed_mps>=1.0 and witness.visible_moving_frames>=3 and witness.peak_projected_height_px>=12.0:real_displaced+=1
		if witness.visible_air_frames>=1 and witness.max_actual_hull_air_gap_m>=.06 and witness.max_angular_radps>=1.0:
			real_flying+=1;highest_airborne=maxf(highest_airborne,witness.max_actual_hull_air_gap_m)
	require(rows.size()==N and unique.size()>=N*.97 and advanced>=N*.90,"150 distinct actual 720p frames and physically advancing ticks")
	require(early_free==0 and premature_pairs==0 and direct.size()>=1 and pin_pairs.size()>=3 and peak_speed>=9.0 and g.foley.audio_events>capture_start_audio,"Actual direct tire contact and subsequent real pin contact chain, no pre-impact self-fall")
	require(real_displaced>=5 and moving_frames>=10 and real_flying>=2 and flying_frames>=3 and highest_airborne>=.12 and paired_contact_frames>=2,"Actual displaced and airborne rotating pins projected visibly over multiple frames")
	require(full>=15 and rack_frames>=60 and stable==N and formation_frames>=5 and chase_frames>=90 and switched and camera_switches.size()==2,"Actual close public Formation approach then rack-facing Chase, no camera hijack or slowdown")
	var added:=int(capture_result.get("pins",0))*10+(200 if bool(capture_result.get("strike",false)) else 0)
	require(int(capture_result.get("pins",0))>=8 and int(capture_result.get("points",-1))==added and g.bowling_score-capture_start_score==added and capture_result.get("rack",0)==RACK_INDEX+1,"Actual late rack natural result has meaningful pin count and exact genuine score; no injected award")
	_manifest(events);print("BOWLING MOVING RACK TRAILER TAKE ","PASS" if errors.is_empty() else "REJECT"," rack=",RACK_INDEX+1," direct=",direct.size()," pin_pairs=",pin_pairs.size()," displaced=",real_displaced," airborne=",real_flying," actual_result=",capture_result," frames=",rows.size())
	finish(0 if errors.is_empty() else 1)
