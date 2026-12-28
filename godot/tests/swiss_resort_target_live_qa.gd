extends SceneTree
## Actual Free Exploration mode -> Swiss stage chooser -> legal Atlas
## placement -> actual keyboard aim and launch; no target or motion injection.
const Gear=preload("res://scripts/swiss/swiss_resort_target_family.gd")
var checks:=0
var fails:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:fails+=1
	print(("PASS " if ok else "FAIL ")+label)
func frames(n:int)->void:
	for i in n:await physics_frame
func wait_stage(stage:int)->Node3D:
	for i in 2000:
		await process_frame
		var g:=current_scene
		if is_instance_valid(g) and g.has_method("explore_stage_index") and g.explore_stage_index()==stage and is_instance_valid(g.get("world")) and g.get("state")=="READY" and is_instance_valid(g.get("exploration_panel")):return g
	return null
func press(g:Node3D,key:Key)->void:
	var e:=InputEventKey.new();e.keycode=key;e.pressed=true;g._unhandled_input(e)
func choose_heading(g:Node3D,heading:float)->void:
	var desired:=fposmod(roundf(heading/5.)*5.,360.)
	for i in 74:
		var error:=wrapf(desired-g.heading,-180.,180.)
		if absf(error)<.01:return
		press(g,KEY_D if error>0. else KEY_A)
func registry_hash(field:Node)->String:
	var rows:Array[String]=[]
	for tile in field.placements:
		for s in field.placements[tile]:rows.append(JSON.stringify([s.id,Vector2(s.position).x,Vector2(s.position).y,s.category,s.mass,s.radius]))
	rows.sort();return "\n".join(rows).sha256_text()
func approaches(g:Node3D,spec:Dictionary)->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	for info in g.targets.resort_gear_sites:
		if info.recipe!="ski_rack" and info.recipe!="wood_toboggan":continue
		var at:Vector2=info.position
		var n:Vector3=g.world.normal_at(at.x,at.y)
		if n.y<.94:continue
		var slope:=Vector2(n.x,n.z)
		var base:=roundf(rad_to_deg(atan2(slope.x,-slope.y))/5.)*5. if slope.length()>.02 else 90.
		for angle in [0.,20.,-20.,45.,-45.,90.,-90.,180.]:
			var heading:=fposmod(base+float(angle),360.);var a:=deg_to_rad(heading)
			var direction:=Vector2(sin(a),-cos(a))
			var start:=at-direction*2.7
			if not FreeExplorePlacement.unsafe(g.world,start,spec).is_empty():continue
			var sn:Vector3=g.world.normal_at(start.x,start.y)
			if sn.y<.94:continue
			# Prefer downhill and similar terrain-grade, then nearby authored
			# site. This is test aim choice, never changes target assignment.
			var merit:=direction.dot(slope)*2.-absf(g.world.height(start.x,start.y)-g.world.height(at.x,at.y))*.08-at.length()*.00001
			if info.recipe=="ski_rack":merit+=.05
			out.append({"id":info.id,"recipe":info.recipe,"position":at,"point":start,"heading":heading,"merit":merit})
	out.sort_custom(func(a,b):return float(a.merit)>float(b.merit))
	return out
func real_clear_ray(g:Node3D,body:RigidBody3D)->bool:
	for y in [0.,.20,.40,-.15]:
		var p:=body.to_global(Vector3(0,y,0))
		var query:=PhysicsRayQueryParameters3D.create(g.tire.global_position,p,1|2);query.exclude=[g.tire.get_rid()]
		var hit:Dictionary=g.world.get_world_3d().direct_space_state.intersect_ray(query)
		if hit.get("collider")==body:return true
	return false
