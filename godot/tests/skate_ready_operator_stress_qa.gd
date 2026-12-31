extends SceneTree
## Actual ordinary Ireland career launch via the existing UI and Space handler.
## No tire pose, velocity, collision, score, target or camera pose injection.
const HEADINGS=[-70,-45,-25,-10,0,10,25,45,70]
const GIANT:="ultra_mining_truck"
const CHILD:="child_bike"
const PROGRESS="user://descent_career_v2.cfg"
var game:Node3D
var placements:Array[Dictionary]=[]
var checks:=0
var failures:=0
var sphere:=SphereShape3D.new()

func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1

func args()->Dictionary:
	var opts:Dictionary={"arm":"","heading":0,"out":"","source":"","native":false,"kind":"career","stage":0,"tire":CHILD,"standoff_arm":"stock","ready_arm":"stock"}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--skate-arm="):opts.arm=a.trim_prefix("--skate-arm=")
		if a.begins_with("--skate-heading="):opts.heading=a.trim_prefix("--skate-heading=").to_int()
		if a.begins_with("--capture-dir="):opts.out=a.trim_prefix("--capture-dir=")
		if a.begins_with("--source-sha="):opts.source=a.trim_prefix("--source-sha=")
		if a=="--native-capture":opts.native=true
		if a.begins_with("--stress-kind="):opts.kind=a.trim_prefix("--stress-kind=")
		if a.begins_with("--stress-stage="):opts.stage=a.trim_prefix("--stress-stage=").to_int()
		if a.begins_with("--stress-tire="):opts.tire=a.trim_prefix("--stress-tire=")
		if a.begins_with("--standoff-arm="):opts.standoff_arm=a.trim_prefix("--standoff-arm=")
		if a.begins_with("--ready-arm="):opts.ready_arm=a.trim_prefix("--ready-arm=")
	return opts

func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func digest()->String:
	return FileAccess.get_sha256(PROGRESS) if FileAccess.file_exists(PROGRESS) else "absent"

func surface(p:Vector3)->float:
	return CameraSubjectVisibility.surface(game.world,p) if game.world is MountainWorld else FreeExplorePlacement.ground(game.world,Vector2(p.x,p.z))
func cam_node()->Camera3D:return game.get("camera") as Camera3D if "camera" in game else game.get("director") as Camera3D
func cam_rig(cam:Camera3D)->SkateCameraRig:return cam.get("skate") as SkateCameraRig
func is_skate(cam:Camera3D)->bool:
	if game.get("state")=="READY" and cam is DescentCamera and cam_rig(cam).ready_primed:return true
	return (cam is DescentCamera and int(cam.get("shot"))==DescentCamera.Shot.SKATE) or (cam is EverestScaleDirector and int(cam.get("view"))==EverestScaleDirector.View.SKATE)
func camera_snapshot(cam:Camera3D)->Dictionary:return cam.call("director_snapshot") if cam is DescentCamera else cam.call("telemetry")
func actual_radius(cam:Camera3D)->float:return float(cam.get("subject_radius")) if cam is DescentCamera else float(game.get("radius"))
func actual_manual(cam:Camera3D)->int:return int(cam.get("manual")) if cam is DescentCamera else int(cam.get("manual_view"))
func actual_shot(cam:Camera3D)->int:return int(cam.get("shot")) if cam is DescentCamera else int(cam.get("view"))
func hit_ledger()->Dictionary:return game.career_hits.hits if "career_hits" in game else game.hit_ids
func shot_count()->int:return int(game.career_hits.launches) if "career_hits" in game else int(game.launch_serial)
func actual_heading()->float:return rad_to_deg(float(game.get("aim"))) if "aim" in game else float(game.get("heading"))-90.0
func actual_power()->float:return float(game.get("speed")) if "speed" in game else float(game.get("power"))

