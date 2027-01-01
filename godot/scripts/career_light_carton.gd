class_name CareerLightCarton
extends RigidBody3D
## Empty, folded recyclable produce carton, a movable finite-mass shell.
## The collision envelope matches the closed outside dimensions. Once a real
## solver contact exceeds the weak seam yield, panels detach with the actual
## body's post-contact linear/angular momentum, not an extra launch impulse.
const SIZE:=Vector3(.44,.16,.68)
const MASS:=.18
const STARTER_PACK_SIZE:=Vector3(.44,.070,.68)
const STARTER_PACK_MASS:=.080
const THICK:=.003
const MIN_IMPULSE:=.055 # design seam-yield threshold, not measured corrugated board data
const MIN_ENERGY:=.055
var previous_velocity:=Vector3.ZERO
var previous_spin:=Vector3.ZERO
var reported:=false
var prior_velocity:=Vector3.ZERO
var prior_spin:=Vector3.ZERO
var target:Node3D
var game:Node3D
var board:Material
var parked_velocity:=Vector3.ZERO
var parked_spin:=Vector3.ZERO
var parked:=true
var physical_dimensions:=SIZE
var physical_recipe:="standard_carton"
# Optional independent evidence only, not a physical feature.
var cadence_forensic:=false
var cadence_last_direct_tick:=-1000000
var solver_queue_enabled:=false
var solver_snapshot_step:=-1
var solver_snapshot:Dictionary={}

# Authored opening packs are physically lower and lighter than the standard
# 180g carton. Selection is static geography and explicit feature state;
# never tire type, heading, observed trajectory, score or live motion.
static func starter_pack_allowed(owner_target:Node3D)->bool:
	if not ExperimentalFeatures.runtime_requested(&"irish_starter_flat_cartons") or not ExperimentalFeatures.unavailable_reason(&"irish_starter_flat_cartons").is_empty():return false
	if not ExperimentalFeatures.runtime_requested(&"irish_starter_playfield"):return false
	if not is_instance_valid(owner_target):return false
	var world:=owner_target.get_parent().get_parent()
	if not is_instance_valid(world) or not "regional_profile" in world or int(world.get("biome"))!=0:return false
	var profile:Variant=world.get("regional_profile")
	var actual_dingle:bool=world.has_method("has_actual_dingle_c") and bool(world.call("has_actual_dingle_c")) and ExperimentalFeatures.runtime_requested(&"irish_actual_dingle_targets_review") and bool(owner_target.get_meta("dingle_actual_placement",false)) and str(owner_target.get_meta("dingle_actual_recipe",""))=="carton" and str(owner_target.get("target_id")).begins_with("B0-DINGLE-PROP-")
	if (not profile is IrishRegionalTerrain or profile is IrishMappedTerrain) and not actual_dingle:return false
	var owner_game:=world.get_parent()
	if not is_instance_valid(owner_game) or not "next_gen_career" in owner_game or not "exploration_mode" in owner_game or not "career" in owner_game:return false
	var career:Variant=owner_game.get("career")
	if not bool(owner_game.get("next_gen_career")) or bool(owner_game.get("exploration_mode")) or career==null or int(career.mode)!=CareerProgress.Mode.CAREER:return false
	if actual_dingle:return true
	var id:=str(owner_target.get("target_id"))
	var p:=owner_target.position
	return (id.begins_with("B0-STARTER-") or id.begins_with("B0-SITE-")) and p.x>=-12. and p.x<=45. and absf(p.z)<=50.

# New preview applies only to actual ordinary Irish starter field cartons.
# No change to physical recipe eligibility (including standard later boxes).
static func starter_carton_art_allowed(owner_target:Node3D)->bool:
	if not ExperimentalFeatures.runtime_requested(&"irish_starter_carton_art_review") or not ExperimentalFeatures.unavailable_reason(&"irish_starter_carton_art_review").is_empty():return false
	if not ExperimentalFeatures.runtime_requested(&"irish_starter_playfield") or not is_instance_valid(owner_target):return false
	var world:=owner_target.get_parent().get_parent()
	if not is_instance_valid(world) or not "regional_profile" in world or int(world.get("biome"))!=0:return false
	var profile:Variant=world.get("regional_profile")
	var actual_dingle:bool=world.has_method("has_actual_dingle_c") and bool(world.call("has_actual_dingle_c")) and ExperimentalFeatures.runtime_requested(&"irish_actual_dingle_targets_review") and bool(owner_target.get_meta("dingle_actual_placement",false)) and str(owner_target.get_meta("dingle_actual_recipe",""))=="carton" and str(owner_target.get("target_id")).begins_with("B0-DINGLE-PROP-")
	if (not profile is IrishRegionalTerrain or profile is IrishMappedTerrain) and not actual_dingle:return false
	var owner_game:=world.get_parent()
	if not is_instance_valid(owner_game) or not "next_gen_career" in owner_game or not "exploration_mode" in owner_game or not "career" in owner_game:return false
	var career:Variant=owner_game.get("career")
	if not bool(owner_game.get("next_gen_career")) or bool(owner_game.get("exploration_mode")) or career==null or int(career.mode)!=CareerProgress.Mode.CAREER:return false
	if actual_dingle:return true
	var id:=str(owner_target.get("target_id"))
	return id.begins_with("B0-STARTER-") or id.begins_with("B0-SITE-")

