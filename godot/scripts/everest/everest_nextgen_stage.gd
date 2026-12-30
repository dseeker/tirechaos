extends Node3D
## Isolated next-generation Stage 6 adapter. Does not replace released
## descent.tscn, change a legacy MountainWorld or grant any unlock.
const STAGE:=5
const GeographicRings=preload("res://scripts/geographic_route_rings.gd")
var route_rings:Node3D
var geographic_foley:Node3D
var world:EverestTerrain
var snow:EverestSnowAvalanche
var director:EverestScaleDirector
var lens_fx:CinematicLensFX
var hud:EverestTelemetryHUD
var targets:EverestTargetField
var tire:TireDeformableBody
var rubber:ShaderMaterial
var career:=CareerRuntime.new()
var exploration_panel:FreeExplorePanel
var exploration_origin:=Vector2(INF,INF)
var exploration_seat:=Vector3.ZERO
var ledger:RefCounted
var spec:Dictionary={}
var state:="LOCKED"
var selected_tire_id:=""
var heading:=90.0
var power:=10.0
var radius:=0.4
var stage_score:=0
var shots_left:=5
var hit_ids:Dictionary={}
var pending_hits:Dictionary={}
var event_counts:Dictionary={}
var events:Array[Dictionary]=[]
# Scoring evidence is finite by target IDs and bounded PB/reward increments;
# preserve it separately from the capped diagnostic history on long runs.
var score_events:Array[Dictionary]=[]
var trace:=LabTrace.new()
var launch_serial:=0
var sample_tick:=0
var score_claims:Dictionary={}
var stage_result:Dictionary={}
var elapsed:=0.0
var run_rest:=preload("res://scripts/run_rest_detector.gd").new()
var valley_seen:=false
var top_speed:=0.0
var path_length:=0.0
var last_position:=Vector3.ZERO
var visual:=false
var controls:Label
var tire_picker:OptionButton
var status_stack:VBoxContainer
var launch_panel:EverestLaunchPanel
var power_slider:HSlider
var aim_slider:HSlider
var launch_button:Button
var aim_preview:MeshInstance3D
var exposure:CameraAttributesPhysical
var target_patches_enabled:=true
var framed_samples:=0
var camera_samples:=0
var minimum_camera_clearance:=99999.0
var snow_releases:=0
var snow_peak_bodies:=0
var auto_return_remaining:=-1.0
var handoff_pending:=false
const CARRY_IN_RUNTIME="everest_stage_runtime"
const CARRY_OUT_RUNTIME="everest_return_runtime"
const CARRY_OUT_STAGE="everest_return_stage"
var physical_hits:=0
var cinematic_clock_usec:=0
var cinematic_was_active:=false
# A single actual equipped consumable per cumulative stage, not per throw.
var power_spent:=false
var slow_remaining:=0.0
var slow_elapsed:=0.0
var magnet_remaining:=0.0
var magnet_seen:Dictionary={}
var ghost_armed:=false
var ghost_passed:RigidBody3D
var ghost_exceptions:Array[RigidBody3D]=[]
var ghost_clear_ticks:=0
var companions:Array[TireDeformableBody]=[]

func _retire_companion(actor:TireDeformableBody)->void:
	if not is_instance_valid(actor):return
	actor.snow_contact_sink=Callable();actor.everest_target_contact_sink=Callable()
	actor.freeze=true;actor.collision_layer=0;actor.collision_mask=0;actor.hide()
	actor.queue_free()

func _companion_positions(predict:=false)->Array[Vector3]:
	var positions:Array[Vector3]=[]
	for actor in companions:
		if not is_instance_valid(actor):continue
		positions.append(actor.position)
		if predict:positions.append(actor.position+actor.linear_velocity*3.0)
	return positions

func _spawn_companion(direction:Vector3,side:float)->void:
	var actor:=TireDeformableBody.new()
	actor.name="EverestCluster_"+("L" if side<0.0 else "R")
	actor.mass=tire.mass;actor.inertia=tire.inertia
	actor.linear_damp=tire.linear_damp;actor.angular_damp=tire.angular_damp
	actor.physics_material_override=tire.physics_material_override.duplicate()
	actor.continuous_cd=true;actor.contact_monitor=true;actor.max_contacts_reported=24
	actor.collision_layer=4;actor.collision_mask=1|2
	actor.deformation.configure(spec,0)
	var shape:=CollisionShape3D.new();var cylinder:=CylinderShape3D.new()
	cylinder.radius=radius;cylinder.height=float(spec.width);shape.shape=cylinder;shape.rotation.x=PI/2;actor.add_child(shape)
	if visual:
		var mesh:=MeshInstance3D.new()
		mesh.mesh=CareerTireArt.build(spec,320 if WebProfile.ipad_full_quality_active() else (192 if WebProfile.compatibility() else 320))
		mesh.material_override=CareerRuntime.livery_material(spec,career.livery_for(str(spec.get("id",career.selected_id))));actor.add_child(mesh)
		career.mount_fitting_visual(mesh,spec)
	var dir:=direction.rotated(Vector3.UP,deg_to_rad(3.*side))
	var p:=tire.position+direction.cross(Vector3.UP)*(float(spec.width)+1.0)*side
	var a:=atan2(dir.x,-dir.z)
	p.y=_support_y(p,a)
	actor.position=p;actor.rotation.y=atan2(-dir.z,dir.x)
	actor.snow_contact_sink=snow.observe_contact
	actor.everest_target_contact_sink=func(body,point,incoming,impulse):_solver_target_contact(body,point,incoming,impulse,str(actor.name))
	add_child(actor)
	actor.set_meta("mechanical_fitting_id",career.resolved_fitting_id())
	actor.linear_velocity=dir*power
	actor.angular_velocity=Vector3.UP.cross(dir)*CareerLaunchProfile.launch_spin(power,radius)
	companions.append(actor)

func _launch_cluster(direction:Vector3)->void:
	if not _consume_power(CampaignPowerups.Power.CLUSTER):return
	_spawn_companion(direction,-1.0);_spawn_companion(direction,1.0)
	_event("cluster_launch",{"count":3,"companions":companions.size(),"speed_mps":power,"mass_each_kg":tire.mass})

func _step_companions()->void:
	for actor in companions.duplicate():
		if not is_instance_valid(actor) or world.outside_map(actor.position) or not actor.position.is_finite():
			_retire_companion(actor);companions.erase(actor)
		elif career.resolved_fitting_id()!="stock":career.update_rolling_fitting_grip(actor,_fitting_surface(actor.position),float(spec.friction))


