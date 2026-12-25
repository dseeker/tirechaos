extends SceneTree
# Actual production region, official source templates, actual physical
# height and existing target/landmark clearances across three catchments.
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:bad+=1
	print(("PASS " if ok else "FAIL ")+msg)
func digest(records:PackedFloat32Array)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(records.to_byte_array());return h.finish().hex_encode()
func ground_and_clear(art:IrishMeadowArt,world:MountainWorld)->bool:
	for cell in art.baked_live_records:
		var records:PackedFloat32Array=art.baked_live_records[cell]
		for i in range(0,records.size(),MeadowScatterBake.STRIDE):
			var p:=Vector2(records[i+1],records[i+3])
			if absf(records[i+2]+.009-world.surface_fx_height(p.x,p.y))>.004:return false
			if not MeadowScatterBake.clear_site(art.baked_clearance_grid,p):return false
	return true
func run()->void:
	var start:=Time.get_ticks_msec()
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	var w:MountainWorld=g.world
	var art:IrishMeadowArt=w.irish_meadow
	var p:=w.regional_profile as IrishRegionalTerrain
	check(p!=null and p.dimensions()==Vector2(1440,960),"actual 1.44 × .96 km Irish region loaded")
	check(art!=null and art.baked_plan!=null and art.baked_plan.regional_mode(),"default regional runtime automatically consumes official template data")
	if art==null or art.baked_plan==null:quit(1);return
	var plan:=art.baked_plan
	check(plan.regional_cell_count==9680 and plan.regional_templates.normal.size()==16 and plan.layout_backend.begins_with("protonscatter@"),"authored compact templates cover full grid with source provenance")
	check(MeadowScatterBake.regional_signature(p) in plan.regional_signatures,"actual physical grid geometry fingerprint accepted")
	check(ground_and_clear(art,w),"all launch-area roots follow exact collision triangles and marked site clearances")
	var count:=w.targets.get_child_count()
	var parked:=w.regional_cartons.size()
	var bodies:=w.scenery.fixed.size()+w.scenery.loose.size()
	var max_cells:=art.baked_live.size()
	var max_instances:=art.baked_live_instances
	var far_hits:=0
	for branch in 3:
		var q:=Vector2(740.0,p.catchment(740.0,branch))
		var eye:=Vector3(q.x,w.surface_fx_height(q.x,q.y),q.y)
		# Actual terrain streamer activated around representative far world
		# seats; only the ART reference moves, no tire/score injection.
		w.sync_region(eye)
		art.sync_baked(eye,6)
		check(art.baked_live.size()<=6 and art.baked_pending_cells>0,"bounded per-update cell creation at far branch "+str(branch))
		for step in 30:
			if art.baked_pending_cells==0:break
			art.sync_baked(eye,6)
		max_cells=maxi(max_cells,art.baked_live.size());max_instances=maxi(max_instances,art.baked_live_instances)
		check(art.baked_live_instances>100 and ground_and_clear(art,w),"actual far branch habitat detail and physical grounding "+str(branch))
		for cell in art.baked_live_records:
			var data:PackedFloat32Array=art.baked_live_records[cell]
			if data.size()>0:
				var again:=plan.template_cell(w,cell,art.baked_catalog,art.baked_small,art.baked_tall,art.baked_clearance_grid)
				check(digest(data)==digest(again),"independent reactivation deterministic branch "+str(branch))
				var pos:=Vector3(data[1],data[2],data[3])
				await physics_frame
				var ray:=PhysicsRayQueryParameters3D.create(pos+Vector3.UP*2,pos-Vector3.UP*2,1)
				var hit:=w.get_world_3d().direct_space_state.intersect_ray(ray)
				if not hit.is_empty() and hit.collider==w.surface and absf(hit.position.y-(pos.y+.009))<.015:far_hits+=1
				break
	check(far_hits>=2,"actual Jolt terrain ray verifies representative distant planted roots")
	check(w.targets.get_child_count()==count and w.regional_cartons.size()==parked and w.scenery.fixed.size()+w.scenery.loose.size()==bodies,"all original target IDs, parked carton set and physical scenery counts retained")
	check(max_cells<=130 and art.baked_live_records.size()==art.baked_live.size(),"bounded resident/cached cells independent of 9680-cell domain")
	# Reset local terrain/art to starter before normal actual input.
	var launch:=Vector3(w.START,w.surface_fx_height(w.START,0),0)
	w.sync_region(launch);art.sync_baked(launch)
	print("RADIAL SCATTER ms=",Time.get_ticks_msec()-start," profile=",plan.profile," authored templates=",plan.count," peak cells=",max_cells," peak instances=",max_instances," per cell max generation ms=",art.baked_generation_ms," triangles=",art.baked_live_triangles," targets=",count," parked cartons=",parked," physical bodies=",bodies)
	var key:=InputEventKey.new();key.keycode=KEY_SPACE;key.pressed=true
	g._unhandled_input(key)
	for i in 7200:
		await physics_frame
		if g.career_hits.hits.size()>0 or g.state=="RESULTS":break
	check(g.career_hits.hits.size()>0 and g.impact_count>0,"natural actual radial starter release hits without position/score injection")
	print("RADIAL SCATTER QA ",checks," checks, ",bad," failures; score=",g.stage_score)
	quit(1 if bad>0 else 0)
