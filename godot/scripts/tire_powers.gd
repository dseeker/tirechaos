class_name TirePowers
extends RefCounted
# Per-launch special tire state. No continuous player steering on any tire.
const ROCKET_DV:=10.0
const STICKY_CAP:=18.0
var boost_left:=false
var collected_mass:=0.0
var spring_armed:=false
var spring_cooldown:=0.0
var springs:=0
var ignition_count:=0
var burning: Dictionary={}
var scraps: Array[Node3D]=[]
var falling_v:=Vector3.ZERO

func reset(game: Node3D) -> void:
	boost_left=game.special_effect_type()==TireSpec.Type.ROCKET
	collected_mass=0.0
	spring_armed=false
	spring_cooldown=0.0
	springs=0
	ignition_count=0
	# On another launch or a new stage extinguish unfinished embers; preserve
	# their partial char but do not leave a permanent emissive wood fragment.
	for chunk in burning.keys():
		if is_instance_valid(chunk) and chunk.get_child_count()>1:
			var mesh:MeshInstance3D=chunk.get_child(1) as MeshInstance3D
			if mesh and mesh.material_override is StandardMaterial3D:
				mesh.material_override.emission_enabled=false
	burning.clear()
	scraps.clear()
	falling_v=Vector3.ZERO

func step(game:Node3D,p:Vector3,v:Vector3,delta:float) -> void:
	var clearance:float=p.y-game.world.height(p.x,p.z)-game.effective_spec().radius
	spring_cooldown=maxf(0.0,spring_cooldown-delta)
	if game.special_effect_type()==TireSpec.Type.SPRING and not game.in_water:
		if clearance>0.42: spring_armed=true
		if spring_armed and v.y < -1.6: falling_v=v
	# Burning wood actually chars and burns away; the debris is no longer a
	# solid obstacle after combustion. The original collision is scored once.
	for chunk in burning.keys():
		if not is_instance_valid(chunk):
			burning.erase(chunk)
			continue
		var left:float=burning[chunk]-delta
		burning[chunk]=left
		if left<=0:
			burning.erase(chunk)
			chunk.collision_layer=0
			chunk.collision_mask=0
			chunk.hide()
			# Preserve node for recorded replay frames; disable force/collision.
			chunk.freeze=true
			game.event("wood_burned",{"fragment":str(chunk.name)})
		elif chunk.get_child_count()>1:
			var mesh:MeshInstance3D=chunk.get_child(1) as MeshInstance3D
			if mesh and mesh.material_override is StandardMaterial3D:
				var fm:StandardMaterial3D=mesh.material_override
				fm.albedo_color=Color(1.0,0.83,0.65).lerp(Color(0.09,0.045,0.023),1.0-left/2.5)
				fm.emission_energy_multiplier=0.8*left/2.5

func ground_contact(game:Node3D) -> void:
	# Actual terrain body entrance triggers the spring. Stored pre-contact
	# falling velocity defines the bounded additional rebound impulse.
	if game.state!="RUNNING" or game.special_effect_type()!=TireSpec.Type.SPRING or game.in_water or not spring_armed or spring_cooldown>0.0: return
	if falling_v.y>=-1.6: return
	var p:Vector3=game.tire.position
	var before:Vector3=game.tire.linear_velocity
	var normal:Vector3=game.world.normal_at(p.x,p.z)
	var rebound:=clampf(-falling_v.dot(normal)*0.90+1.6,3.8,10.5)
	var dv:=maxf(0.0,rebound-before.dot(normal))
	if dv>0.05:
		game.tire.apply_central_impulse(normal*game.tire.mass*dv)
		springs+=1
		game.event("spring_rebound",{"incoming_normal_mps":-falling_v.dot(normal),"delta_v":dv,"impulse_ns":dv*game.tire.mass,"count":springs})
		game.event_label.text="SPRING REBOUND  •  %.1f m/s"%rebound
	spring_armed=false
	falling_v=Vector3.ZERO
	spring_cooldown=0.30

func boost(game:Node3D) -> bool:
	if game.state!="RUNNING" or game.paused or game.replaying or not boost_left or game.special_effect_type()!=TireSpec.Type.ROCKET: return false
	var p:Vector3=game.tire.position
	var clearance:float=p.y-game.world.height(p.x,p.z)-game.effective_spec().radius
	if clearance<0.72 or game.in_water:
		game.event_label.text="ROCKET READY  •  BOOST WHILE AIRBORNE"
		return false
	var v:Vector3=game.tire.linear_velocity
	var forward:=Vector3(v.x,0,v.z)
	if forward.length()<0.5: forward=Vector3(cos(game.aim),0,sin(game.aim))
	var dv:Vector3=forward.normalized()*ROCKET_DV+Vector3.UP*2.7
	game.tire.apply_central_impulse(dv*game.tire.mass)
	boost_left=false
	game.event("rocket_boost",{"clearance":clearance,"impulse_ns":dv.length()*game.tire.mass,"delta_v":LabTrace.vec(dv),"fuel_left":0})
	game.event_label.text="ROCKET BOOST  •  FUEL SPENT"
	_flare(game,game.tire.position-forward.normalized()*0.7,Vector3.UP-forward.normalized(),Color("#ffac57"),0.8)
	return true

