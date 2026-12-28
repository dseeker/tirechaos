extends SceneTree
## Public Free Exploration mode -> Atlas ground validation -> launch button.
## Aim at an existing authored ordinary drum; no injected tire/body motion,
## target creation, contact, score, or career unlock.
const Prop=preload("res://scripts/career_movable_prop.gd")
var checks:=0
var fails:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:fails+=1
	print(("PASS " if ok else "FAIL ")+label)
func frames(n:int)->void:
	for i in n:await physics_frame
func wait_ready(stage:int=0)->Node3D:
	for i in 500:
		await process_frame
		var g:=current_scene
		if is_instance_valid(g) and g.has_method("explore_stage_index") and is_instance_valid(g.get("world")) and g.get("state")=="READY" and g.explore_stage_index()==stage and is_instance_valid(g.get("exploration_panel")):return g
	return null
func choose(g:Node3D,spec:Dictionary)->Array[Dictionary]:
	var ans:Array[Dictionary]=[]
	var targets:int=0
	for target in g.world.targets.get_children():
		if not target is DescentTarget or target.kind!=1 or not target.prop_catalog_id.is_empty() or not is_instance_valid(target.moving_body) or target.broken:continue
		targets+=1
		var body:CareerMovableProp=target.moving_body
		var at:=body.global_position
		var n:Vector3=g.world.normal_at(at.x,at.z)
		if n.y<.83:continue
		for theta in [0.,15.,-15.,30.,-30.,45.,-45.,60.,-60.,90.,-90.,120.,-120.,150.,-150.,180.]:
			var h:=deg_to_rad(theta);var direction:=Vector3(cos(h),0,sin(h))
			for distance in [2.4,3.2,4.0]:
				var start:Vector3=at-direction*float(distance)
				var point:=Vector2(start.x,start.z)
				if not FreeExplorePlacement.unsafe(g.world,point,spec).is_empty():continue
				start.y=FreeExplorePlacement.seat_y(g.world,point,spec,h)
				var ray:=PhysicsRayQueryParameters3D.create(start,at,1|2);ray.exclude=[g.tire.get_rid()]
				var hit:Dictionary=g.world.get_world_3d().direct_space_state.intersect_ray(ray)
				if hit.get("collider")!=body:continue
				var score:float=direction.dot(Vector3(n.x,0,n.z))*2.0-float(distance)*.02
				ans.append({"target":target,"point":point,"heading":theta,"merit":score})
	print("ACTUAL EXISTING ORDINARY DRUMS ",targets," viable ray approaches ",ans.size())
	ans.sort_custom(func(a,b):return float(a.merit)>float(b.merit))
	return ans