static func panels(dimensions:Vector3=SIZE,total_mass:float=MASS)->Array[Dictionary]:
	var ends:Vector3=dimensions
	var out:Array[Dictionary]=[]
	for axis in 3:
		var panel_size:=ends
		panel_size[axis]=THICK
		for other in range(axis):panel_size[other]-=2.0*THICK
		for sign_value in [-1.0,1.0]:
			var offset:=Vector3.ZERO
			offset[axis]=sign_value*(ends[axis]-THICK)*.5
			out.append({"size":panel_size,"offset":offset,"mass":panel_size.x*panel_size.y*panel_size.z})
	var volume:=0.0
	for panel in out:volume+=float(panel.mass)
	for panel in out:panel.mass=float(panel.mass)*total_mass/volume
	return out

static func box_inertia(m:float,s:Vector3)->Vector3:
	return m/12.0*Vector3(s.y*s.y+s.z*s.z,s.x*s.x+s.z*s.z,s.x*s.x+s.y*s.y)

static func shell_inertia(dimensions:Vector3=SIZE,total_mass:float=MASS)->Vector3:
	var result:=Vector3.ZERO
	for p in panels(dimensions,total_mass):
		var r:Vector3=p.offset
		result+=box_inertia(p.mass,p.size)+float(p.mass)*Vector3(r.y*r.y+r.z*r.z,r.x*r.x+r.z*r.z,r.x*r.x+r.y*r.y)
	return result

func build(owner_target:Node3D)->void:
	target=owner_target
	game=owner_target.get_parent().get_parent().get_parent()
	cadence_forensic=OS.get_cmdline_user_args().has("--irish-carton-cadence-forensic")
	solver_queue_enabled=game._carton_solver_queue_enabled()
	name="MovableCarton"
	mass=MASS
	if starter_pack_allowed(owner_target):
		physical_dimensions=STARTER_PACK_SIZE
		physical_recipe="starter_flat_pack"
		mass=STARTER_PACK_MASS
		# Preserve actual bottom seating on the authored ground normal, not
		# levitating the lower hull in the former standard-carton envelope.
		position.y-=(SIZE.y-physical_dimensions.y)*.5
		owner_target.set("career_light_mass",mass)
	inertia=shell_inertia(STARTER_PACK_SIZE,STARTER_PACK_MASS) if physical_recipe=="starter_flat_pack" else shell_inertia()
	freeze=true
	collision_layer=2
	collision_mask=1|4|8|2
	contact_monitor=true
	max_contacts_reported=12
	continuous_cd=true
	body_entered.connect(_contact_entered)
	linear_damp=.15
	angular_damp=.22
	var physical:=PhysicsMaterial.new()
	physical.friction=.36 if physical_recipe=="starter_flat_pack" else .78
	physical.bounce=.015 if physical_recipe=="starter_flat_pack" else .025
	physics_material_override=physical
	var collision:=CollisionShape3D.new()
	var hull:=BoxShape3D.new()
	hull.size=physical_dimensions
	collision.shape=hull
	add_child(collision)
	var reviewed:=starter_carton_art_allowed(owner_target)
	var refined:=CartonSurfaceArt.enabled()
	var seed:=absi(hash(str(owner_target.get("target_id"))))
	board=IrishStarterCartonArt.material(seed) if reviewed else (CartonSurfaceArt.material(seed) if refined else LabArena.material(Color("#b18c59"),0,.92))
	var parts:=panels(STARTER_PACK_SIZE,STARTER_PACK_MASS) if physical_recipe=="starter_flat_pack" else panels()
	for p in parts:add_panel_visual(self,p.size,p.offset,board)
	var tape:Material=IrishStarterCartonArt.material(seed,true) if reviewed else (CartonSurfaceArt.material(seed,true) if refined else LabArena.material(Color("#c7ac82"),0,.82))
	add_panel_visual(self,Vector3(.064,.001,physical_dimensions.z-.01),Vector3(0,physical_dimensions.y*.5+.0005,0),tape)

