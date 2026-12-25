class_name EverestSnowAvalanche
extends Node3D
## Stylized snow gameplay, not an avalanche forecasting model. Inputs are
## measured tire contact impulses and pre-solver approach velocity. Actual
## terrain colliders carry a finite collection of gravity-driven rigid chunks.
signal telemetry(kind: String, data: Dictionary)
signal cinematic_release(point: Vector3, approach: Vector3, severity: float)

const CELL:=12.0
const MAX_RELEASES:=4
const CHUNKS_PER_RELEASE:=16
const MAX_CHUNKS:=MAX_RELEASES*CHUNKS_PER_RELEASE
const MAX_MARKS:=120
const MAX_POWDER:=12
const LIFETIME:=22.0
# Artistic game parameters, intentionally not calibrated for real snow.
const MIN_IMPULSE:=120.0
const MIN_ENERGY:=700.0

var terrain:Node3D
var mountain_base_altitude:=5000.0
var active:=true
var visuals:=true
var released:Dictionary={}
var releases:Array[Dictionary]=[]
var chunks:Array[RigidBody3D]=[]
var powder:Array[GPUParticles3D]=[]
var marks:Array[MeshInstance3D]=[]
var pending:Dictionary={}
var last_powder:Dictionary={}
var time:=0.0
var last_trace:=0.0
var peak_chunks:=0
var snow_material:StandardMaterial3D
var scar_material:ShaderMaterial
var spindrift_material:ShaderMaterial
var contact_fx:SnowContactFX

func configure(source:Node3D, base_altitude:float=5000.0, show_visuals:bool=true)->void:
	terrain=source
	mountain_base_altitude=base_altitude
	visuals=show_visuals
	contact_fx=SnowContactFX.new();add_child(contact_fx);contact_fx.configure(source,DisplayServer.get_name()!="headless")
	snow_material=StandardMaterial3D.new()
	snow_material.albedo_color=Color(0.86,0.93,0.97)
	snow_material.roughness=0.93
	scar_material=ShaderMaterial.new()
	scar_material.shader=preload("res://shaders/everest_snow_scar.gdshader")
	spindrift_material=ShaderMaterial.new()
	spindrift_material.shader=preload("res://shaders/everest_spindrift.gdshader")

func _key(point:Vector3)->Vector2i:
	return Vector2i(floori(point.x/CELL),floori(point.z/CELL))

func _elevation(p:Vector3)->float:
	if terrain.has_method("absolute_elevation"):
		return float(terrain.call("absolute_elevation",p.x,p.z))
	return mountain_base_altitude+terrain.height(p.x,p.z)

func patch_at(point:Vector3)->Dictionary:
	if not is_instance_valid(terrain) or terrain.outside_map(point):return {}
	var p:=Vector3(point.x,terrain.height(point.x,point.z),point.z)
	var n:Vector3=terrain.normal_at(p.x,p.z).normalized()
	var grade:=rad_to_deg(acos(clampf(n.y,-1.0,1.0)))
	var altitude:=_elevation(p)
	var key:=_key(p)
	# Deterministic variation in authored snow coverage, not a hazard model.
	var cover:=clampf(0.75+0.20*sin(key.x*2.7+key.y*1.9),0.0,1.0)
	var snowy:=altitude>=5700.0 and grade<65.0
	var unstable:=snowy and grade>=27.0 and grade<=52.0 and cover>0.61
	return {"id":key,"point":p,"normal":n,"grade":grade,"altitude":altitude,"coverage":cover,"snowy":snowy,"unstable":unstable}

