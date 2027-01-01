extends SceneTree
## Actual combined fixed-space/real camera owner and READY same-rig proof.
## No tire pose, velocity, score, target or camera pose injection.
## Deliberately bounded native raster proof; full-route proof is a distinct identical-source headless arm.
const SHORT_TICKS:=600
class RenderAudit:
	extends Node
	var collect:Callable
	func _process(_dt:float)->void:
		if collect.is_valid():collect.call()
var game:Node3D
var checks:=0
var failures:=0
var sphere:=SphereShape3D.new()
var render_audit:Array[Dictionary]=[]
var native_receipts:Array[Dictionary]=[]
var native_keys:Dictionary={}
var native_dir:=""
var native_pending:=""
var native_ready_armed:=false
var native_material_receipt:Dictionary={}
var native_habitat_ready:Dictionary={}
var native_habitat_final:Dictionary={}
var native_draw_requests:=0
var short_require_second:=false
var expected_material_shader:=""
var expected_atlas_sha:=""
var render_probe:RenderAudit
var original_rig_id:=0
var owner_start:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func v(p:Vector3)->Array:return [p.x,p.y,p.z]
func tf(t:Transform3D)->Array:return [v(t.basis.x),v(t.basis.y),v(t.basis.z),v(t.origin)]
func digest()->String:return FileAccess.get_sha256("user://descent_career_v2.cfg") if FileAccess.file_exists("user://descent_career_v2.cfg") else "absent"
func earned_save_snapshot()->Dictionary:
	var path:="user://descent_career_v2.cfg"
	if not FileAccess.file_exists(path):return {"present":false,"valid":game.state!="RESULTS"}
	var cfg:=ConfigFile.new()
	if cfg.load(path)!=OK:return {"present":true,"valid":false,"reason":"actual save unreadable"}
	var records:Dictionary=cfg.get_value("career","records",{})
	var key0:String="clean:"+CareerProgress.STAGE_IDS[0]+":child_bike"
	var rec:Dictionary=records.get(key0,{})
	var stars:Array=cfg.get_value("career","clean_stars",[])
	var scores:Array=cfg.get_value("career","clean_scores",[])
	var run_stars:int=game.run_stars
	var expected_score:int=game.stage_score if run_stars>0 else 0
	var valid:bool=game.state=="RESULTS" and records.size()==1 and int(rec.get("plays",-1))==1 and int(rec.get("best_hits",-1))==game.career_hits.hits.size() and int(rec.get("clears",-1))==(1 if run_stars>0 else 0) and int(rec.get("best_score",-1))==expected_score and int(rec.get("best_stars",-1))==run_stars
	valid=valid and stars.size()==6 and scores.size()==6 and int(stars[0])==run_stars and int(scores[0])==expected_score and int(cfg.get_value("legacy","furthest_stage",-1))==0 and int(cfg.get_value("legacy","best_score",-1))==0
	return {"present":true,"valid":valid,"record_key":key0,"actual_record":rec,"actual_clean_stars":stars,"actual_clean_scores":scores,"actual_run_stars":run_stars,"actual_earned_tires":game.career.progress.available_tires(),"actual_selected_tire":cfg.get_value("career","selected_tire",""),"actual_attempt_serial":cfg.get_value("career","attempt_serial",-1),"actual_ledger_count":game.career_hits.hits.size()}
func key(code:Key)->void:
	var e:=InputEventKey.new();e.pressed=true;e.keycode=code;game._unhandled_input(e)
func surface(p:Vector3)->float:return CameraSubjectVisibility.surface(game.world,p)
func current_proxy_count()->int:return game.find_children("ActualFixedCameraRenderView","Camera3D",true,false).size()
func is_actual_handheld()->bool:
	var rig:SkateCameraRig=game.camera.skate
	return rig.active and (game.camera.shot==DescentCamera.Shot.SKATE or (game.state=="READY" and rig.ready_primed))
func viewport_rect(panel:Control)->Rect2:
	var m:=panel.get_global_transform_with_canvas()
	var a:=m*Vector2.ZERO;var b:=m*Vector2(panel.size.x,0)
	var c:=m*Vector2(0,panel.size.y);var d:=m*panel.size
	var lo:=a.min(b).min(c).min(d);var hi:=a.max(b).max(c).max(d)
	return Rect2(lo,hi-lo)
