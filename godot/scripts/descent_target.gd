class_name DescentTarget
extends AnimatableBody3D
const KINDS:=["TIMBER CRATE","SUPPLY BARREL","STONE CAIRN","COW SURPRISE","MOUNTAIN HARE","PIG","SHEEP","ROE DEER","RED FOX"]
const POINTS:=[150,250,350,175,225,175,200,225,225]
var kind:=0
const LIGHT_SIZE:=CareerLightCarton.SIZE
var light_body:CareerLightCarton
const MovingProp=preload("res://scripts/career_movable_prop.gd")
const PianoIntact=preload("res://scripts/career_intact_piano.gd")
var piano_body:PianoIntact
var moving_body:MovingProp
var career_light_mass:=0.0
var prop_catalog_id:=""
var prop_pieces:Array[Dictionary]=[]
var prop_mass:=0.0

func display_name()->String:
	return RegionalTargetCatalog.label(prop_catalog_id) if not prop_catalog_id.is_empty() else ("LIGHT PRODUCE CARTON" if career_light_mass>0.0 else KINDS[kind])
func impact_material_kind()->int:
	if prop_pieces.is_empty():return kind
	var biggest:Dictionary={}
	for part in prop_pieces:
		if biggest.is_empty() or part.mass>biggest.mass:biggest=part
	if biggest.role in ["metal"]:return 1
	if biggest.role in ["stone","ice"]:return 2
	return 0
var target_id: String
var broken:=false
var mat: StandardMaterial3D
var trim: StandardMaterial3D
var graze_origin:=Vector3.ZERO
var graze_rotation:=Vector3.ZERO
var graze_phase:=0.0
var head_rig: Node3D
var leg_rigs: Array[Node3D]=[]
var tail_rig: Node3D
var animal_model: Node3D
var animal_animation: AnimationPlayer
var animal_skeleton: Skeleton3D
var ragdoll: WildlifeRagdoll
# recovered only denotes the existing weak, unscored-repeat startle path.
var recovered:=false
var knocked_down:=false
var inert_body:RigidBody3D
var inert_visual_offset:=Transform3D.IDENTITY
var inert_saved_motion:Dictionary={}
var inert_pause:=false
var inert_parked:=false
var inert_frozen:=false
var startle_time:=-1.0
var startle_from:=Vector3.ZERO
var startle_away:=Vector3.RIGHT
var startle_distance:=0.0
var reaction_direction:=Vector3.RIGHT
signal wildlife_downed
const ANIMAL_MASSES=[260.0,3.8,100.0,62.0,34.0,7.0]
const CAREER_HOLSTEIN_MASS:=680.0
var animal_mass_override:=0.0
var animal_proxy_z:=0.0

func set_career_physical_scale()->void:
	if kind!=3:return
	animal_mass_override=CAREER_HOLSTEIN_MASS
	# Licensed skinned rest bounds z=-1.056..1.469m.
	animal_proxy_z=.2067
	for c in get_children():
		if c is CollisionShape3D and c.shape is BoxShape3D:
			c.position.z=animal_proxy_z
			break

func physical_animal_mass()->float:
	return animal_mass_override if animal_mass_override>0.0 else float(ANIMAL_MASSES[kind-3])

func animal_proxy_center()->Vector3:
	return Vector3(0,ANIMAL_SIZES[kind-3].y*.5-.53,animal_proxy_z)
var animal_clip: String
var clip_time:=0.0
var last_animation_tick: int=-1
var gait_velocity:=Vector3.ZERO
var gait_last_time:=-1.0
var gait_animation_time:=-1.0
var gait_blend_from: Array[Transform3D]=[]
var gait_blend_elapsed:=1.0
var hoof_ground_corrections:=0
var hoof_ground_max_error:=0.0
const ANIMAL_MODELS = ["dairy-cow","mountain-hare","pig","sheep","roe-deer","red-fox"]
const ANIMAL_SIZES = [Vector3(0.75,1.50,2.52),Vector3(0.20,0.45,0.45),Vector3(0.54,0.77,1.79),Vector3(0.50,0.85,1.21),Vector3(0.29,1.24,1.16),Vector3(0.19,0.61,1.09)]
const ANIMAL_IDLE = ["graze","idle","root","graze","graze","idle"]
const ANIMAL_MOVE = ["walk","hop","walk","walk","walk","walk"]

