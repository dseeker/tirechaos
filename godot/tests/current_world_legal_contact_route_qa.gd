extends SceneTree
# Held actual native source fixture. Real public UI and Space only;
# no direct target/physics/score/time/camera/state modification.
const FLAGS:=["--irish-scale","--highland-scale","--regional-landcover-art","--regional-horizon-art","--highland-light-normal-field","--regional-ground-ecology","--regional-woodland-groves","--dolomite-strata","--caldera-eroded","--caldera-lithofacies","--caldera-expedition-targets","--caldera-lava-art","--caldera-lava-art-refined","--true-scale-swiss","--swiss-survey-detail","--swiss-village-realist","--swiss-surveyed-skyline","--swiss-exterior-dtm","--true-scale-everest"]
var g:Node3D
var output:FileAccess
var checks:=0
var bad:=0
var launch_frame:=0
var last_tick:=-1
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func v(p:Vector3)->Array:return [p.x,p.y,p.z]
func tf(t:Transform3D)->Dictionary:return {"origin":v(t.origin),"basis":[v(t.basis.x),v(t.basis.y),v(t.basis.z)]}
func record(kind:String,data:Dictionary,flush:=false)->void:
	if output==null:return
	output.store_line(JSON.stringify({"kind":kind,"data":data}))
	if flush:output.flush()
func key(down:bool)->InputEventKey:
	var e:=InputEventKey.new();e.pressed=down;e.keycode=KEY_SPACE;e.physical_keycode=KEY_SPACE
	return e
func shape_row(node:CollisionShape3D)->Dictionary:
	var s:=node.shape
	var data:Dictionary={"transform":tf(node.transform),"disabled":node.disabled,"class":s.get_class() if s!=null else ""}
	if s is BoxShape3D:data["size"]=v(s.size)
	elif s is CylinderShape3D or s is CapsuleShape3D:data["radius"]=s.radius;data["height"]=s.height
	elif s is SphereShape3D:data["radius"]=s.radius
	elif s is ConvexPolygonShape3D:
		var points:Array=[]
		for p in s.points:points.append(v(p))
		data["points"]=points
	return data
func shapes(node:Node)->Array:
	var out:Array=[]
	for n in node.get_children():
		if n is CollisionShape3D:out.append(shape_row(n))
	return out
func target_snapshot(full:=false)->Array:
	var out:Array=[]
	for t:Node in g.world.targets.get_children():
		if not t is DescentTarget:continue
		var actual:=t as DescentTarget
		var row:Dictionary={"id":actual.target_id,"kind":actual.kind,"catalog_id":actual.prop_catalog_id,"material_kind":actual.impact_material_kind(),"broken":actual.broken,"visible":actual.visible,"layer":actual.collision_layer,"mask":actual.collision_mask,"transform":tf(actual.global_transform),"mass":actual.prop_mass,"light_mass":actual.career_light_mass}
		if full:row["shapes"]=shapes(actual)
		if is_instance_valid(actual.light_body):
			row["light_body"]={"transform":tf(actual.light_body.global_transform),"mass":actual.light_body.mass,"parked":actual.light_body.parked,"layer":actual.light_body.collision_layer,"mask":actual.light_body.collision_mask}
			if full:row["light_body"]["shapes"]=shapes(actual.light_body)
		out.append(row)
	out.sort_custom(func(a:Dictionary,b:Dictionary):return a.id<b.id)
	return out
func body_row()->Dictionary:
	return {"tick":int(g.tick),"actual_physics_frame":Engine.get_physics_frames(),"launch_relative_physics_frame":Engine.get_physics_frames()-launch_frame,
		"actual_process_frame":Engine.get_process_frames(),"time":g.time,"time_scale":Engine.time_scale,"paused":get_tree().paused,
		"distance":g.distance,"path":g.total_path,"tire":tf(g.tire.global_transform),"velocity":v(g.tire.linear_velocity),"angular_velocity":v(g.tire.angular_velocity),
		"world_life_clock":g.world.life_clock,"score":g.stage_score,"impact_count":g.impact_count,"fixed_hits":g.fixed_hit_count,"hits":g.career_hits.hits.duplicate(true),
		"audio_events":g.foley.audio_events,"state":g.state,"shots":g.shots,"run_id":g.run_id}