func actual_geometry(cam:Camera3D,force:=false)->Dictionary:
	# Same actual source collision sphere and 64 collision-cylinder boundary
	# points as independent Skate READY fixture. Never infer from rig labels.
	var p:Vector3=game.tire.global_position
	var eye:=cam.global_position
	var size:=cam.get_viewport().get_visible_rect().size
	var radius:float=game.camera.subject_radius
	var row:Dictionary={"actual_view_size":[size.x,size.y],"actual_eye_m":eye.y-surface(eye),"actual_fov":cam.fov,"actual_handheld":is_actual_handheld()}
	if not row.actual_handheld and not force:return row
	var space:=cam.get_world_3d().direct_space_state
	sphere.radius=.22
	var q:=PhysicsShapeQueryParameters3D.new()
	q.shape=sphere;q.transform=Transform3D(Basis.IDENTITY,eye);q.collision_mask=7;q.collide_with_bodies=true;q.collide_with_areas=false
	var near_clearance:=INF
	for x:float in [.0,.5,1.0]:
		for y:float in [.0,.5,1.0]:
			var near_point:=cam.project_position(Vector2(size.x*x,size.y*y),cam.near+.015)
			near_clearance=minf(near_clearance,near_point.y-surface(near_point))
	var ground_hits:=0
	var ground_rays:Array[Dictionary]=[]
	for x:float in [.28,.5,.72]:
		for y:float in [.70,.87]:
			var point:=Vector2(size.x*x,size.y*y)
			var origin:=cam.project_ray_origin(point)
			var ray_dir:=cam.project_ray_normal(point)
			var ray:=PhysicsRayQueryParameters3D.create(origin,origin+ray_dir*80.0,1)
			ray.hit_back_faces=true
			var hit:Dictionary=space.intersect_ray(ray)
			# Original strict ground classification unmodified. Preserve actual
			# ray geometry including rejected blockers and truly absent hits.
			var classified:bool=not hit.is_empty() and (FreeExplorePlacement.is_ground(game.world,hit.get("collider")) or absf(float(hit.position.y)-surface(hit.position))<.38)
			if classified:ground_hits+=1
			var actual:Dictionary={"uv":[x,y],"origin":v(origin),"direction":v(ray_dir),"max_distance_m":80.,"hit":not hit.is_empty(),"classified_ground":classified}
			if not hit.is_empty():
				var collider:Object=hit.get("collider")
				var hp:Vector3=hit.position
				var normal:Vector3=hit.normal
				actual["collider_name"]=str(collider.name) if collider is Node else ""
				actual["collider_class"]=collider.get_class() if is_instance_valid(collider) else ""
				actual["collider_layer"]=collider.collision_layer if collider is CollisionObject3D else -1
				actual["collider_shape_index"]=hit.get("shape",-1)
				actual["actual_hit_position"]=v(hp)
				actual["actual_hit_normal"]=v(normal)
				actual["actual_hit_distance_m"]=origin.distance_to(hp)
				actual["actual_source_ground_y"]=surface(hp)
				actual["actual_source_ground_error_m"]=absf(hp.y-surface(hp))
			ground_rays.append(actual)
	var center:=cam.unproject_position(p)
	var min_uv:=Vector2(INF,INF);var max_uv:=Vector2(-INF,-INF)
	var whole:=true
	for offset:Vector3 in [Vector3.ZERO,Vector3.UP*radius,Vector3.DOWN*radius,Vector3.LEFT*radius,Vector3.RIGHT*radius,Vector3.FORWARD*radius,Vector3.BACK*radius]:
		var probe_point:=p+offset
		var point:=cam.unproject_position(probe_point)
		whole=whole and not cam.is_position_behind(probe_point) and cam.is_position_in_frustum(probe_point)
		min_uv=min_uv.min(point/size);max_uv=max_uv.max(point/size)
	var origin:=p
	origin.y=maxf(origin.y,surface(origin)+.22)
	var los:=PhysicsRayQueryParameters3D.create(origin,eye,1);los.hit_back_faces=true
	var cylinder_shape:CollisionShape3D
	for child in game.tire.get_children():
		if child is CollisionShape3D and child.shape is CylinderShape3D:cylinder_shape=child;break
	var cylinder_whole:=false
	var cylinder_height:=0.
	if is_instance_valid(cylinder_shape):
		var cylinder:=cylinder_shape.shape as CylinderShape3D
		row["physical_cylinder_radius_m"]=cylinder.radius
		row["physical_cylinder_width_m"]=cylinder.height
		row["physical_cylinder_axis"]=v(cylinder_shape.global_basis.y.normalized())
		var cmin:=Vector2(INF,INF);var cmax:=Vector2(-INF,-INF)
		cylinder_whole=true
		for side:float in [-.5,.5]:
			for i in 32:
				var theta:=TAU*float(i)/32.
				var local:=Vector3(cylinder.radius*cos(theta),cylinder.height*side,cylinder.radius*sin(theta))
				var actual_point:=cylinder_shape.global_transform*local
				var screen_point:=cam.unproject_position(actual_point)
				cmin=cmin.min(screen_point/size);cmax=cmax.max(screen_point/size)
				cylinder_whole=cylinder_whole and cam.is_position_in_frustum(actual_point) and not cam.is_position_behind(actual_point)
		cylinder_height=cmax.y-cmin.y
		row["physical_cylinder_bbox_uv"]=[cmin.x,cmin.y,cmax.x,cmax.y]
		var subject_rect:=Rect2(cmin*size,(cmax-cmin)*size)
		var panel:Control=game.launch_controls
		var visible_panel:=is_instance_valid(panel) and panel.is_visible_in_tree()
		var hud_rect:=viewport_rect(panel) if visible_panel else Rect2()
		row["actual_launch_panel_visible"]=visible_panel
		row["actual_launch_panel_rect"]=[hud_rect.position.x,hud_rect.position.y,hud_rect.size.x,hud_rect.size.y]
		row["actual_launch_panel_in_viewport"]=visible_panel and Rect2(Vector2.ZERO,size).encloses(hud_rect)
		row["actual_launch_panel_overlap_fraction"]=subject_rect.intersection(hud_rect).get_area()/maxf(1e-6,subject_rect.get_area()) if visible_panel else 0.
	row["physical_cylinder_framed"]=cylinder_whole
	row["physical_cylinder_height_fraction"]=cylinder_height
	row["sphere_clear"]=space.intersect_shape(q,1).is_empty()
	row["near_min_clearance_m"]=near_clearance
	row["ground_ray_hits"]=ground_hits
	row["ground_ray_total"]=6
	row["actual_ground_ray_receipts"]=ground_rays
	row["center_uv"]=[center.x/size.x,center.y/size.y]
	row["framed"]=cam.is_position_in_frustum(p) and not cam.is_position_behind(p)
	row["sphere_envelope_framed"]=whole
	row["bbox_uv"]=[min_uv.x,min_uv.y,max_uv.x,max_uv.y]
	row["los_clear"]=space.intersect_ray(los).is_empty()
	row["actual_camera_tire_offset"]=v(eye-p)
	return row
