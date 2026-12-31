class_name CareerLightCarton
extends RigidBody3D
## Empty, folded recyclable produce carton, a movable finite-mass shell.
## The collision envelope matches the closed outside dimensions. Once a real
## solver contact exceeds the weak seam yield, panels detach with the actual
## body's post-contact linear/angular momentum, not an extra launch impulse.
const SIZE:=Vector3(.44,.16,.68)
const MASS:=.18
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
# QA-only actual manifold receipt; no contact selection or body write.
var manifold_diagnostic:=false

static func panels()->Array[Dictionary]:
	var ends:Vector3=SIZE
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
	for panel in out:panel.mass=float(panel.mass)*MASS/volume
	return out

static func box_inertia(m:float,s:Vector3)->Vector3:
	return m/12.0*Vector3(s.y*s.y+s.z*s.z,s.x*s.x+s.z*s.z,s.x*s.x+s.y*s.y)

static func shell_inertia()->Vector3:
	var result:=Vector3.ZERO
	for p in panels():
		var r:Vector3=p.offset
		result+=box_inertia(p.mass,p.size)+float(p.mass)*Vector3(r.y*r.y+r.z*r.z,r.x*r.x+r.z*r.z,r.x*r.x+r.y*r.y)
	return result

func build(owner_target:Node3D)->void:
	target=owner_target
	game=owner_target.get_parent().get_parent().get_parent()
	var diagnostic_args:=OS.get_cmdline_user_args()
	if "--carton-manifold-diagnostic" in diagnostic_args and "--no-carton-manifold-diagnostic" not in diagnostic_args:
		for arg:String in diagnostic_args:
			if arg.begins_with("--carton-manifold-diagnostic-target=") and arg.trim_prefix("--carton-manifold-diagnostic-target=")==str(owner_target.get("target_id")):
				manifold_diagnostic=true
	name="MovableCarton"
	mass=MASS
	inertia=shell_inertia()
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
	physical.friction=.78
	physical.bounce=.025
	physics_material_override=physical
	var collision:=CollisionShape3D.new()
	var hull:=BoxShape3D.new()
	hull.size=SIZE
	collision.shape=hull
	add_child(collision)
	var refined:=CartonSurfaceArt.enabled()
	var seed:=absi(hash(str(owner_target.get("target_id"))))
	board=CartonSurfaceArt.material(seed) if refined else LabArena.material(Color("#b18c59"),0,.92)
	for p in panels():add_panel_visual(self,p.size,p.offset,board)
	var tape:Material=CartonSurfaceArt.material(seed,true) if refined else LabArena.material(Color("#c7ac82"),0,.82)
	add_panel_visual(self,Vector3(.064,.001,SIZE.z-.01),Vector3(0,SIZE.y*.5+.0005,0),tape)

static func add_panel_visual(parent:Node3D,size:Vector3,offset:Vector3,material:Material)->void:
	var visual:=MeshInstance3D.new()
	if CartonSurfaceArt.enabled() and material is ShaderMaterial and material.shader==CartonSurfaceArt.SHADER:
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

func _integrate_forces(state:PhysicsDirectBodyState3D)->void:
	if reported or not is_instance_valid(game) or game.state!="RUNNING" or game.paused:return
	var best:Dictionary={}
	var diagnostic_selected_index:=-1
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
		if relative.length()<1.2 or j<MIN_IMPULSE or energy<MIN_ENERGY or j<=float(best.get("impulse_ns",0.0)):continue
		diagnostic_selected_index=i
		best={"impulse_ns":j,"evidence_type":"solver_manifold","relative_speed":relative.length(),"relative_energy_j":energy,"incoming":incoming,
			"actor":actor,"direct":direct,"contact":state.get_contact_local_position(i),"transform":state.transform,
			"body_velocity":state.linear_velocity,"body_spin":state.angular_velocity,"body_before":previous_velocity,
			"body_spin_before":previous_spin,"tire_spin_before":game.pre_contact_spin if direct else actor.angular_velocity,"tire_spin":actor.angular_velocity,"tire_velocity":actor.linear_velocity}
	prior_velocity=previous_velocity
	prior_spin=previous_spin
	previous_velocity=state.linear_velocity
	previous_spin=state.angular_velocity
	if not best.is_empty():
		reported=true
		game._light_carton_contact.call_deferred(target,best)
		# Observe the same actual direct-state snapshot after the original
		# selection and dispatch. No sorting/filtering or receipt substitution.
		if manifold_diagnostic:
			var witness:=_diagnostic_manifold(state,best,diagnostic_selected_index)
			game.event.call_deferred("career_carton_manifold_diagnostic",witness)