## Called only by the actual tire's read-only solver contact sampling.
## No scene tree mutations inside physics integration; merge one manifold per
## tire/patch/tick by summing normal impulse and retaining strongest approach.
func observe_contact(point:Vector3, incoming:Vector3, impulse:float, mass:float, radius:float, dt:float, velocity:Vector3=Vector3.ZERO,width:float=.15,slip:float=0.0)->void:
	if not active or not point.is_finite() or not incoming.is_finite() or not is_finite(impulse) or impulse<=0.0 or mass<=0.0:return
	if is_instance_valid(contact_fx):contact_fx.observe(point,velocity,incoming,impulse,mass,radius,width,slip,dt)
	var patch:=patch_at(point)
	if patch.is_empty() or not patch.snowy:return
	var normal:Vector3=patch.normal
	var toward:=maxf(0.0,-incoming.dot(normal))
	var key:Vector2i=patch.id
	if not pending.has(key):
		pending[key]={"patch":patch,"incoming":incoming,"impulse":0.0,"approach":0.0,"mass":mass,"radius":radius,"dt":dt}
	var item:Dictionary=pending[key]
	item.impulse=float(item.impulse)+impulse
	if toward>float(item.approach):
		item.approach=toward
		item.incoming=incoming

func _physics_process(dt:float)->void:
	if not active:return
	time+=dt
	var jobs:=pending.values()
	pending.clear()
	for item in jobs:_resolve(item)
	for i in range(releases.size()-1,-1,-1):
		var release:Dictionary=releases[i]
		var live:=0
		var distance:=0.0
		var fall:=0.0
		var kinetic:=0.0
		var live_mass:=0.0
		var gravitational_work:=0.0
		var leader:RigidBody3D
		var fastest:=0.0
		for body in release.bodies:
			if not is_instance_valid(body) or body.is_queued_for_deletion():continue
			# Streamed terrain must never leave a free-falling invisible chunk
			# beneath the mesh. The release ends when its local domain ends.
			if terrain.outside_map(body.position) or body.position.y<terrain.height(body.position.x,body.position.z)-3.0:
				body.queue_free()
				continue
			live+=1
			var from:Vector3=body.get_meta("snow_origin")
			distance=maxf(distance,Vector2(body.position.x-from.x,body.position.z-from.z).length())
			fall=maxf(fall,from.y-body.position.y)
			kinetic+=0.5*body.mass*body.linear_velocity.length_squared()
			live_mass+=body.mass
			gravitational_work+=body.mass*9.82*maxf(0.0,from.y-body.position.y)
			if body.linear_velocity.length()>fastest:
				fastest=body.linear_velocity.length()
				leader=body
		release.max_travel=maxf(release.max_travel,distance)
		release.max_fall=maxf(release.max_fall,fall)
		if time-last_trace>=0.5 or time-release.start>=LIFETIME:
			if visuals and is_instance_valid(leader) and fastest>1.5:
				_plume(leader.position,leader.linear_velocity.normalized(),48,clampf(fastest/3.5,1.4,4.0))
			telemetry.emit("snow_avalanche_flow",{"patch":str(release.id),"chunks":live,"elapsed":time-release.start,"travel_m":release.max_travel,"fall_m":release.max_fall,"kinetic_j":kinetic,"gravitational_work_j":gravitational_work,"initial_energy_j":release.initial_energy,"live_mass_kg":live_mass,"mass_kg":release.mass})
		if time-release.start>=LIFETIME or live==0:
			for body in release.bodies:
				if is_instance_valid(body):body.queue_free()
			releases.remove_at(i)
	chunks.assign(chunks.filter(func(body):return is_instance_valid(body) and not body.is_queued_for_deletion()))
	if time-last_trace>=0.5:
		last_trace=time
		for key in last_powder.keys():
			if time-float(last_powder[key])>5.0:last_powder.erase(key)

