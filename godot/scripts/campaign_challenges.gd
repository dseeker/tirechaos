class_name CampaignChallenges
extends RefCounted
## Physical optional flank skill route plus one varied third-star mission
## per existing campaign mountain. Core stage score thresholds stay intact.
const MISSIONS=["CLEAN ROLL — 3 target hits without power-ups","FREESTYLE — 1 hoop, ramp or ricochet","AIRLINE — 2 landed jumps","COOL UNDER FIRE — no lava exposure, travel 65 m","WATER DANCER — 2 lake skips","SUMMIT EXPRESS — 80 km/h and 95 m downhill"]
const RING_RADIUS:=2.05
const RingSweep=preload("res://scripts/route_ring_sweep.gd")
var sequence_progress:Dictionary={}
var sequence_awards:Dictionary={}
var air_centers:Array[Vector3]=[]
var ground_centers:Array[Vector3]=[]
var rings:Array[Dictionary]=[]
var course_heading:=0.0
var ground_course_heading:=0.0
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
	sequence_progress.clear()
	sequence_awards.clear()
	air_centers.clear()
	ground_centers.clear()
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
		course_heading=IrishMappedTerrain.LAUNCH_AIM
	elif game.world.regional_profile!=null and game.world.regional_profile.radial_launch:
		course_heading=game.aim
	ground_course_heading=course_heading
	var direction:=Vector2.from_angle(course_heading)
	var side_dir:=direction.orthogonal()
	var side:=(-1.0 if game.biome%2==0 else 1.0)
	var launch:=Vector2(-12.0,0.0)
	if game.world.regional_profile is TajogaiteSurveyRegion:launch=game.world.regional_profile.launch_point()
	var origin:Vector2=launch+direction*(35.0+game.biome*3.0)+side_dir*side*(11.5+game.biome*1.6)
	var ground_origin:Vector2=launch+direction*(55.0+game.biome*3.0)-side_dir*side*(11.5+game.biome*1.6)
	if game.world.regional_profile is IrishMappedTerrain:
		origin=launch+direction*37.0-side_dir*19.0
		ground_origin=launch+direction*57.0+side_dir*19.0
	# Terrain-aware, deterministic optional flank placement. A ramp and all
	# five airborne centers must have valid open terrain under their corridor.
	var best:=INF
	var ramp_site:=Vector2.INF
	for dx in [-8.0,-4.0,0.0,4.0,8.0,12.0,20.0]:
		for dz in [-8.0,-4.0,0.0,4.0,8.0]:
			var q:Vector2=origin+direction*dx+side_dir*dz
			if not _safe_site(game,q-direction*2.4) or not _safe_site(game,q+direction*2.4):continue
			var grade:float=_ground_y(game,q.x+direction.x*2.4,q.y+direction.y*2.4)-_ground_y(game,q.x-direction.x*2.4,q.y-direction.y*2.4)
			var centers:=_air_plan(game,q)
			if centers.size()!=5:continue
			var score:float=absf(grade+0.55)+absf(dx)*0.035+absf(dz)*0.05
			if score<best:
				best=score
				ramp_site=q
				air_centers=centers
	if ramp_site.is_finite():_make_ramp(game,ramp_site.x,ramp_site.y)
	for dx in [0.0,-7.0,7.0,14.0,21.0]:
		for dz in [0.0,-4.0,4.0,-8.0,8.0]:
			var candidate:Array[Vector3]=[]
			for i in 3:
				var q:Vector2=ground_origin+direction*(dx+7.0*i)+side_dir*dz
				if not _safe_site(game,q):break
				candidate.append(Vector3(q.x,_ground_y(game,q.x,q.y)+1.15,q.y))
			if candidate.size()>ground_centers.size():ground_centers=candidate
			if ground_centers.size()==3:break
		if ground_centers.size()==3:break
	if ground_centers.size()<2:ground_centers.clear()
	# Retain the legacy first air, first ground order for QA consumers.
	_make_air_route(game,0,1)
	_make_ground_route(game,0,1)
	_make_ground_route(game,1,ground_centers.size())
	_make_air_route(game,1,air_centers.size())
	game.event("route_ring_layout",{"ground":ground_centers.size(),"air":air_centers.size(),"heading_rad":course_heading,"ramp":is_instance_valid(ramp)})