func actual_sample(tick:int)->Dictionary:
	var cam:=cam_node()
	var p:Vector3=game.tire.global_position
	var v:Vector3=game.tire.linear_velocity
	var eye:Vector3=cam.global_position
	var direction:Vector3=-cam.global_basis.z
	var size:=cam.get_viewport().get_visible_rect().size
	var radius:=actual_radius(cam)
	var row:Dictionary={"tick":tick,"tire":vec(p),"velocity":vec(v),"speed_mps":v.length(),"score":game.stage_score,"hits":hit_ledger().size(),"state":game.state,"time_scale":Engine.time_scale,"shot":actual_shot(cam),"manual":actual_manual(cam),"camera":vec(eye),"radius_m":radius,"fov":cam.fov,"pitch":rad_to_deg(atan2(direction.y,Vector2(direction.x,direction.z).length())),"absolute_roll_deg":absf(rad_to_deg(asin(clampf(cam.global_basis.x.normalized().dot(Vector3.UP),-1.0,1.0)))),"active":is_skate(cam) and cam_rig(cam).active,"director":camera_snapshot(cam),"tire_clearance_m":p.y-surface(p)-radius,"ground_normal_y":float(game.world.call("normal_at",p.x,p.z).y),"visibility_override":bool(cam.get("visibility_guard_active")) if cam is EverestScaleDirector else false}
	if not row.active:return row
	row["actual_ordinary_nominal_standoff_m"]=cam_rig(cam).handheld_ordinary_range_m
	row["actual_ordinary_standoff_applied"]=SkateCameraRig.handheld_enabled() and ExperimentalFeatures.runtime_requested(&"skate_standoff_review") and radius<=.80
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
	for x:float in [.28,.5,.72]:
		for y:float in [.70,.87]:
			var point:=Vector2(size.x*x,size.y*y)
			var origin:=cam.project_ray_origin(point)
			var ray:=PhysicsRayQueryParameters3D.create(origin,origin+cam.project_ray_normal(point)*80.0,1)
			ray.hit_back_faces=true
			var hit:=space.intersect_ray(ray)
			if not hit.is_empty() and (FreeExplorePlacement.is_ground(game.world,hit.get("collider")) or absf(float(hit.position.y)-surface(hit.position))<.38):ground_hits+=1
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

	# Independent actual collision-cylinder silhouette, including real body
	# spin/wobble/orientation. The enclosing-sphere cardinal-point gate is
	# retained; this additional 64-boundary-point diagnostic is not a waiver.
	var cylinder_shape:CollisionShape3D
	for child in game.tire.get_children():
		if child is CollisionShape3D and child.shape is CylinderShape3D:
			cylinder_shape=child;break
	var cylinder_whole:=false
	var cylinder_height:=0.
	if is_instance_valid(cylinder_shape):
		var cylinder:=cylinder_shape.shape as CylinderShape3D
		row["physical_cylinder_radius_m"]=cylinder.radius
		row["physical_cylinder_width_m"]=cylinder.height
		row["physical_cylinder_axis"]=vec(cylinder_shape.global_basis.y.normalized())
		row["physical_cylinder_axis_to_eye_absdot"]=absf(cylinder_shape.global_basis.y.normalized().dot((eye-p).normalized()))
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
	row["physical_cylinder_framed"]=cylinder_whole
	row["physical_cylinder_height_fraction"]=cylinder_height
	row["sphere_clear"]=space.intersect_shape(q,1).is_empty()
	row["near_min_clearance_m"]=near_clearance
	row["actual_eye_m"]=eye.y-surface(eye)
	row["ground_ray_hits"]=ground_hits
	row["ground_ray_total"]=6
	row["center_uv"]=[center.x/size.x,center.y/size.y]
	row["framed"]=cam.is_position_in_frustum(p) and not cam.is_position_behind(p)
	row["sphere_envelope_framed"]=whole
	row["bbox_uv"]=[min_uv.x,min_uv.y,max_uv.x,max_uv.y]
	row["bbox_height_fraction"]=max_uv.y-min_uv.y
	row["los_clear"]=space.intersect_ray(los).is_empty()
	row["actual_view_size"]=[size.x,size.y]
	row["camera_tire_offset"]=vec(eye-p)
	return row


