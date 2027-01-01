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
	# Exact new Dingle C source never inherits the old artificial ramp or
	# hard-coded legacy route. Its optional geographic ground sequence is
	# authored only after actual dry source/physical clearance validation.
	if IrishDingleTargetLayout.source_world(game.world):
		var source_plan:=IrishDingleTargetLayout.ground_ring_plan(game.world)
		ground_centers.assign(source_plan.centers)
		course_heading=float(source_plan.heading)
		_make_ground_route(game,0,ground_centers.size())
		var actual_centers:Array=[]
		for gate in rings:actual_centers.append({"id":gate.id,"position":LabTrace.vec(gate.center),"plane_normal":LabTrace.vec(gate.normal)})
		game.event("route_ring_layout",{"ground":ground_centers.size(),"air":0,"heading_rad":course_heading,"ramp":false,"actual_dingle_c":true,"source_sha256":source_plan.source_sha256,"actual_centers":actual_centers,"rejected":source_plan.rejected})
		return
	if game.world.regional_profile is IrishMappedTerrain:
		course_heading=IrishMappedTerrain.LAUNCH_AIM
	elif game.world.regional_profile!=null and game.world.regional_profile.radial_launch:
		course_heading=game.aim
	var direction:=Vector2.from_angle(course_heading)
	var side_dir:=direction.orthogonal()
	var side:=(-1.0 if game.biome%2==0 else 1.0)
	var launch:=Vector2(-12.0,0.0)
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
	var traction_bars:Array[MeshInstance3D]=[]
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
		traction_bars.append(stripe)
	game.world.add_child(ramp)
	ramp.global_position=Vector3(x,a,z)
	ramp.rotation.y=-course_heading
	if _irish_ramp_shoulders_enabled(game):_add_irish_ramp_shoulders(game,length,width,crest)
	if IrishRampSkin.active(game):IrishRampSkin.apply(game,ramp,visual,traction_bars,ramp.get_node_or_null("SkillRampShouldersVisual") as MeshInstance3D)

# Early Irish station only: preserve the exact central top, body identity,
# heading, existing award and all planned ring centres. The added physical
# approach/shoulder is geometry, not a tire-specific force or steering aid.
func _irish_ramp_shoulders_enabled(game:Node3D)->bool:
	if not ExperimentalFeatures.runtime_requested(&"irish_starter_ramp_shoulders") or not ExperimentalFeatures.unavailable_reason(&"irish_starter_ramp_shoulders").is_empty():return false
	if not ExperimentalFeatures.runtime_requested(&"irish_starter_playfield") or not game.next_gen_career or game.biome!=0 or game.exploration_mode:return false
	var profile:Variant=game.world.regional_profile
	return profile is IrishRegionalTerrain and not profile is IrishMappedTerrain and profile.rolling_meadows_active and int(game.career.mode)==CareerProgress.Mode.CAREER

func _ramp_local_ground(game:Node3D,lx:float,lz:float)->float:
	var q:=ramp.to_global(Vector3(lx,0.,lz))
	var h:float=game.world.surface_fx_height(q.x,q.z)
	return ramp.to_local(Vector3(q.x,h,q.z)).y

func _ramp_wing_width(lx:float,length:float,rear_width:float)->float:
	# Modest approach footprint; broaden smoothly only where the authored
	# central wedge actually rises toward its fixed rear crest.
	return lerpf(2.4,rear_width,smoothstep(-length*.5,length*.5,lx))

func _ramp_side_top(game:Node3D,lx:float,lz:float,length:float,half:float,crest:float,wing:float)->float:
	var local_wing:=_ramp_wing_width(lx,length,wing)
	var core:=lerpf(.04,crest,clampf((lx+length*.5)/length,0.,1.))
	if absf(lz)<=half+.0001:return core
	var t:=clampf((absf(lz)-half)/local_wing,0.,1.)
	var edge:=signf(lz)*(half+local_wing)
	var lip:=_ramp_local_ground(game,lx,edge)+.008
	if t>=.9999:return lip
	# Match central top at its edge and taper to the real outer ground,
	# never bury the outer physical surface under uneven underlying soil.
	return maxf(lerpf(core,lip,t),_ramp_local_ground(game,lx,lz)+.008)