func _ready() -> void:
	sync_to_physics=false
	graze_origin=position
	graze_rotation=rotation
	graze_phase=float(abs(target_id.hash())%1000)*0.016
	collision_layer=2
	collision_mask=4|8
	mat=LabArena.material([Color("#886044"),Color("#365f85"),Color("#7e8583"),Color("#e7e0ce"),Color("#b28c5e"),Color("#bd9787"),Color("#d4cfc3"),Color("#896644"),Color("#c46e39")][kind],0.65 if kind==1 else 0.0,0.76)
	trim=LabArena.material(Color("#343232"),0.7,0.56)
	if career_light_mass>0.0:
		# The logical stable target ID remains on this node. Its only
		# physical shape/visual belongs to the actual movable 180g carton.
		collision_layer=0
		collision_mask=0
		light_body=CareerLightCarton.new()
		add_child(light_body)
		light_body.build(self)
		return
	# WIP only: real ordinary crates and barrels displace under the solver
	# even below the material yield threshold. Catalog objects retain their
	# separately authored finite-fragment behavior until reviewed.
	if kind in [0,1] and prop_catalog_id.is_empty() and MovingProp.enabled():
		var game=get_parent().get_parent().get_parent()
		if is_instance_valid(game) and "next_gen_career" in game and game.next_gen_career:
			collision_layer=0;collision_mask=0
			moving_body=MovingProp.new()
			moving_body.name="MovableSteelDrum" if kind==1 else "MovableTimberCrate"
			add_child(moving_body)
			moving_body.setup(kind==1,RegionalTargetCatalog.material("metal" if kind==1 else "wood"))
			moving_body.solver_contact.connect(game._moving_prop_contact.bind(self))
			return
	var shape:=CollisionShape3D.new()
	if kind<3 and not prop_catalog_id.is_empty():
		prop_pieces=RegionalTargetCatalog.build(prop_catalog_id)
		# Only the authored Irish piano, explicitly requested desktop career.
		# Any recipe mismatch keeps the original unmodified proxy.
		if kind==0 and prop_catalog_id==PianoIntact.RECIPE and PianoIntact.enabled():
			var game=get_parent().get_parent().get_parent()
			if is_instance_valid(game) and "next_gen_career" in game and game.next_gen_career and game.biome==0:
				var candidate:=PianoIntact.new()
				if candidate.setup(prop_pieces):
					piano_body=candidate
					prop_mass=candidate.mass
					collision_layer=0;collision_mask=0
					add_child(piano_body)
					piano_body.solver_contact.connect(game._intact_piano_contact.bind(self))
					shape.free()
					return
				candidate.free()
				set_meta("finite_piano_setup_rejected",true)
		for part in prop_pieces:
			prop_mass+=part.mass
			var mi:=MeshInstance3D.new()
			mi.mesh=part.mesh;mi.material_override=part.material
			mi.transform=part.transform;mi.scale=part.scale
			add_child(mi)
			var collider:=CollisionShape3D.new()
			collider.shape=part.shape;collider.transform=part.transform
			add_child(collider)
		if not prop_pieces.is_empty():
			shape.free()
			return
	if kind>=3:
		add_to_group("wildlife_proxy")
		var animal_shape:=BoxShape3D.new()
		animal_shape.size=ANIMAL_SIZES[kind-3]
		shape.shape=animal_shape
		shape.position.y=animal_shape.size.y*0.5-0.53
		_animal()
	elif kind==1:
		var cylinder:=CylinderShape3D.new()
		cylinder.radius=0.42
		cylinder.height=1.0
		shape.shape=cylinder
		if ResourceLoader.exists("res://assets/models/barrel.glb"):
			var prop: Node3D=load("res://assets/models/barrel.glb").instantiate()
			add_child(prop)
			WebProfile.optimize_visual_tree(prop,650,true)
			prop.scale=Vector3(1.38,1.10,1.38)
			prop.position=Vector3(0,-0.5,0)
		else:
			var barrel:=CylinderMesh.new()
			barrel.top_radius=0.42
			barrel.bottom_radius=0.42
			barrel.height=1.0
			visual(barrel,Vector3.ZERO,mat)
			for h in [-0.38,0.0,0.38]:
				var rim:=CylinderMesh.new()
				rim.top_radius=0.45
				rim.bottom_radius=0.45
				rim.height=0.065
				visual(rim,Vector3(0,h,0),trim)
	else:
		var box:=BoxShape3D.new()
		box.size=Vector3(0.96,1.0,0.96)
		shape.shape=box
		var cube:=BoxMesh.new()
		cube.size=box.size
		if kind==0 and ResourceLoader.exists("res://assets/models/crate.glb"):
			var prop: Node3D=load("res://assets/models/crate.glb").instantiate()
			add_child(prop)
			WebProfile.optimize_visual_tree(prop,650,true)
			prop.scale=Vector3(1.81,2.13,0.82)
			prop.position=Vector3(0,-0.47,0)
		elif kind==2 and ResourceLoader.exists("res://assets/models/boulder.glb"):
			var prop: Node3D=load("res://assets/models/boulder.glb").instantiate()
			add_child(prop)
			WebProfile.optimize_visual_tree(prop,650,true)
			prop.scale=Vector3(0.78,1.0,0.58)
			prop.position=Vector3(0,-0.45,0)
		else:
			visual(cube,Vector3.ZERO,mat)
		if kind==0 and not ResourceLoader.exists("res://assets/models/crate.glb"):
			for z in [-0.49,0.49]:
				for y in [-0.35,0.35]:
					var bar:=BoxMesh.new()
					bar.size=Vector3(1.02,0.11,0.05)
					visual(bar,Vector3(0,y,z),trim)
				for x in [-0.33,0.33]:
					var bar:=BoxMesh.new()
					bar.size=Vector3(0.13,0.84,0.05)
					visual(bar,Vector3(x,0,z),trim)
		elif kind==2 and not ResourceLoader.exists("res://assets/models/boulder.glb"):
			for h in [-0.29,0.03,0.35]:
				var ledge:=BoxMesh.new()
				ledge.size=Vector3(1.02,0.08,1.02)
				visual(ledge,Vector3(0,h,0),trim)
	add_child(shape)

