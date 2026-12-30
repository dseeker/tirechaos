extends SceneTree
# Resource-level branch route fixture: actual published game DEM posts,
# matching triangles and Jolt contact. No full regional scene streaming.
const Rings=preload("res://scripts/geographic_route_rings.gd")
const Planner=preload("res://scripts/geographic_route_ring_plan.gd")
const Sweep=preload("res://scripts/route_ring_sweep.gd")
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
var branch_stages:=0
var expected_branches:=false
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
	var args:=OS.get_cmdline_user_args()
	expected_branches="--geographic-branches-expect=on" in args
	if not expected_branches and "--geographic-branches-expect=off" not in args:quit(2);return
	check(ExperimentalFeatures.runtime_requested(&"geographic_branch_ring_routes")==expected_branches,"actual desktop branch feature and negative expectation")
	for index in [4,5]:
		var s:=stage_for(index)
		await process_frame
		s.world.build_collision()
		var rings:=Rings.new();s.add_child(rings);rings.configure(s,index)
		var plan:Dictionary=rings.plan
		print("MEASURED PLAN ",index," ",plan)
		var baseline:=Planner.layout(rings.ring_ground_height,rings.ring_site_safe,s.world.summit,false)
		var primary:=plan.duplicate(true);primary.erase("branch_ground")
		check(primary==baseline,"stage %d exact unchanged original ground/air/ramp plan"%index)
		var branches:Array=plan.get("branch_ground",[])
		check(branches.size()<=2 and (expected_branches or branches.is_empty()),"stage %d bounded optional branches and stock fallback"%index)
		if not branches.is_empty():branch_stages+=1
		var used_sites:Array[Vector2]=[]
		if plan.has("ground_site"):used_sites.append(plan.ground_site)
		var used_points:Array[Vector3]=[];used_points.assign(plan.ground);used_points.append_array(plan.air)
		for branch in branches:
			var site:Vector2=branch.site;var centers:Array=branch.points
			var dir:=Vector2.from_angle(branch.heading)
			var profile:Dictionary=Planner.branch_ground_corridor(rings.branch_ground_height,rings.branch_site_safe,site,dir)
			print("GROUND CORRIDOR PROFILE ",JSON.stringify({"stage":index,"sequence":branch.sequence,"actual_planned":branch.ground_corridor,"actual_uncached_replay":profile,"exact_profile_equality":profile==branch.ground_corridor}))
			check(not profile.is_empty() and profile.samples==20 and profile.max_downhill_grade<=.50 and profile.max_adjacent_grade_change<=.18 and profile.max_crossfall<=.32,"stage %d actual source uncached whole-corridor grade/continuity limits"%index)
			check(profile==branch.ground_corridor,"stage %d actual exact planning/uncached profile equality"%index)
			check(centers.size()==3 and branch.sequence in ["GROUND-B","GROUND-C"] and rings.ring_site_safe(branch.approach),"stage %d actual complete distinct safe branch layout"%index)
			for old in used_sites:
				check(site.distance_to(old)>=55.0 and absf(wrapf((site-s.world.summit).angle()-(old-s.world.summit).angle(),-PI,PI))>=TAU/6.0,"actual extra route mutually separated by at least 60 degrees and 55m")
			if plan.has("ramp_site"):check(site.distance_to(plan.ramp_site)>=42.0,"new route avoids original physical ramp")
			for p3:Vector3 in centers:
				check(rings.ring_site_safe(Vector2(p3.x,p3.z)) and absf(p3.y-s.world.height(p3.x,p3.z)-1.15)<.02,"actual safe measured gate seat")
				for old in used_points:check(Vector2(p3.x-old.x,p3.z-old.z).length()>=12.0,"actual disjoint previous gate positions")
			used_sites.append(site);used_points.append_array(centers)
			for gate in rings.challenges.rings:
				if gate.sequence==branch.sequence:check(gate.body.find_children("*","CollisionObject3D",true,false).is_empty(),"actual extra gate has no collider")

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
		air_tire.queue_free();await process_frame
		for branch in branches:
			var sequence:String=branch.sequence;var dir:=Vector2.from_angle(branch.heading)
			var approach:Vector2=branch.approach
			var start3:=Vector3(approach.x,s.world.height(approach.x,approach.y)+.41,approach.y)
			var original_points:=s.stage_score
			var branch_tire:=release(s,rings,start3,dir,16.0)
			for i in 240:
				var prior_pos:=branch_tire.position
				await physics_frame
				rings.step(prior_pos,branch_tire.position,branch_tire.linear_velocity)
				if rings.challenges.sequence_awards.has(sequence):break
			check(rings.challenges.sequence_awards.has(sequence) and s.stage_score==original_points+1100 and s.hit_ids.is_empty(),"stage %d actual Jolt branch %s complete 3-ring/350 chain, zero hit quota"%[index,sequence])
			branch_tire.queue_free();await process_frame
			var after_points:=s.stage_score
			var repeat:=release(s,rings,start3,dir,16.0);var real_repeat_crossing:=false
			for i in 240:
				var prev:=repeat.position;await physics_frame
				rings.step(prev,repeat.position,repeat.linear_velocity)
				for center:Vector3 in branch.points:
					if not Sweep.crossing(prev,repeat.position,center,Vector3(dir.x,0,dir.y),2.05,.34).is_empty():real_repeat_crossing=true
				if real_repeat_crossing:break
			check(real_repeat_crossing and s.stage_score==after_points,"actual Jolt repeat crossing cannot farm a previously collected branch")
			repeat.queue_free();await process_frame
		var final_total:=0
		for e in s.events:
			if e.kind=="ledger_reward":final_total+=int(e.data.points)
		check(final_total==s.stage_score and s.hit_ids.is_empty(),"all source branch points conserved separately from hit quota")
		s.queue_free();await process_frame
	if expected_branches:check(branch_stages>0,"at least one actual measured geographic stage supports new alternate routes")
	print("GEOGRAPHIC BRANCH RINGS %d/%d (%d failed)"%[passed,passed+failed,failed])
	quit(0 if failed==0 else 1)