func _ramp_point(game:Node3D,lx:float,lz:float,length:float,half:float,crest:float,wing:float,apron:float)->Vector3:
	var front:=-length*.5
	var y:=0.
	if absf(lz)>=half+_ramp_wing_width(lx,length,wing)-.0001:y=_ramp_local_ground(game,lx,lz)+.008
	elif lx>=front-.0001:y=_ramp_side_top(game,lx,lz,length,half,crest,wing)
	else:
		var t:=clampf((lx-front+apron)/apron,0.,1.)
		var lip:=_ramp_local_ground(game,front-apron,lz)+.008
		var inner:=_ramp_side_top(game,front,lz,length,half,crest,wing)
		y=lip if t<=.0001 else maxf(lerpf(lip,inner,t),_ramp_local_ground(game,lx,lz)+.008)
	return Vector3(lx,y,lz)

func _ramp_quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3)->PackedVector3Array:
	# Godot clockwise front-face winding matches actual regional terrain
	# (positive-y surface in engine convention), visual and collision exact.
	return PackedVector3Array([a,b,c,b,d,c])

func _ramp_shoulder_plan(game:Node3D,length:float,width:float,crest:float,wing:float,apron:float)->Dictionary:
	var faces:=PackedVector3Array()
	var boundary:=PackedVector3Array()
	var half:=width*.5
	var front:=-length*.5
	var front_outer:=half+_ramp_wing_width(front,length,wing)
	# Side flanks, subdivided to seat to actual physical terrain. No
	# duplicated central ramp triangles and no concealed collision walls.
	for side in [-1,1]:
		for i in 6:
			var x0:=lerpf(front,length*.5,float(i)/6.)
			var x1:=lerpf(front,length*.5,float(i+1)/6.)
			for j in 4:
				var outer0:=half+_ramp_wing_width(x0,length,wing)
				var outer1:=half+_ramp_wing_width(x1,length,wing)
				var za0:float=side*lerpf(half,outer0,float(j)/4.)
				var za1:float=side*lerpf(half,outer0,float(j+1)/4.)
				var zb0:float=side*lerpf(half,outer1,float(j)/4.)
				var zb1:float=side*lerpf(half,outer1,float(j+1)/4.)
				faces.append_array(_ramp_quad(_ramp_point(game,x0,minf(za0,za1),length,half,crest,wing,apron),_ramp_point(game,x1,minf(zb0,zb1),length,half,crest,wing,apron),_ramp_point(game,x0,maxf(za0,za1),length,half,crest,wing,apron),_ramp_point(game,x1,maxf(zb0,zb1),length,half,crest,wing,apron)))
		for i in 7:
			var bx:=lerpf(front,length*.5,float(i)/6.)
			boundary.append(_ramp_point(game,bx,side*(half+_ramp_wing_width(bx,length,wing)),length,half,crest,wing,apron))
	# Short terrain-seated nose apron spans central width plus the side
	# shoulders, explicitly easing the oblique front/side edge.
	var zs:Array[float]=[]
	for j in range(4,-1,-1):zs.append(-lerpf(half,front_outer,float(j)/4.))
	zs.append_array([-half*.5,0.,half*.5,half])
	for j in range(1,5):zs.append(lerpf(half,front_outer,float(j)/4.))
	for i in 2:
		var x0:=lerpf(front-apron,front,float(i)/2.)
		var x1:=lerpf(front-apron,front,float(i+1)/2.)
		for j in range(zs.size()-1):
			faces.append_array(_ramp_quad(_ramp_point(game,x0,zs[j],length,half,crest,wing,apron),_ramp_point(game,x1,zs[j],length,half,crest,wing,apron),_ramp_point(game,x0,zs[j+1],length,half,crest,wing,apron),_ramp_point(game,x1,zs[j+1],length,half,crest,wing,apron)))
	for z in zs:boundary.append(_ramp_point(game,front-apron,z,length,half,crest,wing,apron))
	for side in [-1,1]:boundary.append(_ramp_point(game,front-apron*.5,side*front_outer,length,half,crest,wing,apron))
	var min_normal:=1.
	var worst:Array=[]
	var unsafe_count:=0
	var first_unsafe:Variant=null
	for i in range(0,faces.size(),3):
		var n:Vector3=(faces[i+2]-faces[i]).cross(faces[i+1]-faces[i]).normalized()
		if n.y<min_normal:
			min_normal=n.y
			worst=[LabTrace.vec(ramp.to_global(faces[i])),LabTrace.vec(ramp.to_global(faces[i+1])),LabTrace.vec(ramp.to_global(faces[i+2]))]
		for j in 3:
			var q:=ramp.to_global(faces[i+j])
			if not q.is_finite() or not _safe_site(game,Vector2(q.x,q.z)):
				unsafe_count+=1
				if first_unsafe==null:first_unsafe=LabTrace.vec(q)
	var gap:=0.
	var worst_lip:Variant=null
	for point in boundary:
		var world_point:=ramp.to_global(point)
		var floor_y:float=game.world.surface_fx_height(world_point.x,world_point.z)
		var sample_gap:=absf(world_point.y-floor_y)
		if sample_gap>gap:
			gap=sample_gap
			worst_lip={"point":LabTrace.vec(world_point),"actual_ground_y":floor_y,"gap_m":sample_gap}
	var reasons:Array[String]=[]
	if unsafe_count>0:reasons.append("invalid_actual_site")
	if min_normal<.78:reasons.append("top_normal_below_.78")
	if gap>.020:reasons.append("outer_lip_above_.02m")
	var diagnostic:Dictionary={"front_wing_width_m":2.4,"rear_wing_width_m":wing,"apron_length_m":apron,"triangle_count":faces.size()/3,
		"actual_min_top_normal_y":min_normal,"worst_world_triangle":worst,"actual_max_lip_gap_m":gap,"worst_lip":worst_lip,
		"unsafe_vertex_count":unsafe_count,"first_unsafe_world_point":first_unsafe,"reasons":reasons}
	if not reasons.is_empty():return {"valid":false,"diagnostic":diagnostic}
	return {"valid":true,"diagnostic":diagnostic,"faces":faces,"boundary":boundary,"wing_width":wing,"apron":apron,"min_top_normal_y":min_normal,"max_lip_gap_m":gap}