func _diagnostic_manifold(state:PhysicsDirectBodyState3D,selected:Dictionary,selected_index:int)->Dictionary:
	var contacts:Array[Dictionary]=[]
	var before:Vector3=selected.body_before
	for i in state.get_contact_count():
		var object:=state.get_contact_collider_object(i)
		var rigid:=object as RigidBody3D
		var direct:bool=is_instance_valid(rigid) and rigid==game.tire
		var debris:bool=is_instance_valid(rigid) and rigid.get_parent()==game.world.debris
		var impulse:=state.get_contact_impulse(i)
		var incoming:=Vector3.ZERO
		var speed_mps:=0.
		var energy_j:=0.
		var eligible:=false
		if direct or debris:
			incoming=game.pre_contact_dir*game.pre_contact_speed if direct else rigid.get_meta("incoming",rigid.linear_velocity)
			var relative:=incoming-before
			speed_mps=relative.length()
			energy_j=.5*(mass*rigid.mass/(mass+rigid.mass))*relative.length_squared()
			eligible=speed_mps>=1.2 and impulse.length()>=MIN_IMPULSE and energy_j>=MIN_ENERGY
		var identity:Dictionary={"name":str(object.name) if object is Node else "","path":str(object.get_path()) if object is Node and object.is_inside_tree() else "","class":object.get_class() if is_instance_valid(object) else "","instance_id":state.get_contact_collider_id(i),"rid":str(state.get_contact_collider(i))}
		contacts.append({"index":i,"collider":identity,"local_shape":state.get_contact_local_shape(i),"collider_shape":state.get_contact_collider_shape(i),"local_point":LabTrace.vec(state.get_contact_local_position(i)),"collider_point":LabTrace.vec(state.get_contact_collider_position(i)),"local_normal":LabTrace.vec(state.get_contact_local_normal(i)),"raw_estimated_impulse_vec":LabTrace.vec(impulse),"raw_estimated_impulse_ns":impulse.length(),"local_contact_velocity":LabTrace.vec(state.get_contact_local_velocity_at_position(i)),"collider_contact_velocity":LabTrace.vec(state.get_contact_collider_velocity_at_position(i)),"direct":direct,"debris":debris,"original_gate_eligible":eligible,"source_incoming":LabTrace.vec(incoming),"relative_speed_mps":speed_mps,"relative_energy_j":energy_j,"selected":i==selected_index})
	return {"target":str(target.get("target_id")),"actual_physics_frame":Engine.get_physics_frames(),"reported_contact_count":state.get_contact_count(),"selected_index":selected_index,"selected_raw_estimate_ns":selected.impulse_ns,"selected_point":LabTrace.vec(selected.contact),"selected_source_actor":str(selected.actor.name),"body_before":LabTrace.vec(selected.body_before),"body_after":LabTrace.vec(selected.body_velocity),"body_spin_before":LabTrace.vec(selected.body_spin_before),"body_spin_after":LabTrace.vec(selected.body_spin),"contacts":contacts,"diagnostic_only":true,"selection_unchanged":true}

# Some CCD contact entries are transient and may not survive to the next
# manifold report. The genuine body-enter event plus measured carton
# momentum change gives a conservative fallback; never count a mere near miss.
func _contact_entered(actor:Node)->void:
	if reported or not is_instance_valid(game) or game.state!="RUNNING" or game.paused or not actor is RigidBody3D:return
	var direct:bool=actor==game.tire
	if not direct and actor.get_parent()!=game.world.debris:return
	var incoming:Vector3=game.pre_contact_dir*game.pre_contact_speed if direct else actor.get_meta("incoming",actor.linear_velocity)
	_contact_fallback.call_deferred(actor,incoming,direct,prior_velocity,prior_spin)

func _contact_fallback(actor:RigidBody3D,incoming:Vector3,direct:bool,before:Vector3,before_spin:Vector3)->void:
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