func _oval(size: Vector3,pos: Vector3,m: Material,parent: Node3D=null) -> MeshInstance3D:
	var shape:=SphereMesh.new()
	shape.radius=0.5
	shape.height=1.0
	shape.radial_segments=24
	shape.rings=12
	var mi:=MeshInstance3D.new()
	mi.mesh=shape
	mi.material_override=m
	mi.position=pos
	mi.scale=size
	(self if parent==null else parent).add_child(mi)
	return mi

func _animal() -> void:
	var model_path: String="res://assets/models/"+ANIMAL_MODELS[kind-3]+".glb"
	var scene: PackedScene=load(model_path) if ResourceLoader.exists(model_path) else null
	if scene!=null:
		animal_model=scene.instantiate()
		add_child(animal_model)
		WebProfile.optimize_visual_tree(animal_model,1500,true)
		animal_model.position.y=-0.53
		animal_animation=animal_model.find_child("AnimationPlayer",true,false) as AnimationPlayer
		var skeletons:=animal_model.find_children("*","Skeleton3D",true,false)
		if not skeletons.is_empty(): animal_skeleton=skeletons[0] as Skeleton3D
		if is_instance_valid(animal_animation):
			animal_animation.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			_set_animal_clip(ANIMAL_IDLE[kind-3],graze_phase)
		return
	var dark:=LabArena.material(Color("#25292a"),0.0,0.9)
	var muzzle:=LabArena.material(Color("#bba09a") if kind==3 else Color("#bc9a78"),0.0,0.86)
	var fur:=mat
	head_rig=Node3D.new()
	add_child(head_rig)
	tail_rig=Node3D.new()
	add_child(tail_rig)
	if kind==3:
		_oval(Vector3(1.32,0.62,0.57),Vector3(-0.15,0.16,0),fur)
		_oval(Vector3(0.54,0.51,0.52),Vector3(0.31,0.24,0),fur)
		head_rig.position=Vector3(0.37,0.28,0)
		_oval(Vector3(0.45,0.48,0.42),Vector3(0.20,0.06,0),fur,head_rig)
		_oval(Vector3(0.28,0.23,0.40),Vector3(0.40,-0.06,0),muzzle,head_rig)
		for z in [-0.24,0.24]:
			_oval(Vector3(0.22,0.12,0.12),Vector3(0.24,0.23,z),dark,head_rig)
			_oval(Vector3(0.065,0.065,0.045),Vector3(0.33,0.12,z*0.84),dark,head_rig)
			_oval(Vector3(0.045,0.063,0.055),Vector3(0.49,-0.04,z*0.48),dark,head_rig)
			for x in [-0.49,0.22]:
				var leg:=Node3D.new()
				add_child(leg)
				leg.position=Vector3(x,-0.005,z*0.75)
				leg_rigs.append(leg)
				_oval(Vector3(0.16,0.52,0.16),Vector3(0,-0.24,0),fur,leg)
				_oval(Vector3(0.14,0.13,0.15),Vector3(0,-0.49,0),dark,leg)
			_oval(Vector3(0.38,0.31,0.075),Vector3(-0.34,0.20,z),dark)
			_oval(Vector3(0.22,0.19,0.065),Vector3(0.17,0.08,z),dark)
		tail_rig.position=Vector3(-0.75,0.27,0)
		_oval(Vector3(0.09,0.49,0.08),Vector3(-0.04,-0.18,0),fur,tail_rig).rotation.z=-0.26
		_oval(Vector3(0.13,0.16,0.12),Vector3(-0.11,-0.42,0),dark,tail_rig)
	else:
		_oval(Vector3(0.65,0.50,0.42),Vector3(-0.11,-0.08,0),fur)
		head_rig.position=Vector3(0.18,0.13,0)
		_oval(Vector3(0.30,0.32,0.31),Vector3(0.05,0.07,0),fur,head_rig)
		_oval(Vector3(0.18,0.17,0.18),Vector3(-0.45,0.0,0),LabArena.material(Color("#efeee9"),0.0,0.9))
		for z in [-0.12,0.12]:
			_oval(Vector3(0.11,0.55,0.12),Vector3(0.0,0.34,z),fur,head_rig).rotation.z=0.25
			_oval(Vector3(0.07,0.38,0.05),Vector3(0.02,0.34,z*1.16),muzzle,head_rig).rotation.z=0.25
			_oval(Vector3(0.06,0.07,0.06),Vector3(0.13,0.10,z),dark,head_rig)
			var leg:=Node3D.new()
			add_child(leg)
			leg.position=Vector3(-0.12,-0.26,z)
			leg_rigs.append(leg)
			_oval(Vector3(0.28,0.19,0.19),Vector3(0,-0.10,0),fur,leg)