func build_geographic(game:Node3D,plan:Dictionary)->void:
	rings.clear();sequence_progress.clear();sequence_awards.clear()
	ramp=null;ramp_awarded=false;trick_count=0;air_centers.clear();ground_centers.clear()
	if not plan.get("air",[]).is_empty():
		air_centers.assign(plan.air)
		course_heading=float(plan.air_heading)
		var site:Vector2=plan.ramp_site
		_make_ramp(game,site.x,site.y)
		_make_air_route(game,0,air_centers.size())
	if not plan.get("ground",[]).is_empty():
		ground_centers.assign(plan.ground)
		for i in ground_centers.size():
			_make_ring(game,ground_centers[i],"GROUND",i,ground_centers.size(),float(plan.ground_heading))
	var centers:Array=[]
	for gate in rings:centers.append({"id":gate.id,"position":LabTrace.vec(gate.center),"plane_normal":LabTrace.vec(gate.normal)})
	game.event("route_ring_layout",{"ground":ground_centers.size(),"air":air_centers.size(),"ramp":is_instance_valid(ramp),"geographic":true,"centers":centers})

func clear_geometry()->void:
	for gate in rings:
		if is_instance_valid(gate.body):gate.body.queue_free()
	rings.clear()
	if is_instance_valid(ramp):
		ramp.collision_layer=0;ramp.collision_mask=0;ramp.queue_free()
	ramp=null

func prepare() -> void:
	ramp_armed=false
	ricochet_time=-99.0
	ricochet_body=""
	timing_armed=false
	timing_clock=0.0

# Transparent collectible pickups (no collision wall and no artificial impulse).
# Sites are fixed before a run; they are not fitted to one recorded tire path.
func _ground_y(game:Node3D,x:float,z:float)->float:
	if game.has_method("ring_ground_height"):return game.ring_ground_height(x,z)
	return game.world.trail.grid_height(game.world,x,z)

func _contact_height(game:Node3D,x:float,z:float)->float:
	if game.has_method("ring_contact_height"):return game.ring_contact_height(x,z)
	return _ground_y(game,x,z)

func _safe_site(game:Node3D,q:Vector2)->bool:
	if game.has_method("ring_site_safe"):return game.ring_site_safe(q)
	if game.world.regional_profile is IrishMappedTerrain and not game.world.regional_profile.open_site(q):return false
	return not game.world.outside_map(Vector3(q.x,game.world.height(q.x,q.y),q.y)) and game.world.surface_kind(q.x,q.y) not in ["LAVA","WATER"]

# Called after original V3.2 station placement. Preserve all those
# measured source sites, all air/ramp geometry and every existing ring
# identity/count/reward. Only move three already-created nonphysical
# visual/plane gates to an independently selected source-safe lane.
func relocate_tajogaite_ground(game:Node3D)->bool:
	if not game.world.regional_profile is TajogaiteSurveyRegion or not game.world.regional_profile.crest_enabled():return false
	if ground_centers.size()!=3:return false
	var indexes:Array[int]=[]
	for i in rings.size():
		if str(rings[i].sequence)=="GROUND":indexes.append(i)
	if indexes.size()!=3:return false
	var old:=ground_centers.duplicate()
	var plan:=_tajogaite_ground_plan(game,game.world.regional_profile.launch_point())
	if plan.is_empty():return false
	ground_centers.assign(plan.centers);ground_course_heading=plan.heading
	var ids:Array[String]=[]
	for i in indexes:
		var gate:Dictionary=rings[i];var ix:=int(gate.index)
		var center:Vector3=ground_centers[ix]
		gate.center=center;gate.normal=Vector3(cos(ground_course_heading),0,sin(ground_course_heading))
		gate.body.global_position=center;gate.body.rotation.y=-ground_course_heading
		rings[i]=gate;ids.append(gate.id)
	game.event("tajogaite_ground_relocated",{"old":old,"new":ground_centers,"heading_rad":ground_course_heading,"ids":ids,"source_only_layout":true,"same_gate_sweep_and_awards":true})
	return true

