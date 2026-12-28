extends SceneTree
## Source-only native actual natural Summit Avalanche take. Real 100-tire normal release, capture mid-run at observed dense contact approach.
## No staged body transforms, extra forces, target/score injection, or automatic hit camera cuts.
const Fit=preload("res://scripts/impact_framing.gd")
const FPS:=30
const N:=150
var g:AvalancheGame
var output:=""
var source_sha:=""
var trace_path:=""
var rows:Array[Dictionary]=[]
var errors:Array[String]=[]
var capture_first_frame:=0
var capture_first_tick:=0
var capture_trigger_tick:=0
var capture_start_hits:=0
var capture_start_score:=0
var capture_start_audio:=0
var capture_start_front:=0.0
var capture_subject:RigidBody3D
var prop_initial:Dictionary={}
var prop_motion:Dictionary={}
var fragment_initial:Dictionary={}
var fragment_motion:Dictionary={}
var air_wobble:Dictionary={}
var real_contact_pairs:Dictionary={}
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func require(ok:bool,msg:String)->void:
	if not ok:errors.append(msg);printerr(msg)
func finish(code:int)->void:
	ImpactCinematic.developer_fixed_capture_clock=false;Engine.time_scale=1.0
	if is_instance_valid(g):g.trace.close()
	quit(code)
func _press_c()->void:
	var event:=InputEventKey.new();event.keycode=KEY_C;event.pressed=true;g._unhandled_input(event)
func _leading()->RigidBody3D:
	var lead:RigidBody3D
	for tire in g.active:
		if not is_instance_valid(lead) or tire.global_position.x>lead.global_position.x:lead=tire
	return lead
func _nearby(subject:RigidBody3D,radius:float)->int:
	var count:=0
	for tire in g.active:
		if tire.visible and tire.global_position.distance_squared_to(subject.global_position)<=radius*radius:count+=1
	return count
func _approach(subject:RigidBody3D)->Dictionary:
	var p:=subject.global_position;var vel:=subject.linear_velocity;var dir:=Vector2(vel.x,vel.z).normalized();var closest:=INF;var count:=0
	for body in g.targets:
		if not is_instance_valid(body) or not body.visible or bool(g.target_meta[body].hit):continue
		var d:=Vector2(body.global_position.x-p.x,body.global_position.z-p.z)
		if d.length()<65.0 and d.normalized().dot(dir)>.30:
			closest=minf(closest,d.length());count+=1
	return {"nearest_m":closest if is_finite(closest) else -1.0,"forward_unhit_near":count}
func _visible_tires()->int:
	var count:=0
	for tire in g.active:
		if tire.visible and g.camera.is_position_in_frustum(tire.global_position):count+=1
	return count
func _screen_height(cam:Camera3D,body:RigidBody3D)->float:
	for child in body.get_children():
		if child is CollisionShape3D and child.shape is BoxShape3D:
			var lo:=INF;var hi:=-INF
			for x:float in [-1.,1.]:
				for y:float in [-1.,1.]:
					for z:float in [-1.,1.]:
						var p:Vector3=child.global_transform*(child.shape.size*.5*Vector3(x,y,z))
						if cam.is_position_behind(p):continue
						var py:=cam.unproject_position(p).y;lo=minf(lo,py);hi=maxf(hi,py)
			return hi-lo if is_finite(lo) and is_finite(hi) else 0.0
	# Cylindrical or other actual target envelope: use actual collision shape's debug mesh AABB.
	for child in body.get_children():
		if child is CollisionShape3D and child.shape!=null:
			var mesh:Mesh=child.shape.get_debug_mesh()
			if mesh==null:continue
			var aabb:=mesh.get_aabb();var lo:=INF;var hi:=-INF
			for x:float in [0.,1.]:
				for y:float in [0.,1.]:
					for z:float in [0.,1.]:
						var p:Vector3=child.global_transform*(aabb.position+aabb.size*Vector3(x,y,z))
						if cam.is_position_behind(p):continue
						var py:=cam.unproject_position(p).y;lo=minf(lo,py);hi=maxf(hi,py)
			return hi-lo if is_finite(lo) and is_finite(hi) else 0.0
	return 0.0