func _set_animal_clip(clip: String, at: float) -> void:
	if not is_instance_valid(animal_animation) or not animal_animation.has_animation(clip): return
	if animal_clip!=clip or animal_animation.current_animation!=clip:
		animal_clip=clip
		animal_animation.play(clip)
	clip_time=fposmod(at,animal_animation.get_animation(clip).length)
	if is_instance_valid(animal_skeleton): animal_skeleton.reset_bone_poses()
	animal_animation.seek(clip_time,true)

func startle_from_contact(incoming:Vector3,impulse:float)->void:
	# An underpowered hit does not toss a large animal. Show a short
	# exaggerated self-propelled avoidance step using the licensed gait.
	# Clear the scored proxy so the same encounter cannot farm points.
	if broken:return
	startle_from=position
	startle_away=Vector3(incoming.x,0,incoming.z).normalized()
	if startle_away.length_squared()<.01:startle_away=Vector3.RIGHT
	startle_distance=clampf(.62+impulse/maxf(physical_animal_mass(),1.0)*.8,.62,1.4)
	startle_time=0.0
	broken=true
	recovered=true
	collision_layer=0
	collision_mask=0
	show()

func graze(t: float) -> void:
	if knocked_down or (broken and not recovered): return
	if startle_time>=0.0:
		var old_position:=global_position
		var dt:=maxf(0.0,t-gait_last_time) if gait_last_time>=0.0 else 0.0
		gait_last_time=t
		startle_time+=minf(dt,.10)
		var mountain:=get_parent().get_parent() as MountainWorld
		var move_t:=smoothstep(0.0,.95,startle_time)
		var p:=startle_from+startle_away*startle_distance*move_t
		if is_instance_valid(mountain) and not mountain.outside_map(p) and not mountain.in_lake(p.x,p.z):
			var n:=mountain.normal_at(p.x,p.z)
			var f:=startle_away.slide(n).normalized()
			if f.length_squared()>.1:basis=Basis(n.cross(f).normalized(),n,f)
			position=Vector3(p.x,mountain.height(p.x,p.z),p.z)+n*.53
		if is_instance_valid(animal_animation):
			# The already-cleared weak-contact proxy has its own authored
			# avoidance motion. Match the visual stride to its *actual*
			# displacement (including terrain/blocked moves), not the
			# stale pre-contact grazing velocity. Do not alter the route,
			# score, mask, or collision solver's gait_velocity witness.
			var motion_speed:=global_position.distance_to(old_position)/dt if dt>0.0001 else 0.0
			_animate_gait(ANIMAL_MOVE[kind-3],t,mountain,true,motion_speed)
		if startle_time>=.95:
			startle_time=-1.0
			graze_origin=position
			graze_rotation=rotation
			gait_blend_elapsed=1.0
		return
	var old:=global_position
	var dt:=t-gait_last_time if gait_last_time>=0.0 else 0.0
	gait_last_time=t
	if is_instance_valid(animal_animation):
		# Walk a short continuous curved route instead of sliding between
		# points or snapping 180 degrees at the end of a straight path.
		var phase:=fposmod(t+graze_phase,16.0)
		var walk:=phase>=10.0
		var forward:=Vector3(sin(graze_rotation.y),0,cos(graze_rotation.y))
		var side:=Vector3(forward.z,0,-forward.x)
		var radius: float=[0.78,0.25,0.57,0.52,0.62,0.85][kind-3]
		var angle:=TAU*clampf((phase-10.0)/6.0,0.0,1.0)
		var path_offset:=radius*(forward*sin(angle)+side*(1.0-cos(angle)))
		var direction: Vector3=(forward*cos(angle)+side*sin(angle)).normalized()
		position=graze_origin+path_offset
		var mountain: MountainWorld=get_parent().get_parent() as MountainWorld
		if mountain!=null:
			var normal:=mountain.normal_at(position.x,position.z)
			var tangent:=direction.slide(normal).normalized()
			if tangent.length_squared()<0.1: tangent=direction
			basis=Basis(normal.cross(tangent).normalized(),normal,tangent)
			# Model origin is at the hooves; the target's pivot is .53 m up.
			position=Vector3(position.x,mountain.height(position.x,position.z),position.z)+normal*0.53
		else: rotation.y=atan2(direction.x,direction.z)
		gait_velocity=((global_position-old)/dt).limit_length(2.0) if dt>0.0001 else Vector3.ZERO
		var animation_tick:=int(t*(12.0 if WebProfile.compatibility() else 30.0))
		if animation_tick!=last_animation_tick:
			last_animation_tick=animation_tick
			var clip: String=ANIMAL_MOVE[kind-3] if walk else ("idle" if phase>=7.0 and animal_animation.has_animation("idle") else ANIMAL_IDLE[kind-3])
			_animate_gait(clip,t,mountain,walk)
		return
	if not is_instance_valid(head_rig): return
	# Root motion is bounded to a tiny grazing patch; the actual moving
	# collision body follows it, rather than animating a ghost around a static hitbox.
	var cycle:=t*0.6+graze_phase
	var travel:=0.18 if kind==3 else 0.24
	position=graze_origin+Vector3(sin(cycle)*travel,0,cos(cycle*0.7)*travel*0.6)
	rotation.y=graze_rotation.y+0.12*sin(cycle)
	head_rig.rotation.z=-0.18-0.18*sin(cycle*1.3) if kind==3 else 0.12*sin(t*3.0+graze_phase)
	head_rig.rotation.y=0.12*sin(cycle*1.8)
	for i in leg_rigs.size():
		leg_rigs[i].rotation.z=0.10*sin(t*2.7+graze_phase+float(i)*PI)
	tail_rig.rotation.x=0.3*sin(t*3.5+graze_phase)
	gait_velocity=((global_position-old)/dt).limit_length(2.0) if dt>0.0001 else Vector3.ZERO