func _retiring_target(body:RigidBody3D)->void:
	if ghost_exceptions.has(body):
		if is_instance_valid(tire):tire.remove_collision_exception_with(body)
		ghost_exceptions.erase(body)
		if body==ghost_passed:
			_event("ghost_restored",{"id":body.get_meta("target_id"),"reason":"stream_retired"})
			ghost_passed=null;ghost_clear_ticks=0

func _refresh_ghost_exceptions()->void:
	if not ghost_armed:return
	for body in targets.live.values():
		if is_instance_valid(body) and body.collision_layer==2 and body.is_in_group("everest_nextgen_target") and not ghost_exceptions.has(body):
			tire.add_collision_exception_with(body)
			ghost_exceptions.append(body)

func _arm_ghost()->void:
	if not _consume_power(CampaignPowerups.Power.GHOST):return
	ghost_armed=true
	_refresh_ghost_exceptions()
	_event("ghost_armed",{"exceptions":ghost_exceptions.size()})

func _clear_ghost()->void:
	for body in ghost_exceptions:
		if is_instance_valid(body) and is_instance_valid(tire):tire.remove_collision_exception_with(body)
	ghost_exceptions.clear()
	ghost_armed=false;ghost_passed=null;ghost_clear_ticks=0

func _ghost_overlaps(p:Vector3,margin:=0.0)->Array[Dictionary]:
	var shape:=tire.get_child(0) as CollisionShape3D
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=shape.shape;query.transform=Transform3D(shape.global_basis,p)
	query.margin=margin;query.collision_mask=2;query.collide_with_areas=false
	query.exclude=[tire.get_rid()]
	return tire.get_world_3d().direct_space_state.intersect_shape(query,32)

func _step_ghost(previous:Vector3,p:Vector3)->void:
	if ghost_armed:
		_refresh_ghost_exceptions()
		var start:=previous if previous.distance_to(p)<8.0 else p
		var steps:=clampi(ceili(start.distance_to(p)/.15),1,30)
		for index in range(steps+1):
			for hit in _ghost_overlaps(start.lerp(p,float(index)/steps)):
				var body:=hit.collider as RigidBody3D
				if not is_instance_valid(body) or not ghost_exceptions.has(body):continue
				ghost_passed=body;ghost_armed=false;ghost_clear_ticks=0
				for other in ghost_exceptions:
					if is_instance_valid(other) and other!=body:tire.remove_collision_exception_with(other)
				ghost_exceptions.assign([body])
				_event("ghost_pass",{"id":body.get_meta("target_id"),"position":LabTrace.vec(p)})
				return
	elif is_instance_valid(ghost_passed):
		for hit in _ghost_overlaps(p,.22):
			if hit.collider==ghost_passed:
				ghost_clear_ticks=0;return
		ghost_clear_ticks+=1
		if ghost_clear_ticks>=4:
			_event("ghost_restored",{"id":ghost_passed.get_meta("target_id")})
			_clear_ghost()
	elif not ghost_exceptions.is_empty():
		# A streamed/unloaded phased body no longer has a physical overlap.
		_clear_ghost()

func _step_magnet(delta:float)->void:
	if magnet_remaining<=0.0:return
	magnet_remaining=maxf(0.0,magnet_remaining-delta)
	var total:=Vector3.ZERO
	for body in targets.live.values():
		if not is_instance_valid(body) or body.freeze or not body.get_meta("ferromagnetic",false):continue
		var offset:Vector3=tire.position-body.position
		var distance:=offset.length()
		if distance<.7 or distance>11.0:continue
		var force:Vector3=offset.normalized()*float(body.mass)*lerpf(22.,5.,distance/11.)
		body.apply_central_force(force);total-=force
		var id:String=body.get_meta("target_id")
		if not magnet_seen.has(id):
			magnet_seen[id]=true
			_event("magnet_force",{"id":id,"distance_m":distance,"force_n":force.length(),"force":LabTrace.vec(force),"reaction":LabTrace.vec(-force)})
	tire.apply_central_force(total)
	if magnet_remaining<=0.0:_event("magnet_exit",{"bodies":magnet_seen.size(),"reason":"elapsed"})

func _finish_powers(reason:String)->void:
	_stop_slow(reason);_clear_ghost()
	for actor in companions:_retire_companion(actor)
	companions.clear()
	if magnet_remaining>0.0:_event("magnet_exit",{"bodies":magnet_seen.size(),"reason":reason})
	magnet_remaining=0.0;magnet_seen.clear()


func _supported_equip(choice:int)->bool:
	return choice in [0,1,2,3,4,5,6]

func _consume_power(expected:int)->bool:
	if power_spent or career.active_power()!=expected:return false
	power_spent=true
	_event("powerup_used",{"power":CareerRuntime.CHOICE_LABELS[career.active_choice()],"stock_left":0})
	return true

func activate_power()->bool:
	if state!="RUNNING":return false
	if career.active_power()==CampaignPowerups.Power.SLOW and _consume_power(CampaignPowerups.Power.SLOW):
		slow_remaining=5.0;slow_elapsed=0.0
		Engine.time_scale=minf(Engine.time_scale,.35)
		_event("power_time_slow_enter",{"duration_real_s":5.0,"factor":.35})
		return true
	if career.active_power()==CampaignPowerups.Power.MAGNET and _consume_power(CampaignPowerups.Power.MAGNET):
		magnet_remaining=5.0;magnet_seen.clear()
		_event("magnet_enter",{"duration_sim_s":5.0,"range_m":11.0})
		return true
	return false

func _stop_slow(reason:String)->void:
	if slow_remaining<=0.0:return
	slow_remaining=0.0
	Engine.time_scale=director.impact_cinematic.time_factor() if is_instance_valid(director) and director.impact_cinematic.active else 1.0
	_event("power_time_slow_exit",{"duration_real_s":slow_elapsed,"reason":reason})

func _step_slow(dt:float)->void:
	if slow_remaining<=0.0:return
	var step:=minf(dt,slow_remaining)
	slow_elapsed+=step
	if slow_remaining<=dt:_stop_slow("elapsed")
	else:slow_remaining-=step