func _resolve(item:Dictionary)->void:
	var patch:Dictionary=item.patch
	var key:Vector2i=patch.id
	var p:Vector3=patch.point
	var energy:=0.5*float(item.mass)*pow(float(item.approach),2)
	var impulse:float=item.impulse
	var force:=impulse/maxf(0.001,float(item.dt))
	var intensity:=clampf(impulse/(float(item.mass)*9.81*0.12),0.04,1.0)
	if time-float(last_powder.get(key,-10.0))>0.22:
		last_powder[key]=time
		## Ground-contact rut and powder now emitted continuously by contact_fx.
		## Slab-release powder/marks below remain genuinely avalanche-specific.
		telemetry.emit("snow_contact",{"patch":str(key),"position":LabTrace.vec(p),"unstable":patch.unstable,"impulse_ns":impulse,"force_n":force,"normal_energy_j":energy,"tire_mass_kg":item.mass,"mark_intensity":intensity,"contact_fx":contact_fx.snapshot()})
	if released.has(key) or releases.size()>=MAX_RELEASES or not patch.unstable:return
	if impulse<MIN_IMPULSE or energy<MIN_ENERGY or float(item.approach)<3.0:return
	_release(patch,item,energy,force)

func _release(patch:Dictionary,item:Dictionary,energy:float,force:float)->void:
	var key:Vector2i=patch.id
	var p:Vector3=patch.point
	var n:Vector3=patch.normal
	var downhill:Vector3=(Vector3.DOWN-n*Vector3.DOWN.dot(n)).normalized()
	if downhill.length_squared()<0.1:return
	var across:=n.cross(downhill).normalized()
	var severity:=clampf(sqrt(energy/MIN_ENERGY)*0.35,0.35,1.0)
	var r:=RandomNumberGenerator.new()
	r.seed=hash(key)
	var release_mass:=lerpf(160.0,480.0,severity)
	# Contact only seeds bounded launch momentum; subsequent motion is
	# gravitational. The finite slab mass is not invented every frame.
	var launch_speed:=minf(1.7,minf(float(item.impulse)*0.20/release_mass,sqrt(2.0*energy*0.10/release_mass)))
	var bodies:Array[RigidBody3D]=[]
	var initial_momentum:=0.0
	var initial_energy:=0.0
	var actual_mass:=0.0
	for i in CHUNKS_PER_RELEASE:
		var offset:=across*(float(i%4)-1.5)*0.85+downhill*(float(i/4)-1.5)*0.9
		var pos:=p+offset
		if terrain.outside_map(pos):continue
		var surface_y:float=terrain.height(pos.x,pos.z)
		var size:=Vector3(r.randf_range(0.48,0.72),r.randf_range(0.20,0.32),r.randf_range(0.52,0.76))
		var b:=RigidBody3D.new()
		b.name="ReleasedSnow_%s_%s_%d"%[key.x,key.y,i]
		b.mass=release_mass/CHUNKS_PER_RELEASE
		b.collision_layer=16
		b.collision_mask=1
		b.continuous_cd=true
		b.linear_damp=0.10
		b.angular_damp=0.35
		var pm:=PhysicsMaterial.new()
		pm.friction=0.12
		pm.bounce=0.02
		b.physics_material_override=pm
		var shape:=CollisionShape3D.new()
		var box:=BoxShape3D.new()
		box.size=size
		shape.shape=box
		b.add_child(shape)
		if visuals:
			var mesh:=MeshInstance3D.new()
			var snow:=CapsuleMesh.new()
			snow.radius=0.32
			snow.height=0.78
			mesh.mesh=snow
			mesh.scale=size/Vector3(0.64,0.78,0.64)
			mesh.rotation.z=PI/2
			mesh.material_override=snow_material
			b.add_child(mesh)
		b.position=Vector3(pos.x,surface_y+0.55,pos.z)
		add_child(b)
		b.set_meta("snow_origin",b.position)
		b.linear_velocity=downhill*launch_speed
		bodies.append(b)
		chunks.append(b)
		actual_mass+=b.mass
		initial_momentum+=b.mass*launch_speed
		initial_energy+=0.5*b.mass*launch_speed*launch_speed
	if bodies.is_empty():return
	released[key]=true
	releases.append({"id":key,"bodies":bodies,"start":time,"mass":actual_mass,"max_travel":0.0,"max_fall":0.0,"initial_energy":initial_energy})
	peak_chunks=maxi(peak_chunks,chunks.size())
	if visuals:
		_mark(p,n,3.8,severity)
		_plume(p+Vector3.UP*0.4,downhill,190,3.5)
	telemetry.emit("snow_avalanche_release",{"patch":str(key),"position":LabTrace.vec(p),"downhill":LabTrace.vec(downhill),"grade":patch.grade,"elevation":patch.altitude,"impulse_ns":item.impulse,"force_n":force,"normal_energy_j":energy,"tire_mass_kg":item.mass,"mass_kg":actual_mass,"chunks":bodies.size(),"initial_momentum_ns":initial_momentum,"initial_energy_j":initial_energy,"severity":severity})
	cinematic_release.emit(p,downhill,severity)