# Capture the actual local transforms rather than a synthetic pose clip when
# the skeleton is under physics or recovering. This makes replay exact.
func _bone_transforms() -> Array[Transform3D]:
	var transforms: Array[Transform3D]=[]
	if is_instance_valid(animal_skeleton):
		for index in animal_skeleton.get_bone_count():
			transforms.append(animal_skeleton.get_bone_pose(index))
	return transforms

func _apply_bone_transforms(transforms: Array) -> void:
	if not is_instance_valid(animal_skeleton): return
	for index in mini(transforms.size(),animal_skeleton.get_bone_count()):
		var bone: Transform3D=transforms[index]
		animal_skeleton.set_bone_pose_position(index,bone.origin)
		animal_skeleton.set_bone_pose_rotation(index,bone.basis.get_rotation_quaternion())
		animal_skeleton.set_bone_pose_scale(index,bone.basis.get_scale())
	animal_skeleton.force_update_all_bone_transforms()

func begin_impact(velocity: Vector3, impulse: float, impact_point: Vector3=Vector3.INF, base_velocity: Vector3=Vector3.ZERO, coupled_impulse: Vector3=Vector3.INF,internal_energy_budget:float=INF) -> bool:
	if knocked_down:return false
	knocked_down=true;recovered=false;startle_time=-1.0
	if not is_instance_valid(animal_skeleton):
		_fallback_inert(velocity,impulse,impact_point,base_velocity,coupled_impulse)
		return false
	reaction_direction=Vector3(velocity.x,0,velocity.z).normalized()
	if reaction_direction.length_squared()<0.001: reaction_direction=Vector3.RIGHT
	ragdoll=WildlifeRagdoll.new()
	ragdoll.name="ImpactRagdoll"
	add_child(ragdoll)
	if not ragdoll.initialize(animal_skeleton,ANIMAL_SIZES[kind-3],physical_animal_mass(),velocity,impulse,impact_point,base_velocity,coupled_impulse,internal_energy_budget):
		ragdoll.release()
		ragdoll=null
		_fallback_inert(velocity,impulse,impact_point,base_velocity,coupled_impulse)
		return false
	show()
	return true

