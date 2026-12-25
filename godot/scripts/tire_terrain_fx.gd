class_name TireTerrainFX
extends Node3D
## Noncolliding continuous terrain ejecta. Ground emission requires the tire's
## true terrain body contact and a loaded ground-facing manifold, not speed
## alone. No effect on grip, force, score or tire wear state.
const NATIVE_CLUMPS:=62
const NATIVE_DUST:=42
const LOW_CLUMPS:=31
const LOW_DUST:=22
const ROCK_CAP:=3
const ROCK_GROUP="tire_rock_flecks"
var soil:CPUParticles3D
var grass:CPUParticles3D
var web_grass:WebGroundFlecks
var dust:CPUParticles3D
var soil_material:StandardMaterial3D
var grass_material:StandardMaterial3D
var dust_material:ShaderMaterial
var low_cost:=false
var active_surface:=""
var trace_clock:=0.0
var last_contact:Vector3=Vector3.ZERO
var contact_hold:=0.0
var last_load:=0.0
var last_slip:=0.0
var last_rock_position:=Vector3.INF
var last_rock_time:=-99.0
var live:=false
var metrics:Dictionary={}

static func profile(kind:String,speed:float,slip:float,load_ratio:float,low:bool)->Dictionary:
	if kind not in ["DIRT","GRASS"] or speed<.8 or load_ratio<=0:return {}
	var strength:=clampf(.55+speed*.048+slip*.12+sqrt(minf(load_ratio,8.0))*.17,.65,2.7)
	if kind=="GRASS":strength*=.82
	return {"surface":kind,"speed_mps":speed,"slip_mps":slip,"load_ratio":load_ratio,"visual_strength":strength,
		"clumps":LOW_CLUMPS if low else NATIVE_CLUMPS,"dust":LOW_DUST if low else NATIVE_DUST,"visual_only":true,"low_cost":low}

func initialize(low:bool)->void:
	low_cost=low
	if DisplayServer.get_name()=="headless":return
	soil=make_clumps(Color("#51402c"),false)
	# Preview WebGL low-risk bounded mesh emitter; retain the normal
	# CPU particle implementation for desktop and the stable browser.
	if OS.has_feature("web") and WorldPreviewProfile.FLAG in OS.get_cmdline_user_args():
		grass_material=LabArena.material(Color("#697842"),0,.91)
		web_grass=WebGroundFlecks.new();add_child(web_grass);web_grass.configure(grass_material)
	else:grass=make_clumps(Color("#697842"),true)
	dust=CPUParticles3D.new()
	dust.amount=LOW_DUST if low else NATIVE_DUST
	dust.lifetime=.82
	dust.local_coords=false
	dust.emitting=false
	dust.spread=24.0
	dust.gravity=Vector3(0,.15,0)
	dust.initial_velocity_min=.8
	dust.initial_velocity_max=3.0
	dust.scale_amount_min=.5
	dust.scale_amount_max=1.3
	var fade:=Gradient.new();fade.set_color(0,Color(1,1,1,.95));fade.set_color(1,Color(1,1,1,0));dust.color_ramp=fade
	var quad:=QuadMesh.new();quad.size=Vector2(.44,.44)
	dust_material=ShaderMaterial.new();dust_material.shader=preload("res://shaders/impact_dust.gdshader")
	dust_material.set_shader_parameter("tint",Color(.48,.37,.22,.59));quad.material=dust_material;dust.mesh=quad
	add_child(dust)

func make_clumps(col:Color,grass_type:bool)->CPUParticles3D:
	var emitter:=CPUParticles3D.new()
	emitter.amount=LOW_CLUMPS if low_cost else NATIVE_CLUMPS
	emitter.lifetime=.82 if grass_type else 1.1
	emitter.local_coords=false
	emitter.emitting=false
	emitter.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	emitter.emission_box_extents=Vector3(.04,.014,.04)
	emitter.spread=31 if grass_type else 22
	emitter.gravity=Vector3(0,-9.82,0)
	emitter.angular_velocity_min=-155
	emitter.angular_velocity_max=155
	emitter.angle_min=-180
	emitter.angle_max=180
	emitter.scale_amount_min=.45
	emitter.scale_amount_max=1.2
	var clump:=BoxMesh.new()
	clump.size=Vector3(.058,.024,.10) if grass_type else Vector3(.075,.055,.062)
	var mat:=LabArena.material(col,0,.91)
	clump.material=mat
	if grass_type:grass_material=mat
	else:soil_material=mat
	emitter.mesh=clump
	add_child(emitter)
	return emitter

func reset_run()->void:
	stop()
	trace_clock=0.0
	last_rock_position=Vector3.INF
	last_rock_time=-99.0
	for item in get_tree().get_nodes_in_group(ROCK_GROUP):
		if item.get_parent()==self:item.queue_free()
	if is_instance_valid(soil):
		for emitter in [soil,grass,dust]:
			if is_instance_valid(emitter):emitter.restart();emitter.emitting=false
	if is_instance_valid(web_grass):web_grass.reset()

func stop()->void:
	active_surface=""
	contact_hold=0.0
	live=false
	metrics.clear()
	if is_instance_valid(soil):soil.emitting=false;dust.emitting=false
	if is_instance_valid(grass):grass.emitting=false