func attach_scrap(game:Node3D,target:DescentTarget,velocity:Vector3) -> bool:
	if game.state!="RUNNING" or game.special_effect_type()!=TireSpec.Type.STICKY or target.kind>=3 or collected_mass>=STICKY_CAP: return false
	var mass:=minf(STICKY_CAP-collected_mass,[1.8,2.4,3.4][target.kind])
	if game.next_gen_career and target.career_light_mass>0.0:mass=minf(mass,target.career_light_mass*.25)
	if target.prop_mass>0.0:mass=minf(mass,target.prop_mass*.20)
	collected_mass+=mass
	game.tire.mass+=mass
	if game.next_gen_career:
		# Approximate extra point mass at the real outer carcass radius.
		# Prevent a 6 kg base tire carrying 18 kg with unchanged inertia.
		var r:float=game.effective_spec().radius
		var old_inertia:Vector3=game.tire.inertia
		var local_spin:Vector3=game.tire.global_basis.inverse()*game.tire.angular_velocity
		game.tire.inertia+=Vector3(mass*r*r*0.5,mass*r*r*0.5,mass*r*r)
		# Join the initially stationary scrap without free rotational energy.
		var new_inertia:Vector3=game.tire.inertia
		game.tire.angular_velocity=game.tire.global_basis*Vector3(local_spin.x*old_inertia.x/new_inertia.x,local_spin.y*old_inertia.y/new_inertia.y,local_spin.z*old_inertia.z/new_inertia.z)
	# Attach a harvested piece to the carcass. The stable collider is kept;
	# added weight changes the actual solver mass for subsequent impacts.
	var scrap:=MeshInstance3D.new()
	var shape:=BoxMesh.new()
	shape.size=Vector3(0.14,0.24,0.15)
	scrap.mesh=shape
	scrap.material_override=target.mat
	var r:float=game.effective_spec().radius
	var w:float=game.effective_spec().width
	var a:=scraps.size()*2.399963
	scrap.position=Vector3(cos(a)*r*0.66,sin(a)*r*0.66,(w*0.5+0.07)*(1 if scraps.size()%2==0 else -1))
	scrap.rotation=Vector3(a*0.3,a,0.2)
	game.tire.add_child(scrap)
	scraps.append(scrap)
	game.event("sticky_pickup",{"target":target.target_id,"added_kg":mass,"loaded_kg":collected_mass,"tire_mass_kg":game.tire.mass,"base_mass_kg":game.effective_spec().mass,"impact_mps":velocity.length()})
	game.event_label.text="DEBRIS PICKUP  •  +%.1f kg"%mass
	return true

func ignite(game:Node3D,chunk:RigidBody3D,hit:Vector3) -> void:
	if game.state!="RUNNING" or game.special_effect_type()!=TireSpec.Type.FLAMING: return
	burning[chunk]=2.5
	if chunk.get_child_count()>1:
		var mesh:MeshInstance3D=chunk.get_child(1) as MeshInstance3D
		if mesh and mesh.material_override is StandardMaterial3D:
			var fm:StandardMaterial3D=mesh.material_override
			fm.emission_enabled=true
			fm.emission=Color("#ff4d13")
			fm.emission_energy_multiplier=0.8
			fm.albedo_color=Color("#cf8e69")
	ignition_count+=1
	game.event("wood_ignited",{"fragment":str(chunk.name),"position":LabTrace.vec(hit),"burn_seconds":2.5})
	if ignition_count%7==1: _flare(game,hit,Vector3.UP,Color("#ff7b32"),1.1)

func _flare(game:Node3D,position:Vector3,direction:Vector3,colour:Color,duration:float) -> void:
	if DisplayServer.get_name()=="headless": return
	var fx:=CPUParticles3D.new()
	fx.amount=42
	fx.one_shot=true
	fx.lifetime=duration
	fx.explosiveness=0.35
	fx.direction=direction.normalized()
	fx.spread=37.0
	fx.gravity=Vector3(0,2.5,0)
	fx.initial_velocity_min=0.8
	fx.initial_velocity_max=3.0
	fx.scale_amount_min=0.5
	fx.scale_amount_max=1.2
	var ramp:=Gradient.new()
	ramp.set_color(0,Color(1,1,0.9,1))
	ramp.set_color(1,Color(0.8,0.13,0.0,0.0))
	fx.color_ramp=ramp
	if ImpactContactAtlas.enabled():
		fx.mesh=ImpactContactAtlas.quad(ImpactContactAtlas.EMBER,.070,.032,colour,.93)
		fx.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		var mesh:=SphereMesh.new()
		mesh.radius=0.055
		mesh.height=0.11
		mesh.radial_segments=6
		mesh.rings=3
		var m:=StandardMaterial3D.new()
		m.albedo_color=colour
		m.emission_enabled=true
		m.emission=colour
		m.emission_energy_multiplier=2.0
		mesh.material=m
		fx.mesh=mesh
	game.world.add_child(fx)
	fx.global_position=position
	fx.emitting=true
	game.get_tree().create_timer(duration+1.0).timeout.connect(fx.queue_free)

func status(index:int) -> String:
	match index:
		TireSpec.Type.ICE: return "ICE  •  LOW DRAG / STUDS"
		TireSpec.Type.FLAMING: return "FLAME  •  %d WOOD PIECES"%ignition_count
		TireSpec.Type.STICKY: return "PAYLOAD  +%.1f / %.0f kg"%[collected_mass,STICKY_CAP]
		TireSpec.Type.SPRING: return "REBOUNDS  %02d"%springs
		TireSpec.Type.ROCKET: return "B  •  BOOST READY" if boost_left else "ROCKET  •  FUEL SPENT"
		_: return TireSpec.DESCRIPTION[index]