func _props(cam:Camera3D)->Array[Dictionary]:
	var visible_moving:Array[Dictionary]=[]
	for body in g.targets:
		if not is_instance_valid(body) or not prop_initial.has(str(body.get_instance_id())):continue
		var id:=str(body.get_instance_id());var meta:Dictionary=g.target_meta[body];var init:Dictionary=prop_initial[id]
		if bool(init.hit) or not bool(meta.hit):continue
		var displacement:=body.global_position.distance_to(Vector3(init.position));var speed:=body.linear_velocity.length()
		var witness:Dictionary=prop_motion.get(id,{"target":meta.id,"kind":meta.kind,"max_displacement_m":0.0,"max_speed_mps":0.0,"visible_moving_frames":0,"projected_height_px_peak":0.0})
		witness.max_displacement_m=maxf(witness.max_displacement_m,displacement);witness.max_speed_mps=maxf(witness.max_speed_mps,speed)
		if body.visible and cam.is_position_in_frustum(body.global_position):
			var px:=_screen_height(cam,body);witness.projected_height_px_peak=maxf(witness.projected_height_px_peak,px)
			if displacement>=.20 and speed>=.6 and px>=5.0:
				witness.visible_moving_frames+=1;visible_moving.append({"target":meta.id,"kind":meta.kind,"position":LabTrace.vec(body.global_position),"velocity":LabTrace.vec(body.linear_velocity),"displacement_m":displacement,"height_px":px})
		prop_motion[id]=witness
	for body in g.fragments:
		if not is_instance_valid(body) or not body.visible or not g.fragment_sources.has(body):continue
		var source:RigidBody3D=g.fragment_sources[body]
		if not is_instance_valid(source) or not g.target_meta.has(source):continue
		var source_id:=str(source.get_instance_id())
		if not prop_initial.has(source_id) or bool(prop_initial[source_id].hit):continue
		var id:=str(body.get_instance_id());var meta:Dictionary=g.target_meta[source]
		if not fragment_initial.has(id):fragment_initial[id]=body.global_position
		var displacement:=body.global_position.distance_to(fragment_initial[id]);var speed:=body.linear_velocity.length()
		var witness:Dictionary=fragment_motion.get(id,{"target":meta.id,"kind":meta.kind,"mass_kg":body.mass,"max_displacement_m":0.0,"max_speed_mps":0.0,"visible_moving_frames":0,"projected_height_px_peak":0.0})
		witness.max_displacement_m=maxf(witness.max_displacement_m,displacement);witness.max_speed_mps=maxf(witness.max_speed_mps,speed)
		if cam.is_position_in_frustum(body.global_position):
			var px:=_screen_height(cam,body);witness.projected_height_px_peak=maxf(witness.projected_height_px_peak,px)
			if displacement>=.10 and speed>=.8 and px>=5.0:
				witness.visible_moving_frames+=1;visible_moving.append({"fragment":str(body.name),"source_target":meta.id,"kind":meta.kind,"position":LabTrace.vec(body.global_position),"velocity":LabTrace.vec(body.linear_velocity),"displacement_m":displacement,"height_px":px})
		fragment_motion[id]=witness
	return visible_moving