func frame_safety()->Dictionary:
	var cam:=cam_node()
	if not is_skate(cam) or not cam_rig(cam).active:return {"active":false}
	var eye:=cam.global_position
	var size:=cam.get_viewport().get_visible_rect().size
	var margin:=INF
	for uv:Vector2 in [Vector2.ZERO,Vector2(1,0),Vector2(.5,.5),Vector2(0,1),Vector2.ONE]:
		var point:=cam.project_position(uv*size,cam.near+.015)
		margin=minf(margin,point.y-surface(point))
	sphere.radius=.22
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=sphere;query.transform=Transform3D(Basis.IDENTITY,eye);query.collision_mask=7
	query.collide_with_bodies=true;query.collide_with_areas=false
	var clear:=cam.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()
	return {"active":true,"near_min_m":margin,"sphere_clear":clear}


func frames(n:int=3)->void:
	for i in n:await physics_frame

func send_key(target:Node3D,keycode:Key)->void:
	var event:=InputEventKey.new()
	event.pressed=true;event.keycode=keycode;event.echo=false
	target.call("_unhandled_input",event)

func wait_stage(target:int)->Node3D:
	for i in 800:
		await process_frame
		var candidate:=current_scene
		if is_instance_valid(candidate) and candidate.has_method("explore_stage_index") and int(candidate.call("explore_stage_index"))==target and is_instance_valid(candidate.get("world")) and candidate.get("state")=="READY" and is_instance_valid(candidate.get("exploration_panel")):
			var panel:=candidate.get("exploration_panel") as FreeExplorePanel
			if panel.visible:return candidate
	return null

func choose_row(panel:FreeExplorePanel,picker:FreeExploreChoice,index:int)->bool:
	if not panel.visible or picker.disabled or not is_instance_valid(picker.open_button) or not picker.open_button.is_visible_in_tree() or picker.open_button.disabled:return false
	panel.controls_scroll.ensure_control_visible(picker.open_button)
	await process_frame
	picker.open_button.pressed.emit()
	await process_frame
	if not is_instance_valid(panel.choice_overlay) or index<0 or index>=panel.choice_rows.size():return false
	var row:Button=panel.choice_rows[index]
	panel.choice_scroll.ensure_control_visible(row)
	await process_frame
	if not row.is_visible_in_tree() or row.disabled:return false
	row.pressed.emit()
	await process_frame
	return picker.selected==index and not is_instance_valid(panel.choice_overlay)

func enter_free_stage(stage:int)->bool:
	change_scene_to_file("res://scenes/tire_lab.tscn")
	await scene_changed
	await frames(3)
	var nav:=root.get_node("ModeNavigation")
	nav.open_modes()
	await process_frame
	check(is_instance_valid(nav.hub) and nav.hub.cards.size()==12 and nav.hub.cards[11].is_visible_in_tree() and not nav.hub.cards[11].disabled,"actual visible hub Free Exploration card")
	if failures>0:return false
	nav.hub.cards[11].pressed.emit()
	game=await wait_stage(0)
	if game==null:return false
	check(game.career.exploring() and game.career.read_only and game.state=="READY","actual hub entered read-only Ireland Free Exploration")
	if stage!=0:
		var first:FreeExplorePanel=game.exploration_panel
		var selected:=await choose_row(first,first.stage_picker,stage)
		check(selected and first.stage_button.is_visible_in_tree() and not first.stage_button.disabled,"actual visible mountain chooser row")
		if not selected or first.stage_button.disabled:return false
		first.stage_button.pressed.emit()
		game=await wait_stage(stage)
		if game==null:return false
	await frames(3)
	var panel:FreeExplorePanel=game.exploration_panel
	check(game.career.exploring() and game.career.read_only and game.state=="READY" and not game.career.progress.developer_sandbox and panel.visible and panel.map.map_texture!=null and panel.tire_picker.item_count==15,"actual selected mountain and read-only 15-tire map")
	return failures==0