func impact_step(delta:float)->void:
	if not knocked_down:return
	if is_instance_valid(ragdoll):
		if ragdoll.step(delta):_compact_inert()
	elif is_instance_valid(inert_body) and not inert_pause:
		global_transform=inert_body.global_transform*inert_visual_offset
		gait_velocity=Vector3.ZERO

func _compact_inert()->void:
	if not is_instance_valid(ragdoll):return
	ragdoll.sync_skeleton()
	var body:=ragdoll.compound(self)
	if body==null:return
	ragdoll=null
	_set_inert_body(body)

func _set_inert_body(body:RigidBody3D)->void:
	inert_body=body;inert_body.name="InertAnimal_"+target_id;inert_body.set_meta("wildlife_target_id",target_id);inert_visual_offset=body.global_transform.affine_inverse()*global_transform
	gait_velocity=Vector3.ZERO
	show()
	# Manual source animation remains on its exact final solver bone pose.
	# No idle/walk clip, no repositioning, no restoration of the scored proxy.
	wildlife_downed.emit()

func _fallback_inert(velocity:Vector3,impulse:float,impact_point:Vector3,base_velocity:Vector3,coupled_impulse:Vector3)->void:
	# Import-failed rig retains a genuine finite-mass physical body using
	# the existing authored collision geometry rather than disappearing.
	var body:=RigidBody3D.new();body.name="InertAnimalBody";body.top_level=true;body.freeze=true
	body.mass=physical_animal_mass();body.collision_layer=0;body.collision_mask=0
	body.can_sleep=true;body.continuous_cd=true;body.linear_damp=.6;body.angular_damp=.9
	body.add_to_group("inert_wildlife");add_child(body)
	body.global_transform=global_transform
	for c in get_children():
		if c is CollisionShape3D and c.shape!=null:
			var shape:=CollisionShape3D.new();shape.shape=c.shape;body.add_child(shape);shape.global_transform=c.global_transform
	var transfer:Vector3=coupled_impulse if coupled_impulse.is_finite() else velocity.normalized()*clampf(impulse,0.0,body.mass*12.0)
	body.collision_layer=2;body.collision_mask=1|4|8;body.freeze=false
	body.linear_velocity=base_velocity+transfer/body.mass
	if impact_point.is_finite():body.apply_torque_impulse((impact_point-body.global_position).limit_length(ANIMAL_SIZES[kind-3].length()*.5).cross(transfer))
	_set_inert_body(body)