func _apply_size_power()->void:
	var choice:=career.active_power()
	if choice not in [CampaignPowerups.Power.GROW,CampaignPowerups.Power.SHRINK] or not _consume_power(choice):return
	var factor:=1.65 if choice==CampaignPowerups.Power.GROW else .62
	spec=spec.duplicate()
	for dim in ["radius","width","bead_radius","sidewall","crown_wall","bead_wall","tread_depth"]:
		if spec.has(dim):spec[dim]=float(spec[dim])*factor
	spec.mass=float(spec.mass)*pow(factor,3.0)
	radius=float(spec.radius)
	var shape:=tire.get_child(0) as CollisionShape3D
	var cylinder:=shape.shape as CylinderShape3D
	cylinder.radius=radius;cylinder.height=float(spec.width)
	tire.mass=float(spec.mass);tire.inertia=career.fitted_inertia(spec)
	tire.deformation.configure(spec,0)
	if visual:
		var mesh:=tire.get_child(1) as MeshInstance3D
		mesh.mesh=CareerTireArt.build(spec,640 if WebProfile.ipad_full_quality_active() else (192 if WebProfile.compatibility() else 640))
		rubber=CareerRuntime.livery_material(spec,career.livery_for(str(spec.get("id",career.selected_id))));mesh.material_override=rubber
		career.mount_fitting_visual(mesh,spec)
	director.configure(world,radius,exposure)
	if WebProfile.compatibility():director.attributes=null
	_event("size_mutator",{"scale":factor,"mass_kg":tire.mass,"radius_m":radius,"width_m":spec.width,"inertia":LabTrace.vec(tire.inertia)})


func _ready()->void:
	trace.start()
	geographic_foley=preload("res://scripts/geographic_foley.gd").new();add_child(geographic_foley)
	geographic_foley.reset_contact(STAGE)
	visual=DisplayServer.get_name()!="headless"
	world=EverestTerrain.new();add_child(world);world.build()
	if visual:_lighting()
	director=EverestScaleDirector.new();add_child(director);director.current=true
	if visual:lens_fx=CinematicLensFX.create_for_scene(self)
	if visual or "--everest-ui-fixture" in OS.get_cmdline_user_args():
		hud=EverestTelemetryHUD.new();add_child(hud);_controls()
	# Read-only in capture/headless. The normal scene uses real existing
	# saved entitlements; a fresh profile cannot unlock Stage 6 here.
	if get_tree().has_meta(CARRY_IN_RUNTIME):
		career=get_tree().get_meta(CARRY_IN_RUNTIME)
		get_tree().remove_meta(CARRY_IN_RUNTIME)
	else:career.setup(not visual)
	if ResourceLoader.exists("res://scripts/career_hit_ledger.gd"):
		ledger=load("res://scripts/career_hit_ledger.gd").new()
	_setup_stage()
	if career.exploring():
		exploration_panel=FreeExplorePanel.attach(self)
		exploration_panel.call_deferred("open")

## Integration hook. Caller passes its authoritative career progress, not
## a copied/generated award. Headless prior-history fixtures remain read-only.
func use_profile(progress:CareerProgress,mode:int,read_only:=true)->void:
	career.cancel()
	career.progress=progress
	career.read_only=read_only
	career.selected_id=progress.selected_tire
	career.set_mode(mode)
	_setup_stage()
func _setup_stage()->void:
	if is_instance_valid(route_rings):route_rings.dispose();route_rings=null
	_finish_powers("stage_reset");power_spent=false
	career.start_stage()
	stage_score=0;shots_left=5;hit_ids.clear();pending_hits.clear();score_claims.clear();stage_result.clear();auto_return_remaining=-1.0
	physical_hits=0;snow_releases=0;snow_peak_bodies=0;camera_samples=0;framed_samples=0;minimum_camera_clearance=99999.0;events.clear();score_events.clear();event_counts.clear()
	if ledger!=null:ledger.call("reset",STAGE)
	if is_instance_valid(targets):targets.clear_live();targets.queue_free()
	targets=EverestTargetField.new();add_child(targets);targets.configure(world,visual)
	targets.retiring.connect(_retiring_target)
	targets.enabled=target_patches_enabled
	targets.magnetic_mode=career.selected_choice==6 and career.choice_available(6)
	_event("everest_stage_loaded",{"stage":STAGE,"true_scale":true,"elevation_datum_m":world.altitude_m(0.0),"authored_targets":targets.source_count,"mode":career.mode,"selected_tire":career.selected_id})
	selected_tire_id=career.selected_id
	if not career.progress.stage_available(STAGE,career.mode):
		state="LOCKED";_locked_preview();_refresh_picker();return
	if not career.progress.can_select_tire_for_mode(selected_tire_id,career.mode):
		state="LOCKED";_locked_preview();_refresh_picker();return
	if not _supported_equip(career.selected_choice):
		# Unsupported effects are not silently replaced with a no-op.
		# Do not silently drop a chosen ability or award a fake power result.
		state="EQUIP UNAVAILABLE";_locked_preview();_refresh_picker();return
	route_rings=GeographicRings.new();add_child(route_rings);route_rings.configure(self,STAGE)
	_reset_tire();_refresh_picker()
func _locked_preview()->void:
	geographic_foley.reset_contact(STAGE)
	spec.clear()
	if is_instance_valid(aim_preview):aim_preview.hide()
	if is_instance_valid(tire):
		tire.snow_contact_sink=Callable();tire.everest_target_contact_sink=Callable();tire.collision_layer=0;tire.queue_free();tire=null
	if is_instance_valid(snow):snow.active=false;snow.queue_free();snow=null
	if visual:
		director.configure(world,0.4,exposure)
		if WebProfile.compatibility():director.attributes=null
		var p:=world.summit_position()
		director.position=p+Vector3(-110,110,-140)
		director.look_at(p+Vector3(550,-180,0))
		if controls!=null:controls.text=(TouchCopyReview.label("EVEREST | EQUIP UNAVAILABLE\nG returns to the garage. Select a consumable power or NO EQUIP; special tire variants are not supported here yet.","EVEREST | EQUIP UNAVAILABLE\nTouch Actions: RETURN TO CAREER. Select a consumable power or NO EQUIP; special tire variants are not supported here yet.") if state=="EQUIP UNAVAILABLE" else TouchCopyReview.label("EVEREST | LOCKED\nClear the first five career stages to earn access. G returns to career. This preview grants no tires or scores.","EVEREST | LOCKED\nClear the first five career stages to earn access. Touch Actions: RETURN TO CAREER. This preview grants no tires or scores."))