func actual_impact_geometry(cam:Camera3D)->Dictionary:
	var cue:ImpactCinematic=game.impact_cinematic
	if not cue.active or not cue.first_career_contact:return {}
	var view:=actual_geometry(cam,true)
	var required:bool=game.camera.close_pair_render_required
	var actual_nodes:Array[Node3D]=[]
	if is_instance_valid(cue.tracked):actual_nodes.append(cue.tracked)
	for node in cue.bodies:
		if is_instance_valid(node) and not actual_nodes.has(node):actual_nodes.append(node)
	var bounds_points:Array[Vector3]=[]
	for node in actual_nodes:
		var meshes:Array[Node]=node.find_children("*","MeshInstance3D",true,false)
		if node is MeshInstance3D:meshes.push_front(node)
		for child in meshes:
			var mesh:=child as MeshInstance3D
			if not is_instance_valid(mesh) or not mesh.is_visible_in_tree() or mesh.mesh==null:continue
			for i in 8:
				var p:=mesh.global_transform*mesh.get_aabb().get_endpoint(i)
				if p.is_finite():bounds_points.append(p)
	var size:=cam.get_viewport().get_visible_rect().size
	var whole_target:=not bounds_points.is_empty()
	var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF)
	var points:Array=[]
	for p in bounds_points:
		var uv:=cam.unproject_position(p)/size
		whole_target=whole_target and cam.is_position_in_frustum(p) and not cam.is_position_behind(p)
		lo=lo.min(uv);hi=hi.max(uv);points.append(v(p))
	view["actual_pair_active"]=game.camera.close_pair_render_active
	view["actual_pair_required"]=required
	view["actual_pair_target_full"]=whole_target
	view["actual_pair_target_mesh_count"]=bounds_points.size()/8
	view["actual_pair_target_bounds_points"]=points
	view["actual_pair_target_uv"]=[] if points.is_empty() else [lo.x,lo.y,hi.x,hi.y]
	view["actual_pair_handoff_reason"]=cue.close_pair_handoff_reason
	view["actual_pair_elapsed"]=cue.elapsed
	view["actual_pair_duration"]=cue.sequence_duration
	return view

func actual_impact_safe(row:Dictionary)->bool:
	if row.is_empty() or not bool(row.get("actual_pair_active",false)):return true
	return bool(row.get("sphere_clear",false)) and bool(row.get("physical_cylinder_framed",false)) and float(row.get("near_min_clearance_m",0))>=.05 and int(row.get("ground_ray_hits",0))>=1 and (not bool(row.get("actual_pair_required",false)) or (bool(row.get("actual_pair_target_full",false)) and not row.get("actual_pair_target_bounds_points",[]).is_empty()))

func owner_sample(step:int,start_active:int,start_skips:int)->Dictionary:
	var owner:DescentCamera=game.camera
	var presenter:FixedCameraPresentation=game.fixed_camera_presentation
	var gate:FixedSpaceCinematicGate=game.fixed_space_cinematic_gate
	var rig:Dictionary=owner.skate.snapshot()
	return {"step":step,"position":v(game.tire.global_position),"orientation":tf(game.tire.global_transform),"velocity":v(game.tire.linear_velocity),"angular":v(game.tire.angular_velocity),"sleeping":game.tire.sleeping,"state":game.state,"game_s":game.time,
		"score":game.stage_score,"hits":game.career_hits.hits.size(),"scale":Engine.time_scale,"active_step":gate.active_step-start_active,"skips":gate.skipped_steps-start_skips,
		"actual_aim_deg":rad_to_deg(game.aim),"actual_relative_aim_deg":rad_to_deg(game.control_aim()),"actual_tire_frozen":game.tire.freeze,"actual_owner_transform":tf(owner.global_transform),"actual_owner_lens":owner.lens_snapshot(),"actual_owner_director":owner.director_snapshot(),
		"actual_owner_shot":owner.shot,"actual_manual":owner.manual,"actual_ready_primed":owner.skate.ready_primed,"actual_owner_rig_same":owner.skate.get_instance_id()==original_rig_id,
		"actual_absolute_rig_tick":presenter.tick_count,"actual_relative_rig_tick":presenter.tick_count-owner_start,"actual_pose_epoch":presenter.pose_epoch,
		"actual_proxy_count":current_proxy_count(),"actual_owner_current":owner.current,"actual_proxy_current":is_instance_valid(presenter.proxy) and presenter.proxy.current,
		"actual_standoff_m":owner.skate.handheld_ordinary_range_m,"actual_emergency_cuts":rig.get("emergency_cuts",0),"geometry":actual_geometry(owner),"actual_impact_geometry":actual_impact_geometry(owner)}