func sync_inert_stream(stream:Node,tire_position:Vector3)->void:
	if not knocked_down or not is_instance_valid(stream):return
	if is_instance_valid(ragdoll):
		# If the physical terrain tile retires before settling, retain the
		# exact latest articulated pose and motion rather than falling into void.
		var center:=ragdoll.center_world()
		if not stream.fine.has(stream._key(center)):_compact_inert()
	if not is_instance_valid(inert_body):return
	var loaded:bool=stream.fine.has(stream._key(inert_body.global_position))
	if not loaded:inert_parked=true
	elif inert_body.global_position.distance_to(tire_position)<42.0:inert_parked=false
	_refresh_inert_freeze()

func _refresh_inert_freeze()->void:
	if not is_instance_valid(inert_body):return
	var should_freeze:=inert_pause or inert_parked
	if should_freeze==inert_frozen:return
	inert_frozen=should_freeze
	if should_freeze:
		inert_saved_motion={"position":inert_body.global_transform,"velocity":inert_body.linear_velocity,"spin":inert_body.angular_velocity,"sleeping":inert_body.sleeping}
		inert_body.freeze=true
	else:
		inert_body.freeze=false
		if not inert_saved_motion.is_empty():
			inert_body.global_transform=inert_saved_motion.position;inert_body.linear_velocity=inert_saved_motion.velocity;inert_body.angular_velocity=inert_saved_motion.spin;inert_body.sleeping=inert_saved_motion.sleeping
		inert_saved_motion.clear()

# Measure world terrain beneath each actual hoof, rather than assuming
# the central tangent plane matches the undulating terrain under all four feet.
# Preserve authored swing clearance; only compensate local terrain curvature.
func _ground_pose(mountain: MountainWorld) -> void:
	if mountain==null or not is_instance_valid(animal_skeleton): return
	var sk:=animal_skeleton
	sk.force_update_all_bone_transforms()
	hoof_ground_corrections=0
	hoof_ground_max_error=0.0
	for name in ["front_hoof_L","front_hoof_R","hind_hoof_L","hind_hoof_R"]:
		var index:=sk.find_bone(name)
		if index<0: continue
		var pose:=sk.get_bone_global_pose(index)
		var point:=sk.global_transform*pose.origin
		var base:=sk.global_transform*Vector3(pose.origin.x,0.0,pose.origin.z)
		var error:=mountain.height(base.x,base.z)-base.y
		# Tall stock tolerates more adjustment than tiny woodland animals.
		var correction:=clampf(error,-ANIMAL_SIZES[kind-3].y*0.055,ANIMAL_SIZES[kind-3].y*0.055)
		if absf(correction)<0.003: continue
		hoof_ground_corrections+=1
		var desired:=sk.global_transform.affine_inverse()*(point+Vector3.UP*correction)
		# Small CCD correction on the original articulated limb. Never move or
		# stretch the hoof bone itself; maintain authored segment lengths.
		var original_basis:=pose.basis
		for pass_index in 2:
			var joint:=sk.get_bone_parent(index)
			for chain_index in 3:
				if joint<0: break
				var jp:=sk.get_bone_global_pose(joint)
				var current:=sk.get_bone_global_pose(index).origin
				var a:=(current-jp.origin).normalized()
				var b:=(desired-jp.origin).normalized()
				if a.length_squared()>0.9 and b.length_squared()>0.9:
					var q:=Quaternion(a,b)
					var r:=Quaternion.IDENTITY.slerp(q,minf(1.0,0.15/maxf(q.get_angle(),0.001)))
					jp.basis=Basis(r)*jp.basis
					sk.set_bone_global_pose(joint,jp)
					sk.force_update_all_bone_transforms()
				joint=sk.get_bone_parent(joint)
		var adjusted:=sk.get_bone_global_pose(index)
		adjusted.basis=original_basis
		sk.set_bone_global_pose(index,adjusted)
		sk.force_update_all_bone_transforms()
		hoof_ground_max_error=maxf(hoof_ground_max_error,(adjusted.origin-desired).length())

