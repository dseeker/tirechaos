class_name CampaignPowerups
extends RefCounted
## Consumable powers are separate from the ten tire classes. Campaign earns a
## one-use stage allowance by reaching that stage; a retry keeps spent charges.
## Practice grants one of each. No purchases, currency, or paid advantages.
enum Power { NONE, CLUSTER, SLOW, GROW, SHRINK, MAGNET, GHOST }
const LABELS=["NO POWER-UP","TIRE CLUSTER","TIME SLOW","SIZE MUTATOR +","SIZE MUTATOR −","MAGNETIZE","GHOST TIRE"]
const UNLOCK=[0,2,0,1,1,3,0]
const FIELD_RANGE:=11.0
const FIELD_DURATION:=5.0
var stock: Dictionary={}
var selected:=Power.NONE
var active:=Power.NONE
var used_stage:=0
var career_stage_spent:=false
var scale_factor:=1.0
var slow_remaining:=0.0
var slow_elapsed:=0.0
var magnet_remaining:=0.0
var magnet_seen: Dictionary={}
var cluster: Array[RigidBody3D]=[]
var magnetic_props: Array[RigidBody3D]=[]
var ghost_exceptions: Array[PhysicsBody3D]=[]
var ghost_passed: PhysicsBody3D
var ghost_armed:=false
var ghost_clear_ticks:=0

func stock_key(power:int) -> int:
	return Power.GROW if power==Power.SHRINK else power
func available(power:int) -> bool:
	return power==Power.NONE or int(stock.get(stock_key(power),0))>0
func start_stage(game:Node3D) -> void:
	stock.clear()
	for id in [Power.CLUSTER,Power.SLOW,Power.GROW,Power.MAGNET,Power.GHOST]:
		stock[id]=1 if game.practice_mode or game.biome>=UNLOCK[id] else 0
	selected=Power.NONE
	active=Power.NONE
	used_stage=0
	career_stage_spent=false
	cluster.clear()
	magnetic_props.clear()
	ghost_exceptions.clear()
	ghost_passed=null
	ghost_armed=false
	ghost_clear_ticks=0
	for i in 4:
		var x: float=16.0+float(i)*7.5
		var z: float=10.5 if i%2==0 else -12.0
		if game.world.regional_profile is IrishMappedTerrain:
			var f:=Vector2.from_angle(IrishMappedTerrain.LAUNCH_AIM)
			var q:=IrishMappedTerrain.START+f*x+f.orthogonal()*(15.0 if i%2==0 else -15.0)
			if not game.world.regional_profile.open_site(q):continue
			x=q.x;z=q.y
		if game.world.outside_map(Vector3(x,game.world.height(x,z),z)): continue
		_spawn_magnetic_prop(game,x,z,i)
	if game.next_gen_career:configure_career(game)

func configure_career(game:Node3D)->void:
	# Called only before the first shot of a stage, not on normal retries.
	# Stage charges are separate from unlocked equip entitlements.
	if not game.next_gen_career or game.career.stage_choice>=0:return
	stock.clear()
	selected=game.career.selected_power() as Power
	if selected!=Power.NONE:stock[stock_key(selected)]=1

func lock_career_loadout(game:Node3D)->void:
	# At launch, only the immutable verified token can arm a consumable.
	# Stale/directly edited legacy selection/stock is never carried into run.
	if not game.next_gen_career:return
	var approved:int=game.career.active_power()
	var key:=stock_key(approved)
	for k in stock.keys():
		if approved==Power.NONE or k!=key:stock.erase(k)
	if approved==Power.NONE:
		selected=Power.NONE
		return
	if career_stage_spent:stock[key]=0
	elif stock.has(key):stock[key]=clampi(int(stock[key]),0,1)
	selected=approved as Power if available(approved) else Power.NONE