func set_normal_heading(east_deg:float)->bool:
	if game.state!="READY":return false
	if "aim_slider" in game:
		var slider:=game.get("aim_slider") as HSlider
		if not is_instance_valid(slider) or not slider.is_visible_in_tree():return false
		slider.value=fposmod(east_deg+90.,360.) if slider.min_value>=0. else wrapf(east_deg,-180.,180.)
	else:
		var lp:=game.get("exploration_launch_panel") as EverestLaunchPanel
		if not is_instance_valid(lp) or not lp.aim_slider.is_visible_in_tree():return false
		lp.aim_slider.value=clampf(fposmod(east_deg+90.,360.),0.,359.)
	await process_frame
	return absf(wrapf(actual_heading()-east_deg,-180.,180.))<=2.0

func normal_power(value:float)->bool:
	var slider:HSlider
	if "power_slider" in game:
		slider=game.get("power_slider") as HSlider
	else:
		var lp:=game.get("exploration_launch_panel") as EverestLaunchPanel
		if not is_instance_valid(lp):return false
		slider=lp.power_slider
	if not is_instance_valid(slider):return false
	var bracket:=CareerLaunchProfile.speed_range(game.career.spec())
	# Swiss reflects the selected spec from rendered _process, after the
	# process_frame signal. Do not send an actual user control value into
	# the previous tire's range during this one-frame UI ownership handoff.
	for i in 12:
		if slider.is_visible_in_tree() and slider.editable and absf(slider.min_value-bracket.x)<.001 and absf(slider.max_value-bracket.y)<.001:break
		await process_frame
	print("SKATE_POWER_READY expected=",bracket," visible=",slider.is_visible_in_tree()," editable=",slider.editable," range=",Vector2(slider.min_value,slider.max_value)," before=",actual_power()," requested=",value)
	if not slider.is_visible_in_tree() or not slider.editable or absf(slider.min_value-bracket.x)>=.001 or absf(slider.max_value-bracket.y)>=.001:return false
	slider.value=value
	await process_frame
	await process_frame
	print("SKATE_POWER_SELECTED slider=",slider.value," authoritative=",actual_power()," expected=",value)
	return absf(slider.value-value)<.11 and absf(actual_power()-value)<.11

# Predeclared spatial grid, actual source terrain only. No simulated trajectory
# fitting: choose geometrically interesting downhill/rolling launch regions
# that are safe for both sizes according to the same product map validator.
func geometric_sites(stage:int)->Array[Dictionary]:
	var world:Node3D=game.world
	var bounds:=FreeExplorePlacement.bounds(world)
	var original:Vector3=game.tire.position
	var small:=CareerTireArt.lookup(CHILD)
	var big:=CareerTireArt.lookup(GIANT)
	var choices:Array[Dictionary]=[]
	var index:=0
	var fractions:Array[float]=[.22,.34,.46,.58,.70,.82]
	for xf:float in fractions:
		for zf:float in fractions:
			index+=1
			var q:=bounds.position+bounds.size*Vector2(xf,zf)
			q=Vector2(roundf(q.x),roundf(q.y))
			if q.distance_to(Vector2(original.x,original.z))<minf(150.,bounds.size.length()*.10):continue
			if not FreeExplorePlacement.unsafe(world,q,big).is_empty() or not FreeExplorePlacement.unsafe(world,q,small).is_empty():continue
			var n:Vector3=world.call("normal_at",q.x,q.y)
			var direction:=Vector2(n.x,n.z)
			if not n.is_finite() or direction.length()<.025:continue
			direction=direction.normalized()
			var slope:=rad_to_deg(acos(clampf(n.y,-1.,1.)))
			if slope>38.:continue
			var heights:Array[float]=[]
			var valid:=true
			for distance:float in [0.,4.,8.,16.,24.,32.]:
				var p:=q+direction*distance
				if not bounds.has_point(p):valid=false;break
				heights.append(FreeExplorePlacement.ground(world,p))
			if not valid:continue
			var grades:Array[float]=[]
			var distances:Array[float]=[0.,4.,8.,16.,24.,32.]
			for i in range(1,heights.size()):grades.append((heights[i-1]-heights[i])/(distances[i]-distances[i-1]))
			var grade_span:float=grades.max()-grades.min()
			var drop:=heights[0]-heights[-1]
			var score:float=-absf(slope-(14. if stage==0 else 25.))*.65+clampf(grade_span*28.,0.,18.)+clampf(drop*.35,0.,10.)
			choices.append({"site":q,"east_deg":rad_to_deg(direction.angle()),"slope_deg":slope,"height_samples":heights,"grade_samples":grades,"grade_span":grade_span,"drop_m":drop,"rank":score,"grid_id":index})
	choices.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return float(a.rank)>float(b.rank) if not is_equal_approx(float(a.rank),float(b.rank)) else int(a.grid_id)<int(b.grid_id))
	return choices

