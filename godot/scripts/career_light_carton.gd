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
	if not profile is IrishRegionalTerrain or profile is IrishMappedTerrain:return false
	var owner_game:=world.get_parent()
	if not is_instance_valid(owner_game) or not "next_gen_career" in owner_game or not "exploration_mode" in owner_game or not "career" in owner_game:return false
	var career:Variant=owner_game.get("career")
	if not bool(owner_game.get("next_gen_career")) or bool(owner_game.get("exploration_mode")) or career==null or int(career.mode)!=CareerProgress.Mode.CAREER:return false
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
	if not profile is IrishRegionalTerrain or profile is IrishMappedTerrain:return false
	var owner_game:=world.get_parent()
	if not is_instance_valid(owner_game) or not "next_gen_career" in owner_game or not "exploration_mode" in owner_game or not "career" in owner_game:return false
	var career:Variant=owner_game.get("career")
	if not bool(owner_game.get("next_gen_career")) or bool(owner_game.get("exploration_mode")) or career==null or int(career.mode)!=CareerProgress.Mode.CAREER:return false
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

func _integrate_forces(state:PhysicsDirectBodyState3D)->void:
	if reported or not is_instance_valid(game) or game.state!="RUNNING" or game.paused:return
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
		if relative.length()<1.2 or j<MIN_IMPULSE or energy<MIN_ENERGY or j<=float(best.get("impulse_ns",0.0)):continue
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