func _spawn_magnetic_prop(game:Node3D,x:float,z:float,i:int) -> void:
	var body:=RigidBody3D.new()
	body.name="LooseMetal_%02d"%i
	body.mass=3.0
	body.collision_layer=8
	body.collision_mask=1|2|4|8
	body.freeze=true
	body.contact_monitor=true
	body.max_contacts_reported=6
	body.add_to_group("campaign_magnetic_prop")
	var shape:=CollisionShape3D.new()
	var cylinder:=CylinderShape3D.new()
	cylinder.height=0.46
	cylinder.radius=0.23
	shape.shape=cylinder
	body.add_child(shape)
	var visual:=MeshInstance3D.new()
	var mesh:=CylinderMesh.new()
	mesh.top_radius=0.23
	mesh.bottom_radius=0.23
	mesh.height=0.46
	visual.mesh=mesh
	visual.material_override=LabArena.material(Color("#82949e"),0.84,0.36)
	body.add_child(visual)
	for y in [-0.19,0.19]:
		var band:=MeshInstance3D.new()
		var ring:=CylinderMesh.new()
		ring.top_radius=0.245
		ring.bottom_radius=0.245
		ring.height=0.05
		band.mesh=ring
		band.material_override=LabArena.material(Color("#d8bb67"),0.55,0.5)
		band.position.y=y
		body.add_child(band)
	game.world.debris.add_child(body)
	body.global_position=Vector3(x,game.world.height(x,z)+0.25,z)
	body.body_entered.connect(game._fragment_contact.bind(body))
	magnetic_props.append(body)

func choose(game:Node3D,power:int) -> bool:
	if game.state!="READY" or not available(power): return false
	if game.next_gen_career and (game.career.stage_choice>=0 or power!=game.career.selected_power()):return false
	selected=power as Power
	return true

func prepare(game:Node3D) -> void:
	_clear_ghost(game)
	for actor in cluster:
		if is_instance_valid(actor):
			actor.hide()
			actor.freeze=true
			actor.collision_layer=0
			actor.collision_mask=0
			actor.queue_free()
	cluster.clear()
	active=Power.NONE
	scale_factor=1.0
	slow_remaining=0.0
	slow_elapsed=0.0
	magnet_remaining=0.0
	magnet_seen.clear()
	if not available(selected): selected=Power.NONE

func effective_spec(base:Dictionary) -> Dictionary:
	if is_equal_approx(scale_factor,1.0): return base
	var data:=base.duplicate()
	data.radius=float(base.radius)*scale_factor
	data.width=float(base.width)*scale_factor
	data.mass=float(base.mass)*pow(scale_factor,3.0)
	for dimension in ["bead_radius","sidewall","crown_wall","bead_wall","tread_depth"]:
		if data.has(dimension):data[dimension]=float(base[dimension])*scale_factor
	return data

func _consume(game:Node3D,power:int) -> bool:
	if active!=Power.NONE or not available(power) or power==Power.NONE: return false
	if game.next_gen_career and (game.career.active_power()!=power or career_stage_spent):return false
	var key:=stock_key(power)
	stock[key]=int(stock[key])-1
	if game.next_gen_career:career_stage_spent=true
	active=power as Power
	used_stage+=1
	game.event("powerup_used",{"power":LABELS[power],"stock_left":stock[key],"stage_uses":used_stage})
	return true

func before_launch(game: Node3D) -> void:
	if selected not in [Power.GROW,Power.SHRINK] or not _consume(game,selected): return
	scale_factor=1.65 if selected==Power.GROW else 0.62
	var spec:=effective_spec(game.base_tire_spec())
	var shape:=game.tire.get_child(0) as CollisionShape3D
	var cylinder:=shape.shape as CylinderShape3D
	cylinder.radius=spec.radius
	cylinder.height=spec.width
	game.tire.mass=spec.mass
	if game.tire is TireDeformableBody: game.tire.deformation.configure(spec,game.tire_index)
	game.tire_visual.extra_cull_margin=spec.radius*0.4
	if game.next_gen_career:
		game.rebuild_scaled_career_tire(spec)
	else:
		game.tire_visual.mesh=TireMesh.build_hero_carcass(spec.radius,spec.width,spec.tread)
		game.rubber.set_shader_parameter("radius",spec.radius)
		game.rubber.set_shader_parameter("width",spec.width)
	var p:Vector3=game.tire.position
	game.tire.position.y=CareerLaunchProfile.seated_y(game.world,p.x,p.z,spec,game.aim) if game.next_gen_career else game.world.height(p.x,p.z)+spec.radius+0.12
	game.last_position=game.tire.position
	game.last_x=game.tire.position.x
	var data:Dictionary={"scale":scale_factor,"radius":spec.radius,"width":spec.width,"mass_kg":spec.mass}
	if game.next_gen_career:
		data.bead_radius=spec.bead_radius
		data.inertia=LabTrace.vec(game.tire.inertia)
	game.event("size_mutator",data)