func _tires(cam:Camera3D)->Dictionary:
	var visible:=0;var full:=0;var airborne:=0;var tilted:=0;var peak_speed:=0.0;var contact_pairs:Dictionary={};var visible_pairs:=0;var bodies:Array[Dictionary]=[]
	for tire in g.active:
		if not is_instance_valid(tire) or not tire.visible:continue
		var p:=tire.global_position;var id:=int(str(tire.name).get_slice("_",1));var shape:CylinderShape3D=g.tire_shapes[g._variant(id)]
		var speed:=tire.linear_velocity.length();peak_speed=maxf(peak_speed,speed)
		var axis_y:=absf(tire.global_basis.z.normalized().y)
		var extent:float=shape.radius*sqrt(maxf(0.0,1.0-axis_y*axis_y))+shape.height*.5*axis_y
		var clearance:=p.y-g.ground_height(p.x,p.z)-extent
		var framed:=cam.is_position_in_frustum(p)
		if framed:
			var fit:=Fit.projected(cam,p,tire.global_basis,shape.radius,shape.height)
			visible+=1
			if fit.full:full+=1
			var witness:Dictionary=air_wobble.get(id,{"min_axis_y":1.0,"max_axis_y":0.0,"peak_angular_radps":0.0,"min_air_axis_y":1.0,"max_air_axis_y":0.0,"visible_air_frames":0,"peak_clearance_m":0.0})
			witness.min_axis_y=minf(witness.min_axis_y,axis_y);witness.max_axis_y=maxf(witness.max_axis_y,axis_y);witness.peak_angular_radps=maxf(witness.peak_angular_radps,tire.angular_velocity.length());witness.peak_clearance_m=maxf(witness.peak_clearance_m,clearance)
			if axis_y>.55:tilted+=1
			if clearance>.55 and tire.contact_monitor and not g.region_node.terrain in tire.get_colliding_bodies():
				airborne+=1;witness.visible_air_frames+=1
				witness.min_air_axis_y=minf(witness.min_air_axis_y,axis_y);witness.max_air_axis_y=maxf(witness.max_air_axis_y,axis_y)
			air_wobble[id]=witness
			bodies.append({"id":id,"position":LabTrace.vec(p),"velocity":LabTrace.vec(tire.linear_velocity),"angular_velocity":LabTrace.vec(tire.angular_velocity),"axis_y":axis_y,"ground_clearance_m":clearance,"full":fit.full,"height_ratio":fit.bounds.size.y})
		if not tire.contact_monitor:continue
		for other in tire.get_colliding_bodies():
			if not other is RigidBody3D or not (other in g.active or g.target_meta.has(other) or g.fragment_sources.has(other)):continue
			var a:=str(tire.get_instance_id());var b:=str(other.get_instance_id());var pair:=a+":"+b if a<b else b+":"+a
			if contact_pairs.has(pair):continue
			var both_visible:=framed and cam.is_position_in_frustum(other.global_position)
			contact_pairs[pair]=true
			if both_visible:visible_pairs+=1
			if not real_contact_pairs.has(pair):real_contact_pairs[pair]={"tire":str(tire.name),"other":str(other.name),"frames_observed":0,"visible_frames":0}
			real_contact_pairs[pair].frames_observed+=1
			if both_visible:real_contact_pairs[pair].visible_frames+=1
	return {"visible_tires":visible,"full_tires":full,"visible_airborne":airborne,"visible_tilted":tilted,"actual_monitored_contact_pairs":contact_pairs.size(),"visible_contact_pairs":visible_pairs,"peak_active_speed_mps":peak_speed,"visible_bodies":bodies}