func _tajogaite_ground_plan(game:Node3D,launch:Vector2)->Dictionary:
	var w:MountainWorld=game.world;var h0:=w.height(launch.x,launch.y)
	var candidates:Array[Dictionary]=[]
	for sector in range(1,12):
		for angular in [-.10,0.,.10]:
			var heading:=TAU*sector/12.+float(angular)
			var dir:=Vector2.from_angle(heading);var side:=dir.orthogonal()
			# Optional lane can reward a real approach near existing visible
			# equipment; this is static source position/angle, not a tire
			# trajectory. Do not alter any of those ordinary target sites.
			var visible_alignment:=0
			for t in w.targets.get_children():
				var delta:=Vector2(t.position.x,t.position.z)-launch
				if delta.length()>4. and delta.length()<38. and absf(wrapf(delta.angle()-heading,-PI,PI))<.16:visible_alignment+=1
			if visible_alignment==0:continue
			# Source terrain affordance only: low cross-grade, consistent
			# fall line, three real existing ring sites seven metres apart.
			var cross:=0.;var bend:=0.;var prev_grade:=0.
			for i in range(2,34):
				var q:=launch+dir*float(i);var n:=w.normal_at(q.x,q.y)
				var horiz:=Vector2(n.x,n.z)
				var grade:=horiz.dot(dir)
				cross+=absf(horiz.dot(side))
				if i>2:bend+=absf(grade-prev_grade)
				prev_grade=grade
			for r in [14.,18.,22.]:
				var centers:Array[Vector3]=[]
				var h_prev:=h0;var rank:=0.
				for i in 3:
					var q:=launch+dir*(float(r)+7.*i)
					if not _safe_site(game,q) or w.normal_at(q.x,q.y).y<.88:break
					if w.targets.get_children().any(func(t):return Vector2(t.position.x,t.position.z).distance_to(q)<3.15):break
					var h:=_ground_y(game,q.x,q.y)
					if h_prev-h<.20:break
					if air_centers.any(func(p):return Vector2(p.x,p.z).distance_to(q)<3.5):break
					if is_instance_valid(ramp) and Vector2(ramp.global_position.x,ramp.global_position.z).distance_to(q)<5.0:break
					centers.append(Vector3(q.x,h+1.15,q.y))
					rank+=w.normal_at(q.x,q.y).y+minf(h_prev-h,3.)*.06
					h_prev=h
				if centers.size()==3:
					rank-=cross/32.*4.5+bend/32.*2.2+float(r)*.012
					rank+=mini(visible_alignment,3)*.33
					candidates.append({"centers":centers,"heading":heading,"rank":rank})
	if candidates.is_empty():return {}
	candidates.sort_custom(func(a,b):return float(a.rank)>float(b.rank))
	return candidates.front()

func _make_ground_route(game:Node3D,first:int,end:int)->void:
	for i in range(first,mini(end,ground_centers.size())):
		_make_ring(game,ground_centers[i],"GROUND",i,ground_centers.size())

func _air_plan(game:Node3D,site:Vector2)->Array[Vector3]:
	var dir:=Vector2.from_angle(course_heading)
	var start:=site-dir*2.4
	var end:=site+dir*2.4
	var a:float=_ground_y(game,start.x,start.y)
	var b:float=_ground_y(game,end.x,end.y)-a
	var crest:=maxf(b+1.65,1.45)
	var slope:=atan2(crest-.04,4.8)
	var ramp_top:=Vector3(end.x,a+crest,end.y)
	# Search an authored range of feasible approach energies, independently
	# of the player's later trajectory. No impulses, magnets or path rails.
	for nominal_speed in [14.0,16.0,18.0,20.0,22.0]:
		var centers:Array[Vector3]=[]
		var vx:float=nominal_speed*cos(slope)
		var vy:float=nominal_speed*sin(slope)
		for i in 5:
			var distance:=3.5+float(i)*3.0
			var t:=distance/vx
			var p:=ramp_top+Vector3(dir.x,0,dir.y)*distance
			if not _safe_site(game,Vector2(p.x,p.z)):break
			p.y+=0.7+vy*t-4.9*t*t
			if p.y-_ground_y(game,p.x,p.z)<1.6:break
			centers.append(p)
		if centers.size()==5:return centers
	return []

func _make_air_route(game:Node3D,first:int,end:int)->void:
	for i in range(first,mini(end,air_centers.size())):
		_make_ring(game,air_centers[i],"AIR",i,air_centers.size())

