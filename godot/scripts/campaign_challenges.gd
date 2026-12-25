class_name CampaignChallenges
extends RefCounted
## Physical optional flank skill route plus one varied third-star mission
## per existing campaign mountain. Core stage score thresholds stay intact.
const MISSIONS=["CLEAN ROLL — 3 target hits without power-ups","FREESTYLE — 1 hoop, ramp or ricochet","AIRLINE — 2 landed jumps","COOL UNDER FIRE — no lava exposure, travel 65 m","WATER DANCER — 2 lake skips","SUMMIT EXPRESS — 80 km/h and 95 m downhill"]
const RING_RADIUS:=1.45
var rings:Array[Dictionary]=[]
var course_heading:=0.0
var ramp:StaticBody3D
var ramp_armed:=false
var ramp_awarded:=false
var trick_count:=0
var ricochet_count:=0
var ricochet_time:=-99.0
var ricochet_body:=""
var used_ricochets: Dictionary={}
var timing_armed:=false
var timing_clock:=0.0
var jump_total:=0
var water_total:=0
var best_distance:=0.0
var max_speed:=0.0
var lava_seen:=false
var mission_complete:=false

func build(game:Node3D) -> void:
	rings.clear()
	ramp=null
	ramp_awarded=false
	trick_count=0
	ricochet_count=0
	used_ricochets.clear()
	jump_total=0
	water_total=0
	best_distance=0.0
	max_speed=0.0
	lava_seen=false
	mission_complete=false
	course_heading=0.0
	if game.world.regional_profile is IrishMappedTerrain:
		var mapped:IrishMappedTerrain=game.world.regional_profile
		course_heading=IrishMappedTerrain.LAUNCH_AIM
		var forward:=Vector2.from_angle(course_heading)
		var side_dir:=forward.orthogonal()
		var launch:=IrishMappedTerrain.START
		var ramp_site:=launch+forward*37.0-side_dir*19.0
		var high_site:=ramp_site+forward*7.0
		var ground_site:=launch+forward*57.0+side_dir*19.0
		if mapped.open_site(ramp_site) and mapped.open_site(high_site):
			_make_ramp(game,ramp_site.x,ramp_site.y)
			_make_ring(game,high_site.x,high_site.y,2.1,"HIGH HOOP")
		if mapped.open_site(ground_site):_make_ring(game,ground_site.x,ground_site.y,1.15,"GROUND HOOP")
		return
	var side:=(-1.0 if game.biome%2==0 else 1.0)
	var x:float=23.0+game.biome*3.0
	var z:float=side*(11.5+game.biome*1.6)
	# Search an accessible grade for the optional approach rather than put a
	# ramp below the ballistic path of an already-airborne tire.
	var site:=Vector2(x,z)
	var best:=INF
	for dx in [-8.0,-4.0,0.0,4.0,8.0,12.0]:
		for dz in [-4.0,0.0,4.0]:
			var px:float=x+dx
			var pz:float=z+dz
			if absf(pz)<8.0 or game.world.surface_kind(px,pz) in ["LAVA","WATER"]:continue
			var grade:float=game.world.trail.grid_height(game.world,px+2.4,pz)-game.world.trail.grid_height(game.world,px-2.4,pz)
			var score:float=absf(grade+0.55)+absf(dx)*0.035+absf(dz)*0.05
			if score<best:
				best=score
				site=Vector2(px,pz)
	x=site.x
	z=site.y
	_make_ramp(game,x,z)
	_make_ring(game,x+7.0,z,2.1,"HIGH HOOP")
	_make_ring(game,x+20.0,-z,1.15,"GROUND HOOP")

func prepare() -> void:
	ramp_armed=false
	ricochet_time=-99.0
	ricochet_body=""
	timing_armed=false
	timing_clock=0.0

func _make_ring(game:Node3D,x:float,z:float,height:float,label:String) -> void:
	var p:=Vector3(x,game.world.height(x,z)+height,z)
	var body:=StaticBody3D.new()
	body.name="SkillGate_%d"%rings.size()
	body.collision_layer=1
	body.collision_mask=4|8
	body.add_to_group("trick_gate_frame")
	var visual:=MeshInstance3D.new()
	var torus:=TorusMesh.new()
	torus.inner_radius=RING_RADIUS
	torus.outer_radius=RING_RADIUS+0.14
	torus.rings=36
	torus.ring_segments=12
	visual.mesh=torus
	visual.rotation.z=PI*0.5
	var mat:=LabArena.material(Color("#eac64f"),0.55,0.34)
	mat.emission_enabled=true
	mat.emission=Color("#b9891e")
	mat.emission_energy_multiplier=0.23
	visual.material_override=mat
	body.add_child(visual)
	for i in 16:
		var theta:=TAU*float(i)/16.0
		var collider:=CollisionShape3D.new()
		var cap:=CapsuleShape3D.new()
		cap.radius=0.085
		cap.height=TAU*(RING_RADIUS+0.07)/16.0+0.05
		collider.shape=cap
		collider.position=Vector3(0,cos(theta),sin(theta))*(RING_RADIUS+0.07)
		collider.quaternion=Quaternion(Vector3.UP,Vector3(0,-sin(theta),cos(theta)))
		body.add_child(collider)
	game.world.add_child(body)
	body.global_position=p
	body.rotation.y=-course_heading
	rings.append({"id":"B%d-GATE-%d"%[game.biome,rings.size()],"center":p,"body":body,"passed":false,"label":label,"visual":visual})