static func add_panel_visual(parent:Node3D,size:Vector3,offset:Vector3,material:Material,source_offset:Vector3=Vector3.ZERO,released:bool=false)->void:
	var visual:=MeshInstance3D.new()
	if material is ShaderMaterial and material.shader==IrishStarterCartonArt.SHADER:
		var original_offset:Vector3=source_offset if released else offset
		visual.mesh=IrishStarterCartonArt.mesh(size,original_offset,int(material.get_shader_parameter("pattern_seed")),released,bool(material.get_shader_parameter("tape")))
	elif CartonSurfaceArt.enabled() and material is ShaderMaterial and material.shader==CartonSurfaceArt.SHADER:
		visual.mesh=CartonSurfaceArt.mesh(size,offset,bool(material.get_shader_parameter("tape")))
	else:
		var mesh:=BoxMesh.new();mesh.size=size;visual.mesh=mesh
	visual.material_override=material
	visual.position=offset
	parent.add_child(visual)

func park(enable:bool)->void:
	if parked==enable:return
	parked=enable
	if enable:
		parked_velocity=linear_velocity
		parked_spin=angular_velocity
		freeze=true
	else:
		freeze=false
		linear_velocity=parked_velocity
		angular_velocity=parked_spin

func retire()->void:
	park(true)
	collision_layer=0
	collision_mask=0

func _cadence(kind:String,data:Dictionary)->void:
	if cadence_forensic and is_instance_valid(game) and is_instance_valid(target):game._carton_cadence_event(target,kind,data)

func _cadence_integrate(state:PhysicsDirectBodyState3D)->bool:
	if not cadence_forensic or not is_instance_valid(game) or not is_instance_valid(target):return false
	var direct_present:=false
	for i in state.get_contact_count():
		if state.get_contact_collider_object(i)==game.tire:direct_present=true
	if not direct_present and Engine.get_physics_frames()-cadence_last_direct_tick>12:return false
	var contacts:Array[Dictionary]=[]
	for i in state.get_contact_count():
		var actor:=state.get_contact_collider_object(i) as RigidBody3D
		var point:=state.get_contact_local_position(i)
		var impulse:=state.get_contact_impulse(i)
		var row:Dictionary={"index":i,"actor_valid":is_instance_valid(actor),"direct":is_instance_valid(actor) and actor==game.tire,"point":LabTrace.vec(point),"collider_point":LabTrace.vec(state.get_contact_collider_position(i)),"impulse":LabTrace.vec(impulse),"impulse_ns":impulse.length(),"normal":LabTrace.vec(state.get_contact_local_normal(i))}
		if is_instance_valid(actor):
			row["actor_name"]=str(actor.name)
			row["actor_mass_kg"]=actor.mass
			row["actor_velocity"]=LabTrace.vec(actor.linear_velocity)
			row["actor_angular"]=LabTrace.vec(actor.angular_velocity)
			var incoming:Vector3=game.pre_contact_dir*game.pre_contact_speed if actor==game.tire else actor.get_meta("incoming",actor.linear_velocity)
			var relative:=incoming-previous_velocity
			row["incoming"]=LabTrace.vec(incoming)
			row["relative_speed_mps"]=relative.length()
			row["relative_energy_j"]=.5*(mass*actor.mass/(mass+actor.mass))*relative.length_squared()
		contacts.append(row)
	_cadence("integrate_entry",{"reported":reported,"game_state":game.state,"paused":game.paused,"actual_direct_contact_present":direct_present,"actual_contact_count":state.get_contact_count(),"body_position":LabTrace.vec(state.transform.origin),"body_mass_kg":mass,"body_velocity":LabTrace.vec(state.linear_velocity),"body_angular":LabTrace.vec(state.angular_velocity),"previous_velocity":LabTrace.vec(previous_velocity),"previous_spin":LabTrace.vec(previous_spin),"prior_velocity":LabTrace.vec(prior_velocity),"prior_spin":LabTrace.vec(prior_spin),"game_pre_dir":LabTrace.vec(game.pre_contact_dir),"game_pre_speed":game.pre_contact_speed,"contacts":contacts})
	return true