func _snap(i:int)->void:
	var cam:Camera3D=g.camera;var sub:=g.formation_subject
	var im:=root.get_texture().get_image();var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME);var primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	if im==null or im.is_empty() or im.get_size()!=Vector2i(1280,720) or draws<=0 or primitives<=0:require(false,"Missing real 720p frame %d"%i);return
	var f:=output.path_join("frame_%04d.png"%i)
	if im.save_png(f)!=OK:require(false,"PNG write failed %d"%i);return
	var sub_valid:=is_instance_valid(sub) and sub in g.active and sub.visible
	var subject_full:=false;var subject_height:=0.0;var relative:=Vector3.ZERO;var camera_distance:=INF
	if sub_valid:
		var id:=int(str(sub.name).get_slice("_",1));var shape:CylinderShape3D=g.tire_shapes[g._variant(id)];var fit:=Fit.projected(cam,sub.global_position,sub.global_basis,shape.radius,shape.height)
		subject_full=fit.full;subject_height=fit.bounds.size.y;relative=cam.global_position-sub.global_position;camera_distance=relative.length()
	rows.append({"frame":i,"logical_seconds":float(i)/FPS,"engine_process_frame":Engine.get_process_frames(),"physics_tick":Engine.get_physics_frames(),"elapsed":g.elapsed,"time_factor":Engine.time_scale,"phase":g.phase,"released":g.released,"active":g.active.size(),"moving":g.stopped_at_motion,"front_x":g.furthest_x,"hits":g.hits,"score":g.score_base,"chains":g.chains,"audio_events":g.foley.audio_events,"camera_view":g.camera_view,"camera_mode":g.camera_mode,"camera":LabTrace.vec(cam.global_position),"camera_ground_clearance_m":cam.global_position.y-g.ground_height(cam.global_position.x,cam.global_position.z),"camera_distance_m":camera_distance if is_finite(camera_distance) else -1.0,"relative_camera":LabTrace.vec(relative),"subject":str(sub.name) if sub_valid else "","subject_unchanged":sub_valid and sub==capture_subject,"subject_full":subject_full,"subject_height_ratio":subject_height,"formation":g.formation.snapshot(),"tires":_tires(cam),"visible_moving_real_props":_props(cam),"draw_calls":draws,"primitives":primitives,"sha256":FileAccess.get_sha256(f)})
func _events()->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	if not FileAccess.file_exists(trace_path):return result
	for line in FileAccess.get_file_as_string(trace_path).split("\n",false):
		var row=JSON.parse_string(line)
		if row is Dictionary:result.append(row)
	return result