func step(world:MountainWorld,tire:TireDeformableBody,spec:Dictionary,dt:float)->Dictionary:
	var p:=tire.global_position
	var kind:=world.surface_kind(p.x,p.z)
	var grounded:=tire.get_colliding_bodies().has(world.surface)
	var previous_live:=live
	var previous_surface:=active_surface
	if not grounded or kind not in ["DIRT","GRASS"] or world.outside_map(p):
		stop()
		return {"active":false,"surface":kind,"grounded":grounded,"visual_only":true} if previous_live else {}
	var normal:=world.normal_at(p.x,p.z)
	var forward:=tire.linear_velocity.slide(normal)
	var speed:=forward.length()
	var load_ratio:=0.0
	var slip:=0.0
	var point:=p
	var j:=0.0
	for patch in tire.deformation.patches:
		if not patch.active or patch.impulse<=0 or patch.world_normal.dot(-normal)<.58:continue
		var offset:Vector3=tire.global_basis*patch.local_point
		var weight:float=patch.impulse
		if weight>j:
			j=weight
			point=p+offset
			slip=(tire.linear_velocity+tire.angular_velocity.cross(offset)).slide(normal).length()
	if j>0.0:
		load_ratio=j/maxf(.0001,tire.mass*9.82*dt)
		contact_hold=.075
		last_contact=point
		last_load=load_ratio
		last_slip=slip
	elif contact_hold>0.0:
		# Preserve a smooth plume across small manifold report gaps only
		# while the actual terrain body remains in solver contact.
		contact_hold=maxf(0.0,contact_hold-dt)
		load_ratio=last_load
		slip=last_slip
		point=p-normal*float(spec.radius)
	else:
		stop()
		return {"active":false,"surface":kind,"grounded":true,"visual_only":true} if previous_live else {}
	metrics=profile(kind,speed,slip,load_ratio,low_cost)
	if metrics.is_empty():
		stop()
		return {"active":false,"surface":kind,"grounded":true,"visual_only":true} if previous_live else {}
	live=true;active_surface=kind
	metrics.active=true
	metrics.grounded=true
	metrics.solver_patch_ns=j
	metrics.position=LabTrace.vec(point)
	var direction:=(-forward.normalized()*.83+normal*.64).normalized()
	metrics.eject_direction=LabTrace.vec(direction)
	if is_instance_valid(soil):
		var strength:float=metrics.visual_strength
		var clump:CPUParticles3D=soil if kind=="DIRT" else grass
		soil.emitting=kind=="DIRT"
		if is_instance_valid(grass):grass.emitting=kind=="GRASS"
		var origin:=point+normal*.035-forward.normalized()*float(spec.radius)*.10
		var extent:=clampf(float(spec.width)*.25,.025,.17)
		if is_instance_valid(clump):
			clump.global_position=origin
			clump.direction=direction
			clump.initial_velocity_min=1.4+strength*.50
			clump.initial_velocity_max=2.8+strength*2.35
			clump.scale_amount_max=.9+strength*.65
			clump.emission_box_extents=Vector3.ONE*extent
		elif is_instance_valid(web_grass) and kind=="GRASS":
			web_grass.emit_contact(origin,direction,strength,extent,dt)
			metrics["clumps"]=WebGroundFlecks.CAPACITY
			metrics["web_grass_flecks"]=web_grass.snapshot()
		dust.global_position=origin
		dust.direction=(-forward.normalized()*.88+normal*.4).normalized()
		dust.initial_velocity_max=1.9+strength*1.35
		dust.scale_amount_max=.7+strength*.64
		dust_material.set_shader_parameter("tint",Color(.52,.38,.23,.66) if kind=="DIRT" else Color(.58,.50,.34,.47))
		dust.emitting=true
	trace_clock+=dt
	if not previous_live or kind!=previous_surface or trace_clock>=.25:
		trace_clock=0.0
		return metrics.duplicate(true)
	return {}

func rock_hit(p:Vector3,incoming:Vector3,impulse:float,mass:float,radius:float,time:float)->Dictionary:
	if impulse<=0.0 or incoming.length()<1.2:return {}
	if last_rock_position.is_finite() and p.distance_to(last_rock_position)<1.25 and time-last_rock_time<.3:return {}
	last_rock_time=time;last_rock_position=p
	var strength:=clampf(1.0+.22*log(1.0+impulse)+.24*log(1.0+impulse/maxf(.001,mass)),1.1,3.8)
	var count:=clampi(roundi(22*strength),28,72)
	if low_cost:count=mini(count,30)
	var data:Dictionary={"position":LabTrace.vec(p),"speed_mps":incoming.length(),"impulse_ns":impulse,"visual_strength":strength,"particles":count,"visual_only":true,"low_cost":low_cost}
	if DisplayServer.get_name()=="headless":return data
	var active:Array[Node]=[]
	for node in get_tree().get_nodes_in_group(ROCK_GROUP):
		if node.get_parent()==self and not node.is_queued_for_deletion():active.append(node)
	while active.size()>=ROCK_CAP:active.pop_front().queue_free()
	var rubber:=CPUParticles3D.new()
	rubber.amount=count
	rubber.one_shot=true
	rubber.explosiveness=.98
	rubber.lifetime=.65
	rubber.local_coords=false
	rubber.emitting=false
	rubber.spread=76
	rubber.direction=(-incoming.normalized()*.45+Vector3.UP).normalized()
	rubber.initial_velocity_min=2.0
	rubber.initial_velocity_max=4.5+strength*2.1
	rubber.gravity=Vector3(0,-9.82,0)
	rubber.scale_amount_min=.4
	rubber.scale_amount_max=1.0+strength*.2
	rubber.angular_velocity_min=-180
	rubber.angular_velocity_max=180
	var piece:=BoxMesh.new();piece.size=Vector3(.058,.012,.024)*clampf(radius/.30,.65,2.3)
	piece.material=LabArena.material(Color("#242423"),0,.86)
	rubber.mesh=piece
	add_child(rubber);rubber.global_position=p;rubber.add_to_group(ROCK_GROUP);rubber.emitting=true
	get_tree().create_timer(1.05,false).timeout.connect(func():if is_instance_valid(rubber):rubber.queue_free())
	return data
