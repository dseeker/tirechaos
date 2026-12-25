extends SceneTree
# Controlled local test terrain, NOT DEM footage. Real Jolt cylinder contacts.
const Snow=preload("res://scripts/everest_snow_avalanche.gd")
const Tire=preload("res://scripts/tire_deformable_body.gd")
var failures:=0
var checks:=0
var reports:Array[Dictionary]=[]
var snow:Node3D
var landscape:Node3D
var tire:RigidBody3D
class FixtureTerrain extends Node3D:
	func height(x:float,z:float)->float:
		return 2400.0-maxf(0.0,x)*0.70-z*0.08
	func normal_at(x:float,z:float)->Vector3:
		return Vector3(0.70 if x>0.0 else 0.0,1.0,0.08).normalized()
	func outside_map(p:Vector3)->bool:
		return absf(p.x)>240.0 or absf(p.z)>80.0
	func absolute_elevation(x:float,z:float)->float:
		return 5000.0+height(x,z)
	func create()->void:
		var triangles:=PackedVector3Array()
		for interval in [Vector2(-240.0,0.0),Vector2(0.0,240.0)]:
			var x0:float=interval.x
			var x1:float=interval.y
			var a:=Vector3(x0,height(x0,-80),-80)
			var b:=Vector3(x1,height(x1,-80),-80)
			var c:=Vector3(x1,height(x1,80),80)
			var d:=Vector3(x0,height(x0,80),80)
			triangles.append_array([a,b,c,a,c,d])
		var body:=StaticBody3D.new()
		body.add_to_group("everest_snow_surface")
		var shape:=CollisionShape3D.new()
		var mesh:=ConcavePolygonShape3D.new()
		mesh.backface_collision=true
		mesh.set_faces(triangles)
		shape.shape=mesh
		body.add_child(shape)
		add_child(body)
func check(ok:bool,msg:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func _initialize()->void:call_deferred("run")
func on_event(kind:String,data:Dictionary)->void:
	data["event"]=kind
	reports.append(data.duplicate(true))
	if kind!="snow_contact":print(JSON.stringify(data))
func events(kind:String)->Array:
	return reports.filter(func(r):return r.event==kind)
func spawn(x:float,z:float,mass:float,speed:float)->void:
	if is_instance_valid(tire):
		tire.queue_free()
		await physics_frame
	tire=Tire.new()
	tire.mass=mass
	tire.contact_monitor=true
	tire.max_contacts_reported=16
	tire.continuous_cd=true
	tire.collision_layer=4
	tire.collision_mask=1
	tire.snow_contact_sink=snow.observe_contact
	var col:=CollisionShape3D.new()
	var shape:=CylinderShape3D.new()
	shape.radius=0.45
	shape.height=0.28
	col.shape=shape
	col.rotation.x=PI/2
	tire.add_child(col)
	tire.position=Vector3(x,landscape.height(x,z)+0.85,z)
	root.add_child(tire)
	tire.linear_velocity=Vector3(0,-speed,0)
	for i in 100:await physics_frame
func run()->void:
	landscape=FixtureTerrain.new()
	root.add_child(landscape)
	landscape.create()
	snow=Snow.new()
	root.add_child(snow)
	snow.configure(landscape,5000.0,OS.get_cmdline_user_args().has("--visuals"))
	snow.telemetry.connect(on_event)
	check(not snow.patch_at(Vector3(-20,2400,0)).unstable,"flat high snow stays stable")
	var p:=Vector3(30,landscape.height(30,-2),-2)
	check(snow.patch_at(p).unstable,"authored steep snowy patch available")
	await spawn(-20,0,110,15)
	check(events("snow_contact").size()>0,"real strong collision on stable slope observed")
	check(events("snow_avalanche_release").is_empty(),"stable snow not released by large tire")
	var before:=events("snow_contact").size()
	await spawn(30,-2,0.36,20)
	check(events("snow_contact").size()>before,"real weak tire collision observed")
	check(events("snow_avalanche_release").is_empty(),"weak tire cannot release unstable slab")
	await spawn(30,-2,110,15)
	var hits:=events("snow_avalanche_release")
	check(hits.size()==1,"real strong tire impact releases one slab")
	if hits.size()>0:
		var hit:Dictionary=hits[0]
		check(hit.initial_momentum_ns<=hit.impulse_ns*0.20+0.001,"launch momentum bounded by measured tire impulse")
		check(hit.initial_energy_j<=hit.normal_energy_j*0.10+0.001,"launch energy bounded by measured contact approach")
		check(hit.mass_kg>0.0 and hit.mass_kg<=480.1,"finite slab mass")
		check(hit.chunks<=16 and snow.chunks.size()<=64,"bounded real rigid chunk count")
		check(hit.downhill[0]>0.5 and hit.downhill[1]<0.0 and hit.downhill[2]>0.0,"terrain-derived non-axis downhill flow")
		var count:=0
		for body in snow.chunks:
			if body is RigidBody3D and body.mass>0:count+=1
		check(count==16,"all chunks are actual massed Jolt bodies")
	await spawn(30,-2,110,15)
	check(events("snow_avalanche_release").size()==1,"depleted slab cannot release twice")
	var start:=Time.get_ticks_msec()
	for i in 360:await physics_frame
	var duration:=Time.get_ticks_msec()-start
	var flow:=events("snow_avalanche_flow")
	check(flow.size()>0,"continuous physical flow telemetry")
	if flow.size()>0:
		var last:Dictionary=flow[-1]
		check(last.travel_m>3.0 and last.fall_m>1.0,"chunks actually travel and fall downhill")
		check(last.kinetic_j>=0.0 and last.kinetic_j<1e6,"finite kinetic evolution")
		check(last.kinetic_j<=last.gravitational_work_j+last.initial_energy_j+50.0,"motion energy supplied by contact and gravitational descent")
	# Choose distinct unstable cells by deterministic terrain classification.
	var candidates:Array[Vector3]=[]
	for x in range(42,112,12):
		for z in range(-38,40,12):
			var q:=Vector3(x,landscape.height(x,z),z)
			if snow.patch_at(q).unstable:candidates.append(q)
	for i in 4:
		await spawn(candidates[i].x,candidates[i].z,110,15)
	check(events("snow_avalanche_release").size()==4,"four release saturation cap under actual contacts")
	check(snow.peak_chunks==64 and snow.chunks.size()==64,"active physics performance cap of 64 rigid chunks")
	if is_instance_valid(tire):tire.queue_free()
	for i in 2900:await physics_frame
	check(snow.chunks.is_empty() and snow.releases.is_empty(),"expired chunks and release tracking freed")
	check(snow.released.size()==4,"depleted patches remain depleted")
	print("SNOW QA ",checks," checks, ",failures," failures. 360 steps wall ms ",duration," peak rigid chunks ",snow.peak_chunks)
	quit(1 if failures>0 else 0)