func choose_tire(id:String)->bool:
	if career.exploring():
		if is_instance_valid(exploration_panel):exploration_panel.open()
		return false
	if state!="READY" or career.attempt_serial>=0 or career.stage_choice>=0:return false
	if not career.select(CareerProgress.TIRE_IDS.find(id)):return false
	selected_tire_id=id;_reset_tire();_refresh_picker();return true
func _reset_tire()->void:
	geographic_foley.reset_contact(STAGE)
	Engine.time_scale=1.0
	cinematic_was_active=false
	cinematic_clock_usec=0
	if is_instance_valid(tire):
		tire.snow_contact_sink=Callable();tire.everest_target_contact_sink=Callable();tire.collision_layer=0;tire.queue_free()
	if is_instance_valid(snow):snow.active=false;snow.queue_free()
	snow=EverestSnowAvalanche.new();add_child(snow);snow.configure(world,world.altitude_m(0.0),visual and not WebProfile.compatibility())
	snow.telemetry.connect(_snow_event)
	snow.cinematic_release.connect(director.snow_slab_release)
	spec=career.spec()
	if spec.is_empty():state="LOCKED";return
	radius=float(spec.radius)
	tire=TireDeformableBody.new();tire.name="Stage6CareerTire"
	tire.mass=float(spec.mass);tire.inertia=career.fitted_inertia(spec)
	tire.linear_damp=float(spec.linear_damp);tire.angular_damp=float(spec.angular_damp)
	tire.freeze=true;tire.continuous_cd=true;tire.contact_monitor=true;tire.max_contacts_reported=24
	tire.collision_layer=4;tire.collision_mask=1|2
	tire.deformation.configure(spec,0)
	var pm:=PhysicsMaterial.new();pm.friction=float(spec.friction);pm.bounce=float(spec.bounce);tire.physics_material_override=pm
	var shape:=CollisionShape3D.new();var cylinder:=CylinderShape3D.new();cylinder.radius=radius;cylinder.height=float(spec.width);shape.shape=cylinder;shape.rotation.x=PI/2;tire.add_child(shape)
	if visual:
		var mesh:=MeshInstance3D.new();mesh.mesh=CareerTireArt.build(spec,640 if WebProfile.ipad_full_quality_active() else (192 if WebProfile.compatibility() else 640));rubber=CareerRuntime.livery_material(spec,career.livery_for(str(spec.get("id",career.selected_id))));mesh.material_override=rubber;tire.add_child(mesh)
	tire.snow_contact_sink=snow.observe_contact
	tire.everest_target_contact_sink=_solver_target_contact
	var p:=_exploration_start();tire.position=p+Vector3.UP*(radius+0.12);add_child(tire)
	career.install_ready_fitting(tire,tire.get_child(1) as Node3D if visual else null,spec,_fitting_surface(p))
	world.request_chunks(tire.position)
	targets.sync(tire.position)
	director.configure(world,radius,exposure)
	if WebProfile.compatibility():director.attributes=null
	var range_mps:=CareerLaunchProfile.speed_range(spec)
	power=clampf(power,range_mps.x,range_mps.y)
	if is_instance_valid(route_rings):route_rings.bind_tire(tire)
	state="READY";elapsed=0.0;run_rest.reset();valley_seen=false;path_length=0.0;top_speed=0.0;last_position=tire.position;pending_hits.clear();auto_return_remaining=-1.0
	_preview_aim()
	_refresh_controls()
func _seat_height(aim:float)->float:
	return FreeExplorePlacement.seat_y(world,exploration_origin,spec,aim-PI*.5) if career.exploring() and exploration_origin.is_finite() else _support_y(world.summit_position(),aim)
func _support_y(p:Vector3,aim:float)->float:
	var forward:=Vector2(sin(aim),-cos(aim))
	var axis:=Vector2(-forward.y,forward.x)
	var top:=world.height(p.x,p.z)+radius
	for i in 13:
		var t:=lerpf(-PI*.5,PI*.5,float(i)/12.)
		for side in [-.5,-.25,0.,.25,.5]:
			var q:=Vector2(p.x,p.z)+forward*radius*sin(t)+axis*float(spec.width)*float(side)
			top=maxf(top,world.height(q.x,q.y)+radius*cos(t))
	return top+0.12
func launch(requested_speed:float,aim_deg:float)->bool:
	if state!="READY" or shots_left<=0 or not is_instance_valid(tire) or (career.exploring() and is_instance_valid(exploration_panel) and exploration_panel.visible):return false
	if career.exploring() and exploration_origin.is_finite():
		var reason:=FreeExplorePlacement.release_safe(self,world,exploration_origin,spec,deg_to_rad(aim_deg-90.0))
		if not reason.is_empty():
			if is_instance_valid(exploration_panel):exploration_panel.open();exploration_panel.status.text=reason
			return false
	if ledger==null:return false # no career gate without shared formal ledger
	if career.attempt_serial<0 and not career.begin(STAGE):return false
	if career.stage_tire_id!=career.selected_id:return false
	spec=career.spec()
	if not career.install_ready_fitting(tire,tire.get_child(1) as Node3D if visual else null,spec,_fitting_surface(tire.position)):
		career.cancel();return false
	_event("career_mechanical_fitting_launch",{"fitting_id":career.resolved_fitting_id(),"recordless":career.fitting_recordless(),"mass_kg":tire.mass,"inertia":LabTrace.vec(tire.inertia),"bounce":tire.physics_material_override.bounce,"friction":tire.physics_material_override.friction})
	shots_left-=1
	launch_serial+=1;sample_tick=0
	ledger.call("begin_launch")
	_apply_size_power()
	var speeds:=CareerLaunchProfile.speed_range(spec);power=clampf(requested_speed,speeds.x,speeds.y)
	heading=fposmod(aim_deg,360.0);var a:=deg_to_rad(heading);var dir:=Vector3(sin(a),0,-cos(a))
	tire.position.y=_seat_height(a);tire.rotation.y=atan2(-dir.z,dir.x)
	tire.freeze=false;tire.linear_velocity=dir*power;tire.angular_velocity=Vector3.UP.cross(dir)*CareerLaunchProfile.launch_spin(power,radius)
	last_position=tire.position;director.start_measurement(tire);state="RUNNING"
	if career.active_power()==CampaignPowerups.Power.GHOST:_arm_ghost()
	if career.active_power()==CampaignPowerups.Power.CLUSTER:_launch_cluster(dir)
	_event("launch",{"id":selected_tire_id,"mass_kg":tire.mass,"radius_m":radius,"speed_mps":power,"heading":heading,"shots_left":shots_left})
	if is_instance_valid(aim_preview):aim_preview.hide()
	_refresh_controls()
	return true