func carton_solver_snapshot(step:int)->Dictionary:
	return solver_snapshot if solver_snapshot_step==step else {}

func offer_tire_solver_manifold(actor:RigidBody3D,state:PhysicsDirectBodyState3D,index:int)->void:
	if not solver_queue_enabled or reported or not is_instance_valid(game) or game.state!="RUNNING" or game.paused or actor!=game.tire:return
	var incoming:Vector3=game.pre_contact_dir*game.pre_contact_speed
	# Read both actual contact positions from the tire-side solver. The
	# collider point is this carton's point, matching its own source callback.
	game._offer_carton_solver_record(self,{"kind":"manifold","source":"tire","actor":actor,"direct":true,"point":state.get_contact_collider_position(index),"other_contact":state.get_contact_local_position(index),"normal":-state.get_contact_local_normal(index),"impulse":-state.get_contact_impulse(index),"incoming":incoming,"tire_spin_before":game.pre_contact_spin,"tire_spin":state.angular_velocity,"tire_velocity":state.linear_velocity})

func _integrate_forces(state:PhysicsDirectBodyState3D)->void:
	var cadence_sampled:bool=_cadence_integrate(state) if cadence_forensic else false
	if reported or not is_instance_valid(game) or game.state!="RUNNING" or game.paused:return
	if solver_queue_enabled:
		solver_snapshot_step=game.fixed_space_cinematic_gate.active_step
		solver_snapshot={"transform":state.transform,"body_velocity":state.linear_velocity,"body_spin":state.angular_velocity,"body_before":previous_velocity,"body_spin_before":previous_spin}
		# Retain a raw actual callback snapshot whenever a body genuinely
		# changes motion (diagnostic threshold only; never used for scoring).
		if cadence_forensic and (state.linear_velocity.distance_to(previous_velocity)>.05 or state.angular_velocity.distance_to(previous_spin)>.05):
			_cadence("queue_actual_body_snapshot",{"source_active_step":solver_snapshot_step,"actual_transform":[LabTrace.vec(state.transform.basis.x),LabTrace.vec(state.transform.basis.y),LabTrace.vec(state.transform.basis.z),LabTrace.vec(state.transform.origin)],"body_before":LabTrace.vec(previous_velocity),"body_after":LabTrace.vec(state.linear_velocity),"body_spin_before":LabTrace.vec(previous_spin),"body_spin_after":LabTrace.vec(state.angular_velocity)})
	var best:Dictionary={}
	for i in state.get_contact_count():
		var actor:=state.get_contact_collider_object(i) as RigidBody3D
		if not is_instance_valid(actor):continue
		var direct:bool=actor==game.tire
		if not direct and actor.get_parent()!=game.world.debris:continue
		var incoming:Vector3=game.pre_contact_dir*game.pre_contact_speed if direct else actor.get_meta("incoming",actor.linear_velocity)
		var relative:=incoming-previous_velocity
		var j:=state.get_contact_impulse(i).length()
		var reduced_mass:=mass*actor.mass/(mass+actor.mass)
		var energy:=.5*reduced_mass*relative.length_squared()
		if solver_queue_enabled:
			game._offer_carton_solver_record(self,{"kind":"manifold","source":"carton","actor":actor,"direct":direct,"point":state.get_contact_local_position(i),"other_contact":state.get_contact_collider_position(i),"normal":state.get_contact_local_normal(i),"impulse":state.get_contact_impulse(i),"incoming":incoming,"tire_spin_before":game.pre_contact_spin if direct else actor.angular_velocity,"tire_spin":actor.angular_velocity,"tire_velocity":actor.linear_velocity})
			continue
		if relative.length()<1.2 or j<MIN_IMPULSE or energy<MIN_ENERGY or j<=float(best.get("impulse_ns",0.0)):continue
		best={"impulse_ns":j,"evidence_type":"solver_manifold","relative_speed":relative.length(),"relative_energy_j":energy,"incoming":incoming,
			"actor":actor,"direct":direct,"contact":state.get_contact_local_position(i),"transform":state.transform,
			"body_velocity":state.linear_velocity,"body_spin":state.angular_velocity,"body_before":previous_velocity,
			"body_spin_before":previous_spin,"tire_spin_before":game.pre_contact_spin if direct else actor.angular_velocity,"tire_spin":actor.angular_velocity,"tire_velocity":actor.linear_velocity}
	prior_velocity=previous_velocity
	prior_spin=previous_spin
	previous_velocity=state.linear_velocity
	previous_spin=state.angular_velocity
	if cadence_sampled:
		_cadence("integrate_result",{"reported_before":reported,"best_exists":not best.is_empty(),"best_direct":bool(best.get("direct",false)),"best_impulse_ns":float(best.get("impulse_ns",0.)),"best_relative_speed_mps":float(best.get("relative_speed",0.)),"best_relative_energy_j":float(best.get("relative_energy_j",0.))})
	if not best.is_empty():
		reported=true
		game._light_carton_contact.call_deferred(target,best)