func collect_render()->void:
	if not is_instance_valid(game) or not is_instance_valid(game.tire):return
	var presenter:FixedCameraPresentation=game.fixed_camera_presentation
	var cam:Camera3D=presenter.proxy if is_instance_valid(presenter.proxy) else game.camera
	render_audit.append({"actual_process_frame":Engine.get_process_frames(),"actual_physics_frame":Engine.get_physics_frames(),"actual_pose_epoch":presenter.pose_epoch,"actual_rig_tick":presenter.tick_count,"actual_proxy_count":current_proxy_count(),"actual_proxy_current":is_instance_valid(presenter.proxy) and presenter.proxy.current,"actual_owner_current":game.camera.current,"state":game.state,"actual_render_transform":tf(cam.global_transform),"actual_geometry":actual_geometry(cam),"actual_impact_geometry":actual_impact_geometry(cam)})
	native_request_if_needed()
func native_request_if_needed()->void:
	if not native_pending.is_empty() or not is_instance_valid(game.fixed_camera_presentation.proxy):return
	var key0:=""
	var cue:ImpactCinematic=game.impact_cinematic
	if game.state=="READY" and native_ready_armed:key0="00-ready"
	elif game.state=="RUNNING":
		if game.time<.14 and not cue.active:key0="01-release"
		elif game.time>=.38 and game.time<.75 and not cue.active and not game.first_career_contact_used:key0="02-rolling"
		elif cue.active and game.camera.close_pair_render_required and cue.elapsed>=.07 and cue.elapsed<.27:key0="03-impact-pair-early"
		elif cue.active and game.camera.close_pair_render_required and cue.elapsed>=.34 and cue.elapsed<.50:key0="04-impact-pair-mid"
		elif cue.active and game.camera.close_pair_render_active and not game.camera.close_pair_render_required and cue.elapsed>=.85 and cue.elapsed<1.38:key0="05-impact-handoff"
		elif game.first_career_contact_used and not cue.active and game.camera.shot==DescentCamera.Shot.SKATE:
			if not native_keys.has("06-return"):key0="06-return"
			elif game.career_hits.hits.size()>=2 and game.time<4.2:key0="07-second-contact"
	if key0.is_empty() or native_keys.has(key0):return
	native_pending=key0
	native_draw_requests+=1
	RenderingServer.render_loop_enabled=true
func native_capture()->void:
	if native_pending.is_empty():return
	var key0:=native_pending;native_pending=""
	RenderingServer.render_loop_enabled=false
	var image:Image=root.get_texture().get_image()
	var path:=native_dir.path_join(key0+".png")
	var cam:Camera3D=root.get_camera_3d()
	if not is_instance_valid(cam) or image==null or image.get_width()!=1280 or image.get_height()!=720 or image.save_png(path)!=OK:
		check(false,"native actual original image "+key0);return
	native_keys[key0]=true
	var cue:ImpactCinematic=game.impact_cinematic
	var row:Dictionary={"key":key0,"file":path.get_file(),"sha256":FileAccess.get_sha256(path),"actual_process_frame":Engine.get_process_frames(),"actual_physics_frame":Engine.get_physics_frames(),"actual_render_pose":tf(cam.global_transform),"actual_owner_pose":tf(game.camera.global_transform),"actual_width":image.get_width(),"actual_height":image.get_height(),"actual_geometry":actual_geometry(cam),"actual_impact_geometry":actual_impact_geometry(cam),"actual_fixed_proxy_current":cam==game.fixed_camera_presentation.proxy and cam.current,"actual_owner_current":game.camera.current,"state":game.state,"game_s":game.time,"actual_position":v(game.tire.global_position),"actual_velocity":v(game.tire.linear_velocity),"actual_angular":v(game.tire.angular_velocity),"actual_frozen":game.tire.freeze,"actual_shot":game.camera.shot,"actual_cue_active":cue.active,"actual_elapsed":cue.elapsed,"actual_score":game.stage_score,"actual_ledger":game.career_hits.hits.duplicate(true),"actual_first_used":game.first_career_contact_used}
	native_receipts.append(row)
	var out:=native_dir.path_join("native-frames.partial.jsonl")
	var f:=FileAccess.open(out,FileAccess.READ_WRITE if FileAccess.file_exists(out) else FileAccess.WRITE)
	if f!=null:f.seek_end();f.store_line(JSON.stringify(row));f.close()
	print("ACTUAL_NATIVE_C_FRAME "+JSON.stringify({"key":key0,"tick":row.actual_physics_frame,"sha256":row.sha256}))