# Actual solver manifold, no score or scene mutation in force integration.
func _solver_target_contact(body:Node,point:Vector3,incoming:Vector3,impulse:float,source:="tire")->void:
	if state!="RUNNING" or not is_instance_valid(body) or impulse<=0.0:return
	var id:String=body.get_meta("target_id","")
	if id.is_empty() or hit_ids.has(id):return
	var previous:Dictionary=pending_hits.get(id,{})
	if previous.is_empty() or impulse>float(previous.impulse):pending_hits[id]={"body":body,"point":point,"incoming":incoming,"impulse":impulse,"source":source}
func _apply_target_hits()->void:
	for id in pending_hits:
		var h:Dictionary=pending_hits[id]
		if not is_instance_valid(h.body) or hit_ids.has(id):continue
		var category:String=h.body.get_meta("target_category","rock")
		var speed:float=h.incoming.length()
		if bool(ledger.call("hit",id,category,speed,float(h.impulse),elapsed)):
			geographic_foley.target_contact(h.point,category,speed)
			hit_ids[id]=true;targets.mark_hit(h.body);physical_hits+=1
			var base_points:int=h.body.get_meta("base_points",350)
			stage_score+=base_points
			_event("physical_target_hit",{"id":id,"category":category,"speed_mps":speed,"normal_impulse_ns":h.impulse,"source":h.source,"base_points":base_points,"score":stage_score,"point":[h.point.x,h.point.y,h.point.z]})
			if h.source=="tire" and director.begin_impact(tire,h.body,h.point,h.incoming,id):
				cinematic_was_active=true
				_event("impact_cinematic_enter",{"id":id,"duration_real_s":ImpactCinematic.DURATION,"contact":LabTrace.vec(h.point),"tire_mass_kg":tire.mass})
				_event("slow_motion_enter",{"id":id,"factor":ImpactCinematic.SLOW_FACTOR,"impact_speed":speed})
	pending_hits.clear()
func _claim()->void:
	var rewards:Dictionary=ledger.call("claim_rewards")
	for label in rewards:
		var points:int=int(rewards[label])
		if points>0:
			stage_score+=points;score_claims[label]=int(score_claims.get(label,0))+points
			_event("ledger_reward",{"label":label,"points":points,"score":stage_score})
func _snow_event(kind:String,data:Dictionary)->void:
	_event(kind,data)
	if kind=="snow_avalanche_release":snow_releases+=1
func _event(kind:String,data:Dictionary)->void:
	event_counts[kind]=int(event_counts.get(kind,0))+1
	trace.write(kind,launch_serial,data)
	# Bounded diagnostic history, full counters never discarded.
	if events.size()<4096:events.append({"event":kind,"time":elapsed,"data":data.duplicate(true)})
	if kind in ["physical_target_hit","ledger_reward"]:
		score_events.append({"event":kind,"time":elapsed,"data":data.duplicate(true)})
func _fitting_surface(point:Vector3)->String:
	# Same measured terrain category as the existing snow contact FX.
	if is_instance_valid(snow) and is_instance_valid(snow.contact_fx):
		var kind:=snow.contact_fx.kind_at(point)
		if kind in ["ICE","POWDER"]:return kind
	return "ROCK"
func _physics_process(delta:float)->void:
	if state!="RUNNING":return
	var p:=tire.position;var v:=tire.linear_velocity
	if not p.is_finite() or not v.is_finite() or not tire.angular_velocity.is_finite():
		_finish_run("UNSTABLE");return
	if world.outside_map(p):
		_finish_run("OFF MAP");return
	if career.resolved_fitting_id()!="stock":career.update_rolling_fitting_grip(tire,_fitting_surface(p),float(spec.friction))
	geographic_foley.observe_body(tire,EverestTerrain.COLLISION_GROUP,_fitting_surface,false,STAGE,delta,Engine.time_scale<0.95)
	_step_companions()
	world.request_chunks(p,v,snow.flow_fronts(),_companion_positions(true));targets.sync(p,_companion_positions())
	if ghost_armed or not ghost_exceptions.is_empty():_step_ghost(last_position,p)
	_step_magnet(delta)
	if is_instance_valid(route_rings):route_rings.step(last_position,p,v)
	elapsed+=delta;path_length+=last_position.distance_to(p);last_position=p;top_speed=maxf(top_speed,v.length())
	_apply_target_hits();ledger.call("observe",v.length(),path_length);_claim()
	director.sample_physics(tire,delta,true)
	sample_tick+=1
	if trace.file!=null and sample_tick%trace.stride==0:
		trace.write("sample",launch_serial,{"position":LabTrace.vec(p),"velocity":LabTrace.vec(v),"altitude_m":world.altitude_m(p.y),"path_m":path_length,"score":stage_score,"hits":hit_ids.size(),"camera_position":LabTrace.vec(director.position),"director":director.telemetry(),"snow_releases":snow_releases,"active_terrain_tiles":world.fine.size()})
	if not visual:
		_track_cinematic_camera(delta/maxf(Engine.time_scale,.01))
		_sample_camera()
	if visual and rubber!=null:tire.deformation.apply(rubber)
	snow_peak_bodies=maxi(snow_peak_bodies,snow.peak_chunks)
	if not valley_seen and world.reached_valley(p):
		valley_seen=true
		# Preserve the geographic valley third-star objective, not extra points.
		_event("valley_milestone",{"position":LabTrace.vec(p),"speed_mps":v.length(),"points":0,"path_m":path_length,"score":stage_score})
	if run_rest.observe(tire,radius,delta):_finish_run("RUN COMPLETE")