func run()->void:
	var case_name:=""
	var filename:=""
	var trace_path:=""
	var expected_foley:=false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--route-case="):case_name=a.trim_prefix("--route-case=")
		if a.begins_with("--route-observations="):filename=a.trim_prefix("--route-observations=")
		if a.begins_with("--trace="):trace_path=a.trim_prefix("--trace=")
		if a=="--route-expected-foley=on":expected_foley=true
	check(case_name in ["resisted-16","destructive-0"] and not filename.is_empty() and not trace_path.is_empty(),"explicit predeclared case and raw observation/actual trace paths")
	if bad:quit(1);return
	output=FileAccess.open(filename,FileAccess.WRITE)
	check(output!=null,"actual raw observation file opened")
	if bad:quit(1);return
	var expected_aim:=16.0 if case_name=="resisted-16" else 0.0
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 5:await physics_frame
	var profile:RegionalTerrainScale=g.world.regional_profile
	var actual_feature:=ExperimentalFeatures.runtime_requested(&"resisted_impact_foley")
	check(Array(WorldPreviewProfile.selected())==FLAGS and profile!=null and profile.stage==0 and profile.dimensions()==Vector2(1440,960),"actual same official map and all 19 flags")
	check(g.state=="READY" and g.next_gen_career and g.career.selected_id=="child_bike" and is_equal_approx(g.tire.mass,.36) and g.shots==5 and g.run_id==0 and g.stage_score==0 and g.career_hits.hits.is_empty() and g.slow_enabled,"actual fresh career and ordinary default cinema")
	check(g.tire.position.distance_to(Vector3(-12,144.323715209961,0))<.001 and g.power_slider.max_value==13.0 and actual_feature==expected_foley,"actual fresh map spawn, legal max and selected audio variant")
	check(g.trace.file!=null and g.trace.path==trace_path,"actual existing LabTrace started")
	if case_name=="destructive-0":check(not actual_feature,"destructive candidate uses original unmodified audio path")
	# Only ordinary UI controls. Their existing READY re-seating callback
	# remains the same game behavior, not a QA body/velocity placement.
	g.power_slider.value=g.power_slider.max_value
	g.aim_slider.value=expected_aim
	check(g.power_slider.value==13.0 and g.aim_slider.value==expected_aim,"actual requested legal UI values")
	record("before",{"case":case_name,"expected_foley":expected_foley,"actual_feature":actual_feature,"world_flags":Array(WorldPreviewProfile.selected()),"spawn":v(g.tire.position),"aim":g.aim_slider.value,"power":g.power_slider.value,"physics_hz":Engine.physics_ticks_per_second,"engine_hash":str(Engine.get_version_info().hash),"slow_enabled":g.slow_enabled,"targets":target_snapshot(true)},true)
	if bad:output.close();quit(1);return
	launch_frame=Engine.get_physics_frames()
	root.push_input(key(true),true);root.push_input(key(false),true)
	check(g.state=="RUNNING" and g.run_id==1 and g.shots==4 and not g.tire.freeze and is_equal_approx(g.tire.linear_velocity.length(),13.0) and g.tick==0,"actual one public Space at legal launch tick0")
	record("launch",body_row(),true)
	if bad:output.close();quit(1);return
	var first_hit:Dictionary={}
	var prefix:Array[int]=[]
	var prefix_ok:=true
	last_tick=0
	for i in 30000:
		await physics_frame
		if g.tick!=last_tick:
			if g.tick!=last_tick+1:check(false,"missing actual consecutive solver tick "+str(g.tick))
			last_tick=g.tick
			var row:=body_row()
			record("tick",row,g.tick%120==0 or g.state!="RUNNING")
			if g.tick>=56 and g.tick<=528 and g.tick%8==0:
				prefix.append(g.tick)
				prefix_ok=prefix_ok and Engine.time_scale==1.0 and not get_tree().paused and g.distance>=4.0
		if first_hit.is_empty() and not g.career_hits.hits.is_empty():
			first_hit={"row":body_row(),"target":str(g.career_hits.hits.keys()[0]),"targets":target_snapshot()}
			record("first_hit",first_hit,true)
		if g.state!="RUNNING":break
	check(prefix.size()==60 and prefix.front()==56 and prefix.back()==528 and prefix_ok,"actual 60 legal moving prefix ticks at 1x")
	check(not first_hit.is_empty() and first_hit.row.tick>528,"actual first genuine accepted hit after unchanged prefix")
	if not first_hit.is_empty():
		var entry:Dictionary=first_hit.row.hits[first_hit.target]
		check(entry.evidence_ns>0 and entry.speed_mps>=1.2,"actual genuine target ledger evidence")
		if case_name=="resisted-16":
			check(first_hit.target=="B0-SITE-68" and first_hit.row.tick==8495 and entry.category=="RESISTED TARGET","actual predeclared fresh resisted target and tick reproduced")
		else:
			check(first_hit.target=="B0-SITE-07" and entry.category=="BROKEN TARGET" and first_hit.row.impact_count>0 and first_hit.row.audio_events>0,"actual predeclared destructive target and actual sound after prefix")
	check(g.state=="RESULTS" and g.tire.linear_velocity.length()<=.18001,"actual bounded natural no-motion result")
	if case_name=="resisted-16":
		check(g.stage_score==776 and g.tick==23181 and g.career_hits.hits.size()==1 and g.impact_count==0 and g.foley.audio_events==(1 if expected_foley else 0),"actual exact original route/score/impact count, only expected real Foley event changes")
	var final:Dictionary=body_row()
	final["rest"]=g.run_rest.snapshot()
	final["targets"]=target_snapshot()
	final["career_result"]=g.career.last_result
	record("terminal",final,true)
	var before_world:=g.world
	for i in 420:
		if g.state=="READY":break
		await physics_frame
	check(g.state=="READY" and g.world==before_world and g.run_id==1 and g.shots==4 and g.stage_score==final.score and g.career_hits.hits==final.hits and g.tire.freeze,"actual same-world autoREADY preserved score/shot/hits")
	record("auto_ready",body_row(),true)
	record("result",{"checks":checks,"failures":bad},true)
	output.close()
	print("CURRENT WORLD LEGAL CONTACT ROUTE ",case_name," checks=",checks," failures=",bad)
	quit(int(bad>0))