func native_source_binding()->Dictionary:
	var world:MountainWorld=game.world
	var mat:=world.ground_material as ShaderMaterial
	var material=world.get("dingle_c_surface_material")
	var h=world.get("dingle_c_surface_habitat")
	var result:Dictionary={"shader":mat.shader.resource_path if is_instance_valid(mat) and mat.shader!=null else "","bound":is_instance_valid(material),"same_habitat_owner":is_instance_valid(material) and material.habitat==h}
	if not is_instance_valid(material) or not is_instance_valid(mat):return result
	result["source_ok"]=material.source_ok;result["receipt"]=material.receipt
	var tex:=mat.get_shader_parameter("c_source_atlas") as Texture2D
	if is_instance_valid(tex):
		var im:=tex.get_image()
		if im!=null:
			var raw:=im.get_data()
			var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(raw)
			result["actual_atlas_sha"]=hash.finish().hex_encode();result["actual_atlas_size"]=[im.get_width(),im.get_height()];result["actual_atlas_bytes"]=raw.size();result["actual_atlas_float"]=im.get_format()==Image.FORMAT_RGBAF
	var maps:Array=[]
	for i in 6:
		var row:Array=[]
		for prefix in ["c_color_","c_normal_","c_orm_"]:
			var t:=mat.get_shader_parameter(prefix+str(i)) as Texture2D
			row.append(t.resource_path if is_instance_valid(t) else "")
		maps.append(row)
	result["actual_pbr_maps"]=maps
	return result
func safe(g:Dictionary,ready:bool)->bool:
	if not bool(g.get("actual_handheld",false)):return true
	var ok:bool=bool(g.get("sphere_clear",false)) and bool(g.get("sphere_envelope_framed",false)) and bool(g.get("physical_cylinder_framed",false)) and bool(g.get("los_clear",false)) and float(g.get("near_min_clearance_m",0))>=.05 and int(g.get("ground_ray_hits",0))>=1
	if ready:ok=ok and bool(g.get("actual_launch_panel_visible",false)) and bool(g.get("actual_launch_panel_in_viewport",false)) and float(g.get("actual_launch_panel_overlap_fraction",1.))<.001
	return ok
func visible_click(point:Vector2)->void:
	var m:=InputEventMouseMotion.new();m.position=point;m.global_position=point;root.push_input(m,true);await process_frame
	for pressed:bool in [true,false]:
		var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=point;e.global_position=point;e.pressed=pressed;root.push_input(e,true)
		await process_frame

func current_aim_pointer(slider:HSlider,value:float)->bool:
	var inst:=game.get("career_launch_instrument") as CareerLaunchInstrument
	if not is_instance_valid(inst):return false
	for i in 12:
		if inst.is_visible_in_tree() and inst.angle.available():break
		await process_frame
	print("ACTUAL_AIM_INSTRUMENT visible=",inst.is_visible_in_tree()," available=",inst.angle.available()," source=",inst.angle.source==slider," root=",root.get_visible_rect()," rect=",inst.angle.get_global_rect())
	if not inst.is_visible_in_tree() or not inst.angle.available() or inst.angle.source!=slider:return false
	var box:=inst.angle.get_global_rect()
	if not root.get_visible_rect().encloses(box):return false
	var a:=deg_to_rad(value)
	await visible_click(box.get_center()+Vector2(sin(a),-cos(a))*minf(box.size.x,box.size.y)*.33)
	print("ACTUAL_AIM_POINTER expected=",value," selected=",slider.value," actual=",rad_to_deg(game.aim)," focus=",root.gui_get_focus_owner()==inst.angle)
	return absf(wrapf(slider.value-value,-180.,180.))<=.11 and root.gui_get_focus_owner()==inst.angle

func current_power_pointer(slider:HSlider,value:float)->bool:
	var inst:=game.get("career_launch_instrument") as CareerLaunchInstrument
	if not is_instance_valid(inst):return false
	for i in 12:
		if inst.is_visible_in_tree() and inst.power.available():break
		await process_frame
	print("ACTUAL_POWER_INSTRUMENT visible=",inst.is_visible_in_tree()," available=",inst.power.available()," source=",inst.power.source==slider," root=",root.get_visible_rect()," rect=",inst.power.get_global_rect())
	if not inst.is_visible_in_tree() or not inst.power.available() or inst.power.source!=slider:return false
	var box:=inst.power.get_global_rect()
	if not root.get_visible_rect().encloses(box):return false
	await visible_click(box.position+Vector2(7.+(value-slider.min_value)/(slider.max_value-slider.min_value)*(box.size.x-14.),box.size.y*.5))
	print("ACTUAL_POWER_POINTER expected=",value," selected=",slider.value," actual=",game.speed," focus=",root.gui_get_focus_owner()==inst.power)
	return absf(slider.value-value)<.11 and root.gui_get_focus_owner()==inst.power


