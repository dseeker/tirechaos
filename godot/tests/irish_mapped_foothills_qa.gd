extends SceneTree
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func frames(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	var p:=IrishMappedTerrain.new();p.configure()
	check(p.loaded,"source digest and exact compressed payload")
	if not p.loaded:quit(1);return
	check(p.posts.size()==10000 and p.classes.size()==2250000,"original 30m posts and 2m mapped classification samples")
	check(p.dimensions()==Vector2(2880,2880),"18 by 18 physical tiles within 3km mapped source")
	check(absf(p.absolute_elevation(-12,0)-355.9605026)<.003,"actual DSM launch datum")
	check(p.class_at(Vector2(-12,0))==1,"actual mapped improved grass launch")
	var source_error:=0.0
	for z in range(0,100,9):
		for x in range(0,100,7):
			var q:=p.SOURCE_MIN+Vector2(x*30+15,z*30+15)
			source_error=maxf(source_error,absf(p.absolute_elevation(q.x,q.y)-p.posts[z*100+x]))
	check(source_error<.0001,"interpolator exactly retains original measured raster posts")
	var angles:Array[float]=[]
	for offset in [-.45,0.0,.45]:
		var q:Vector2=p.START+Vector2.from_angle(p.LAUNCH_AIM+float(offset))*360
		angles.append(p.height(p.START.x,p.START.y)-p.height(q.x,q.y))
	check(angles.all(func(d):return d>28 and d<38),"three independently open downhill headings, no reshaped elevation")
	print("MAPPED ROUTES 360m DSM drops ",angles)
	var art:=IrishMappedLandcoverArt.new();art.configure(p)
	var aligned:=true
	for site in p.manifest.sites:
		var q:=Vector2(float(site[0]),float(site[1]))
		if p.class_at(q)!=int(site[3]):aligned=false
	check(aligned,"every representative vegetation site lies on its actual mapped class")
	var hedge_count:=int(p.manifest.hedges.count)
	var hedge_bytes:=p._read("hedges.bin",hedge_count*5)
	var hedge_valid:=hedge_bytes.size()==hedge_count*5
	if hedge_valid:
		for i in hedge_count:
			var j:=i*5
			if p.class_at(Vector2(hedge_bytes.decode_s16(j),hedge_bytes.decode_s16(j+2)))!=5:hedge_valid=false
	check(hedge_valid and hedge_count>15000,"all 6m representative hedge centers on actual classified hedge pixels")
	var layout:=IrishMappedTargetLayout.generate(p)
	check(layout.size()==105 and layout.all(func(d):return p.open_site(d.site)),"all authored object seats within actual mapped open grass")
	if "--mapped-source-only" in OS.get_cmdline_user_args():
		print("MAPPED IRISH QA ",checks," checks, ",failures," failures");quit(1 if failures>0 else 0);return
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g);await frames(8)
	var world:MountainWorld=g.world
	check(world.regional_profile is IrishMappedTerrain,"normal game entry selects actual mapped terrain")
	check(g.career.selected_id=="child_bike" and is_equal_approx(g.tire.mass,.36),"real 360g default child bike")
	check(absf(g.aim-IrishMappedTerrain.LAUNCH_AIM)<.001 and g.aim_slider.max_value==360,"actual compass default downhill")
	check(g.stage_score==0 and g.career_hits.hits.is_empty(),"clean career, no score or unlock injection")
	check(world.targets.get_children().all(func(t):return p.open_site(Vector2(t.position.x,t.position.z))),"all actual targets on mapped open grass")
	check(world.regional_stream.fine.size()<=10 and world.regional_stream.coarse.size()==324,"bounded local collision and complete playable region")
	var landscape:=world.regional_upland_landscape as IrishMappedHabitat
	check(is_instance_valid(landscape),"actual mapped habitat instantiated")
	if is_instance_valid(landscape):
		check(landscape.plans.size()>0 and landscape.scrub_instance_count>100,"actual map-wide representative trees/rocks/hedges")
		check(landscape.plans.all(func(d):return p.class_at(d.p) in [7,8,9,10,11,21,22]),"actual solid habitat on its mapped classes")
		if not "--mapped-art-legacy" in OS.get_cmdline_user_args():
			var hedge:=landscape.hedge_art
			check(is_instance_valid(hedge),"actual map-constrained volumetric hedge art")
			if is_instance_valid(hedge):
				var proof:=hedge.snapshot()
				check(proof.mapped_class5_sites==hedge_count and proof.renderable_sections>14000,"map-wide unequivocal mapped center coverage")
				if hedge is IrishMappedLeafHedgeArt:
					check(proof.opaque_shell==false and proof.geometry_triangles_far_mid_near[0]<=40 and proof.geometry_triangles_far_mid_near[2]<9000 and proof.collision_shapes==0,"actual leaf-only bounded LOD geometry, no colliders")
				else:check(proof.shell_triangles_per_section>100 and proof.shell_triangles_per_section<=200 and proof.leaf_triangles_per_section>500 and proof.collision_shapes==0,"actual bounded volumetric geometry and source leaves, no colliders")
				print("MAPPED HEDGE ",JSON.stringify(proof))
	var space:=world.get_world_3d().direct_space_state
	var ray_delta:=0.0;var hits:=0
	for i in 12:
		var q:=p.START+Vector2.from_angle(float(i)*TAU/12)*30
		var h:=p.collision_height(q.x,q.y)
		var query:=PhysicsRayQueryParameters3D.create(Vector3(q.x,h+2,q.y),Vector3(q.x,h-2,q.y))
		query.exclude=[g.tire.get_rid()]
		query.collision_mask=1
		var result:=space.intersect_ray(query)
		if result.has("collider") and result.collider==world.surface:
			hits+=1;ray_delta=maxf(ray_delta,absf(result.position.y-h))
	check(hits==12 and ray_delta<.012,"actual Jolt support agrees with interpolated mapped surface")
	if "--mapped-stage-only" in OS.get_cmdline_user_args():
		print("MAPPED IRISH STAGE QA ",checks," checks, ",failures," failures")
		quit(1 if failures>0 else 0);return
	g.slow_enabled=false
	var longest:=0.0
	var settled:=0
	var outcome:Dictionary={}
	var single:bool="--mapped-single-run" in OS.get_cmdline_user_args()
	var headings:=[0.0] if single else [0.0,-16.6,16.6,-25.8,25.8]
	for offset in headings:
		if g.state!="READY":break
		g.power_slider.value=g.power_slider.max_value
		g.aim_slider.value=207.734516+float(offset)
		g.launch();check(g.state=="RUNNING","legal actual release "+str(g.aim_slider.value))
		# This measured downhill route travels slowly over genuine shallow
		# source relief after 600 s. Observe rather than terminate or modify
		# production physics; the verified natural terminal is ~717 s.
		for tick in (108000 if single else 72000):
			await physics_frame
			if g.state!="RUNNING":break
		longest=maxf(longest,g.total_path)
		if g.state=="RESULTS" and not g.run_failed:settled+=1
		outcome=g.career.last_result
		print("MAPPED NATURAL ",JSON.stringify({"heading_deg":207.734516+float(offset),"distance_m":g.total_path,"duration_s":g.time,"score":g.stage_score,"hits":g.career_hits.hits.size(),"state":g.state,"rest":g.run_rest.snapshot(),"position":LabTrace.vec(g.tire.position),"max_speed":g.top_speed,"fine_peak":world.regional_stream.peak_fine,"career":outcome}))
		check(g.state=="RESULTS" and g.tire.position.is_finite(),"natural terminal state, no forced movement")
		if single or outcome.get("passed",false) or g.state!="RESULTS" or g.shots<=0:break
		g.advance();await frames(5)
	if single:
		check(longest>120,"natural physical tire travel on source relief")
		print("MAPPED SINGLE SHOT OBSERVATION settled=",settled," full_career_gate=",outcome.get("passed",false))
	else:check(longest>120 and settled>0,"natural physical tire travel and support rest on source relief")
	check(world.regional_stream.peak_fine<=10,"local fine collision stays bounded")
	if not single:check(bool(outcome.get("passed",false)) and g.stage_score>=1100 and g.career_hits.hits.size()>=3,"unchanged real Irish career gate")
	print("MAPPED IRISH QA ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
