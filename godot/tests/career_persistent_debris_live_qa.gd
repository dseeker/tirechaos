extends SceneTree
const PersistentDebris=preload("res://scripts/career_persistent_debris.gd")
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
func wait_stage(stage:int)->Node3D:
	for i in 2000:
		await process_frame
		if is_instance_valid(current_scene) and current_scene.has_method("explore_stage_index") and current_scene.explore_stage_index()==stage and is_instance_valid(current_scene.get("exploration_panel")) and current_scene.state=="READY":return current_scene
	return null
func run()->void:
	var before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	change_scene_to_file("res://scenes/tire_lab.tscn");await scene_changed;await frames(2)
	var nav:=root.get_node("ModeNavigation");nav.open_modes();await process_frame
	# Public hub route with stage-selection metadata to avoid retaining two
	# very large terrain resources in this constrained local verifier.
	set_meta(FreeExplorePlacement.STAGE_META,1)
	nav.hub.cards[11].pressed.emit();var g:=await wait_stage(1)
	check(g!=null,"actual public Free Exploration Highland map via normal hub route")
	if g==null:quit(1);return
	var panel:FreeExplorePanel=g.exploration_panel
	var spec:=CareerTireArt.lookup("heavy_truck")
	var opts:Array[Dictionary]=[]
	for a:DescentTarget in g.world.targets.get_children():
		if a.kind!=0 or not a.prop_catalog_id.is_empty() or a.career_light_mass>0.:continue
		var p:=Vector2(a.global_position.x,a.global_position.z)
		var n:Vector3=g.world.normal_at(p.x,p.y);var slope:=Vector2(n.x,n.z)
		print("ACTUAL CRATE AVAILABLE ",a.target_id," pos ",a.global_position," normal ",n)
		for j in 16:
			var yaw:=float(j)*TAU/16.;var dir:=Vector2(cos(yaw),sin(yaw))
			for dist in [2.4,2.9,3.4]:
				var start:=p-dir*float(dist)
				if not FreeExplorePlacement.unsafe(g.world,start,spec).is_empty():continue
				var n0:Vector3=g.world.normal_at(start.x,start.y)
				if n0.y<.85:continue
				var merit:=dir.dot(slope)*2.-absf(g.world.height(p.x,p.y)-g.world.height(start.x,start.y))*.1
				opts.append({"target":a,"point":start,"yaw":yaw,"merit":merit})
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
		var target:DescentTarget=o.target
		var center:=target.global_position
		var off:Vector3=center-g.tire.global_position;aim(g,atan2(off.z,off.x))
		await frames(2)
		var ray:=PhysicsRayQueryParameters3D.create(g.tire.global_position,center,1|2);ray.exclude=[g.tire.get_rid()]
		var hit:Dictionary=g.world.get_world_3d().direct_space_state.intersect_ray(ray)
		if (hit.get("collider")==target or hit.get("collider")==target.moving_body) and absf(FreeExplorePlacement.ground(g.world,o.point)-target.global_position.y)<1.6:a=target;break
		print("REJECT ",target.target_id," ",str(hit.get("collider"))," ",str(g.tire.global_position))
	check(a!=null,"actual legal Atlas launch seat with clear ray to crate")
	if a==null:quit(1);return
	g.power_slider.value=clampf(10.,g.power_slider.min_value,g.power_slider.max_value)
	var pre:=a.global_position;var id:=a.target_id;var orig_id:=a.get_instance_id()
	var contact:={"seen":false,"at":{}}
	g.tire.body_entered.connect(func(b:Node):
		if b==a or b==a.moving_body:
			contact.seen=true
			contact.at={"frame":Engine.get_physics_frames(),"tire_pos":str(g.tire.global_position),"current_v":str(g.tire.linear_velocity),"cached_previous_v":str(g.tire.snow_previous_velocity),"game_pre_dir":str(g.pre_contact_dir),"game_pre_speed":g.pre_contact_speed}
			print("ACTUAL_CRATE_BODY_ENTERED ",JSON.stringify(contact.at))
	)
	check(g.tire.freeze and g.tire.linear_velocity.length()<.001 and g.stage_score==0,"no injected velocity or score")
	print("ACTUAL_CRATE_AIM ",JSON.stringify({"id":id,"origin":str(g.tire.global_position),"crate":str(pre),"heading_deg":rad_to_deg(g.aim),"power":g.speed,"tire_mass_kg":g.tire.mass,"moving":is_instance_valid(a.moving_body)}))
	press(g,KEY_SPACE);check(g.state=="RUNNING","normal SPACE launch")
	var fragments:Dictionary={};var initial:Dictionary={};var max_disp:=0.;var max_speed:=0.;var witness:Dictionary={};var frozen_result:=0;var ticks_after:=0;var first_score:=0;var first_hits:=0;var measured:Dictionary={};var history:Array[Dictionary]=[]
	for i in 3000:
		await physics_frame
		if not a.broken or fragments.is_empty():
			history.append({"frame":Engine.get_physics_frames(),"v":str(g.tire.linear_velocity),"pos":str(g.tire.global_position),"cached":str(g.tire.snow_previous_velocity),"game_pre_dir":str(g.pre_contact_dir),"game_pre_speed":g.pre_contact_speed})
			if history.size()>10:history.pop_front()
		for man in g.tire.surface_manifolds:
			if man.collider==a and man.impulse>0.:
				measured=man.duplicate();measured.erase("collider")
				print("ACTUAL_CRATE_MANIFOLD ",JSON.stringify(measured))
		if a.broken and fragments.is_empty():
			print("ACTUAL_CRATE_PREVIOUS_TICKS ",JSON.stringify(history))
			witness=g.last_career_prop_impact.duplicate(true);first_score=g.stage_score;first_hits=g.career_hits.hits.size()
			for b:RigidBody3D in g.world.debris.get_children():
				if b.global_position.distance_to(pre)<3.:
					fragments[b.get_instance_id()]=b;initial[b.get_instance_id()]=b.global_position
			print("ACTUAL_CRATE_SPLIT ",JSON.stringify({"contact":contact.seen,"pieces":fragments.size(),"witness":witness,"first_score":first_score,"first_hits":first_hits}))
		if not fragments.is_empty():
			ticks_after+=1
			for nid in fragments:
				var p:RigidBody3D=fragments[nid]
				if not is_instance_valid(p):continue
				max_disp=maxf(max_disp,p.global_position.distance_to(initial[nid]));max_speed=maxf(max_speed,p.linear_velocity.length())
		if g.state=="RESULTS":break
	check(a.broken and contact.seen and not fragments.is_empty(),"actual crate collision fractures and releases physical pieces")
	check(max_disp>.2 and max_speed>.2,"actual debris displaced by genuine contact")
	if g.state=="RESULTS":
		for b:RigidBody3D in fragments.values():
			if is_instance_valid(b) and b.freeze:frozen_result+=1
		press(g,KEY_SPACE);await frames(3)
		check(g.state=="READY" and a.get_instance_id()==orig_id and a.broken and a.collision_layer==0,"ordinary continue keeps original retired crate")
		var same:=0;var frozen_ready:=0
		for nid in fragments:
			var b:RigidBody3D=fragments[nid]
			if is_instance_valid(b) and b.get_instance_id()==nid:same+=1;frozen_ready+=int(b.freeze)
		print("ACTUAL_CRATE_PERSISTENCE ",JSON.stringify({"pieces":fragments.size(),"same":same,"frozen_result":frozen_result,"frozen_ready":frozen_ready,"id":id}))
		check(same==fragments.size(),"actual persistent debris body identities")
		var ready_guard:=true
		for retained:RigidBody3D in fragments.values():
			ready_guard=ready_guard and PersistentDebris.ready_unfreeze_allowed(retained)!=PersistentDebris.enabled()
		check(ready_guard,"ordinary-career READY unfreeze gate assessed against actual retained solver body IDs (exploration Continue route, not career UI)")
		check(first_score==205 and first_hits==1 and fragments.size()==8,"first original score, hit and released pieces exact")
		if "--persistent-debris-park-route" in OS.get_cmdline_user_args():
			var held:Dictionary={}
			for nid in fragments:
				var body:RigidBody3D=fragments[nid]
				held[nid]={"pose":body.global_transform,"saved":body.get_meta(PersistentDebris.STATE_KEY,{})}
			var bound:=FreeExplorePlacement.bounds(g.world)
			var far:=false
			for xf in [.85,.20,.75,.30,.55]:
				for zf in [.2,.7,.5,.9,.1]:
					var q:=bound.position+bound.size*Vector2(xf,zf)
					if q.distance_to(Vector2(pre.x,pre.z))<700. or not FreeExplorePlacement.unsafe(g.world,q,spec).is_empty():continue
					if not panel.visible:panel.open()
					panel.tire_picker.select(CareerProgress.TIRE_IDS.find("heavy_truck"));panel.map.selected=q;panel._picked(q)
					if panel.confirm_button.disabled:continue
					panel.confirm_button.pressed.emit()
					for i in 140:
						await physics_frame
						if not panel.busy:break
					if panel.visible:continue
					if not PersistentDebris.terrain_resident(g.world,pre):far=true;break
				if far:break
			check(far,"actual legal remote Atlas placement retires original physics tile")
			if not far:quit(1);return
			var n:Vector3=g.world.normal_at(g.tire.global_position.x,g.tire.global_position.z)
			aim(g,atan2(n.z,n.x));g.power_slider.value=g.power_slider.min_value
			press(g,KEY_SPACE);await frames(14)
			check(g.state=="RUNNING","actual ordinary release at remotely resident terrain")
			var safe:=true
			for nid in fragments:
				var body:RigidBody3D=fragments[nid]
				safe=safe and is_instance_valid(body) and body.freeze and body.global_transform.is_equal_approx(held[nid].pose) and not PersistentDebris.terrain_resident(g.world,body.global_position)
				if PersistentDebris.enabled():safe=safe and body.get_meta(PersistentDebris.STATE_KEY)==held[nid].saved
			check(safe,"all old physical fragment identities/motion parked unchanged over nonresident original terrain throughout live remote launch")
			print("PERSISTENT_DEBRIS_REMOTE ",JSON.stringify({"distance_m":g.tire.global_position.distance_to(pre),"body_count":fragments.size(),"all_parked":safe,"state":g.state,"first_score":first_score,"first_hits":first_hits}))
			print("CRATE_PARK_ROUTE_AUDIT ",checks-bad,"/",checks," failures=",bad);quit(int(bad>0));return
		# Second legal Atlas placement near persistent actual debris; use
		# the same heavy truck and actual course body, never moving either.
		var retry_options:Array[Dictionary]=[]
		for b:RigidBody3D in fragments.values():
			if not is_instance_valid(b):continue
			var bp:=Vector2(b.global_position.x,b.global_position.z)
			if absf(b.global_position.y-FreeExplorePlacement.ground(g.world,bp))>1.0:continue
			for i in 16:
				var yaw:=float(i)*TAU/16.;var dir:=Vector2(cos(yaw),sin(yaw))
				for dist in [1.9,2.4,2.9]:
					var q:=bp-dir*float(dist)
					if not FreeExplorePlacement.unsafe(g.world,q,spec).is_empty():continue
					var slope:Vector3=g.world.normal_at(q.x,q.y)
					retry_options.append({"body":b,"q":q,"merit":dir.dot(Vector2(slope.x,slope.z))})
		retry_options.sort_custom(func(x,y):return float(x.merit)>float(y.merit))
		var second:RigidBody3D
		for option in retry_options.slice(0,40):
			if not panel.visible:panel.open()
			panel.tire_picker.select(CareerProgress.TIRE_IDS.find("heavy_truck"))
			panel.map.selected=option.q;panel._picked(option.q)
			if panel.confirm_button.disabled:continue
			panel.confirm_button.pressed.emit()
			for i in 140:
				await physics_frame
				if not panel.busy:break
			if panel.visible:continue
			var b:RigidBody3D=option.body
			var off:Vector3=b.global_position-g.tire.global_position;aim(g,atan2(off.z,off.x))
			await frames(2)
			var ray:=PhysicsRayQueryParameters3D.create(g.tire.global_position,b.global_position,1|2|8);ray.exclude=[g.tire.get_rid()]
			var hit:Dictionary=g.world.get_world_3d().direct_space_state.intersect_ray(ray)
			if hit.get("collider")==b:second=b;break
		check(is_instance_valid(second),"second legal map launch has clear physical ray to same persistent fragment")
		if is_instance_valid(second):
			var prior:=second.global_transform;var second_id:=second.get_instance_id();var second_before:=second.freeze
			var saved:Dictionary=second.get_meta(PersistentDebris.STATE_KEY,{})
			var active:=PersistentDebris.enabled()
			print("PERSISTENT_DEBRIS_SAVED ",JSON.stringify({"active":active,"id":second_id,"pose":str(prior),"saved":saved}))
			if active:check(saved.get("parked",false) and saved.pose.is_equal_approx(prior) and second.freeze and second.mass==.75,"actual result retains exact finite fragment pose and saved solver motion")
			var contact2:={"seen":false}
			g.tire.body_entered.connect(func(b:Node):if b==second:contact2.seen=true)
			g.power_slider.value=clampf(8.,g.power_slider.min_value,g.power_slider.max_value)
			press(g,KEY_SPACE)
			var displacement:=0.;var nearby:=false;var frozen_running:=true;var speed_after_contact:=0.;var max_after_contact_displacement:=0.;var contact_position:=Vector3.ZERO
			for frame in 400:
				await physics_frame
				if g.state!="RUNNING":break
				nearby=nearby or g.tire.global_position.distance_to(second.global_position)<3.
				displacement=maxf(displacement,second.global_position.distance_to(prior.origin))
				frozen_running=frozen_running and second.freeze
				if contact2.seen:
					contact_position=second.global_position
					for i in 30:
						await physics_frame
						speed_after_contact=maxf(speed_after_contact,second.linear_velocity.length())
						max_after_contact_displacement=maxf(max_after_contact_displacement,second.global_position.distance_to(contact_position))
					displacement=maxf(displacement,second.global_position.distance_to(prior.origin));break
			check(nearby and contact2.seen and second.get_instance_id()==second_id,"subsequent actual running tire physically contacts same persistent fragment")
			if active:
				check(not frozen_running and not second.freeze and speed_after_contact>.03 and max_after_contact_displacement>.01,"same finite fragment physically responds after actual secondary solver contact")
				check(second.mass==.75 and second.collision_layer==8 and a.broken and a.collision_layer==0 and g.stage_score==0,"mass/layers, retired source and no duplicate score preserved")
			else:check(frozen_running and second.global_transform.is_equal_approx(prior) and displacement==0.,"explicit/default legacy retained frozen obstacle")
			print("ACTUAL_CRATE_SECOND_CONTACT ",JSON.stringify({"id":second_id,"contact":contact2.seen,"nearby":nearby,"frozen_ready":second_before,"frozen_running":frozen_running,"displacement_m":displacement,"after_contact_displacement_m":max_after_contact_displacement,"after_contact_peak_speed_mps":speed_after_contact,"same_pose":second.global_transform.is_equal_approx(prior),"mass_kg":second.mass,"coll_layer":second.collision_layer,"score":g.stage_score}))

			if active and g.state=="RUNNING":
				var before_pause_pose:=second.global_transform;var before_pause_v:=second.linear_velocity;var before_pause_spin:=second.angular_velocity;var before_pause_sleep:=second.sleeping
				press(g,KEY_P);await frames(14)
				var paused_motion:Dictionary=second.get_meta(PersistentDebris.STATE_KEY,{})
				check(g.paused and second.freeze and second.global_transform.is_equal_approx(before_pause_pose) and paused_motion.velocity==before_pause_v and paused_motion.spin==before_pause_spin and paused_motion.sleeping==before_pause_sleep,"actual pause preserves same active fragment exact real solver motion")
				press(g,KEY_P)
				check(not g.paused and not second.freeze and second.global_transform.is_equal_approx(before_pause_pose) and second.linear_velocity==before_pause_v and second.angular_velocity==before_pause_spin and second.sleeping==before_pause_sleep,"actual resume preserves pose/motion/sleep with no impulse")

	print("ACTUAL_CRATE_SUMMARY ",JSON.stringify({"max_fragment_displacement_m":max_disp,"max_fragment_speed_mps":max_speed,"id":id,"pieces":fragments.size(),"state":g.state,"broken":a.broken,"contact":contact.seen}))
	check(before==(FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"),"ordinary career save unchanged")
	print("CRATE_ACTUAL_AUDIT ",checks-bad,"/",checks," failures=",bad);quit(int(bad>0))