func run()->void:
	var active:=Prop.plastic_enabled()
	var before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	change_scene_to_file("res://scenes/tire_lab.tscn");await scene_changed;await frames(2)
	var nav:=root.get_node("ModeNavigation");nav.open_modes();await process_frame
	check(nav.hub.cards.size()==12 and nav.hub.cards[11].visible,"actual public Free Exploration card")
	nav.hub.cards[11].pressed.emit()
	var g:=await wait_ready()
	check(g!=null,"actual public Free Exploration stage READY")
	if g==null:quit(1);return
	var stage:=0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--plastic-live-stage="):stage=clampi(arg.trim_prefix("--plastic-live-stage=").to_int(),0,3)
	if stage!=0:
		var picker:FreeExplorePanel=g.exploration_panel
		picker.stage_picker.select(stage);picker.stage_picker.item_selected.emit(stage);picker.stage_button.pressed.emit()
		g=await wait_ready(stage)
		check(g!=null,"actual Atlas stage chooser loads requested stage")
		if g==null:quit(1);return
	await frames(3)
	check(g.career.exploring() and g.career.read_only and g.state=="READY","public isolated read-only profile")
	var ordinary:=0;var moving:=0;var crates:=0;var catalog:=0
	for target in g.world.targets.get_children():
		if not target is DescentTarget:continue
		if target.kind==1 and target.prop_catalog_id.is_empty():
			ordinary+=1
			if is_instance_valid(target.moving_body):moving+=1
		if target.kind==0 and is_instance_valid(target.moving_body):crates+=1
		if not target.prop_catalog_id.is_empty() and is_instance_valid(target.moving_body):catalog+=1
	print("ACTUAL STAGE TARGET BACKENDS ",JSON.stringify({"ordinary_barrels":ordinary,"moving_barrels":moving,"moving_crates":crates,"moving_catalog":catalog}))
	check(ordinary>0 and moving==(ordinary if active or Prop.enabled() else 0) and catalog==0 and (Prop.enabled() or crates==0),"actual stage target selection changes ordinary drums only")
	if not active:
		check(before==(FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"),"normal career save unchanged")
		print("PLASTIC_BARREL_LIVE_QA ",checks-fails,"/",checks," failures=",fails);quit(0 if fails==0 else 1);return
	var spec:=CareerTireArt.lookup("heavy_truck")
	var options:=choose(g,spec)
	check(not options.is_empty(),"existing authored movable barrel and real unobstructed approach")
	if options.is_empty():quit(1);return
	var panel:FreeExplorePanel=g.exploration_panel
	var chosen:Dictionary={}
	for option in options.slice(0,12):
		if not panel.visible:panel.open()
		panel.tire_picker.select(CareerProgress.TIRE_IDS.find("heavy_truck"))
		panel.map.selected=option.point;panel._picked(option.point)
		if panel.confirm_button.disabled:continue
		panel.confirm_button.pressed.emit()
		for i in 60:
			await physics_frame
			if not panel.busy:break
		if not panel.visible and g.career.selected_id=="heavy_truck":chosen=option;break
	check(not chosen.is_empty(),"actual Atlas ground confirmation selects heavy tire and terrain-seated launch")
	if chosen.is_empty():quit(1);return
	var target:DescentTarget=chosen.target;var body:CareerMovableProp=target.moving_body
	var old:=body.global_position;var id:=target.target_id
	var heading:=float(chosen.heading)
	if g._radial_launch():heading=fposmod(heading+90.,360.)
	g.aim_slider.value=heading;g.power_slider.value=10.
	check(g.stage_score==0 and g.career_hits.hits.is_empty() and g.tire.freeze and g.tire.linear_velocity.length()<.001,"no injected score or tire velocity before actual launch")
	var contacts:Array[Dictionary]=[]
	body.solver_contact.connect(func(data:Dictionary):contacts.append(data.duplicate()))
	g.launch_button.pressed.emit()
	check(g.state=="RUNNING" and not g.tire.freeze,"real launch button begins solver simulation")
	print("ACTUAL LAUNCH site=",id," origin=",g.tire.global_position," heading=",heading," intended_target=",old," speed=",g.tire.linear_velocity.length())
	for i in 300:
		await physics_frame
		if not contacts.is_empty() and g.career_hits.hits.has(id):break
	check(not contacts.is_empty() and g.career_hits.hits.has(id),"actual solver-contact callback awards existing unique target hit")
	if not contacts.is_empty():
		var d:=contacts[0]
		print("ACTUAL PLASTIC LIVE ",JSON.stringify({"target":id,"impulse":d.impulse_ns,"normal_impulse":d.get("plastic_normal_impulse_ns",0.),"normal_energy_estimate":d.get("plastic_normal_energy_estimate_j",0.),"depth":d.get("dent_depth_m",0.),"revision":body.plastic_revision,"bands":body.plastic_clipped_bands,"score":g.stage_score,"hit_ids":g.career_hits.hits.size(),"position":str(body.global_position),"start":str(old),"retired":body.retired,"target_broken":target.broken,"body_velocity":str(body.linear_velocity)}))
		check(d.evidence_type=="solver_manifold" and body.plastic_revision>0 and body.plastic_state_preserved and not body.retired and not target.broken and body.global_position.distance_to(old)>.001 and g.stage_score>0,"actual integrated dent proxy, barrel displacement and score, no shattering")
	check(before==(FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"),"no ordinary career save changed")
	print("PLASTIC_BARREL_LIVE_QA ",checks-fails,"/",checks," failures=",fails)
	quit(0 if fails==0 else 1)