# Some CCD contact entries are transient and may not survive to the next
# manifold report. The genuine body-enter event plus measured carton
# momentum change gives a conservative fallback; never count a mere near miss.
func _contact_entered(actor:Node)->void:
	if cadence_forensic and is_instance_valid(game) and actor==game.tire:
		cadence_last_direct_tick=Engine.get_physics_frames()
		_cadence("direct_enter",{"reported":reported,"game_state":game.state,"paused":game.paused,"body_velocity":LabTrace.vec(linear_velocity),"body_spin":LabTrace.vec(angular_velocity),"prior_velocity":LabTrace.vec(prior_velocity),"prior_spin":LabTrace.vec(prior_spin),"previous_velocity":LabTrace.vec(previous_velocity),"game_pre_dir":LabTrace.vec(game.pre_contact_dir),"game_pre_speed":game.pre_contact_speed})
	if reported or not is_instance_valid(game) or game.state!="RUNNING" or game.paused or not actor is RigidBody3D:return
	var direct:bool=actor==game.tire
	if not direct and actor.get_parent()!=game.world.debris:return
	var incoming:Vector3=game.pre_contact_dir*game.pre_contact_speed if direct else actor.get_meta("incoming",actor.linear_velocity)
	if cadence_forensic and direct:_cadence("fallback_scheduled",{"incoming":LabTrace.vec(incoming),"prior_velocity":LabTrace.vec(prior_velocity),"prior_spin":LabTrace.vec(prior_spin)})
	if solver_queue_enabled:
		game._offer_carton_solver_record(self,{"kind":"body_enter","source":"carton","actor":actor,"direct":direct,"incoming":incoming,"before":prior_velocity,"before_spin":prior_spin})
		return
	_contact_fallback.call_deferred(actor,incoming,direct,prior_velocity,prior_spin)

func _contact_fallback(actor:RigidBody3D,incoming:Vector3,direct:bool,before:Vector3,before_spin:Vector3)->void:
	if cadence_forensic and direct:
		var rel:=incoming-before
		var energy:=.5*(mass*actor.mass/(mass+actor.mass))*rel.length_squared() if is_instance_valid(actor) else 0.
		_cadence("fallback_entry",{"reported":reported,"actor_valid":is_instance_valid(actor),"game_state":game.state if is_instance_valid(game) else "INVALID","paused":game.paused if is_instance_valid(game) else true,"before":LabTrace.vec(before),"body_velocity":LabTrace.vec(linear_velocity),"incoming":LabTrace.vec(incoming),"actual_body_delta_impulse_ns":mass*(linear_velocity-before).length(),"actual_relative_speed_mps":rel.length(),"actual_relative_energy_j":energy})
	if reported or not is_instance_valid(actor) or not is_instance_valid(game) or game.state!="RUNNING" or game.paused:return
	var relative:=incoming-before
	if relative.length()<1.2:return
	var j:=mass*(linear_velocity-before).length()
	var energy:=.5*(mass*actor.mass/(mass+actor.mass))*relative.length_squared()
	if j<MIN_IMPULSE or energy<MIN_ENERGY:return
	var point:=actor.global_position
	reported=true
	game._light_carton_contact(target,{"impulse_ns":j,"evidence_type":"solver_body_delta","relative_speed":relative.length(),"relative_energy_j":energy,"incoming":incoming,
		"actor":actor,"direct":direct,"contact":point,"transform":global_transform,"body_velocity":linear_velocity,"body_spin":angular_velocity,"body_before":before,
		"body_spin_before":before_spin,"tire_spin_before":game.pre_contact_spin if direct else actor.angular_velocity,"tire_spin":actor.angular_velocity,"tire_velocity":actor.linear_velocity})
