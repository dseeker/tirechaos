extends SceneTree
# Natural 100-tire release through genuine kilometer-scale terrain.
var bad:=0
var checks:=0
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:bad+=1
	print(("PASS " if ok else "FAIL ")+msg)
func _initialize()->void:call_deferred("run")
func run()->void:
	var region:=2
	var count:=100
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--storm-map="):region=arg.trim_prefix("--storm-map=").to_int()
		if arg.begins_with("--storm-count="):count=arg.trim_prefix("--storm-count=").to_int()
	var g:AvalancheGame=load("res://scenes/avalanche.tscn").instantiate()
	root.add_child(g)
	for i in 3:await physics_frame
	check(g.select_map(region),"select regional physical map")
	for i in 3:await physics_frame
	var bounds:=StormRegion.bounds(region)
	if region==2:
		check(bounds.size.x==1080 and bounds.size.y==300,"1.08km x300m open physical terrain")
		var matched:=true
		for point in [Vector2(-426.34,-41.24),Vector2(-155.88,72.59),Vector2(12.18,-93.57),Vector2(160.92,79.21),Vector2(306.25,-83.9),Vector2(440.2,62.2)]:
			var p:=Vector3(point.x,g.ground_height(point.x,point.y),point.y)
			var q:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*2,p-Vector3.UP*2,1)
			var hit:=g.get_world_3d().direct_space_state.intersect_ray(q)
			matched=matched and not hit.is_empty() and hit.get("collider")==g.region_node.terrain and absf(hit.position.y-p.y)<.03
		check(matched,"arbitrary barycentric terrain heights match real collision within 3cm")
		check(g.region_node.hazards.size()==89 and g.field_x()==450 and g.field_z()==125,"scattered real rock hazards and open planning footprint")
		var hulls:=true
		for rock in g.region_node.hazards:
			hulls=hulls and rock.get_child_count()>0 and rock.get_child(0) is CollisionShape3D and rock.get_child(0).shape is ConvexPolygonShape3D
		check(hulls,"all 89 authored rocks use actual model convex collision hulls")
	var seats:Dictionary={}
	for e in g.layout:seats[floori(e.x/g.zone_step())]=true
	check(seats.size()==3 and g.budget_used<=g.BUDGET,"three physically separated purchased demolition sections")
	g.tire_count=count;g.pattern=1
	check(g.begin(),"actual release confirmed")
	var velocities_at_95:=-1
	var hits_at_95:=-1
	var zones:Array[Dictionary]=[{},{},{}]
	var actual_chase_samples:=0
	var actual_chase_framed:=0
	for i in 72000:
		await physics_frame
		if g.phase=="RESULTS":break
		if g.elapsed>=95.0 and velocities_at_95<0:
			velocities_at_95=g.stopped_at_motion
			hits_at_95=g.hits
			print("PAST CAP ",region," at ",g.elapsed," moving=",velocities_at_95," hits=",hits_at_95)
		if i%12==0:
			if region==2 and g.elapsed>3.0 and not g.active.is_empty():
				var lead:RigidBody3D
				for body in g.active:
					if not is_instance_valid(lead) or body.position.x>lead.position.x:lead=body
				actual_chase_samples+=1
				if g.camera.is_position_in_frustum(lead.global_position):actual_chase_framed+=1
			for tire in g.active:
				for sec in 3:
					if tire.position.x>=float(sec)*g.zone_step() and not zones[sec].has(tire):
						zones[sec][tire]=tire.position.z
		if i%12000==0:print("SAMPLE ",g.elapsed," moving=",g.stopped_at_motion," hits=",g.hits," furthest=",g.furthest_x)
	for sec in 3:
		var zz:Array=zones[sec].values();zz.sort()
		print("SECTION ",sec+1," z arrivals ",zz)
	check(g.phase=="RESULTS","natural settlement/out-of-map completed without time cap")
	if g.phase!="RESULTS":
		print("UNSETTLED AT ",g.elapsed," moving=",g.stopped_at_motion," active=",g.active.size()," score=",g.score_base)
		quit(1);return
	var r:=g.result
	print("KM RESULT ",JSON.stringify(r)," hits beyond old cap=",r.hits-hits_at_95 if hits_at_95>=0 else 0)
	check(r.released==count and r.peak_active<=count,"all planned rigid bodies released; bounded pool")
	check(r.hits>0 and r.hits<=r.objects and r.score>0,"natural unique scoring")
	check(r.section_arrivals[0]>0 and r.section_arrivals[1]>0 and r.section_arrivals[2]>0,"actual traversal of all three sections")
	check(r.motion_at_finish==0 and r.finish_reason in ["SETTLED","OUT OF MAP"],"only physical quiet/out-of-map triggers result")
	check(Engine.time_scale==1.0 and g.camera_view==0,"normal simulation and unchanged selected camera")
	if region==2:
		check(r.furthest_x-g.launch_x()>900.0,"actual tire travelled over 900 horizontal metres")
		check(r.hits>=15 and r.barrels_burst>0 and r.chains>0,"substantial actual regional destruction, barrels and real chains")
		if count==100:check(hits_at_95>=0 and r.hits>hits_at_95,"actual new score beyond former time cap")
		check(actual_chase_samples>0 and float(actual_chase_framed)/actual_chase_samples>.85,"real lateral chase leads framed >85% of sampled gameplay")
		print("CAMERA FRAMED ",actual_chase_framed,"/",actual_chase_samples)
	var prior_runs:int=g.local_record().get("runs",0)
	g.reset_planning()
	check(g.begin(),"explicit stop fixture begins")
	for i in 400:
		await physics_frame
		if g.phase=="RELEASE" and g.released>0:break
	g.stop_storm()
	check(g.phase=="RESULTS" and g.result.finish_reason=="PLAYER STOP" and not g.result.record_saved and g.local_record().get("runs",0)==prior_runs,"manual Stop ends and does not fabricate a completed best")
	print("KM QA ",checks," assertions, ",bad," failures")
	quit(1 if bad else 0)