func _mark(point:Vector3,normal:Vector3,width:float,intensity:float)->void:
	while marks.size()>=MAX_MARKS:marks.pop_front().queue_free()
	var m:=MeshInstance3D.new()
	# Project tessellated scar to sampled ground instead of a floating box.
	var mesh:=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var axis:=normal.cross(Vector3.FORWARD).normalized()
	if axis.length_squared()<0.2:axis=Vector3.RIGHT
	var forward:=axis.cross(normal).normalized()
	var size:=width*lerpf(0.7,1.0,intensity)
	for iz in 4:
		for ix in 4:
			for corner in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
				var uv:Vector2=(Vector2(ix,iz)+corner)/4.0
				var p:Vector3=point+axis*(uv.x-0.5)*size+forward*(uv.y-0.5)*size*1.25
				p.y=terrain.height(p.x,p.z)+0.04
				mesh.set_uv(uv)
				mesh.set_normal(terrain.normal_at(p.x,p.z))
				mesh.add_vertex(p-point)
	m.mesh=mesh.commit()
	var mat:=scar_material.duplicate() as ShaderMaterial
	mat.set_shader_parameter("strength",intensity*0.85)
	m.material_override=mat
	add_child(m)
	m.position=point
	marks.append(m)

func _plume(point:Vector3,direction:Vector3,count:int,scale:float)->void:
	while powder.size()>=MAX_POWDER:powder.pop_front().queue_free()
	var plume:=GPUParticles3D.new()
	plume.amount=count
	plume.one_shot=true
	plume.lifetime=2.8
	plume.explosiveness=0.8
	var pm:=ParticleProcessMaterial.new()
	pm.direction=(direction+Vector3.UP*0.5).normalized()
	pm.spread=52.0
	pm.initial_velocity_min=0.6*scale
	pm.initial_velocity_max=2.5*scale
	pm.gravity=Vector3(0,-1.8,0)
	pm.scale_min=0.20*scale
	pm.scale_max=0.70*scale
	plume.process_material=pm
	var opacity:=Gradient.new()
	opacity.set_color(0,Color(1,1,1,0.9))
	opacity.add_point(0.35,Color(1,1,1,0.65))
	opacity.set_color(2,Color(1,1,1,0.0))
	var ramp:=GradientTexture1D.new()
	ramp.gradient=opacity
	pm.color_ramp=ramp
	var cloud:=QuadMesh.new()
	cloud.size=Vector2(1.0,1.0)
	cloud.material=spindrift_material
	plume.draw_pass_1=cloud
	add_child(plume)
	plume.position=point
	plume.emitting=true
	powder.append(plume)

## Streaming owner can pin a few current flow-front locations in addition to
## the tire. No chunk generation or terrain mutation is performed here.
func flow_fronts()->Array[Vector3]:
	var fronts:Array[Vector3]=[]
	for release in releases:
		var leader:RigidBody3D
		var distance:=-1.0
		for body in release.bodies:
			if not is_instance_valid(body) or body.is_queued_for_deletion():continue
			var from:Vector3=body.get_meta("snow_origin")
			var d:float=from.distance_squared_to(body.position)
			if d>distance:
				distance=d
				leader=body
		if is_instance_valid(leader):fronts.append(leader.position)
	return fronts
