extends SceneTree
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(v:bool,s:String)->void:
	checks+=1;bad+=int(not v);print("PASS " if v else "FAIL ",s)
func frames(n:int)->void:
	for i in n:await physics_frame
func press(g:Node3D,key:Key)->void:
	var e:=InputEventKey.new();e.keycode=key;e.pressed=true;g._unhandled_input(e)
func centroid(a:DescentTarget)->Vector3:
	if is_instance_valid(a.ragdoll):
		var p:=Vector3.ZERO;var m:=0.
		for b:RigidBody3D in a.ragdoll.bodies.values():p+=b.global_position*b.mass;m+=b.mass
		return p/maxf(m,0.001)
	return a.inert_body.global_position if is_instance_valid(a.inert_body) else a.global_position
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func aim(g:Node3D,yaw:float)->void:
	g.aim_slider.value=fposmod(rad_to_deg(yaw)+90.,360.) if g._radial_launch() else wrapf(rad_to_deg(yaw),-180.,180.)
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
	var spec:=CareerTireArt.lookup("heavy_truck")
	var opts:Array[Dictionary]=[]
	var kind:=3 if "--cow" in OS.get_cmdline_user_args() else 6
	for a:DescentTarget in g.world.wildlife:
		if a.kind!=kind:continue
		var p:=Vector2(a.global_position.x,a.global_position.z)
		var n:Vector3=g.world.normal_at(p.x,p.y);var slope:=Vector2(n.x,n.z)
		print("ACTUAL ANIMAL AVAILABLE ",a.target_id," pos ",a.global_position," normal ",n)
		for j in 16:
			var yaw:=float(j)*TAU/16.;var dir:=Vector2(cos(yaw),sin(yaw))
			for dist in [2.4,2.9,3.4]:
				var start:=p-dir*float(dist)
				if not FreeExplorePlacement.unsafe(g.world,start,spec).is_empty():continue
				var n0:Vector3=g.world.normal_at(start.x,start.y)
				if n0.y<.85:continue
				var merit:=dir.dot(slope)*2.-absf(g.world.height(p.x,p.y)-g.world.height(start.x,start.y))*.1
				opts.append({"animal":a,"point":start,"yaw":yaw,"merit":merit})
	opts.sort_custom(func(a,b):return float(a.merit)>float(b.merit))
	var a:DescentTarget
	for o in opts.slice(0,40):
		if not panel.visible:panel.open()
		panel.tire_picker.select(CareerProgress.TIRE_IDS.find("heavy_truck"))
		panel.map.selected=o.point;panel._picked(o.point)
		if panel.confirm_button.disabled:continue
		panel.confirm_button.pressed.emit()
		for i in 140:
			await physics_frame
			if not panel.busy:break
		if panel.visible or g.career.selected_id!="heavy_truck":continue
		var animal:DescentTarget=o.animal
		var center:=animal.to_global(animal.animal_proxy_center())
		var off:Vector3=center-g.tire.global_position;aim(g,atan2(off.z,off.x))
		await frames(2)
		var ray:=PhysicsRayQueryParameters3D.create(g.tire.global_position,center,1|2);ray.exclude=[g.tire.get_rid()]
		var hit:Dictionary=g.world.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.get("collider")==animal and absf(FreeExplorePlacement.ground(g.world,o.point)-animal.global_position.y)<1.6:a=animal;break
		print("REJECT ",animal.target_id," ",str(hit.get("collider"))," ",str(g.tire.global_position))
	check(a!=null,"actual legal Atlas launch seat with clear ray to animal")
	if a==null:quit(1);return
	g.power_slider.value=clampf(10.,g.power_slider.min_value,g.power_slider.max_value)
	var pre:=a.global_position
	var before_id:=a.get_instance_id();var id:=a.target_id
	check(g.tire.freeze and g.tire.linear_velocity.length()<.001 and g.stage_score==0,"no injected velocity or score")
	print("ACTUAL_WILDLIFE_AIM ",JSON.stringify({"id":id,"kind":a.kind,"origin":vec(g.tire.global_position),"animal":vec(pre),"heading_deg":rad_to_deg(g.aim),"power":g.speed,"tire_mass_kg":g.tire.mass,"animal_mass_kg":a.physical_animal_mass()}))
	press(g,KEY_SPACE)
	check(g.state=="RUNNING","normal SPACE launch")
	var witness:Dictionary={};var initial_com:=Vector3.ZERO;var initial_root:=Vector3.ZERO;var max_com:=0.;var max_root:=0.;var max_projection:=0.;var bodies:=0;var joints:=0;var comp_id:=0;var saw_ground:=false;var camera:=Vector3.ZERO;var max_cam:=0.;var ticks_after:=0
	for i in 2400:
		await physics_frame
		if witness.is_empty() and not g.last_wildlife_momentum.is_empty() and g.last_wildlife_momentum.target==id:
			witness=g.last_wildlife_momentum.duplicate(true);initial_com=centroid(a);initial_root=a.ragdoll.center_world() if is_instance_valid(a.ragdoll) else a.global_position;camera=g.camera.global_position
			if is_instance_valid(a.ragdoll):bodies=a.ragdoll.bodies.size();joints=a.ragdoll.joints.size()
			print("ACTUAL_WILDLIFE_INITIAL ",JSON.stringify({"witness":witness,"com":vec(initial_com),"root":vec(initial_root),"aggregate_actual":vec(a.ragdoll.aggregate_momentum()) if is_instance_valid(a.ragdoll) else [],"ragdoll":is_instance_valid(a.ragdoll),"bodies":bodies,"joints":joints}))
		if not witness.is_empty():
			ticks_after+=1
			var com:=centroid(a);var rt:=a.ragdoll.center_world() if is_instance_valid(a.ragdoll) else a.global_position
			max_com=maxf(max_com,Vector2(com.x-initial_com.x,com.z-initial_com.z).length());max_root=maxf(max_root,Vector2(rt.x-initial_root.x,rt.z-initial_root.z).length());max_projection=maxf(max_projection,(com-initial_com).dot(Vector3(witness.impulse).normalized()))
			max_cam=maxf(max_cam,g.camera.global_position.distance_to(camera))
			if is_instance_valid(a.ragdoll):saw_ground=saw_ground or a.ragdoll.grounded
			if ticks_after%60==0 or ticks_after==1:print("ACTUAL_WILDLIFE_TRACE ",JSON.stringify({"ticks":ticks_after,"time":g.time,"com":vec(com),"root":vec(rt),"tire":vec(g.tire.global_position),"ragdoll":is_instance_valid(a.ragdoll),"grounded":saw_ground,"inert":is_instance_valid(a.inert_body),"camera":vec(g.camera.global_position),"orbit":g.wildlife_orbit.active}))
			if is_instance_valid(a.inert_body):
				comp_id=a.inert_body.get_instance_id()
				if g.state=="RESULTS" or ticks_after>1100:break
		if g.state=="RESULTS":break
	check(not witness.is_empty(),"actual released tire physically contacts targeted animal")
	check(bodies>=8 and joints>=7 and witness.get("contact_evidence")=="solver_manifold" and witness.get("solver_impulse_ns",0.)>0.,"genuine solver manifold and articulated skeleton")
	check(max_com>.15 and max_projection>.1,"actual mass-weighted body centroid moves along hit, not in-place fall")
	check(comp_id>0 and a.broken and a.knocked_down and not a.recovered and a.visible,"actual persistent compound remains down after articulated contact")
	print("ACTUAL_WILDLIFE_SUMMARY ",JSON.stringify({"id":id,"animal_root_m":max_root,"mass_centroid_horizontal_m":max_com,"projected_displacement_m":max_projection,"max_camera_displacement_m":max_cam,"physical_ground_contact":saw_ground,"body_id":comp_id,"physical_shapes":a.inert_body.get_child_count() if is_instance_valid(a.inert_body) else 0,"scored":g.stage_score,"state":g.state,"inert":is_instance_valid(a.inert_body),"same_target":a.get_instance_id()==before_id}))
	if g.state=="RESULTS":
		press(g,KEY_SPACE);await frames(3)
		check(g.state=="READY" and is_instance_valid(a.inert_body) and a.inert_body.get_instance_id()==comp_id and a.get_instance_id()==before_id,"ordinary continue keeps same downed body and source identity")
	check(before==(FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"),"ordinary career save unchanged")
	print("WILDLIFE_ACTUAL_AUDIT ",checks-bad,"/",checks," failures=",bad);quit(int(bad>0))