func on_launch(game:Node3D,direction:Vector3,spec:Dictionary) -> void:
	if game.next_gen_career and game.career.active_power()!=selected:selected=Power.NONE
	for body in magnetic_props:
		if is_instance_valid(body): body.freeze=false
	if selected==Power.CLUSTER and _consume(game,selected):
		for sign_value in [-1,1]: _spawn_cluster(game,direction,spec,sign_value)
		game.event("cluster_launch",{"count":3,"companions":cluster.size(),"speed":game.tire.linear_velocity.length() if game.next_gen_career else game.speed})
	elif selected==Power.GHOST and _consume(game,selected):
		_arm_ghost(game)
	elif selected in [Power.SLOW,Power.MAGNET] and available(selected):
		game.event_label.text="Q  •  "+LABELS[selected]+" READY"

func _spawn_cluster(game:Node3D,direction:Vector3,spec:Dictionary,sign_value:int) -> void:
	var actor:=RigidBody3D.new()
	actor.name="Cluster_%d_%s"%[game.run_id,"L" if sign_value<0 else "R"]
	actor.mass=spec.mass
	if game.next_gen_career:actor.inertia=game.tire.inertia
	actor.linear_damp=game.tire.linear_damp
	actor.angular_damp=game.tire.angular_damp
	actor.continuous_cd=true
	actor.collision_layer=4
	actor.collision_mask=1|2|8
	actor.contact_monitor=true
	actor.max_contacts_reported=8
	actor.add_to_group("campaign_cluster")
	actor.physics_material_override=game.tire.physics_material_override.duplicate()
	var shape:=CollisionShape3D.new()
	var cylinder:=CylinderShape3D.new()
	cylinder.radius=spec.radius
	cylinder.height=spec.width
	shape.shape=cylinder
	shape.rotation.x=PI*0.5
	actor.add_child(shape)
	var mesh:=MeshInstance3D.new()
	mesh.mesh=game.tire_visual.mesh
	mesh.material_override=game.rubber.duplicate()
	mesh.material_override.set_shader_parameter("contact_deformation",false)
	actor.add_child(mesh)
	if game.next_gen_career:
		game.career.mount_fitting_visual(mesh,spec)
		actor.set_meta("mechanical_fitting_id",game.career.resolved_fitting_id())
	game.world.debris.add_child(actor)
	var dir:=direction.rotated(Vector3.UP,deg_to_rad(3.0*sign_value))
	var side:=direction.cross(Vector3.UP).normalized()
	var p:Vector3=game.tire.global_position+side*(float(spec.width)+1.0)*sign_value
	p.y=CareerLaunchProfile.seated_y(game.world,p.x,p.z,spec,atan2(dir.z,dir.x)) if game.next_gen_career else game.world.height(p.x,p.z)+float(spec.radius)+0.12
	actor.global_position=p
	actor.rotation.y=-atan2(dir.z,dir.x)
	var launch_speed:float=game.tire.linear_velocity.length() if game.next_gen_career else game.speed
	actor.linear_velocity=dir*launch_speed
	actor.angular_velocity=actor.global_basis.z*(-CareerLaunchProfile.launch_spin(launch_speed,float(spec.radius)) if game.next_gen_career else -launch_speed/float(spec.radius))
	actor.set_meta("incoming",actor.linear_velocity)
	actor.body_entered.connect(_cluster_contact.bind(actor,game))
	cluster.append(actor)