func _add_irish_ramp_shoulders(game:Node3D,length:float,width:float,crest:float)->void:
	# Fixed geometric candidates assessed only against real terrain slopes,
	# not any measured tire path or player aim. Fail closed if there is no
	# genuinely shallow, safe, terrain-seated complete shoulder.
	var plan:Dictionary={}
	var diagnostics:Array[Dictionary]=[]
	for wing in [4.4,4.8,5.2,5.6]:
		for apron in [1.6,2.4]:
			var candidate:=_ramp_shoulder_plan(game,length,width,crest,wing,apron)
			diagnostics.append(candidate.diagnostic)
			if candidate.valid:plan=candidate;break
		if not plan.is_empty():break
	ramp.set_meta("irish_starter_ramp_shoulders_candidates",diagnostics)
	if plan.is_empty():
		game.event("irish_starter_ramp_shoulders_unavailable",{"reason":"No safe complete physical shoulder candidate","ramp":LabTrace.vec(ramp.global_position),"candidates":diagnostics})
		return
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for point in plan.faces:surface.add_vertex(point)
	surface.generate_normals()
	var mesh:=surface.commit()
	var collision:=CollisionShape3D.new()
	collision.name="SkillRampShouldersCollision"
	collision.shape=mesh.create_trimesh_shape()
	ramp.add_child(collision)
	var visual:=MeshInstance3D.new()
	visual.name="SkillRampShouldersVisual"
	visual.mesh=mesh
	visual.material_override=LabArena.material(Color("#647378"),.55,.72)
	ramp.add_child(visual)
	var reseat:=_reseat_irish_ramp_carton(game)
	if not bool(reseat.ok):
		ramp.remove_child(collision);collision.queue_free()
		ramp.remove_child(visual);visual.queue_free()
		game.event("irish_starter_ramp_shoulders_unavailable",{"reason":"No safe physical prop clearance","prop":reseat})
		return
	var receipt:Dictionary={"clearance_reseat":reseat,"actual_front_wing_width_m":2.4,"actual_wing_width_m":plan.wing_width,"actual_apron_length_m":plan.apron,"actual_triangles":plan.faces.size()/3,
		"actual_min_top_normal_y":plan.min_top_normal_y,"actual_max_lip_gap_m":plan.max_lip_gap_m,
		"actual_boundary_points":plan.boundary,"central_geometry_unchanged":true,"physical_shape":"ConcavePolygonShape3D","visual_collision_same_triangles":true}
	ramp.set_meta("irish_starter_ramp_shoulders",receipt)
	game.event("irish_starter_ramp_shoulders",{"ramp":LabTrace.vec(ramp.global_position),"width":receipt.actual_wing_width_m,"apron":receipt.actual_apron_length_m,"triangles":receipt.actual_triangles,"min_top_normal_y":receipt.actual_min_top_normal_y,"max_lip_gap_m":receipt.actual_max_lip_gap_m,"central_geometry_unchanged":true})