func run()->void:
	var before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	change_scene_to_file("res://scenes/tire_lab.tscn");await scene_changed;await frames(2)
	var nav:=root.get_node("ModeNavigation");nav.open_modes();await process_frame
	check(nav.hub.cards.size()==12 and nav.hub.cards[11].visible,"actual public Free Exploration card")
	nav.hub.cards[11].pressed.emit();var g:=await wait_stage(0)
	check(g!=null,"actual public Irish entry")
	if g==null:quit(1);return
	var panel:FreeExplorePanel=g.exploration_panel
	panel.stage_picker.select(4);panel.stage_picker.item_selected.emit(4);panel.stage_button.pressed.emit()
	g=await wait_stage(4);check(g!=null,"actual Atlas Swiss chooser loads geographic stage")
	if g==null:quit(1);return
	await frames(3)
	panel=g.exploration_panel
	check(g.career.exploring() and g.career.read_only and g.state=="READY","public isolated read-only Swiss profile")
	print("SWISS_LIVE_REGISTRY ",JSON.stringify({"count":g.targets.source_count,"sha":registry_hash(g.targets),"resort_sites":g.targets.resort_gear_sites.size(),"default_release":str(g.world.release_m)}))
	check(g.targets.source_count==8977,"same 8977 registered Swiss target identities")
	if not Gear.allowed():
		check(g.targets.resort_gear_sites.is_empty(),"explicit negative preserves actual public Swiss generic field")
		check(before==(FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"),"ordinary career save unchanged")
		print("SWISS_RESORT_LIVE_QA ",checks-fails,"/",checks," failures=",fails);quit(0 if fails==0 else 1);return
	check(g.targets.resort_gear_sites.size()==64,"actual public field has 64 sparse registered resort gear sites")
	var spec:=CareerTireArt.lookup("heavy_truck")
	var options:=approaches(g,spec)
	check(not options.is_empty(),"existing registered actual resort gear and legal downhill approach choices")
	if options.is_empty():quit(1);return
	var chosen:Dictionary={};var body:RigidBody3D
	# Check actual geometry after ordinary map placement and terrain stream.
	# No direct body relocation or source edits to force a collision.
	for option in options.slice(0,16):
		if not panel.visible:panel.open()
		panel.tire_picker.select(CareerProgress.TIRE_IDS.find("heavy_truck"))
		panel.map.selected=option.point;panel._picked(option.point)
		if panel.confirm_button.disabled:continue
		panel.confirm_button.pressed.emit()
		for i in 140:
			await physics_frame
			if not panel.busy:break
		if panel.visible or g.career.selected_id!="heavy_truck":continue
		choose_heading(g,float(option.heading))
		await frames(2)
		body=g.targets.live.get(option.id) as RigidBody3D
		if is_instance_valid(body) and body.get_meta("resort_gear",false) and real_clear_ray(g,body):chosen=option;break
		print("ACTUAL_RESORT_APPROACH_REJECT ",option.id," body=",is_instance_valid(body)," actual_geometry=",body.get_meta("resort_gear",false) if is_instance_valid(body) else false)
	check(not chosen.is_empty(),"actual Atlas ground confirmation and streamed compound resort target with clear physical ray")
	if chosen.is_empty():quit(1);return
	var id:=str(chosen.id);var pos:=body.global_position
	var original_points:int=body.get_meta("base_points",0)
	var old_mass:float=body.get_meta("resort_original_mass_kg",0.)
	check(g.stage_score==0 and g.hit_ids.is_empty() and g.tire.freeze and g.tire.linear_velocity.length()<.001,"no injected score or tire velocity")
	var shapes:=0
	for c in body.get_children():
		if c is CollisionShape3D:shapes+=1
	check(shapes>=4 and body.mass==float(RegionalTargetCatalog.ASSEMBLED_KG[chosen.recipe]) and original_points==440,"actual compound body has its recipe mass, multiple physical hulls and unchanged base score")
	press(g,KEY_SPACE)
	check(g.state=="RUNNING" and not g.tire.freeze,"real keyboard Space launch")
	print("ACTUAL_RESORT_LAUNCH ",JSON.stringify({"target":id,"recipe":chosen.recipe,"origin":str(g.tire.global_position),"target_position":str(pos),"heading":g.heading,"tire_speed":g.tire.linear_velocity.length(),"tire_mass":g.tire.mass,"target_mass":body.mass,"original_mass":old_mass}))
	var max_displacement:=0.0;var max_speed:=0.0;var hit:Dictionary={};var after_ticks:=0
	for i in 450:
		await physics_frame
		if not is_instance_valid(body):break
		max_displacement=maxf(max_displacement,body.global_position.distance_to(pos));max_speed=maxf(max_speed,body.linear_velocity.length())
		if g.hit_ids.has(id):
			after_ticks+=1
			for e in g.score_events:
				if e.event=="physical_target_hit" and e.data.id==id:hit=e.data
			if after_ticks>=36:break
		if g.state!="RUNNING":break
	check(not hit.is_empty() and hit.normal_impulse_ns>0.0 and hit.base_points==original_points and hit.resort_recipe==chosen.recipe,"actual Jolt solver contact used existing target ID and ledger score")
	check(max_displacement>.20 and max_speed>.20 and is_instance_valid(body) and not body.freeze,"actual unparked compound object displaced/tumbled under Jolt; no scripted impulse")
	var count:=0
	for e in g.score_events:
		if e.event=="physical_target_hit" and e.data.id==id:count+=1
	check(count==1 and g.targets.struck.has(id),"one unique actual target score and registered retirement identity")
	check(before==(FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"),"ordinary career save unchanged")
	print("ACTUAL_RESORT_HIT ",JSON.stringify({"hit":hit,"max_displacement_m":max_displacement,"max_body_speed_mps":max_speed,"score":g.stage_score,"hit_ids":g.hit_ids.size(),"actual_body_shapes":shapes,"actual_body_spin":str(body.angular_velocity) if is_instance_valid(body) else "retired"}))
	print("SWISS_RESORT_LIVE_QA ",checks-fails,"/",checks," failures=",fails)
	quit(0 if fails==0 else 1)
