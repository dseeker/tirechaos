extends SceneTree
# Formal-source A/B: legal programmatic UI and actual weak scored contact.
# Stock proves ghost; enabled proves same persistent physical second contact.
# No teleport after confirmed placement, synthetic contact, score or impulse.
var active:=WorldPreviewProfile.enabled("--career-weak-wildlife-persistent-review")
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(v:bool,s:String)->void:
	checks+=1;bad+=int(not v);print("PASS " if v else "FAIL ",s)
func frames(n:int)->void:
	for i in n:await physics_frame
func press(g:Node3D,key:Key)->void:
	var e:=InputEventKey.new();e.keycode=key;e.pressed=true;g._unhandled_input(e)
func aim(g:Node3D,yaw:float)->void:
	g.aim_slider.value=fposmod(rad_to_deg(yaw)+90.,360.) if g._radial_launch() else wrapf(rad_to_deg(yaw),-180.,180.)
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func attempt_seat(g:Node3D,panel:FreeExplorePanel,p:Vector2,tire_id:String,target:DescentTarget,first:bool)->bool:
	if not panel.visible:panel.open()
	panel.tire_picker.select(CareerProgress.TIRE_IDS.find(tire_id))
	panel.map.selected=p;panel._picked(p)
	if panel.confirm_button.disabled:return false
	panel.confirm_button.pressed.emit()
	for i in 140:
		await physics_frame
		if not panel.busy:break
	if panel.visible or g.career.selected_id!=tire_id:return false
	var center:=target.inert_body.global_position if active and not first and is_instance_valid(target.inert_body) else target.to_global(target.animal_proxy_center())
	var off:Vector3=center-g.tire.global_position;aim(g,atan2(off.z,off.x))
	await frames(2)
	center=target.inert_body.global_position if active and not first and is_instance_valid(target.inert_body) else target.to_global(target.animal_proxy_center())
	var ray:=PhysicsRayQueryParameters3D.create(g.tire.global_position,center,1|2|8);ray.exclude=[g.tire.get_rid()]
	var hit:Dictionary=g.world.get_world_3d().direct_space_state.intersect_ray(ray)
	if first:return hit.get("collider")==target and absf(FreeExplorePlacement.ground(g.world,p)-target.global_position.y)<1.6
	return (hit.get("collider")==target.inert_body if active else hit.is_empty()) and absf(FreeExplorePlacement.ground(g.world,p)-target.global_position.y)<1.6