func _animate_gait(clip: String,t: float,mountain: MountainWorld,walk: bool,motion_speed:float=-1.0) -> void:
	var dt:=clampf(t-gait_animation_time,0.0,0.10) if gait_animation_time>=0.0 else 0.0
	gait_animation_time=t
	var changed:=animal_clip!=clip
	if changed:
		gait_blend_from=_bone_transforms()
		gait_blend_elapsed=0.0
	var rate:=1.0
	if walk:
		# Calibrate one animation cycle to the approximate stride of each
		# source rig, so hooves do not march rapidly while the animal creeps.
		var stride: float=[0.78,0.26,0.52,0.42,0.53,0.36][kind-3]
		var speed:=motion_speed if motion_speed>=0.0 else gait_velocity.length()
		# Zero measured displacement during an avoidance step is truly
		# stationary: keep the pose rather than marching in place.
		# Ordinary locomotion retains its original playback-rate floor.
		rate=clampf(speed*animal_animation.get_animation(clip).length/stride,0.0 if motion_speed>=0.0 else 0.25,1.85)
	_set_animal_clip(clip,0.0 if changed else clip_time+dt*rate)
	if gait_blend_elapsed<0.42 and not gait_blend_from.is_empty():
		gait_blend_elapsed+=dt
		var blend:=smoothstep(0.0,0.42,gait_blend_elapsed)
		var dest:=_bone_transforms()
		for i in dest.size(): dest[i]=gait_blend_from[i].interpolate_with(dest[i],blend)
		_apply_bone_transforms(dest)
	_ground_pose(mountain)

func freeze_impact(enable: bool) -> void:
	if is_instance_valid(ragdoll):ragdoll.freeze_motion(enable)
	inert_pause=enable;_refresh_inert_freeze()

func animal_pose() -> Dictionary:
	if is_instance_valid(animal_model):
		var data: Dictionary={"transform":transform,"clip":animal_clip,"time":clip_time}
		if knocked_down or is_instance_valid(ragdoll) or gait_blend_elapsed<0.42: data.bones=_bone_transforms()
		return data
	return {"transform":transform,"head":head_rig.rotation,"legs":leg_rigs.map(func(n):return n.rotation),"tail":tail_rig.rotation}

func apply_animal_pose(pose: Dictionary) -> void:
	transform=pose.transform
	if is_instance_valid(animal_model):
		if pose.has("bones"): _apply_bone_transforms(pose.bones)
		else:
			if is_instance_valid(animal_skeleton): animal_skeleton.reset_bone_poses()
			_set_animal_clip(pose.clip,pose.time)
			_ground_pose(get_parent().get_parent() as MountainWorld)
		return
	head_rig.rotation=pose.head
	for i in leg_rigs.size(): leg_rigs[i].rotation=pose.legs[i]
	tail_rig.rotation=pose.tail

func visual(mesh: Mesh,pos: Vector3,material: Material) -> void:
	var m:=MeshInstance3D.new()
	m.mesh=mesh
	m.material_override=material
	add_child(m)
	m.position=pos