func _make_ring(game:Node3D,p:Vector3,sequence:String,index:int,count:int,heading:=NAN) -> void:
	var angle:=course_heading if is_nan(heading) else heading
	var body:=Node3D.new()
	body.name="SkillGate_%s_%d"%[sequence,index]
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
	mat.emission=Color("#efb92c")
	mat.emission_energy_multiplier=0.65
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	visual.material_override=mat
	body.add_child(visual)
	var label:=Label3D.new()
	label.text="%s  %d/%d"%[sequence,index+1,count]
	label.position=Vector3.UP*(RING_RADIUS+0.65)
	label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size=42
	label.pixel_size=.012
	label.modulate=Color("#ffe6a1")
	body.add_child(label)
	game.world.add_child(body)
	body.global_position=p
	body.rotation.y=-angle
	rings.append({"id":"B%d-%s-%d"%[game.biome,sequence,index],"center":p,"body":body,"passed":false,"label":sequence+" HOOP","visual":visual,"sequence":sequence,"index":index,"count":count,"normal":Vector3(cos(angle),0,sin(angle))})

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
	var a:float=_ground_y(game,start.x,start.y)
	var b:float=_ground_y(game,end.x,end.y)-a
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
	# A fast movement segment may traverse multiple gates in a single tick.
	# Sort intersection times so chain scoring respects physical crossing order.
	var crossings:Array[Dictionary]=[]
	var radius:float=game.effective_spec().radius
	if v.length()>3.0:
		for gate in rings:
			if gate.passed:continue
			var sample:=RingSweep.crossing(previous,p,gate.center,gate.normal,RING_RADIUS,radius)
			if not sample.is_empty():
				var q:Vector3=sample.point
				var clearance:float=q.y-_contact_height(game,q.x,q.z)-radius
				if gate.sequence=="AIR" and clearance<.45:continue
				crossings.append({"gate":gate,"sweep":sample,"air_clearance":clearance})
	crossings.sort_custom(func(a,b):return a.sweep.t<b.sweep.t)
	for crossing in crossings:
		_collect(game,crossing,v.length())
	if ramp_armed and not ramp_awarded and is_instance_valid(ramp):
		var clearance:float=p.y-_contact_height(game,p.x,p.z)-game.effective_spec().radius
		var along:float=(p-ramp.global_position).dot(Vector3(cos(course_heading),0,sin(course_heading)))
		if along>2.35 and along<13.0 and clearance>0.7 and v.length()>3.0:
			ramp_awarded=true
			ramp_armed=false
			trick_count+=1
			game.event("trick_ramp",{"position":LabTrace.vec(p),"clearance_m":clearance,"speed_mps":v.length()})
			game._bonus(180,"RAMP LAUNCH")

func _collect(game:Node3D,crossing:Dictionary,speed:float)->void:
	var gate:Dictionary=crossing.gate
	if gate.passed:return
	gate.passed=true
	trick_count+=1
	var sequence:String=gate.sequence
	var index:int=gate.index
	var progress:int=sequence_progress.get(sequence,0)
	# Ordered stage-level chain, persistent across throws. Out-of-order
	# crossings award their own points but cannot be farmed or reset.
	if index==progress:sequence_progress[sequence]=progress+1
	var points:=250
	game.event("trick_gate",{"id":gate.id,"position":LabTrace.vec(crossing.sweep.point),"clearance_m":crossing.sweep.clearance,"air_clearance_m":crossing.air_clearance,"speed_mps":speed,"sequence":sequence,"index":index,"points":points})
	game._bonus(points,"HOOP THREAD")
	game.foley.collect_ring(crossing.sweep.point,index,false)
	if sequence_progress.get(sequence,0)==gate.count and not sequence_awards.has(sequence):
		sequence_awards[sequence]=true
		var bonus:=750 if sequence=="AIR" else 350
		game._bonus(bonus,"%s CHAIN COMPLETE"%sequence)
		game.foley.collect_ring(crossing.sweep.point,index,true)
		game.event("route_ring_chain",{"sequence":sequence,"collected":gate.count,"points":bonus})
	# The pickup has no collider. Fade and expand its visible mesh immediately
	# after the crossing, then remove it from the visible stage for good.
	var body:Node3D=gate.body
	var mat:StandardMaterial3D=gate.visual.material_override
	var tween:=body.create_tween().set_parallel(true)
	gate["tween"]=tween
	tween.tween_property(body,"scale",Vector3.ONE*1.6,.38)
	tween.tween_property(mat,"albedo_color:a",0.0,.38)
	tween.tween_property(mat,"emission_energy_multiplier",0.0,.38)
	tween.chain().tween_callback(body.hide)

# Replay restores only appearance; it never scores or modifies the ledger.
func snapshot()->Array:
	var frames:Array=[]
	for gate in rings:
		var body:Node3D=gate.body
		var mat:StandardMaterial3D=gate.visual.material_override
		frames.append([body.visible,body.scale,mat.albedo_color.a,mat.emission_energy_multiplier])
	return frames

func restore_visuals(frames:Array)->void:
	for i in mini(frames.size(),rings.size()):
		var gate:Dictionary=rings[i]
		var frame:Array=frames[i]
		var body:Node3D=gate.body
		var mat:StandardMaterial3D=gate.visual.material_override
		body.visible=frame[0]
		body.scale=frame[1]
		mat.albedo_color.a=frame[2]
		mat.emission_energy_multiplier=frame[3]

func settle_visuals()->void:
	for gate in rings:
		if not gate.passed:continue
		if gate.has("tween") and gate.tween.is_valid():gate.tween.kill()
		gate.body.hide()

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

func route_status()->String:
	var total:=rings.size()
	var taken:=0
	for gate in rings:
		if gate.passed:taken+=1
	return "RINGS %d/%d"%[taken,total] if total>0 else ""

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