func _cluster_contact(body:Node,actor:RigidBody3D,game:Node3D) -> void:
	if game.state!="RUNNING" or game.paused or not (body is DescentTarget) or body.broken: return
	var v:Vector3=actor.get_meta("incoming",actor.linear_velocity)
	if v.length()<1.2: return
	game.event("cluster_contact",{"actor":str(actor.name),"target":body.target_id,"speed_mps":v.length()})
	if game.next_gen_career:
		game._break_target.call_deferred(body,v,false,actor.global_position,actor.mass,actor)
	else:game._break_target.call_deferred(body,v,false)

func activate(game:Node3D) -> bool:
	if game.state!="RUNNING" or game.paused or game.replaying or selected not in [Power.SLOW,Power.MAGNET]: return false
	if not _consume(game,selected): return false
	if selected==Power.SLOW:
		slow_remaining=FIELD_DURATION
		slow_elapsed=0.0
		game.event("power_time_slow_enter",{"duration_real_s":FIELD_DURATION,"factor":0.35})
	else:
		magnet_remaining=FIELD_DURATION
		game.event("magnet_enter",{"duration_sim_s":FIELD_DURATION,"range_m":FIELD_RANGE})
	game.event_label.text=LABELS[selected]+" ACTIVE"
	return true

func step_real(game:Node3D,dt:float) -> void:
	if slow_remaining<=0: return
	var step:=minf(dt,slow_remaining)
	slow_elapsed+=step
	slow_remaining=maxf(0.0,slow_remaining-step)
	if slow_remaining<=0.0:
		game.event("power_time_slow_exit",{"duration_real_s":slow_elapsed})

func time_factor() -> float:
	return 0.35 if slow_remaining>0.0 else 1.0

func step(game:Node3D,previous:Vector3,p:Vector3,v:Vector3,delta:float) -> void:
	for actor in cluster:
		if not is_instance_valid(actor): continue
		actor.set_meta("incoming",actor.linear_velocity)
		if game.world.outside_map(actor.global_position):
			actor.freeze=true
			actor.collision_layer=0
			actor.collision_mask=0
			actor.hide()
		elif game.next_gen_career and game.career.resolved_fitting_id()!="stock":
			var kind:String=game.world.surface_kind(actor.global_position.x,actor.global_position.z)
			var base:float=game.base_tire_spec().friction*TireSpec.traction_multiplier(game.special_effect_type(),kind,game.world.traction(actor.global_position.x,actor.global_position.z))
			game.career.update_rolling_fitting_grip(actor,kind,base)
	if ghost_armed or is_instance_valid(ghost_passed): _ghost_step(game,previous,p,v)
	if magnet_remaining>0.0:
		magnet_remaining=maxf(0.0,magnet_remaining-delta)
		var total:=Vector3.ZERO
		for obj in game.world.debris.get_children():
			if not (obj is RigidBody3D) or obj.freeze or obj.is_in_group("campaign_cluster"): continue
			var offset:Vector3=p-obj.global_position
			var dist:=offset.length()
			if dist>FIELD_RANGE or dist<0.7: continue
			var force:Vector3=offset.normalized()*obj.mass*lerpf(22.0,5.0,dist/FIELD_RANGE)
			obj.apply_central_force(force)
			total-=force
			if not magnet_seen.has(obj.get_instance_id()):
				magnet_seen[obj.get_instance_id()]=true
				game.event("magnet_force",{"body":str(obj.name),"distance":dist,"mass_kg":obj.mass,"force_n":force.length(),"force":LabTrace.vec(force)})
		if total.length()>0.0: game.tire.apply_central_force(total)
		if magnet_remaining<=0.0: game.event("magnet_exit",{"bodies":magnet_seen.size()})

func _arm_ghost(game:Node3D) -> void:
	ghost_armed=true
	ghost_clear_ticks=0
	for obj in game.world.targets.get_children():
		if obj is PhysicsBody3D and obj.collision_layer!=0: _add_ghost_exception(game,obj)
		if obj is DescentTarget and is_instance_valid(obj.light_body) and obj.light_body.collision_layer!=0:_add_ghost_exception(game,obj.light_body)
		if obj is DescentTarget and is_instance_valid(obj.piano_body) and obj.piano_body.collision_layer!=0:_add_ghost_exception(game,obj.piano_body)
	for obj in game.world.debris.get_children():
		if obj is PhysicsBody3D and obj.collision_layer!=0: _add_ghost_exception(game,obj)
	for group in ["terrain_obstacle","field_wall","farm_structure","scenery_obstacle","trick_ramp","trick_gate_frame"]:
		for obj in game.get_tree().get_nodes_in_group(group):
			if obj is PhysicsBody3D and game.world.is_ancestor_of(obj): _add_ghost_exception(game,obj)
	game.event("ghost_armed",{"exceptions":ghost_exceptions.size()})