func _finish_run(reason:String)->void:
	geographic_foley.update_roll(0.0,false,STAGE)
	var final_motion:=run_rest.snapshot()
	final_motion["linear_mps"]=tire.linear_velocity.length()
	final_motion["rim_mps"]=tire.angular_velocity.length()*radius
	_apply_target_hits();_claim()
	_finish_powers("run_ended")
	tire.freeze=true;state=reason
	_end_camera_time("run_ended")
	var status:Dictionary=ledger.call("snapshot")
	var hits:int=int(status.get("hit_count",0));var hit_goal:int=int(status.get("hit_goal",8))
	_event("run_complete",{"reason":reason,"valley_seen":valley_seen,"final_motion":final_motion,"path_m":path_length,"score":stage_score,"hits":hits,"altitude":world.altitude_m(tire.position.y)})
	# User's career rule: score + distinct genuine hits + valid normal end.
	# A valley visit is an optional objective/medal; only actual settling can
	# clear a run. Going off-map or unstable cannot clear, regardless of score.
	stage_result=career.call("finish",stage_score,valley_seen,reason,power_spent,status)
	_event("career_attempt_result",stage_result)
	if not career.exploring() and reason in ["RUN COMPLETE","OFF MAP"]:auto_return_remaining=3.0
func retry()->bool:
	if career.exploring():return explore_ready()
	if state in ["READY","RUNNING","LOCKED","EQUIP UNAVAILABLE"] or bool(stage_result.get("passed",false)):return false
	if shots_left<=0:
		shots_left=5
		ledger.call("refill")
		_event("career_volley_refill",{"shots_left":shots_left,"score":stage_score,"hits":hit_ids.size()})
	_reset_tire();return true
func prepare_navigation_departure(reload:=false)->void:
	_finish_powers("navigation")
	_end_camera_time("navigation")
	# The authoritative same CareerRuntime travels in memory. An active
	# abandoned launch is canceled; no score or award is manufactured.
	career.cancel()
	if reload:
		get_tree().set_meta(CARRY_IN_RUNTIME,career)
	elif not career.exploring():
		get_tree().set_meta(CARRY_OUT_RUNTIME,career)
		var return_stage:=career.progress.recommended_stage(career.mode)
		get_tree().set_meta(CARRY_OUT_STAGE,clampi(return_stage,0,4))
func return_to_career()->void:
	if career.exploring():
		if is_instance_valid(exploration_panel):exploration_panel.open()
		return
	if handoff_pending:return
	handoff_pending=true
	prepare_navigation_departure(false)
	get_tree().call_deferred("change_scene_to_file","res://scenes/descent_next_gen.tscn")
func _sample_camera()->void:
	camera_samples+=1
	if director.is_position_in_frustum(tire.position):framed_samples+=1
	minimum_camera_clearance=minf(minimum_camera_clearance,director.position.y-world.height(director.position.x,director.position.z))
func _power_time_factor()->float:
	return .35 if slow_remaining>0.0 else 1.0

func _power_status()->String:
	if slow_remaining>0.0:return "TIME SLOW %.1fs"%slow_remaining
	if magnet_remaining>0.0:return "MAGNETIZE %.1fs"%magnet_remaining
	if ghost_armed:return "GHOST • FIRST OBSTACLE"
	if is_instance_valid(ghost_passed):return "GHOST • PHASING"
	if not companions.is_empty():return "CLUSTER • %d COMPANIONS"%companions.size()
	if career.selected_choice==0:return "NO EQUIP"
	return CareerRuntime.CHOICE_LABELS[career.selected_choice]+(" SPENT" if power_spent else " READY")

func _end_camera_time(reason:String)->void:
	if is_instance_valid(director):director.cancel_impact()
	if cinematic_was_active:
		_event("impact_cinematic_exit",{"reason":reason,"elapsed_real_s":director.impact_cinematic.elapsed})
		_event("slow_motion_exit",{"reason":reason})
	cinematic_was_active=false
	Engine.time_scale=_power_time_factor()

func _track_cinematic_camera(dt:float)->void:
	if state=="READY":
		var a:=deg_to_rad(heading)
		director.ready_ground_view(world,tire,radius,dt,Vector3(sin(a),0,-cos(a)))
	else:director.track(world,tire,radius,dt,state=="RUNNING")
	var sequence:=director.impact_cinematic
	if sequence.active:
		sequence.marker_clock-=dt
		if sequence.marker_clock<=0.0:
			sequence.marker_clock=.20
			_event("impact_cinematic_sample",sequence.snapshot(director,tire.position))
		Engine.time_scale=minf(sequence.time_factor(),_power_time_factor())
	elif cinematic_was_active:_end_camera_time("complete_or_manual")
	else:Engine.time_scale=_power_time_factor()

func _process(delta:float)->void:
	var clock_step:=ImpactCinematic.frame_dt(delta,cinematic_clock_usec)
	cinematic_clock_usec=clock_step.now
	var dt:float=clock_step.dt
	_step_slow(dt)
	if auto_return_remaining>=0.0:
		auto_return_remaining-=dt
		if auto_return_remaining<=0.0:
			auto_return_remaining=-1.0
			if bool(stage_result.get("passed",false)):return_to_career();return
			else:retry()
	_refresh_controls()
	if not visual or not is_instance_valid(tire):return
	_track_cinematic_camera(dt)
	if is_instance_valid(lens_fx):lens_fx.refresh_scene(dt,director.optic.profile if state=="RUNNING" else "LAUNCH_WIDE",director,self,world)
	if state=="RUNNING":_sample_camera()
	if is_instance_valid(hud):hud.refresh(director.telemetry())
func _controls()->void:
	var layer:=CanvasLayer.new();layer.layer=5;add_child(layer)
	# Same safe top-left status stack and reserved right navigation area as
	# the shared HUD pass. Also adapt to older centred menu layouts.
	status_stack=VBoxContainer.new();status_stack.name="EverestStatusStack"
	status_stack.mouse_filter=Control.MOUSE_FILTER_IGNORE
	layer.add_child(status_stack)
	status_stack.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	status_stack.offset_left=20.0;status_stack.offset_right=-250.0
	status_stack.offset_top=18.0;status_stack.offset_bottom=18.0
	status_stack.add_theme_constant_override("separation",5)
	controls=Label.new()
	controls.name="EverestStatusText"
	controls.mouse_filter=Control.MOUSE_FILTER_IGNORE
	controls.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	controls.add_theme_font_size_override("font_size",18)
	controls.add_theme_constant_override("outline_size",8)
	controls.add_theme_color_override("font_outline_color",Color.BLACK)
	status_stack.add_child(controls)
	launch_panel=EverestLaunchPanel.new();layer.add_child(launch_panel)
	launch_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	launch_panel.offset_left=20;launch_panel.offset_right=-20
	launch_panel.offset_top=-184;launch_panel.offset_bottom=-14
	tire_picker=launch_panel.tire_picker;power_slider=launch_panel.power_slider
	aim_slider=launch_panel.aim_slider;launch_button=launch_panel.launch_button
	launch_panel.requested_tire.connect(func(id:String):
		if not choose_tire(id):_refresh_picker()
	)
	launch_panel.requested_power.connect(_set_power)
	launch_panel.requested_heading.connect(_set_heading)
	launch_panel.primary_pressed.connect(_primary_action)
	launch_panel.garage_pressed.connect(return_to_career)
	launch_panel.camera_pressed.connect(func():director.cycle_camera())
	launch_panel.reset_pressed.connect(func():
		if career.exploring():explore_ready()
		else:_setup_stage())
	if visual:
		aim_preview=MeshInstance3D.new();aim_preview.name="EverestAimDirection"
		aim_preview.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m:=StandardMaterial3D.new();m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode=BaseMaterial3D.CULL_DISABLED;m.albedo_color=Color("#ffb344");m.emission_enabled=true;m.emission=Color("#ff793e");m.emission_energy_multiplier=.45
		aim_preview.material_override=m;add_child(aim_preview);aim_preview.hide()