func _manifest(events:Array[Dictionary])->void:
	var rd:=RenderingServer.get_rendering_device()
	var doc:Dictionary={"source_sha":source_sha,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"device":rd.get_device_name() if rd else RenderingServer.get_video_adapter_name(),"natural_legal_release":true,"staged_body_transforms":false,"actual_mid_run_capture":true,"actual_summit_map":2,"real_layout_objects":g.layout.size() if is_instance_valid(g) else 0,"planned_tires":100,"pattern":1,"fps":FPS,"capture_start_engine_frame":capture_first_frame,"capture_trigger_physics_tick":capture_trigger_tick,"capture_start_physics_tick":capture_first_tick,"capture_start_hits":capture_start_hits,"capture_start_score":capture_start_score,"movie_writer_path":Engine.get_write_movie_path(),"frame_size":[1280,720],"runtime_game_director_after_release":true,"real_contact_pairs":real_contact_pairs,"visible_air_wobble":air_wobble,"actual_target_displacement":prop_motion,"actual_fragment_displacement":fragment_motion,"actual_runtime_events":events,"rows":rows,"errors":errors,"verdict":"PASS" if errors.is_empty() else "REJECT"}
	var f:=FileAccess.open(output.path_join("take.json"),FileAccess.WRITE)
	if f==null:require(false,"Manifest write failed");return
	f.store_string(JSON.stringify(doc,"\t")+"\n");f.close()
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
		if a.begins_with("--capture-source-sha="):source_sha=a.trim_prefix("--capture-source-sha=")
		if a.begins_with("--trace="):trace_path=a.trim_prefix("--trace=")
	if output.is_empty() or source_sha.length()!=40 or trace_path!=output.path_join("runtime.jsonl") or not OS.has_feature("editor") or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan":finish(2);return
	if DirAccess.dir_exists_absolute(output) or DirAccess.make_dir_recursive_absolute(output)!=OK:finish(2);return
	ImpactCinematic.developer_fixed_capture_clock=true;Engine.time_scale=1.0;RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("reduce_motion",false,false)
	g=load("res://scenes/avalanche.tscn").instantiate();root.add_child(g);current_scene=g;await ticks(3)
	if not StormRegion.Summit.enabled() or not g.select_map(2) or not g.summit_active() or g.trace.file==null or g.trace.stride!=1:require(false,"Actual Summit feature, normal map selection and mandatory per-tick trace unavailable");_manifest(_events());finish(3);return
	await ticks(3)
	if g.layout.size()!=75 or g.targets.size()!=75:require(false,"Actual normal Summit example authored 75-object plan unavailable");_manifest(_events());finish(3);return
	g.tire_count=100;g.pattern=1
	if not g.begin(false):require(false,"Normal 100-tire actual release rejected");_manifest(_events());finish(3);return
	var manual:=false;var manual_start:=0.0;var ready:=false
	# Actual natural simulation (3min max *30 frames), not a staging teleport. Render loop off until observed action.
	for i in 180*FPS:
		await process_frame
		if i%300==0:print("SUMMIT TRAILER WAIT elapsed=",g.elapsed," released=",g.released," active=",g.active.size()," hits=",g.hits," front=",g.furthest_x)
		if g.phase=="RESULTS":break
		if g.phase!="RELEASE" or g.released!=100:continue
		var lead:=_leading()
		if not is_instance_valid(lead):continue
		var approach:=_approach(lead)
		if not manual and lead.linear_velocity.length()>16.0 and approach.nearest_m>=0.0 and approach.nearest_m<=65.0 and approach.forward_unhit_near>=2 and _nearby(lead,22.0)>=3:
			_press_c();manual=true;manual_start=g.elapsed
			if g.camera_view!=1:require(false,"Actual public C did not select Formation");break
		if not manual or not g.formation.active or g.elapsed-manual_start<.45:continue
		var subject:=g.formation_subject
		if not is_instance_valid(subject) or not subject in g.active:continue
		var target_approach:=_approach(subject)
		if subject.linear_velocity.length()>=14.0 and target_approach.nearest_m>=0.0 and target_approach.nearest_m<=34.0 and target_approach.forward_unhit_near>=2 and _nearby(subject,18.0)>=3 and _visible_tires()>=3:
			capture_subject=subject;ready=true;break
	if not ready or not errors.is_empty():require(false,"Natural run did not offer actual dense visible Formation approach within bounded window");_manifest(_events());finish(4);return
	require(absf(g.get_process_delta_time()-1.0/FPS)<.002,"Run with actual --fixed-fps 30 game process delta")
	if not errors.is_empty():_manifest(_events());finish(4);return
	for c in g.find_children("*","CanvasLayer",true,false):
		if not c is CinematicLensFX:c.visible=false
	capture_trigger_tick=Engine.get_physics_frames();capture_start_hits=g.hits;capture_start_score=g.score_base;capture_start_audio=g.foley.audio_events;capture_start_front=g.furthest_x
	for body in g.targets:
		if is_instance_valid(body):prop_initial[str(body.get_instance_id())]={"position":body.global_position,"hit":bool(g.target_meta[body].hit)}
	# Capture starts on next actual game render; no pause or outcome manipulation.
	RenderingServer.render_loop_enabled=true
	for i in N:
		await process_frame
		if i==0:capture_first_frame=Engine.get_process_frames();capture_first_tick=Engine.get_physics_frames()
		await RenderingServer.frame_post_draw;_snap(i)
		if not errors.is_empty():break
	g.trace.close();var events:=_events();var new_hits:Array[Dictionary]=[];var direct_count:=0;var contact_kinds:Dictionary={};var target_ids:Dictionary={};var fracture_count:=0;var burst_count:=0
	for e:Dictionary in events:
		if int(e.physics_tick)<=capture_trigger_tick or rows.is_empty() or int(e.physics_tick)>int(rows.back().physics_tick):continue
		if e.event=="target_hit":
			new_hits.append(e.data);target_ids[e.data.target]=true
			if e.data.method=="contact":contact_kinds[e.data.kind]=true;direct_count+=int(e.data.direct)
		elif e.event=="crate_fractured":fracture_count+=1
		elif e.event=="barrel_burst":burst_count+=1
	var first_frame:=-1;var last_tick:=-1;var advanced:=0;var unique:Dictionary={};var subject_full:=0;var close:=0;var crowd_frames:=0;var displacement_frames:=0;var visible_contact_frames:=0;var stable:=0;var max_angle:=0.0;var max_speed:=0.0;var max_airborne:=0
	for row in rows:
		if first_frame<0:first_frame=row.engine_process_frame
		require(row.engine_process_frame==first_frame+row.frame,"Every process frame captured exactly once")
		if last_tick>=0 and row.physics_tick>last_tick:advanced+=1
		last_tick=row.physics_tick;unique[row.sha256]=true
		if row.subject_full:subject_full+=1
		if row.subject_height_ratio>=.08 and row.subject_height_ratio<=.90 and row.camera_distance_m>0.0 and row.camera_distance_m<=16.0:close+=1
		if row.tires.visible_tires>=4 and row.tires.full_tires>=3:crowd_frames+=1
		if row.visible_moving_real_props.size()>=2 and row.tires.visible_tires>=3:displacement_frames+=1
		if row.tires.visible_contact_pairs>0:visible_contact_frames+=1
		if row.subject_unchanged and row.camera_view==1 and row.camera_mode=="FORMATION DRONE" and row.camera_ground_clearance_m>.35 and is_equal_approx(row.time_factor,1.0):stable+=1
		max_speed=maxf(max_speed,row.tires.peak_active_speed_mps);max_airborne=maxi(max_airborne,row.tires.visible_airborne)
		var r0:Array=rows[0].relative_camera;var r1:Array=row.relative_camera;max_angle=maxf(max_angle,absf(Vector2(r0[0],r0[2]).angle_to(Vector2(r1[0],r1[2]))))
	var airborne_wobble_count:=0
	for w:Dictionary in air_wobble.values():
		if w.visible_air_frames>=2 and w.max_air_axis_y-w.min_air_axis_y>=.10 and w.max_axis_y-w.min_axis_y>=.20 and w.peak_angular_radps>=1.0:airborne_wobble_count+=1
	var displaced:=0
	for witness:Dictionary in prop_motion.values()+fragment_motion.values():
		if witness.max_displacement_m>=.40 and witness.max_speed_mps>=1.0 and witness.visible_moving_frames>=3 and witness.projected_height_px_peak>=8.0:displaced+=1
	var visible_pairs:=0
	for pair:Dictionary in real_contact_pairs.values():
		if pair.visible_frames>0:visible_pairs+=1
	require(rows.size()==N and unique.size()>=N*.97 and advanced>=N*.90,"150 distinct actual 720p frames and physically advancing ticks")
	require(target_ids.size()>=3 and direct_count>=2 and contact_kinds.size()>=2 and g.hits-capture_start_hits>=3 and g.score_base>capture_start_score and g.foley.audio_events>capture_start_audio,"Actual new material-specific rigid target hits, causal score and existing impact foley routing")
	require(real_contact_pairs.size()>=3 and visible_pairs>=2 and visible_contact_frames>=4,"Observed simultaneous physical multi-body contact density, not invented collision")
	require(displaced>=3 and displacement_frames>=5 and fracture_count+burst_count>=1,"Actual moving target or physical fragment displacement in projected frame; existing arcade barrel pulse if observed")
	require(airborne_wobble_count>=2 and max_airborne>=1 and max_speed>=22.22,"Multiple actual visible airborne rotating/axle-wobbling storm tires and gravity-built high speed")
	require(subject_full>=N*.85 and close>=N*.65 and crowd_frames>=N*.60 and stable==N and max_angle>=.35,"Actual stable manual close Formation orbit, visible crowd, no automatic camera hijack or slowdown")
	require(g.phase=="RELEASE" and g.released==100 and g.furthest_x>capture_start_front+5.0 and g.stopped_at_motion>0,"Actual natural storm continues without forced result")
	_manifest(events);print("SUMMIT AVALANCHE TRAILER TAKE ","PASS" if errors.is_empty() else "REJECT"," new_hits=",target_ids.size()," materials=",contact_kinds.keys()," real_contact_pairs=",real_contact_pairs.size()," visible_pairs=",visible_pairs," displaced=",displaced," airborne_wobble=",airborne_wobble_count," frames=",rows.size())
	finish(0 if errors.is_empty() else 1)