func _add_ghost_exception(game:Node3D,obj:PhysicsBody3D) -> void:
	if not ghost_exceptions.has(obj) and obj!=game.world.surface:
		ghost_exceptions.append(obj)
		game.tire.add_collision_exception_with(obj)

func _clear_ghost(game:Node3D) -> void:
	for body in ghost_exceptions:
		if is_instance_valid(body) and is_instance_valid(game.tire): game.tire.remove_collision_exception_with(body)
	ghost_exceptions.clear()
	ghost_armed=false
	ghost_clear_ticks=0
	ghost_passed=null

func _ghost_overlaps(game:Node3D,p:Vector3,margin:float=0.0) -> Array:
	var shape:=game.tire.get_child(0) as CollisionShape3D
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=shape.shape
	query.margin=margin
	query.transform=Transform3D(shape.global_basis,p)
	query.collision_mask=1|2|8
	query.collide_with_areas=false
	query.exclude=[game.tire.get_rid(),game.world.surface.get_rid()]
	return game.tire.get_world_3d().direct_space_state.intersect_shape(query,32)

func _ghost_step(game:Node3D,previous:Vector3,p:Vector3,v:Vector3) -> void:
	if ghost_armed:
		if previous.distance_to(p)>8.0: previous=p
		var steps:=clampi(ceili(previous.distance_to(p)/0.15),1,30)
		for index in range(steps+1):
			for hit in _ghost_overlaps(game,previous.lerp(p,float(index)/float(steps))):
				var body:PhysicsBody3D=hit.collider as PhysicsBody3D
				if not is_instance_valid(body) or not ghost_exceptions.has(body): continue
				ghost_passed=body
				ghost_armed=false
				ghost_clear_ticks=0
				for other in ghost_exceptions.duplicate():
					if other!=body and is_instance_valid(other): game.tire.remove_collision_exception_with(other)
				ghost_exceptions.assign([body])
				game.event("ghost_pass",{"body":str(body.name),"speed_mps":v.length(),"position":LabTrace.vec(p),"remaining":0})
				game.event_label.text="GHOST  •  OBSTACLE PHASED"
				return
	elif is_instance_valid(ghost_passed):
		# Jolt has a convex margin and deferred contact callbacks. Restore only
		# after the entire carcass clears a wider query for consecutive ticks.
		for hit in _ghost_overlaps(game,p,0.22):
			if hit.collider==ghost_passed:
				ghost_clear_ticks=0
				return
		ghost_clear_ticks+=1
		if ghost_clear_ticks<4:return
		game.tire.remove_collision_exception_with(ghost_passed)
		game.event("ghost_restored",{"body":str(ghost_passed.name)})
		ghost_passed=null
		ghost_exceptions.clear()

func finish(game:Node3D) -> void:
	_clear_ghost(game)
	if slow_remaining>0.0:
		game.event("power_time_slow_exit",{"duration_real_s":slow_elapsed,"reason":"run_ended"})
	if magnet_remaining>0.0: game.event("magnet_exit",{"bodies":magnet_seen.size(),"reason":"run_ended"})
	slow_remaining=0.0
	magnet_remaining=0.0

func status() -> String:
	if slow_remaining>0.0:return "TIME SLOW  %.1fs"%slow_remaining
	if magnet_remaining>0.0:return "MAGNETIZE  %.1fs"%magnet_remaining
	if ghost_armed:return "GHOST  •  FIRST OBSTACLE"
	if active!=Power.NONE:return LABELS[active]+" USED"
	if selected in [Power.SLOW,Power.MAGNET]:return "Q  •  "+LABELS[selected]+" READY"
	return LABELS[selected]
