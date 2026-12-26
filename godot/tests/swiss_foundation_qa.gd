extends SceneTree
## Actual geo landmark collider and legacy structure seating. No terrain
## modification, no fixture scoring or artificial forces. Optional --swiss-
## survey-detail checks same stable footing across current/source height.
const Runtime=preload("res://scripts/career_runtime.gd")
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func ticks(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	var e=load("res://scenes/swiss_nextgen_stage.tscn").instantiate();root.add_child(e);await ticks(4)
	var fields:Dictionary=e.landmarks.foundation_records
	check(fields.size()==e.landmarks.buildings.size() and fields.size()>20,"every actual geographic house/lift has one fixed footing")
	var worst_gap:=-INF;var worst_intrusion:=-INF;var towers:=0
	for b in e.landmarks.buildings:
		var f:Dictionary=fields[str(b.name)]
		var c:CollisionShape3D=b.get_node_or_null("FoundationCollider")
		var box:=c.shape as BoxShape3D if is_instance_valid(c) else null
		check(box!=null and Vector2(box.size.x,box.size.z).is_equal_approx(f.size) and is_equal_approx(b.position.y+c.position.y-box.size.y*.5,f.bottom) and is_equal_approx(b.position.y+c.position.y+box.size.y*.5,f.top),"exact original footprint and actual footing collider "+str(b.name))
		# Independently sample a denser grid than construction support grid.
		var n:=maxi(3,ceili(maxf(f.size.x,f.size.y)/.18))
		var low:=INF;var high:=-INF
		for ix in n+1:
			for iz in n+1:
				var v:Vector3=b.global_transform*Vector3((float(ix)/n-.5)*f.size.x,0,(float(iz)/n-.5)*f.size.y)
				var h:float=e.world.height(v.x,v.z);low=minf(low,h);high=maxf(high,h)
				if e.world.survey_detail_enabled and e.world.has_method("survey_height_at"):
					var detail:float=e.world.call("survey_height_at",v.x,v.z);low=minf(low,detail);high=maxf(high,detail)
		var gap:float=f.bottom-low;var intrusion:float=high-f.top
		worst_gap=maxf(worst_gap,gap);worst_intrusion=maxf(worst_intrusion,intrusion)
		check(gap<=.001 and intrusion<=.001,"no floating or terrain through actual geo floor "+str(b.name))
		if f.kind=="lift":
			towers+=1
			var support:CollisionShape3D=b.get_node_or_null("LiftSupportCollider")
			check(is_instance_valid(support) and (support.shape as BoxShape3D).size.is_equal_approx(Vector3(1.2,9,1.2)) and is_zero_approx(support.position.y-4.5),"actual lift tower scale unchanged "+str(b.name))
	check(towers>0,"actual lift pylons have independent supports")
	print("GEO FOOTING ",fields.size()," towers=",towers," max_bottom_gap_m=",worst_gap," max_floor_intrusion_m=",worst_intrusion)
	# Intent-only fixture: actual geo launch, normal early real motion.
	var profile:=CareerProgress.new();profile.clean_stars.assign([2,2,2,2,0,0]);profile.clean_scores.assign([1265,2013,2875,3450,0,0]);profile.selected_tire="suv"
	e.use_profile(profile,CareerProgress.Mode.CAREER,true);await ticks(3)
	check(e.state=="READY" and e.launch(14.0,90.0),"natural actual geo Swiss launch remains available")
	await ticks(360)
	check(e.tire.position.is_finite() and e.path_length>0.0,"normal gravity-driven actual geo launch remains finite")
	root.remove_child(e);e.queue_free();await ticks(2)
	var g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(4)
	g.career.progress.clean_stars.assign([2,2,2,2,2,0]);g.career.progress.clean_scores.assign([1265,2013,2875,3450,4250,0])
	check(g._career_set_stage(4,Runtime.Progress.Mode.CAREER),"actual legacy Swiss fallback stage")
	await ticks(3)
	var posts:=0;var rails:=0;var roofs:=0;worst_gap=-INF
	for child in g.world.get_children():
		if not child is MeshInstance3D or not child.has_meta("structure_role"):continue
		var role:String=child.get_meta("structure_role")
		var b:StaticBody3D=g.world.scenery.get_node_or_null(str(child.get_meta("structure_body","")))
		check(is_instance_valid(b) and b.global_transform.is_equal_approx(child.global_transform) and (b.get_child(0).shape as BoxShape3D).size.is_equal_approx(child.mesh.get_aabb().size),"actual original-identity legacy mesh/collider pose and size "+role+":"+str(child.get_meta("structure_body","")))
		if role=="fence_rail":rails+=1
		if role=="shelter_roof":roofs+=1
		if role not in ["fence_post","shelter_post"]:continue
		posts+=1
		var s:Vector3=child.mesh.get_aabb().size
		var min_h:=INF
		for x in [-.5,0,.5]:
			for z in [-.5,0,.5]:
				var p:Vector3=child.global_position+Vector3(x*s.x,0,z*s.z)
				min_h=minf(min_h,g.world.height(p.x,p.z))
		var gap:float=child.global_position.y-s.y*.5-min_h
		worst_gap=maxf(worst_gap,gap)
		check(gap<=.001,"no floating actual legacy support on steep land "+role)
	check(posts==24 and rails==9 and roofs==3,"original three shelter/fence sites and obstacle counts preserved")
	print("LEGACY FOOTING posts=",posts," rails=",rails," roofs=",roofs," max_bottom_gap_m=",worst_gap)
	print("SWISS FOUNDATION QA checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