# The unchanged authored original B0-SITE-05 carton was geometrically
# under the new side shoulder. Keep its actual node, ID, recipe/physics
# resource intact; relocate only if it currently intersects the new
# physical footprint, before all additional starter pocket placements.
func _reseat_irish_ramp_carton(game:Node3D)->Dictionary:
	var world:MountainWorld=game.world
	var target:=world.targets.get_node_or_null("B0-SITE-05") as DescentTarget
	if target==null:return {"ok":true,"moved":false,"reason":"original carton absent"}
	var site:=Vector2(target.global_position.x,target.global_position.z)
	var bounds:Dictionary={}
	if IrishStarterPlayfield.body_clear(ramp,site,IrishStarterPlayfield.PROP_RADIUS_M+.65,bounds):
		return {"ok":true,"moved":false,"reason":"original carton already physically clear"}
	if not is_instance_valid(target.light_body) or not target.light_body.freeze or target.broken:
		return {"ok":false,"moved":false,"reason":"expected unchanged original frozen carton"}
	var local:=ramp.to_local(target.global_position)
	var direction:float=signf(local.z)
	if is_zero_approx(direction):direction=1.
	var protected_rings:Array[Vector3]=[]
	protected_rings.append_array(ground_centers);protected_rings.append_array(air_centers)
	var obstacles:Array[Node]=world.get_tree().get_nodes_in_group("terrain_obstacle")
	var ramps:Array[Node]=world.get_tree().get_nodes_in_group("trick_ramp")
	var rejected:Array[Dictionary]=[]
	var old_position:=target.global_position
	var seat_offset:float=old_position.y-world.surface_fx_height(site.x,site.y)
	# Search only small outward offsets from the original authored site
	# relative to the actual ramp, independent of player aim or tire.
	for extra in [2.4,3.2,4.0,4.8,5.6]:
		for longitudinal in [0.,1.0,-1.0,2.0,-2.0]:
			var q:Vector3=ramp.to_global(Vector3(local.x+longitudinal,local.y,local.z+direction*extra))
			var point:=Vector2(q.x,q.z)
			var why:=IrishStarterPlayfield.clearance_reason(world,point,bounds,obstacles,protected_rings,ramps,false,target)
			if not why.is_empty():
				rejected.append({"site":[point.x,point.y],"reason":why});continue
			var normal:Vector3=world.normal_at(point.x,point.y)
			var axis:Vector3=target.global_basis.x.slide(normal).normalized()
			if axis.length_squared()<.9:continue
			var new_basis:=Basis(axis,normal,axis.cross(normal))
			target.global_transform=Transform3D(new_basis,Vector3(point.x,world.surface_fx_height(point.x,point.y)+seat_offset,point.y))
			target.force_update_transform();target.light_body.force_update_transform()
			var receipt:Dictionary={"ok":true,"moved":true,"id":target.target_id,"original":LabTrace.vec(old_position),"new":LabTrace.vec(target.global_position),
				"actual_ground_y":world.surface_fx_height(point.x,point.y),"seat_offset_m":seat_offset,"normal_y":normal.y,
				"actual_mass_kg":target.light_body.mass,"actual_recipe":target.light_body.physical_recipe,"physical_dimensions":LabTrace.vec(target.light_body.physical_dimensions),
				"candidate_rejections":rejected}
			target.set_meta("irish_starter_ramp_carton_reseated",receipt)
			game.event("irish_starter_ramp_carton_reseated",receipt)
			return receipt
	return {"ok":false,"moved":false,"id":target.target_id,"candidate_rejections":rejected}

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