func _refresh_picker()->void:
	if launch_panel==null:return
	launch_panel.set_tires(career.progress.available_tires_for_mode(career.mode),career.selected_id)
	_refresh_controls()

func _refresh_controls()->void:
	if launch_panel==null:return
	var menu:=get_node_or_null("/root/ModeNavigation")
	var w:=get_viewport().get_visible_rect().size.x
	if is_instance_valid(menu) and is_instance_valid(menu.main_menu_button):
		var menu_x:float=menu.main_menu_button.get_global_rect().position.x
		status_stack.offset_right=-maxf(250.0,w-menu_x+12.0)
	var i:=CareerProgress.TIRE_IDS.find(selected_tire_id)
	var label:String=CareerProgress.TIRE_LABELS[i] if i>=0 else "—"
	controls.text="06 / 06   EVEREST  •  %s\n%s   •  SCORE %d / 4000   •  HITS %d / 8   •  THROWS %d"%[state,label,stage_score,hit_ids.size(),shots_left]
	if is_instance_valid(route_rings):controls.text+="  •  "+route_rings.status()
	if career.exploring():controls.text="FREE EXPLORATION  •  EVEREST  •  "+state+"\n"+label+TouchCopyReview.label("  •  F7 MAP  •  NO CAREER RECORD","  •  EXPLORE MAP  •  NO CAREER RECORD")
	if state=="LOCKED":controls.text+="\nClear the first five mountains to earn access."
	elif state=="EQUIP UNAVAILABLE":controls.text+="\nChoose a supported consumable or NO EQUIP in the garage."
	elif career.selected_choice!=0:controls.text+=TouchCopyReview.label("\nQ  •  ","\nPOWER-UP  •  ")+_power_status()
	var speeds:=CareerLaunchProfile.speed_range(spec) if not spec.is_empty() else Vector2(0,1)
	launch_panel.reflect(state,heading,power,speeds,career.stage_choice>=0,stage_score,hit_ids.size(),shots_left,bool(stage_result.get("passed",false)))
	if career.exploring():
		launch_panel.summary.text="EXPLORATION  •  SESSION POINTS %d  •  HITS %d"%[stage_score,hit_ids.size()]
		launch_panel.garage_button.text=TouchCopyReview.label("MAP [F7]","MAP");launch_panel.reset_button.text="RETURN TO READY";launch_panel.tip.text=TouchCopyReview.label("F7 map placement  ·  A/D aim  ·  W/S power  ·  SPACE release  ·  no career records",("EXPLORE MAP  ·  SET AIM / POWER  ·  TAP LAUNCH  ·  NO CAREER RECORDS" if state=="READY" and not launch_panel.launch_button.disabled else ("EXPLORE MAP  ·  NO CAREER RECORDS" if state in ["LOCKED","EQUIP UNAVAILABLE","READY"] else ("TAP CONTINUE  ·  NO CAREER RECORDS" if not launch_panel.launch_button.disabled else "EXPLORE MAP  ·  NO CAREER RECORDS"))))
	if is_instance_valid(hud):hud.reserve_bottom(launch_panel.size.y+12.0 if launch_panel.visible else 0.0)
	if is_instance_valid(aim_preview):aim_preview.visible=state=="READY"

func _set_power(value:float)->void:
	if state!="READY" or spec.is_empty():return
	var speeds:=CareerLaunchProfile.speed_range(spec)
	power=clampf(value,speeds.x,speeds.y)
	_refresh_controls()

func _set_heading(value:float)->void:
	if state!="READY":return
	heading=fposmod(value,360.0)
	_preview_aim()
	_refresh_controls()

func _preview_aim()->void:
	if state!="READY" or not is_instance_valid(tire):return
	var a:=deg_to_rad(heading)
	var dir:=Vector3(sin(a),0,-cos(a))
	tire.position.y=_seat_height(a);tire.rotation.y=atan2(-dir.z,dir.x)
	last_position=tire.position
	director.forward=dir
	if not is_instance_valid(aim_preview):return
	# Flat, non-colliding directional marker, not a trajectory promise.
	var length:=clampf(radius*5.0,3.0,12.0)
	var width:=clampf(radius*.3,.16,.46)
	var side:=Vector3(-dir.z,0,dir.x)
	var start:=tire.position+dir*(radius+.25)
	var neck:=start+dir*length*.68
	var tip:=start+dir*length
	var verts:Array[Vector3]=[start-side*width,start+side*width,neck+side*width, start-side*width,neck+side*width,neck-side*width,neck-side*width*2.7,neck+side*width*2.7,tip]
	var mesh:=ImmediateMesh.new();mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in verts:
		v.y=world.height(v.x,v.z)+.16
		mesh.surface_add_vertex(v)
	mesh.surface_end();aim_preview.mesh=mesh

func _primary_action()->void:
	if state=="READY":launch(power,heading)
	elif career.exploring():explore_ready()
	elif state not in ["RUNNING","LOCKED","EQUIP UNAVAILABLE"]:
		auto_return_remaining=-1.0
		if stage_result.get("passed",false):return_to_career()
		else:retry()

