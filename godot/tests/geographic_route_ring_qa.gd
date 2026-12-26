extends SceneTree
# Resource-level geographic fixture: actual published game DEM posts,
# matching triangles and Jolt contact. No full regional scene streaming.
const Rings=preload("res://scripts/geographic_route_rings.gd")
class MeasuredWorld:
	extends Node3D
	var dem:Resource
	var summit:Vector2
	var swiss:=false
	func height(x:float,z:float)->float:return dem.height(x,z)
	func summit_position()->Vector3:return Vector3(summit.x,height(summit.x,summit.y),summit.y)
	func outside_map(p:Vector3)->bool:return not Rect2(dem.origin_m,Vector2(dem.dimensions-Vector2i.ONE)*dem.spacing_m).has_point(Vector2(p.x,p.z))
	func water_site_at(x:float,z:float)->int:
		if not swiss:return -1
		var locs:=[Vector2(1750,-660),Vector2(-1130,-710),Vector2(4400,470),Vector2(2230,4540)]
		for i in locs.size():
			if Vector2(x,z).distance_to(locs[i])<24.0:return i
		return -1
	func build_collision()->void:
		var spacing:float=dem.spacing_m
		var center:Vector2i=Vector2i(((summit-dem.origin_m)/spacing).floor())
		var span:=ceili(600.0/spacing)
		var faces:=PackedVector3Array()
		for iz in range(center.y-span,center.y+span):
			for ix in range(center.x-span,center.x+span):
				var q:Vector2=dem.origin_m+Vector2(ix,iz)*spacing
				var a:=Vector3(q.x,dem.sample_vertex(ix,iz),q.y)
				var b:=Vector3(q.x+spacing,dem.sample_vertex(ix+1,iz),q.y)
				var c:=Vector3(q.x,dem.sample_vertex(ix,iz+1),q.y+spacing)
				var d:=Vector3(q.x+spacing,dem.sample_vertex(ix+1,iz+1),q.y+spacing)
				faces.append_array(PackedVector3Array([a,c,b,b,c,d]))
		var body:=StaticBody3D.new()
		body.collision_layer=1
		var mat:=PhysicsMaterial.new();mat.friction=.36;mat.bounce=.04;body.physics_material_override=mat
		var shape:=CollisionShape3D.new()
		var concave:=ConcavePolygonShape3D.new();concave.set_faces(faces)
		# Two equivalent triangle sides, exact measured heights.
		concave.backface_collision=true;shape.shape=concave
		body.add_child(shape);add_child(body)
class Stage:
	extends Node3D
	var world:=MeasuredWorld.new()
	var stage_score:=0
	var score_claims:Dictionary={}
	var targets=null
	var spec:Dictionary={"radius":.34}
	var hit_ids:Dictionary={}
	var events:Array[Dictionary]=[]
	var state:="READY"
	func _ready()->void:add_child(world)
	func _event(kind:String,data:Dictionary)->void:events.append({"kind":kind,"data":data})
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
	if ok:passed+=1
	else:failed+=1
	print(("PASS " if ok else "FAIL ")+label)
func _initialize()->void:call_deferred("run")
func stage_for(index:int)->Stage:
	var s:=Stage.new()
	s.world.swiss=index==4
	var path:="res://assets/elevation/swiss/swiss_dem_10m.res" if index==4 else "res://assets/elevation/everest/everest_dem_30m.tres"
	s.world.dem=load(path)
	s.world.summit=Vector2(-10,10) if index==4 else s.world.dem.origin_m+Vector2(s.world.dem.summit_cell)*s.world.dem.spacing_m
	root.add_child(s)
	return s
func release(s:Stage,rings:Node3D,p:Vector3,direction:Vector2,speed:float)->RigidBody3D:
	var tire:=RigidBody3D.new()
	tire.mass=1.1;tire.collision_layer=4;tire.collision_mask=1
	tire.contact_monitor=true;tire.max_contacts_reported=8;tire.continuous_cd=true
	var mat:=PhysicsMaterial.new();mat.friction=.72;mat.bounce=.08;tire.physics_material_override=mat
	var c:=CollisionShape3D.new();var cylinder:=CylinderShape3D.new()
	cylinder.radius=.34;cylinder.height=.10;c.shape=cylinder;c.rotation.x=PI*.5;tire.add_child(c)
	s.add_child(tire);tire.rotation.y=-direction.angle()
	tire.position=p
	# Local rolling approach on the measured fall-line, before the challenge.
	# Initial tangent velocity only; all future motion is actual Jolt.
	var grade:float=(s.world.height(p.x+direction.x,p.z+direction.y)-s.world.height(p.x-direction.x,p.z-direction.y))*.5
	tire.linear_velocity=Vector3(direction.x,grade,direction.y).normalized()*speed
	tire.angular_velocity=Vector3(direction.y,0,-direction.x)*speed/.34
	rings.bind_tire(tire);s.state="RUNNING"
	return tire