func place_from_map(id:String,q:Vector2)->bool:
	var panel:FreeExplorePanel=game.exploration_panel
	if not panel.visible:
		send_key(game,KEY_F7)
		await process_frame
	var picked:=await choose_row(panel,panel.tire_picker,CareerProgress.TIRE_IDS.find(id))
	if not picked:return false
	panel.controls_scroll.ensure_control_visible(panel.z_spin)
	await process_frame
	panel.x_spin.value=q.x;panel.z_spin.value=q.y
	await process_frame
	var actual:Vector2=panel.map.selected
	if actual.distance_to(q)>1.1 or panel.confirm_button.disabled or not panel.confirm_button.is_visible_in_tree():
		placements.append({"requested":[q.x,q.y],"id":id,"ok":false,"status":panel.status.text})
		return false
	panel.confirm_button.pressed.emit()
	for i in 120:
		await physics_frame
		if not panel.busy:break
	var accepted:bool=not panel.busy and not panel.visible and game.career.selected_id==id and game.state=="READY" and game.tire.freeze and Vector2(game.tire.position.x,game.tire.position.z).distance_to(actual)<.20
	placements.append({"requested":[q.x,q.y],"actual":[actual.x,actual.y],"id":id,"ok":accepted,"status":panel.status.text,"position":vec(game.tire.position)})
	return accepted

func legal_shared_site(stage:int,wanted:String,heading_offset:float=0.)->Dictionary:
	# Both size arms first perform the same largest-tire legal placement
	# through the visible map. The child arm then reopens the same real panel
	# and revalidates the *same* site. No hidden tire pose or direct validator
	# invocation: the product confirm signal owns all placements.
	var choices:=geometric_sites(stage)
	print("SKATE_STRESS_SITE_CANDIDATES ",stage," count=",choices.size())
	for i in mini(choices.size(),12):
		var site:Dictionary=choices[i].duplicate(true)
		site.east_deg=wrapf(float(site.east_deg)+heading_offset,-180.,180.)
		var panel:FreeExplorePanel=game.exploration_panel
		if panel.visible:
			panel.cancel_button.pressed.emit()
			await process_frame
		if not await set_normal_heading(float(site.east_deg)):
			print("SKATE_STRESS_HEADING_REJECT ",site.east_deg," actual=",actual_heading());continue
		if not await place_from_map(GIANT,site.site):
			print("SKATE_STRESS_PLACEMENT_REJECT ",site.site," ",placements[-1] if not placements.is_empty() else "no UI receipt");continue
		var accepted:Vector2=Vector2(game.tire.position.x,game.tire.position.z)
		if wanted!=GIANT:
			if not await place_from_map(wanted,accepted):return {}
		if not await set_normal_heading(float(site.east_deg)):return {}
		var at:Vector3=game.tire.position
		if Vector2(at.x,at.z).distance_to(accepted)>.20 or game.career.selected_id!=wanted:return {}
		site["site_actual"]=[accepted.x,accepted.y]
		site["site"]=[site.site.x,site.site.y]
		site["actual_ready_position"]=vec(at)
		site["actual_heading"]=actual_heading()
		return site
	return {}