func _input(event:InputEvent)->void:
	if _exploration_keys(event):return
	# A focused slider/button must not consume the established Space launch
	# shortcut, or let Space activate Garage. Preserve universal pause/menu.
	if get_tree().paused or not event is InputEventKey or not event.pressed:return
	if is_instance_valid(tire_picker) and tire_picker.get_popup().visible:return
	var settings:=get_node_or_null("/root/PlayerSettings")
	if is_instance_valid(settings) and is_instance_valid(settings.panel) and settings.panel.visible:return
	match event.keycode:
		KEY_A:_set_heading(heading-5.0)
		KEY_D:_set_heading(heading+5.0)
		KEY_W:_set_power(power+.5)
		KEY_S:_set_power(power-.5)
		KEY_SPACE:
			if not event.echo:_primary_action()
		KEY_R:
			if not event.echo and not career.exploring():_setup_stage()
			elif not event.echo and state!="RUNNING":explore_ready()
		KEY_C:
			if not event.echo:director.cycle_camera()
		KEY_L:
			if not event.echo and is_instance_valid(lens_fx):lens_fx.toggle_scene()
		KEY_Q:
			if not event.echo:activate_power()
		KEY_G:
			if not event.echo and state!="RUNNING":return_to_career()
		_:return
	get_viewport().set_input_as_handled()
func _exit_tree()->void:
	_finish_powers("scene_exit")
	Engine.time_scale=1.0
	trace.close()
func _lighting()->void:
	var environment:=Environment.new()
	var sky:=Sky.new()
	var pano:=PanoramaSkyMaterial.new()
	pano.panorama=preload("res://assets/skies/kloofendal_43d_clear_puresky.hdr")
	sky.sky_material=pano
	sky.radiance_size=Sky.RADIANCE_SIZE_128
	environment.sky=sky
	environment.background_mode=Environment.BG_SKY
	var en:=WorldEnvironment.new()
	en.environment=environment
	exposure=CameraAttributesPhysical.new()
	add_child(en)
	var sun:=DirectionalLight3D.new()
	sun.basis=Basis.looking_at(-Vector3(-.43,.68,.59).normalized(),Vector3.UP)
	add_child(sun)
	var physical_units:=bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false))
	EverestVisualCalibration.apply(en,sun,exposure,WebProfile.compatibility(),physical_units)
	DesktopVisualQuality.install_surveyed(self,en,sun,STAGE)
	print("EVEREST LIGHTING renderer=",RenderingServer.get_current_rendering_method()," physical_units=",physical_units," world_exposure=",is_instance_valid(en.camera_attributes)," sun_lux=",sun.light_intensity_lux," sun_energy=",sun.light_energy," sky_intensity=",environment.background_intensity," ambient=",environment.ambient_light_energy," sky_class=",environment.sky.sky_material.get_class())
	# Director Compatibility cameras use the WorldEnvironment's fixed,
	# calibrated exposure; only their lens/FOV changes, never auto-exposure.
	if OutdoorAtmospherePilot.active(self):
		# Source-baked solar horizon is tied to the fixed base sun direction.
		# Dynamic sky/sun mode must not retain an obsolete cast shadow field.
		world.set_survey_sun_occlusion(false)
		var atmosphere:=OutdoorAtmospherePilot.new()
		atmosphere.name="OutdoorAtmospherePilot"
		add_child(atmosphere)
		atmosphere.configure(environment,sun,pano.panorama,world.altitude_m(world.summit_position().y),world.altitude_m(0.0),true)

func _exploration_start()->Vector3:
	if career.exploring() and exploration_origin.is_finite():return Vector3(exploration_origin.x,FreeExplorePlacement.ground(world,exploration_origin),exploration_origin.y)
	return world.summit_position()
func explore_stage_index()->int:return STAGE
func explore_ready()->bool:
	if not career.exploring() or state in ["RUNNING","LOCKED","EQUIP UNAVAILABLE"]:return false
	if state!="READY":
		career.start_stage();stage_score=0;shots_left=5;hit_ids.clear();pending_hits.clear();score_claims.clear();score_events.clear();stage_result.clear();ledger.call("reset",STAGE);_reset_tire()
	return state=="READY"
func explore_switch_stage(index:int)->void:
	if not career.exploring() or state=="RUNNING" or index==STAGE or not career.progress.stage_available(index,career.mode) or handoff_pending:return
	handoff_pending=true;career.cancel();get_tree().set_meta(FreeExplorePlacement.RUNTIME_META,career);get_tree().set_meta(FreeExplorePlacement.STAGE_META,index)
	get_tree().call_deferred("change_scene_to_file",FreeExplorePlacement.SCENE)
func explore_place(point:Vector2,id:String)->Dictionary:
	if not career.exploring() or state!="READY" or not career.progress.can_select_tire_for_mode(id,career.mode):return {"ok":false,"reason":"Exploration placement unavailable."}
	var checked:=await FreeExplorePlacement.validate(self,world,point,CareerTireArt.lookup(id),deg_to_rad(heading-90.0))
	if not checked.get("ok",false):return checked
	if not career.select(CareerProgress.TIRE_IDS.find(id)):return {"ok":false,"reason":"Unable to select this tire."}
	selected_tire_id=id;exploration_origin=point;exploration_seat=checked.position;_reset_tire();_refresh_picker()
	_event("exploration_placement",{"stage":STAGE,"position":LabTrace.vec(tire.position),"ground_y":checked.ground_y,"normal_y":checked.normal_y,"tire_id":id,"career_recorded":false})
	return checked
func _exploration_keys(e:InputEvent)->bool:
	if not career.exploring() or not is_instance_valid(exploration_panel):return false
	if exploration_panel.visible and e is InputEventKey:
		if e.pressed and not e.echo and e.keycode in [KEY_ESCAPE,KEY_F7]:exploration_panel.close();get_viewport().set_input_as_handled()
		return true
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_F7:
		exploration_panel.open();get_viewport().set_input_as_handled();return true
	return false

func touch_review_actions()->Dictionary:
	var actions:Dictionary={"camera":"CHANGE CAMERA","retry":"RETRY CURRENT RUN"}
	if state!="RUNNING":
		actions["garage"]="RETURN TO CAREER"
		if career.exploring():actions["map"]="FREE EXPLORE MAP"
	if state=="RUNNING":actions["ability"]="POWER-UP"
	return actions

func touch_review_action(action:String)->void:
	if not ExperimentalFeatures.runtime_requested(&"touch_first_controls") or not touch_review_actions().has(action):return
	match action:
		"camera":director.cycle_camera()
		"retry":
			if career.exploring():explore_ready()
			else:_setup_stage()
		"garage":return_to_career()
		"map":
			if is_instance_valid(exploration_panel):exploration_panel.open()
		"ability":activate_power()