func run()->void:
	for index in [4,5]:
		var s:=stage_for(index)
		await process_frame
		s.world.build_collision()
		var rings:=Rings.new();s.add_child(rings);rings.configure(s,index)
		var plan:Dictionary=rings.plan
		print("MEASURED PLAN ",index," ",plan)
		check(plan.ground.size() in [2,3] and plan.air.size()==5,"stage %d has terrain-measured ground and air routes"%index)
		check(s.stage_score==0 and s.hit_ids.is_empty(),"no score or hit on layout")
		var first:Vector3=plan.ground[0]
		var direction:=Vector2.from_angle(plan.ground_heading)
		var start2:=Vector2(first.x,first.z)-direction*5.0
		var start:=Vector3(start2.x,s.world.height(start2.x,start2.y)+.41,start2.y)
		var tire:=release(s,rings,start,direction,16.0)
		for i in 200:
			var prev:=tire.position
			await physics_frame
			rings.step(prev,tire.position,tire.linear_velocity)
			if rings.challenges.sequence_awards.has("GROUND"):break
		print("MEASURED ROLL ",index," pos=",tire.position," speed=",tire.linear_velocity.length()," score=",s.stage_score," ",rings.status())
		check(s.stage_score==1100 and rings.challenges.sequence_awards.has("GROUND") and s.hit_ids.is_empty(),"stage %d actual measured-slope full 3-ring chain, zero hit quota"%index)
		var sum:=0
		for e in s.events:
			if e.kind=="ledger_reward":sum+=int(e.data.points)
		check(s.stage_score==sum,"stage %d exact score event conservation"%index)
		var prior:=s.stage_score
		# No active movement on READY cannot award, even a valid segment.
		s.state="READY";rings.step(first-Vector3(direction.x,0,direction.y)*2,first+Vector3(direction.x,0,direction.y)*2,Vector3(direction.x,0,direction.y)*20)
		check(s.stage_score==prior,"READY never awards pickup")
		tire.queue_free();await process_frame
		var ramp:StaticBody3D=rings.challenges.ramp
		var air_dir:=Vector2.from_angle(plan.air_heading)
		var air_start2:=Vector2(ramp.position.x,ramp.position.z)-air_dir*7.0
		var air_start:=Vector3(air_start2.x,s.world.height(air_start2.x,air_start2.y)+.41,air_start2.y)
		var air_tire:=release(s,rings,air_start,air_dir,20.0)
		var peak:=0.0
		for i in 300:
			var prev:=air_tire.position
			await physics_frame
			rings.step(prev,air_tire.position,air_tire.linear_velocity)
			peak=maxf(peak,air_tire.position.y-s.world.height(air_tire.position.x,air_tire.position.z)-.34)
			if rings.challenges.sequence_awards.has("AIR"):break
		print("MEASURED AIR ",index," pos=",air_tire.position," speed=",air_tire.linear_velocity.length()," score=",s.stage_score," peak=",peak," ",rings.status()," ramp=",rings.challenges.ramp_awarded)
		check(rings.challenges.ramp_awarded and peak>.7,"stage %d genuine ramp collision and jump"%index)
		check(s.stage_score==3280 and rings.challenges.sequence_awards.has("AIR") and s.hit_ids.is_empty(),"stage %d all 5 geographic aerial circles and chain, zero hit quota"%index)
		var total:=0
		for e in s.events:
			if e.kind=="ledger_reward":total+=int(e.data.points)
		check(total==s.stage_score,"stage %d all physical ramp/ring-chain points conserved by real events"%index)
		var claimed:=0
		for points in s.score_claims.values():claimed+=int(points)
		check(claimed==total,"stage %d style breakdown conserves every actual ring/ramp point"%index)
		check(rings.foley.clips.size()==2 and rings.foley.clips[0].data.size()>0 and rings.foley.clips[1].data.size()>rings.foley.clips[0].data.size(),"stage %d shared pickup/completion audio clips initialized"%index)
		air_tire.queue_free();s.queue_free();await process_frame
	print("GEOGRAPHIC ROUTE RINGS %d/%d (%d failed)"%[passed,passed+failed,failed])
	quit(0 if failed==0 else 1)
