extends SceneTree
# Natural release only, no target/camera or velocity injection.
var checks:=0
var bad:=0
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:bad+=1
	print(("PASS " if ok else "FAIL ")+msg)
func _initialize()->void:call_deferred("run")
func run()->void:
	var regions:Array[int]=[0,1,2,3,4]
	var count:=100
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--storm-map="):regions=[arg.trim_prefix("--storm-map=").to_int()]
		if arg.begins_with("--storm-count="):count=arg.trim_prefix("--storm-count=").to_int()
	var g:AvalancheGame=load("res://scenes/avalanche.tscn").instantiate()
	root.add_child(g)
	for i in 3:await physics_frame
	for region in regions:
		check(g.select_map(region),"select regional arena "+str(region))
		check(is_instance_valid(g.region_node.terrain) and g.region_node.hazards.size()>5,"real expanded terrain+obstacle bodies")
		var b:=StormRegion.bounds(region)
		check(b.size==Vector2(1080,300) if region==2 else b.size==Vector2(230,76),"actual continuous region footprint")
		for i in 2:await physics_frame
		var matched:=true
		for x in ([-426.0,12.0,160.0,305.0] if region==2 else [-50.0,12.0,40.0,75.0]):
			var p:=Vector3(x,g.ground_height(x,25.0),25.0)
			var query:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*2,p-Vector3.UP*2,1)
			var hit:=g.get_world_3d().direct_space_state.intersect_ray(query)
			matched=matched and not hit.is_empty() and hit.get("collider")==g.region_node.terrain and absf(hit.position.y-p.y)<.03
		check(matched,"actual triangle collider follows terrain height across all sections")
		var sections:Dictionary={}
		for e in g.layout:sections[floori(float(e.x)/g.zone_step())]=true
		check(sections.size()==3 and g.budget_used<=g.BUDGET,"authored layout spans three real demolition sections")
		g.tire_count=count
		g.pattern=1
		var manual:=g.camera_view
		check(g.begin(),"actual release confirmed")
		for i in 72000:
			await physics_frame
			if g.phase=="RESULTS":break
		check(g.phase=="RESULTS" and g.released==count,"all planned bodies naturally released, results reached")
		if g.phase!="RESULTS":quit(1);return
		var r:=g.result
		print("EXPANDED RESULT ",region," ",JSON.stringify(r))
		check(r.section_arrivals[0]>0 and r.section_arrivals[1]>0 and r.section_arrivals[2]>0,"actual rolling tires traverse all three sections")
		check(r.hits>0 and r.hits<=r.objects and r.score>0,"actual unique targets produce score")
		check(r.last_hit_s-r.first_hit_s>=5.0 and r.last_hit_s>10.0,"meaningful sustained hit window, not artificial wait")
		check(r.barrels_burst>0 and r.chains>0,"physical barrel burst and chain reaction")
		check(g.camera_view==manual and Engine.time_scale==1.0,"no automatic camera or slow motion hijack")
		var marked:=0
		for meta in g.target_meta.values():
			if meta.hit:marked+=1
		check(marked==r.hits and r.peak_active<=count,"one score per target and finite pool")
		g.reset_planning()
	print("EXPANDED QA ",checks," assertions, ",bad," failures")
	quit(1 if bad else 0)