func _make_ramp(game:Node3D,x:float,z:float) -> void:
	ramp=StaticBody3D.new()
	ramp.name="SkillJumpRamp"
	ramp.collision_layer=1
	ramp.collision_mask=4|8
	ramp.add_to_group("trick_ramp")
	var length:=4.8
	var width:=2.8
	var dir:=Vector2.from_angle(course_heading)
	var start:=Vector2(x,z)-dir*length*.5
	var end:=Vector2(x,z)+dir*length*.5
	var a:float=game.world.trail.grid_height(game.world,start.x,start.y)
	var b:float=game.world.trail.grid_height(game.world,end.x,end.y)-a
	var crest:=maxf(b+1.65,1.45)
	var points:=PackedVector3Array([
		Vector3(-length*0.5,-0.38,-width*0.5),Vector3(-length*0.5,-0.38,width*0.5),
		Vector3(length*0.5,b-0.38,-width*0.5),Vector3(length*0.5,b-0.38,width*0.5),
		Vector3(-length*0.5,0.04,-width*0.5),Vector3(-length*0.5,0.04,width*0.5),
		Vector3(length*0.5,crest,-width*0.5),Vector3(length*0.5,crest,width*0.5)])
	var shape:=CollisionShape3D.new()
	var convex:=ConvexPolygonShape3D.new()
	convex.points=points
	shape.shape=convex
	ramp.add_child(shape)
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for triangle in [[4,6,5],[5,6,7],[0,2,4],[4,2,6],[1,5,3],[5,7,3],[2,3,6],[6,3,7],[0,4,1],[1,4,5],[0,1,2],[1,3,2]]:
		# Two-sided material accommodates the custom triangle topology.
		for index in triangle: surface.add_vertex(points[index])
	surface.generate_normals()
	var visual:=MeshInstance3D.new()
	visual.mesh=surface.commit()
	var mat:=LabArena.material(Color("#677785"),0.65,0.60)
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	visual.material_override=mat
	ramp.add_child(visual)
	# Paint traction bars on the genuine ramp surface.
	for i in 6:
		var stripe:=MeshInstance3D.new()
		var box:=BoxMesh.new()
		box.size=Vector3(0.13,0.025,width*0.90)
		stripe.mesh=box
		stripe.material_override=LabArena.material(Color("#d4a833"),0.15,0.75)
		var t:=float(i+1)/7.0
		stripe.position=Vector3(lerpf(-length*0.5,length*0.5,t),lerpf(0.04,crest,t)+0.02,0)
		stripe.rotation.z=atan2(crest-0.04,length)
		ramp.add_child(stripe)
	game.world.add_child(ramp)
	ramp.global_position=Vector3(x,a,z)
	ramp.rotation.y=-course_heading

func step(game:Node3D,previous:Vector3,p:Vector3,v:Vector3) -> void:
	if game.surface_name=="LAVA" and game.heat>0.0: lava_seen=true
	if previous.distance_to(p)<8.0:
		for gate in rings:
			if gate.passed: continue
			var center:Vector3=gate.center
			var forward:=Vector3(cos(course_heading),0,sin(course_heading))
			var a:float=(previous-center).dot(forward)
			var b:float=(p-center).dot(forward)
			if a<0.0 and b>=0.0 or a>0.0 and b<=0.0:
				if absf(b-a)<0.0001:continue
				var crossing:=previous.lerp(p,-a/(b-a))
				var radial:float=(crossing-center).slide(forward).length()
				var radius:float=game.effective_spec().radius
				if radial+radius<=RING_RADIUS and v.length()>3.0:
					gate.passed=true
					trick_count+=1
					var mat:StandardMaterial3D=gate.visual.material_override
					mat.albedo_color=Color("#63bb91")
					mat.emission=Color("#48a677")
					game.event("trick_gate",{"id":gate.id,"position":LabTrace.vec(crossing),"clearance_m":RING_RADIUS-radius-radial,"speed_mps":v.length()})
					game._bonus(250,"HOOP THREAD")
	if ramp_armed and not ramp_awarded and is_instance_valid(ramp):
		var clearance:float=p.y-game.world.height(p.x,p.z)-game.effective_spec().radius
		var along:float=(p-ramp.global_position).dot(Vector3(cos(course_heading),0,sin(course_heading)))
		if along>2.35 and along<13.0 and clearance>0.7 and v.length()>3.0:
			ramp_awarded=true
			ramp_armed=false
			trick_count+=1
			game.event("trick_ramp",{"position":LabTrace.vec(p),"clearance_m":clearance,"speed_mps":v.length()})
			game._bonus(180,"RAMP LAUNCH")