func capture_frame(path:String)->bool:
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	return img.get_width()>=1280 and img.get_height()>=720 and img.save_png(path)==OK

func capture_ready_frame(path:String,tick:int)->Dictionary:
	await RenderingServer.frame_post_draw
	var receipt:=actual_sample(tick)
	var img:=root.get_texture().get_image()
	if img.get_width()<1280 or img.get_height()<720 or img.save_png(path)!=OK:return {}
	receipt["file"]=path.get_file();receipt["png_width"]=img.get_width();receipt["png_height"]=img.get_height()
	return receipt

func run()->void:
	var opts:=args()
	check(opts.arm in ["stock","positive","negative"] and opts.kind in ["career","free"] and int(opts.heading) in HEADINGS and int(opts.stage) in [0,2,4] and opts.tire in CareerTireArt.LOOK_IDS and str(opts.out)!="" and str(opts.source).length()==40,"exact one stress arm, stage, tire and output")
	check(digest()=="absent" and not FileAccess.file_exists("user://descent_career_v2.cfg.previous") and not FileAccess.file_exists("user://descent_scores.cfg"),"disposable fresh ordinary profile")
	check(SkateCameraRig.handheld_enabled()==(opts.arm=="positive"),"actual effective camera arm")
	check(opts.standoff_arm in ["stock","positive","negative"] and ExperimentalFeatures.runtime_requested(&"skate_standoff_review")==(String(opts.standoff_arm)=="positive"),"actual optional common standoff arm")
	check(opts.ready_arm in ["stock","positive","negative"] and SkateCameraRig.ready_enabled()==(String(opts.ready_arm)=="positive"),"actual optional READY operator arm")
	check(not bool(opts.native) or (DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus"),"native requests actual Forward+ viewport")
	check(int(opts.stage)!=4 or bool(opts.native),"Swiss true-scale camera requires actual visual process")
	if failures>0:quit(1);return
	DirAccess.make_dir_recursive_absolute(str(opts.out))
	var site:Dictionary={}
	var ready_initial:Dictionary={}
	var ready_rows:Array[Dictionary]=[]
	var ready_native_captures:Array[Dictionary]=[]
	var ready_safety_frames:=0
	var ready_safety_failures:=0
	var ready_safety_min:=INF
	var ready_safety_first:Array[Dictionary]=[]
	if opts.kind=="career":
		game=load("res://scenes/descent_next_gen.tscn").instantiate()
		root.add_child(game)
		await frames(5)
		check(is_instance_valid(game.world) and is_instance_valid(game.tire) and game.next_gen_career and game.biome==0 and game.state=="READY","actual ordinary Ireland career")
		check(game.career.mode==0 and game.career.selected_id==CHILD and game.career.progress.available_tires()==[CHILD] and not game.career.progress.developer_sandbox,"clean child with no sandbox")
		check(game.career_hits.hits.is_empty() and game.stage_score==0 and is_equal_approx(game.speed,12.) and is_zero_approx(game.aim),"real untouched legal first shot power and aim")
		ready_initial=actual_sample(0)
		if bool(opts.native):
			var initial_native:=await capture_ready_frame(str(opts.out).path_join("initial-ready.png"),0)
			check(not initial_native.is_empty(),"actual initial READY native PNG")
			if not initial_native.is_empty():ready_native_captures.append(initial_native)
		if int(opts.heading)!=0:game.aim_slider.value=float(opts.heading)
		check(absf(wrapf(actual_heading()-float(opts.heading),-180.,180.))<.1,"requested actual career aim control")
	else:
		if not await enter_free_stage(int(opts.stage)):check(false,"actual Free Exploration stage route");quit(2);return
		site=await legal_shared_site(int(opts.stage),str(opts.tire),float(opts.heading))
		check(not site.is_empty(),"actual approved shared legal site via real map chooser")
		if site.is_empty():
			var failure_file:=FileAccess.open(str(opts.out).path_join("placement-failure.json"),FileAccess.WRITE)
			if failure_file!=null:failure_file.store_string(JSON.stringify(placements));failure_file.close()
			quit(2);return
		check(game.career.exploring() and game.career.read_only and game.tire.freeze and game.career.selected_id==str(opts.tire) and not game.exploration_panel.visible,"chosen actual legal tire and seated launch; no career")
		var spec:=CareerTireArt.lookup(str(opts.tire))
		check(absf(game.tire.mass-float(spec.mass))<maxf(.001,float(spec.mass)*.0001) and absf(actual_radius(cam_node())-float(spec.radius))<.001,"actual unscaled catalog size and mass")
		var live_spec:Dictionary=game.career.spec()
		var speed_range:=CareerLaunchProfile.speed_range(live_spec)
		var power:=clampf(12.,speed_range.x,speed_range.y)
		check(await normal_power(power),"actual launch power slider respects catalog limit")
		ready_initial=actual_sample(0)
		if bool(opts.native):
			var initial_native:=await capture_ready_frame(str(opts.out).path_join("initial-ready.png"),0)
			check(not initial_native.is_empty(),"actual initial READY native PNG")
			if not initial_native.is_empty():ready_native_captures.append(initial_native)
	check(is_instance_valid(cam_node()) and actual_manual(cam_node())==0 and game.state=="READY","actual default camera, not manual pose")
	if failures>0:quit(2);return
	var ready_start:=Engine.get_physics_frames()
	var ready_last_process:=-1
	var ready_last_tick:=-12
	while Engine.get_physics_frames()-ready_start<240:
		await physics_frame
		var rt:=Engine.get_physics_frames()-ready_start
		var process_id:=Engine.get_process_frames()
		if process_id!=ready_last_process:
			ready_last_process=process_id
			var ss:=frame_safety()
			if ss.active:
				ready_safety_frames+=1;ready_safety_min=minf(ready_safety_min,float(ss.near_min_m))
				if not bool(ss.sphere_clear) or float(ss.near_min_m)<.05:
					ready_safety_failures+=1
					if ready_safety_first.size()<16:ready_safety_first.append({"tick":rt,"witness":ss})
		if rt>=ready_last_tick+12:
			ready_rows.append(actual_sample(rt));ready_last_tick=rt
	check(game.state=="READY" and game.tire.freeze and shot_count()==0,"actual aim settle retained READY/frozen tire and zero launches")
	if opts.ready_arm=="positive":check(cam_rig(cam_node()).ready_primed and cam_rig(cam_node()).active,"actual same rig primed before release")
	var ready_tire:Vector3=game.tire.global_position
	var ready_camera:Vector3=cam_node().global_position
	var ready_dir:Vector3=-cam_node().global_basis.z
	var ready_receipt:Dictionary={"actual_ready_sample":actual_sample(240),"initial_ready_sample":ready_initial,"position":vec(ready_tire),"camera":vec(ready_camera),"eye_m":ready_camera.y-surface(ready_camera),"pitch_deg":rad_to_deg(atan2(ready_dir.y,Vector2(ready_dir.x,ready_dir.z).length())),"radius_m":actual_radius(cam_node()),"power_mps":actual_power(),"heading_deg":actual_heading(),"source":opts.source}
	if bool(opts.native):
		var settled_native:=await capture_ready_frame(str(opts.out).path_join("ready.png"),240)
		check(not settled_native.is_empty(),"actual settled READY native PNG")
		if not settled_native.is_empty():ready_native_captures.append(settled_native)
	var desired_power:=actual_power()
	# Ordinary public launch input, with the map fully closed.
	send_key(game,KEY_SPACE)
	check(game.state=="RUNNING" and not game.tire.freeze and absf(game.tire.linear_velocity.length()-desired_power)<.12,"actual legal release via Space, no velocity injection")
	if game.state!="RUNNING":quit(2);return
	var start:=Engine.get_physics_frames()
	var native_capture:bool=bool(opts.native)
	var count:=Engine.physics_ticks_per_second*4
	var rows:Array[Dictionary]=[]
	var captures:Array[Dictionary]=[]
	var thresholds:Array[int]=[1,12,45,120,300]
	var next_capture:=0
	var last_tick:=-12
	var last_process:=-1
	var safety_frames:=0
	var safety_failures:=0
	var safety_min_near:=INF
	var safety_first_failures:Array[Dictionary]=[]
	while Engine.get_physics_frames()-start<count and game.state=="RUNNING":
		await physics_frame
		var tick:=Engine.get_physics_frames()-start
		var process_id:=Engine.get_process_frames()
		if process_id!=last_process:
			last_process=process_id
			var safety:=frame_safety()
			if safety.active:
				safety_frames+=1
				safety_min_near=minf(safety_min_near,float(safety.near_min_m))
				if not bool(safety.sphere_clear) or float(safety.near_min_m)<.05:
					safety_failures+=1
					if safety_first_failures.size()<16:safety_first_failures.append({"tick":tick,"process_frame":process_id,"witness":safety})
		if tick>=last_tick+12:
			rows.append(actual_sample(tick));last_tick=tick
		if native_capture and next_capture<thresholds.size() and tick>=thresholds[next_capture] and is_skate(cam_node()) and cam_rig(cam_node()).active:
			await RenderingServer.frame_post_draw
			var receipt:=actual_sample(Engine.get_physics_frames()-start)
			if not bool(receipt.active):continue
			var img:=root.get_texture().get_image()
			var name:="frame-%02d.png"%next_capture
			var result:=img.save_png(str(opts.out).path_join(name))
			check(result==OK and img.get_width()>=1280 and img.get_height()>=720,"actual native PNG "+name)
			receipt["file"]=name;receipt["png_width"]=img.get_width();receipt["png_height"]=img.get_height()
			captures.append(receipt);next_capture+=1
	check(rows.size()>=12 and shot_count()==1 and game.tire.global_position.is_finite(),"real observed physical route, one legal launch")
	check(not native_capture or captures.size()>=2,"two or more actual native active Skate frames")
	if opts.kind=="free":check(digest()=="absent","actual map and launch never wrote career save")
	var output:Dictionary={"source":opts.source,"arm":opts.arm,"ready_arm":opts.ready_arm,"ready_effective":SkateCameraRig.ready_enabled(),"ready_rows":ready_rows,"ready_native_captures":ready_native_captures,"ready_frame_safety":{"active_frames":ready_safety_frames,"failures":ready_safety_failures,"min_near_m":ready_safety_min,"first_failures":ready_safety_first},"standoff_arm":opts.standoff_arm,"standoff_effective":ExperimentalFeatures.runtime_requested(&"skate_standoff_review"),"kind":opts.kind,"heading":opts.heading,"stage":opts.stage,"tire_id":opts.tire,"native":native_capture,"renderer":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name(),"physics_hz":Engine.physics_ticks_per_second,"effective":SkateCameraRig.handheld_enabled(),"checks":checks,"failures":failures,"site":site,"placements":placements,"ready":ready_receipt,"rows":rows,"captures":captures,"frame_safety":{"active_frames":safety_frames,"failures":safety_failures,"min_near_m":safety_min_near,"first_failures":safety_first_failures},"score":game.stage_score,"hit_ledger":hit_ledger(),"save_after":digest(),"state":game.state}
	var f:=FileAccess.open(str(opts.out).path_join("route.json"),FileAccess.WRITE)
	if f==null:quit(2);return
	f.store_string(JSON.stringify(output));f.close()
	print("SKATE_TERRAIN_STRESS_RESULT ",checks-failures,"/",checks," rows=",rows.size()," captures=",captures.size())
	game.trace.close()
	Engine.time_scale=1.0
	quit(0 if failures==0 else 1)