func run()->void:
	var before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	change_scene_to_file("res://scenes/tire_lab.tscn");await scene_changed;await frames(2)
	var nav:=root.get_node("ModeNavigation");nav.open_modes();await process_frame
	nav.hub.cards[11].pressed.emit()
	var g:Node3D
	for i in 2000:
		await process_frame
		if is_instance_valid(current_scene) and current_scene.has_method("explore_stage_index") and current_scene.explore_stage_index()==0 and is_instance_valid(current_scene.get("exploration_panel")) and current_scene.state=="READY":
			g=current_scene;break
	check(g!=null,"actual public Free Exploration Irish map")
	if g==null:quit(1);return
	var panel:FreeExplorePanel=g.exploration_panel
	var tire_id:="adult_bike"
	var spec:=CareerTireArt.lookup(tire_id)
	var candidates:Array[Dictionary]=[]
	for animal:DescentTarget in g.world.wildlife:
		if animal.kind!=3:continue
		var p:=Vector2(animal.global_position.x,animal.global_position.z)
		var n:Vector3=g.world.normal_at(p.x,p.y);var slope:=Vector2(n.x,n.z)
		for j in 16:
			var dir:=Vector2.from_angle(float(j)*TAU/16.)
			for dist in [1.6,2.,2.4,2.9]:
				var start:=p-dir*float(dist)
				if not FreeExplorePlacement.unsafe(g.world,start,spec).is_empty():continue
				var n0:Vector3=g.world.normal_at(start.x,start.y)
				if n0.y<.85:continue
				candidates.append({"animal":animal,"point":start,"merit":dir.dot(slope)*2.-absf(g.world.height(p.x,p.y)-g.world.height(start.x,start.y))*.1})
	candidates.sort_custom(func(x,y):return float(x.merit)>float(y.merit))
	var a:DescentTarget
	for rec in candidates.slice(0,40):
		if await attempt_seat(g,panel,rec.point,tire_id,rec.animal,true):a=rec.animal;break
	check(is_instance_valid(a),"actual legal Atlas launch seat with clear ray to intact cow")
	if not is_instance_valid(a):quit(1);return
	var id:=a.target_id;var body_id:=a.get_instance_id();var pre:=a.global_position
	g.power_slider.value=clampf(8.,g.power_slider.min_value,g.power_slider.max_value)
	check(g.tire.freeze and g.tire.linear_velocity.length()<.001 and g.stage_score==0 and not a.broken,"no injected velocity or score; original intact animal")
	if "--weak-wildlife-near-miss-qa" in OS.get_cmdline_user_args():
		# Same legal seat, deliberate aim away via normal control. No credited hit.
		aim(g,g.aim+PI*.5)
		var initial:Vector3=g.tire.global_position;var closest:=INF;var observed_miss:={"contact":false}
		g.tire.body_entered.connect(func(body:Node):if body==a:observed_miss.contact=true)
		press(g,KEY_SPACE);check(g.state=="RUNNING","normal SPACE launch with deliberately unrelated heading")
		for j in 80:
			await physics_frame
			closest=minf(closest,g.tire.global_position.distance_to(a.global_position))
			if g.state!="RUNNING":break
		check(not observed_miss.contact and not g.career_hits.hits.has(id) and not a.broken and not a.knocked_down and a.collision_layer!=0 and not is_instance_valid(a.ragdoll) and not is_instance_valid(a.inert_body),"actual uncredited ordinary wildlife remains intact and collidable")
		print("WEAK_WILDLIFE_NEAR_MISS ",JSON.stringify({"id":id,"origin":vec(initial),"tire_position":vec(g.tire.global_position),"animal_position":vec(a.global_position),"closest_m":closest,"contact":observed_miss.contact,"credited":g.career_hits.hits.has(id),"score":g.stage_score,"layer":a.collision_layer,"mask":a.collision_mask,"broken":a.broken,"knocked_down":a.knocked_down}))
		check(before==(FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"),"ordinary career save unchanged")
		print("WEAK_WILDLIFE_AUDIT ",checks-bad,"/",checks," failures=",bad);quit(int(bad>0));return
	var observed:={"seen":false}
	g.tire.body_entered.connect(func(body:Node):if body==a:observed.seen=true)
	print("WEAK_WILDLIFE_AIM ",JSON.stringify({"id":id,"origin":vec(g.tire.global_position),"animal":vec(pre),"heading_deg":rad_to_deg(g.aim),"power":g.speed,"tire_mass_kg":g.tire.mass,"animal_mass_kg":a.physical_animal_mass()}))
	press(g,KEY_SPACE);check(g.state=="RUNNING","normal SPACE launch")
	var rag_count:=0;var joint_count:=0;var initial_solution:Dictionary={};var grounded:=false;var witness:Dictionary={};var measured_max:=0.;var first_score:=0;var first_hit:Dictionary={};var first_pose:=Vector3.ZERO;var continued_move:=0.;var cleared_startle:=false;var motion_after_startle:=0.;var samples:=0
	for i in 3200:
		await physics_frame
		var evidence:Dictionary=g.tire.wildlife_contact_witness(a)
		if not evidence.is_empty() and float(evidence.get("solver_impulse_ns",0.))>measured_max:
			witness=evidence.duplicate(true);measured_max=float(witness.solver_impulse_ns)
		if first_hit.is_empty() and g.career_hits.hits.has(id):
			first_hit=g.career_hits.hits[id].duplicate(true);first_score=g.stage_score;first_pose=a.global_position
			print("WEAK_WILDLIFE_FIRST ",JSON.stringify({"witness":witness,"score":first_score,"ledger":first_hit,"broken":a.broken,"recovered":a.recovered,"knocked_down":a.knocked_down,"layer":a.collision_layer,"mask":a.collision_mask,"visible":a.visible}))
		if not first_hit.is_empty():
			if active and is_instance_valid(a.ragdoll):
				rag_count=maxi(rag_count,a.ragdoll.bodies.size());joint_count=maxi(joint_count,a.ragdoll.joints.size());grounded=grounded or a.ragdoll.grounded
				if initial_solution.is_empty():initial_solution=g.last_wildlife_momentum.duplicate(true)
			continued_move=maxf(continued_move,a.global_position.distance_to(first_pose))
			if a.startle_time<0.:
				if not cleared_startle:first_pose=a.global_position;cleared_startle=true
				motion_after_startle=maxf(motion_after_startle,a.global_position.distance_to(first_pose))
			samples+=1
		if g.state=="RESULTS":break
	check(observed.seen and not witness.is_empty() and measured_max>0.,"genuine actual tire contact and positive solver-manifold impulse")
	check(not first_hit.is_empty() and first_hit.get("category")=="RESISTED TARGET" and first_score>0 and float(first_hit.get("evidence_ns",0.))>0.,"actual uniquely credited weak resisted contact, not uncredited avoidance")
	if active:
		check(a.broken and a.knocked_down and not a.recovered and a.visible and a.collision_layer==0,"credited weak contact now retains downed visible animal")
		check(rag_count==21 and joint_count==20 and grounded and is_instance_valid(a.inert_body),"actual articulated Jolt ground contact compacts to persistent finite body")
		check(not initial_solution.is_empty() and initial_solution.impulse.length()>0. and initial_solution.momentum_error<.001 and initial_solution.energy_after_j<=initial_solution.energy_before_j and initial_solution.local_impulse_energy_j<=initial_solution.internal_energy_budget_j+.001,"finite positive coupled transfer conserves translational momentum and energy budget")
		print("WEAK_WILDLIFE_PHYSICAL ",JSON.stringify({"solution":initial_solution,"body_count":rag_count,"joint_count":joint_count,"grounded":grounded,"inert_mass":a.inert_body.mass if is_instance_valid(a.inert_body) else -1.,"inert_shapes":a.inert_body.get_child_count() if is_instance_valid(a.inert_body) else 0}))
	else:
		check(a.broken and a.recovered and not a.knocked_down and a.visible and a.collision_layer==0 and a.collision_mask==0 and not is_instance_valid(a.ragdoll) and not is_instance_valid(a.inert_body),"credited visible animal loses all collision with no finite persistent body")
		check(cleared_startle and motion_after_startle>.01,"after avoidance clip the same credited noncollidable animal returns to ordinary moving gait")
	print("WEAK_WILDLIFE_SUMMARY ",JSON.stringify({"id":id,"witness":witness,"score":first_score,"first_hit":first_hit,"max_avoidance_and_motion_m":continued_move,"post_startle_gait_m":motion_after_startle,"samples":samples,"same_source":a.get_instance_id()==body_id,"collision_layer":a.collision_layer,"collision_mask":a.collision_mask,"ragdoll":is_instance_valid(a.ragdoll),"finite_body":is_instance_valid(a.inert_body),"state":g.state}))
	if g.state!="RESULTS":check(false,"actual natural result required before second same-world launch");quit(1);return
	var persistent_id:=a.inert_body.get_instance_id() if active and is_instance_valid(a.inert_body) else 0
	press(g,KEY_SPACE);await frames(3)
	check(g.state=="READY" and a.get_instance_id()==body_id and a.visible and a.broken and a.collision_layer==0,"normal Continue preserves exact same visible retired source proxy")
	var retry:Array[Dictionary]=[]
	if active:check(is_instance_valid(a.inert_body) and a.inert_body.get_instance_id()==persistent_id,"same finite body survives normal Continue")
	var center:=a.inert_body.global_position if active and is_instance_valid(a.inert_body) else a.to_global(a.animal_proxy_center())
	var cp:=Vector2(center.x,center.z)
	for j in 16:
		var dir:=Vector2.from_angle(float(j)*TAU/16.)
		for dist in [1.6,2.,2.4,2.9]:
			var q:=cp-dir*float(dist)
			if not FreeExplorePlacement.unsafe(g.world,q,spec).is_empty():continue
			var n:Vector3=g.world.normal_at(q.x,q.y)
			if n.y<.85:continue
			retry.append({"point":q,"merit":dir.dot(Vector2(n.x,n.z))-absf(g.world.height(q.x,q.y)-g.world.height(cp.x,cp.y))*.1})
	retry.sort_custom(func(x,y):return float(x.merit)>float(y.merit))
	var placed:=false
	for rec in retry.slice(0,40):
		if await attempt_seat(g,panel,rec.point,tire_id,a,false):placed=true;break
	check(placed,"second actual legal Atlas placement verifies expected persistent collider or legacy clear ray")
	if not placed:quit(1);return
	var second_contact:={"seen":false}
	var actual_second_body:=a.inert_body if active else null
	var second_origin:Vector3=actual_second_body.global_position if is_instance_valid(actual_second_body) else Vector3.ZERO
	var second_manifold:Dictionary={};var second_movement:=0.;var second_peak:=0.;var second_count:=0;var second_before:=Vector3.ZERO;var second_after:=Vector3.ZERO
	g.tire.body_entered.connect(func(body:Node):if body==a or (active and body==a.inert_body):second_contact.seen=true)
	g.power_slider.value=clampf(8.,g.power_slider.min_value,g.power_slider.max_value)
	press(g,KEY_SPACE)
	var inside:=false;var nearest:=INF;var inside_position:=Vector3.ZERO;var animal_position:=Vector3.ZERO
	var half:Vector3=DescentTarget.ANIMAL_SIZES[a.kind-3]*.5
	for i in 360:
		await physics_frame
		if active and is_instance_valid(actual_second_body):
			var direct_state:=PhysicsServer3D.body_get_direct_state(g.tire.get_rid())
			if direct_state!=null:
				for j in direct_state.get_contact_count():
					if direct_state.get_contact_collider_object(j)!=actual_second_body:continue
					var impulse:=direct_state.get_contact_impulse(j);var normal:=direct_state.get_contact_local_normal(j).normalized()
					if absf(impulse.dot(normal))>float(second_manifold.get("normal_ns",0.)):
						second_manifold={"normal_ns":absf(impulse.dot(normal)),"impulse":vec(impulse),"normal":vec(normal),"point":vec(direct_state.get_contact_local_position(j)),"frame":Engine.get_physics_frames()}
			second_movement=maxf(second_movement,actual_second_body.global_position.distance_to(second_origin))
			second_peak=maxf(second_peak,actual_second_body.linear_velocity.length())
			if not second_contact.seen:second_before=g.tire.linear_velocity
			else:
				if second_count==0:second_after=g.tire.linear_velocity;inside_position=g.tire.global_position;animal_position=actual_second_body.global_position
				second_count+=1
		var local:=a.to_local(g.tire.global_position)-a.animal_proxy_center()
		nearest=minf(nearest,local.length())
		if not active and absf(local.x)<=half.x and absf(local.y)<=half.y and absf(local.z)<=half.z:
			inside=true;inside_position=g.tire.global_position;animal_position=a.global_position;break
		if active and second_count>=24:break
		if g.state!="RUNNING":break
	if active:check(second_contact.seen and not g.career_hits.hits.has(id) and g.stage_score==0,"second actual tire collision with same persistent animal and no duplicate score")
	if active:check(second_count>0 and second_peak>0.001 and second_before.distance_to(second_after)>2.0 and float(second_manifold.get("normal_ns",0.))>0.,"same finite body receives actual motion following second contact")
	else:check(inside and not second_contact.seen and not g.career_hits.hits.has(id),"second real moving tire center enters former animal proxy volume with no physical contact or duplicate credit")
	print("WEAK_WILDLIFE_SECOND ",JSON.stringify({"id":id,"inside_old_proxy":inside,"nearest_center_m":nearest,"tire_position":vec(inside_position),"animal_position":vec(animal_position),"same_target":a.get_instance_id()==body_id,"contact":second_contact.seen,"duplicate":g.career_hits.hits.has(id),"score":g.stage_score,"collision_layer":a.collision_layer,"collision_mask":a.collision_mask,"physical_body_movement_m":second_movement,"physical_body_peak_mps":second_peak,"second_pre_mps":vec(second_before),"second_post_mps":vec(second_after),"sample_count":second_count,"actual_manifold":second_manifold}))
	check(before==(FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"),"ordinary career save unchanged")
	print("WEAK_WILDLIFE_AUDIT ",checks-bad,"/",checks," failures=",bad);quit(int(bad>0))