func ramp_contact(game:Node3D,body:Node) -> void:
	if body==ramp and not ramp_awarded:
		ramp_armed=true
		game.event("ramp_contact",{"position":LabTrace.vec(game.tire.global_position)})

func ricochet(game:Node3D,body:Node,before:Vector3,after:Vector3) -> void:
	if before.length()<3.0 or after.length()<1.0 or before.angle_to(after)<deg_to_rad(20):return
	var id:=str(body.name)+":"+str(body.get_instance_id())
	if used_ricochets.has(id):return
	ricochet_time=game.time
	ricochet_body=id
	game.event("ricochet_armed",{"body":str(body.name),"angle_deg":rad_to_deg(before.angle_to(after))})

func target_hit(game:Node3D,target:DescentTarget,direct:bool) -> void:
	if not direct or game.time-ricochet_time>2.5 or ricochet_body.is_empty():return
	used_ricochets[ricochet_body]=true
	ricochet_count+=1
	trick_count+=1
	game.event("trick_ricochet",{"target":target.target_id,"seconds_after_wall":game.time-ricochet_time})
	game._bonus(120,"RICOCHET CHAIN")
	ricochet_body=""
	ricochet_time=-99.0

func start_timing() -> void:
	timing_armed=true
	timing_clock=0.0

func update_ready(delta:float) -> void:
	if timing_armed:timing_clock=fposmod(timing_clock+delta,1.4)

func release_phase() -> float:
	return timing_clock/1.4

func on_launch(game: Node3D) -> void:
	if not timing_armed:return
	var timing_error:=absf(release_phase()-0.5)
	var perfect:=timing_error<=0.075
	game.event("release_timing",{"phase":release_phase(),"error":timing_error,"perfect":perfect})
	if perfect:
		trick_count+=1
		game._bonus(120,"PERFECT RELEASE")
	timing_armed=false

func finish_attempt(game:Node3D) -> bool:
	jump_total+=game.jumps
	water_total+=game.water_skips
	best_distance=maxf(best_distance,game.distance)
	max_speed=maxf(max_speed,game.top_speed)
	match game.biome:
		0: mission_complete=(game.career_hits.hits.size() if game.next_gen_career else game.impact_count)>=3 and game.campaign_powerups.used_stage==0
		1: mission_complete=trick_count>=1
		2: mission_complete=jump_total>=2
		3: mission_complete=not lava_seen and best_distance>=65.0
		4: mission_complete=water_total>=2
		5: mission_complete=max_speed*3.6>=80.0 and best_distance>=95.0
	game.event("mission_result",{"objective":MISSIONS[game.biome],"complete":mission_complete,"target_hits":game.impact_count,"powerups":game.campaign_powerups.used_stage,"tricks":trick_count,"jumps":jump_total,"skips":water_total,"lava_exposed":lava_seen,"distance":best_distance,"speed_kmh":max_speed*3.6})
	return mission_complete

func status(game:Node3D) -> String:
	if mission_complete:return "BONUS OBJECTIVE COMPLETE"
	match game.biome:
		0:return "CLEAN ROLL  •  %d/3 HITS  |  %d POWERS"%[mini(game.career_hits.hits.size() if game.next_gen_career else game.impact_count,3),game.campaign_powerups.used_stage]
		1:return "FREESTYLE  •  %d/1 SKILL SHOTS"%mini(trick_count,1)
		2:return "AIRLINE  •  %d/2 JUMPS"%mini(jump_total+(game.jumps if game.state=="RUNNING" else 0),2)
		3:return "COOL UNDER FIRE  •  %dm/65m  |  %s"%[roundi(maxf(best_distance,game.distance)),"LAVA EXPOSED" if lava_seen else "CLEAN"]
		4:return "WATER DANCER  •  %d/2 SKIPS"%mini(water_total+(game.water_skips if game.state=="RUNNING" else 0),2)
		5:return "SUMMIT EXPRESS  •  %d/80 KM/H  |  %d/95m"%[roundi(maxf(max_speed,game.top_speed)*3.6),roundi(maxf(best_distance,game.distance))]
	return ""