func run()->void:
	var arm:="positive";var heading:=0;var fps:=120;var source_sha:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--c-camera-arm="):arm=arg.trim_prefix("--c-camera-arm=")
		if arg.begins_with("--c-camera-heading="):heading=arg.trim_prefix("--c-camera-heading=").to_int()
		if arg.begins_with("--c-camera-fps="):fps=arg.trim_prefix("--c-camera-fps=").to_int()
		if arg.begins_with("--c-camera-source="):source_sha=arg.trim_prefix("--c-camera-source=")
		if arg.begins_with("--native-capture-dir="):native_dir=arg.trim_prefix("--native-capture-dir=")
		if arg=="--native-short-require-second":short_require_second=true
		if arg.begins_with("--native-expected-material-shader="):expected_material_shader=arg.trim_prefix("--native-expected-material-shader=")
		if arg.begins_with("--native-expected-atlas-sha="):expected_atlas_sha=arg.trim_prefix("--native-expected-atlas-sha=")
	check(not native_dir.is_empty() and DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus" and not OS.get_cmdline_user_args().has("--capture-mode"),"actual native source ordinary gameplay, no capture mode")
	check(expected_material_shader.begins_with("res://shaders/") and expected_material_shader.ends_with(".gdshader") and expected_atlas_sha.length()==64 and fps==120,"declared actual native short profile, source-bound material and 120Hz")
	if failures>0:quit(2);return
	RenderingServer.render_loop_enabled=false
	RenderingServer.frame_post_draw.connect(native_capture)
	var positive:=arm=="positive"
	var expected:Variant=true if positive else false if arm=="negative" else null
	check(arm=="positive" and heading in [-25,0,25] and fps in [30,120] and source_sha.length()==40,"declared actual C legal camera context")
	check(ExperimentalFeatures.cli_decision(&"irish_dingle_c_fixed_camera_review")==expected and ExperimentalFeatures.runtime_requested(&"irish_dingle_c_fixed_camera_review")==positive,"actual opt-in and explicit negative decision")
	check(ExperimentalFeatures.runtime_requested(&"impact_fixed_space_gate_review") and ExperimentalFeatures.runtime_requested(&"irish_fixed_camera_presentation_review") and not ExperimentalFeatures.runtime_requested(&"impact_physics_clock_review"),"same preexisting fixed-space/rig request and old clock OFF in all C arms")
	check(ExperimentalFeatures.runtime_requested(&"skate_handheld_review") and ExperimentalFeatures.runtime_requested(&"skate_standoff_review") and ExperimentalFeatures.runtime_requested(&"skate_ready_operator_review") and ExperimentalFeatures.runtime_requested(&"skate_intimate_mount_review"),"same grounded intimate camera flags")
	check(OS.get_environment("IRISH_COMBINED_CAMERA_ISOLATED")=="1" and "irish-combined-camera-qa" in OS.get_environment("XDG_DATA_HOME") and digest()=="absent" and not FileAccess.file_exists("user://tirechaos-settings.cfg"),"actual fresh disposable profile")
	if failures>0:quit(2);return
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game)
	render_probe=RenderAudit.new();render_probe.collect=collect_render;render_probe.process_priority=10000;root.add_child(render_probe)
	for i in 12:await physics_frame
	if not is_instance_valid(game.tire) or not is_instance_valid(game.world):check(false,"actual fresh tire/world");quit(2);return
	check(game.state=="READY" and game.biome==0 and game.next_gen_career and game.career.mode==0 and game.career.selected_id=="child_bike" and game.tire.freeze,"actual ordinary child Ireland READY")
	var profile:=game.world.regional_profile as IrishDingleCoherentTerrain
	check(profile!=null and game.world.has_actual_dingle_c() and profile.loaded,"actual verified C terrain active; no fallback")
	if profile==null or failures>0:quit(2);return
	var source_receipt:Dictionary={"height_sha":profile.source_height_sha,"class_sha":profile.source_class_sha,"apron_sha":profile.source_apron_sha,"height_count":profile.heights.size(),"class_bytes":profile.classes.size(),"native_spacing":profile.fine_spacing_m,"bounds":[profile.minimum.x,profile.minimum.y,profile.maximum.x,profile.maximum.y],"start_source_y":profile.height(-10.,-210.),"pond_active":profile.authored_pond_active}
	check(profile.source_height_sha==IrishDingleCoherentTerrain.HEIGHT_SHA and profile.source_class_sha==IrishDingleCoherentTerrain.CLASS_SHA and profile.source_apron_sha==IrishDingleCoherentTerrain.APRON_SHA and profile.heights.size()==721*481 and profile.classes.size()==721*481*2 and profile.fine_spacing_m==2 and profile.minimum==Vector2(-160,-480) and profile.maximum==Vector2(1280,480),"actual full C source hashes, native lattice and extent")
	check(game.dingle_crest_active and absf(profile.height(-10.,-210.)-50.365654)<.00001 and not profile.authored_pond_active and ExperimentalFeatures.runtime_requested(&"irish_actual_dingle_tire_damping_review") and game.world.target_count>0 and game.world.wildlife.size()>0 and IrishDingleTargetLayout.active(game.world),"actual C launch source and living gameplay, optional ponds OFF")
	check(absf(game.tire.global_position.x+10.)<.1 and absf(game.tire.global_position.z+210.)<.1 and game.challenges.air_centers.is_empty() and not is_instance_valid(game.challenges.ramp),"actual C original legal starting location, no transplanted ramp")
	check(game._fixed_space_cinematic_gate_enabled()==positive and game._fixed_camera_presentation_enabled()==positive and current_proxy_count()==(1 if positive else 0) and game.camera.current!=positive,"actual C gate/owner effective only in new opt-in")
	check(game.launch_button.visible and not game.launch_button.disabled and is_equal_approx(game.speed,12.) and is_zero_approx(game.control_aim()) and is_equal_approx(rad_to_deg(game.aim),-15.),"untouched real relative launch controls and actual surveyed base yaw")
	if failures>0:print("DINGLE_CAMERA_PREFLIGHT_RED "+JSON.stringify(source_receipt));quit(2);return
	native_material_receipt=native_source_binding()
	native_habitat_ready=game.world.actual_dingle_c_habitat_snapshot()
	var low:Dictionary=native_habitat_ready.get("low_flora",{})
	var fauna:Dictionary=native_habitat_ready.get("scenic_fauna",{})
	check(bool(native_material_receipt.get("source_ok",false)) and bool(native_material_receipt.get("same_habitat_owner",false)) and str(native_material_receipt.get("shader",""))==expected_material_shader and str(native_material_receipt.get("actual_atlas_sha",""))==expected_atlas_sha and native_material_receipt.get("actual_atlas_size",[])==[721,1178] and bool(native_material_receipt.get("actual_atlas_float",false)) and int(native_material_receipt.get("actual_atlas_bytes",0))==13589408,"actual C native shader shared source and full RGBAF source texture")
	check(int(low.get("actual_roots",0))>0 and bool(low.get("actual_tread_observer_bound",false)) and int(low.get("actual_new_colliders",-1))==0 and int(fauna.get("actual_scenic_corvids",0))>0 and int(fauna.get("actual_pollinators",0))>0,"actual C native low flora and animated fauna source")
	if failures>0:print("DINGLE_NATIVE_SOURCE_RED "+JSON.stringify({"material":native_material_receipt,"habitat":native_habitat_ready}));quit(2);return
	original_rig_id=game.camera.skate.get_instance_id()
	check(not game.trace.path.is_empty() and game.trace.file!=null,"actual durable source solver/event trace")
	var ready_start:Vector3=game.tire.global_position
	var ready_active:int=game.fixed_space_cinematic_gate.active_step;var ready_skips:int=game.fixed_space_cinematic_gate.skipped_steps
	owner_start=game.fixed_camera_presentation.tick_count
	var ready_rows:Array[Dictionary]=[owner_sample(0,ready_active,ready_skips)]
	if heading!=0:check(await current_aim_pointer(game.aim_slider,float(heading)),"actual visible compass pointer")
	check(is_equal_approx(rad_to_deg(game.control_aim()),float(heading)) and is_equal_approx(rad_to_deg(game.aim),float(heading)-15.),"actual selected relative heading and absolute source yaw")
	for i in range(1,121):
		await physics_frame
		ready_rows.append(owner_sample(i,ready_active,ready_skips))
		if i==95:native_ready_armed=true
	check(game.tire.global_position==ready_start and game.tire.linear_velocity==Vector3.ZERO and game.tire.freeze and game.stage_score==0 and game.career_hits.launches==0,"actual READY camera aim leaves frozen tire unchanged")
	check(ready_rows.all(func(r):return bool(r.actual_ready_primed) and bool(r.actual_owner_rig_same) and r.actual_proxy_count==(1 if positive else 0) and bool(r.actual_proxy_current)==positive and bool(r.actual_owner_current)!=positive and int(r.actual_emergency_cuts)==0 and safe(r.geometry,true)),"actual all READY source cylinder/sphere/ground/LOS/HUD safe, same rig and correct owner")
	var prior_eye:Vector3=game.camera.global_position
	var prior:=owner_sample(0,ready_active,ready_skips)
	var start:Vector3=game.tire.global_position
	if failures>0:print("DINGLE_CAMERA_READY_RED "+JSON.stringify(ready_rows));quit(2);return
	key(KEY_SPACE)
	check(game.state=="RUNNING" and is_equal_approx(game.tire.linear_velocity.length(),12.) and game.career_hits.launches==1,"one actual legal SPACE release")
	var start_tick:=Engine.get_physics_frames();var start_process:=Engine.get_process_frames()
	var active_start:int=game.fixed_space_cinematic_gate.active_step;var skip_start:int=game.fixed_space_cinematic_gate.skipped_steps
	owner_start=game.fixed_camera_presentation.tick_count
	var rows:Array[Dictionary]=[owner_sample(0,active_start,skip_start)]
	var cue_seen:=false;var return_seen:=false;var cue_ticks:=0
	for i in range(1,SHORT_TICKS+1):
		await physics_frame
		var r:=owner_sample(i,active_start,skip_start)
		r["actual_cinematic_active"]=game.impact_cinematic.active
		r["actual_first_contact_used"]=game.first_career_contact_used
		r["actual_cinematic_elapsed"]=game.impact_cinematic.elapsed
		if game.impact_cinematic.active and game.first_career_contact_used:cue_seen=true;cue_ticks+=1
		if cue_seen and not game.impact_cinematic.active and game.camera.shot==DescentCamera.Shot.SKATE:return_seen=true
		rows.append(r)
		if game.state!="RUNNING":break
	var actual_steps:int=int(rows[-1].step)
	var earned:=earned_save_snapshot()
	check(actual_steps==SHORT_TICKS and game.state=="RUNNING" and rows.size()==SHORT_TICKS+1,"actual complete declared 600 rig-tick running short window, not a full route")
	if positive:
		check(rows[-1].actual_relative_rig_tick==actual_steps and rows[-1].active_step+rows[-1].skips==actual_steps and rows.all(func(r):return r.scale==1.),"actual unscaled fixed ownership and true solver pacing")
	check(rows.all(func(r):return bool(r.actual_owner_rig_same) and r.actual_proxy_count==(1 if positive else 0) and bool(r.actual_proxy_current)==positive and bool(r.actual_owner_current)!=positive),"actual one correct current camera and same rig")
	var first:Dictionary=rows[1]
	var first_eye:=Vector3(first.actual_owner_transform[3][0],first.actual_owner_transform[3][1],first.actual_owner_transform[3][2])
	check(first.actual_owner_shot==DescentCamera.Shot.SKATE and not bool(first.actual_ready_primed) and first_eye.distance_to(prior_eye)<=(12.+8.)/120.+.16 and safe(first.geometry,false),"actual first release preserves low rig and bounded camera step")
	check(float(first.geometry.physical_cylinder_height_fraction)>=.78*float(prior.geometry.physical_cylinder_height_fraction),"actual first release retains physical tire framing")
	check(rows.all(func(r):return not bool(r.geometry.actual_handheld) or (int(r.actual_emergency_cuts)==0 and safe(r.geometry,false))),"all actual canonical Skate frames source collision/framing safe")
	check(cue_seen and return_seen and cue_ticks>=190 and cue_ticks<=202,"actual source first cinematic observed and real Skate return under fixed 1.65s envelope")
	var pair_rows:=rows.filter(func(r):return bool(r.actual_impact_geometry.get("actual_pair_required",false)))
	var handoff_rows:=rows.filter(func(r):return bool(r.actual_impact_geometry.get("actual_pair_active",false)) and not bool(r.actual_impact_geometry.get("actual_pair_required",false)))
	check(pair_rows.size()>0 and handoff_rows.size()>0 and rows.all(func(r):return actual_impact_safe(r.actual_impact_geometry)),"actual canonical source target mesh/tire pair then intentional tire-only handoff, full physical framing and ground clearance")
	check(handoff_rows.all(func(r):return not str(r.actual_impact_geometry.get("actual_pair_handoff_reason","")).is_empty()),"actual explicit reason before target handoff")
	check(bool(earned.valid) and not FileAccess.file_exists("user://tirechaos-settings.cfg"),"actual legitimate save and no unrelated settings write")
	render_probe.set_process(false)
	RenderingServer.render_loop_enabled=false
	RenderingServer.frame_post_draw.disconnect(native_capture)
	native_habitat_final=game.world.actual_dingle_c_habitat_snapshot()
	var expected_keys:Array=["00-ready","01-release","02-rolling","03-impact-pair-early","04-impact-pair-mid","05-impact-handoff","06-return"]
	if short_require_second:expected_keys.append("07-second-contact")
	check(expected_keys.all(func(k):return native_keys.has(k)),"all actual original READY, rolling, paired impact, deliberate handoff and real return; second only if predeclared as short-window objective")
	check(native_receipts.all(func(f):return bool(f.actual_fixed_proxy_current) and not bool(f.actual_owner_current) and f.actual_width==1280 and f.actual_height==720 and safe(f.actual_geometry,f.state=="READY") and actual_impact_safe(f.actual_impact_geometry)),"actual captured current camera geometry and image extent")
	var full:=FileAccess.open(native_dir.path_join("native-capture-report.json"),FileAccess.WRITE)
	if full!=null:full.store_line(JSON.stringify({"source":source_sha,"flags":OS.get_cmdline_user_args(),"heading":heading,"actual_frames":native_receipts,"actual_material":native_material_receipt,"actual_habitat_ready":native_habitat_ready,"actual_habitat_final":native_habitat_final,"draw_requests":native_draw_requests,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"display":DisplayServer.get_name(),"engine":Engine.get_version_info(),"actual_render_scale":root.scaling_3d_scale,"actual_taa":root.use_taa,"actual_msaa":int(root.msaa_3d),"actual_gameplay_only":true,"capture_scope":"bounded_short_native","planned_rig_ticks":SHORT_TICKS,"actual_rig_ticks":actual_steps,"full_route_claim":false,"short_require_second":short_require_second,"expected_material_shader":expected_material_shader,"expected_atlas_sha":expected_atlas_sha,"editorial_accepted":false,"physical_gpu_claim":false}));full.close()
	check(not render_audit.is_empty() and render_audit.all(func(r):return r.actual_proxy_count==(1 if positive else 0) and bool(r.actual_proxy_current)==positive and bool(r.actual_owner_current)!=positive and safe(r.actual_geometry,r.state=="READY") and actual_impact_safe(r.actual_impact_geometry)),"actual render-path camera ownership and source pair/handheld geometry safe")
	var final:Dictionary={"score":game.stage_score,"ledger":game.career_hits.hits.duplicate(true),"state":game.state,"save_after":digest(),"actual_earned_save":earned,"actual_observed_steps":actual_steps,"actual_first_cue_seen":cue_seen,"actual_skate_return_seen":return_seen,"actual_cue_ticks":cue_ticks}
	print("DINGLE_C_CAMERA_IMPACT_ROUTE "+JSON.stringify({"arm":arm,"heading":heading,"fps":fps,"source_sha":source_sha,"source_receipt":source_receipt,"checks":checks,"failures":failures,"actual_ready_rows":ready_rows,"actual_rows":rows,"actual_render_audit":render_audit,"start_position":v(start),"actual_physics_ticks":Engine.get_physics_frames()-start_tick,"actual_process_frames":Engine.get_process_frames()-start_process,"capture_scope":"bounded_short_native","planned_rig_ticks":SHORT_TICKS,"full_route_claim":false,"final":final,"renderer":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name()}))
	game.set_process(false);game.set_physics_process(false);game.process_mode=Node.PROCESS_MODE_DISABLED
	game.fixed_camera_presentation.close(game.camera);game.trace.close();Engine.time_scale=1.
	quit(0 if failures==0 else 1)
