extends SceneTree
# Actual radial career world and native official data. Test new art in
# representative real terrain cells, then normal tire input unchanged.
const Progress=preload("res://scripts/career_progress.gd")
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;if not ok:bad+=1
	print(("PASS " if ok else "FAIL ")+msg)
func run()->void:
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	g.career.progress.clean_stars.assign([3,3,3,3,3,3])
	g.career.progress.clean_scores.assign([1600,2200,3200,3800,4200,5000])
	check(g._career_set_stage(3,Progress.Mode.CAREER),"actual unlocked radial Caldera via campaign")
	await physics_frame
	var w:MountainWorld=g.world
	var art:=w.caldera_biome_scatter
	var terrain:=w.regional_profile as CalderaRadialRegion
	check(terrain!=null and terrain.dimensions()==Vector2(4480,4480),"actual 4.48km radial terrain")
	check(art!=null and art.plan.backend.begins_with("protonscatter@"),"actual native runtime consumes pinned official authored templates")
	if art==null:quit(1);return
	var target_count:=w.targets.get_child_count()
	var parked:=w.regional_cartons.size()
	var bodies:=w.scenery.fixed.size()+w.scenery.loose.size()
	check(art.trees.size()>8 and art.tree_bodies.is_empty(),"sparse lower deadwood authored without eager summit physics bodies")
	var lower:Vector3=art.trees[0].origin
	w.sync_region(lower);art.sync_trees(lower)
	await physics_frame
	var actual_tree_ray:=false
	for body:StaticBody3D in art.tree_bodies.values():
		var shape:ConcavePolygonShape3D=body.get_child(0).shape
		var faces:=shape.get_faces()
		for i in range(0,faces.size(),3):
			var a:Vector3=body.global_transform*faces[i]
			var b:Vector3=body.global_transform*faces[i+1]
			var c:Vector3=body.global_transform*faces[i+2]
			var mid:Vector3=(a+b+c)/3.0
			if mid.y<terrain.collision_height(mid.x,mid.z)+.6:continue
			var n:= (b-a).cross(c-a).normalized()
			if absf(n.y)>.75 or n.length_squared()<.9:continue
			var ray:=PhysicsRayQueryParameters3D.create(mid+n*.10,mid-n*.10,1)
			var hit:=w.get_world_3d().direct_space_state.intersect_ray(ray)
			if not hit.is_empty() and hit.collider==body:actual_tree_ray=true;break
		if actual_tree_ray:break
	check(art.tree_bodies.size()>0 and actual_tree_ray,"lower approach activates real scanned wood physics and actual Jolt ray")
	var start:=Vector3(-12,w.surface_fx_height(-12,0),0)
	w.sync_region(start);art.sync_trees(start)
	check(art.tree_bodies.is_empty() and w.scenery.fixed.size()+w.scenery.loose.size()==bodies,"actual lower colliders unload before upper route")

	var all_trees_safe:=true
	for tr in art.trees:
		var p:=tr.origin
		if Vector2(p.x,p.z).distance_to(CalderaRadialRegion.CRATER)<1345.0 or terrain.lava_signed_distance(p.x,p.z)<62.0:all_trees_safe=false
	check(all_trees_safe,"no trunks in hotter upper/crater routes or active lava")
	var total:=0
	var ground_rays:=0
	var deterministic:=true
	var ground_ok:=true
	var habitat_ok:=true
	for branch in [0,2,4,6]:
		var site:=terrain.route_point(700.0,branch,22.0)
		var pos:=Vector3(site.x,terrain.collision_height(site.x,site.y),site.y)
		w.sync_region(pos)
		art.sync_at(pos,4)
		check(art.live.size()<=4,"bounded activation on far branch "+str(branch))
		for k in 45:
			if art.pending<=0:break
			art.sync_at(pos)
		var local_count:=art.active_count
		check(local_count>100,"visible irregular scattered microclasts on branch "+str(branch))
		total+=local_count
		var one_ray:=false
		for cell in art.records:
			var rs:Array=art.records[cell]
			if rs.is_empty():continue
			if art._clast_records(cell)!=rs:deterministic=false
			for r:Dictionary in rs:
				var p:Vector3=r.ground
				ground_ok=ground_ok and absf(terrain.collision_height(p.x,p.z)-p.y)<.001
				habitat_ok=habitat_ok and terrain.lava_signed_distance(p.x,p.z)>=3.0 and Vector2(p.x,p.z).distance_to(CalderaRadialRegion.CRATER)>=200.0 and MeadowScatterBake.clear_site(art.clearance,Vector2(p.x,p.z),.25)
				if not one_ray:
					await physics_frame
					var query:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*2,p-Vector3.UP*2,1)
					var hit:=w.get_world_3d().direct_space_state.intersect_ray(query)
					if not hit.is_empty() and hit.collider==w.surface and absf(hit.position.y-p.y)<.02:ground_rays+=1;one_ray=true
		print("BIOME branch=",branch," residents=",local_count," cells=",art.live.size()," pending=",art.pending)
	check(deterministic,"same official template deterministic after regeneration")
	check(ground_ok and ground_rays>=3,"actual Jolt triangle contact supports scattered roots")
	check(habitat_ok,"every clast outside lava/crater and actual equipment clearance")
	check(art.max_cells<=105 and art.records.size()==art.live.size(),"bounded cell/cache residency over 20km2")
	check(target_count==w.targets.get_child_count() and parked==w.regional_cartons.size() and bodies==w.scenery.fixed.size()+w.scenery.loose.size(),"streaming does not inject target, rigid body, score or collider changes")
	w.sync_region(start);art.sync_at(start)
	print("CALDERA BIOME profile=",art.plan.profile," trees=",art.trees.size()," max_cells=",art.max_cells," max_instances=",art.max_instances," max_cell_ms=",art.last_generation_ms," targets=",target_count," parked=",parked," rays=",ground_rays," sampled_residents=",total)
	var launch:=InputEventKey.new();launch.keycode=KEY_SPACE;launch.pressed=true;g._unhandled_input(launch)
	for i in 7200:
		await physics_frame
		if g.state=="RESULTS":break
	check(g.total_path>400.0 and g.time>30.0,"normal actual Caldera starter tire still runs hundreds of metres on real terrain")
	print("BIOME NORMAL RELEASE path=",g.total_path," m time=",g.time,"s hits=",g.career_hits.hits.size()," score=",g.stage_score," p=",g.tire.position)
	print("CALDERA BIOME QA ",checks," checks, ",bad," failures; score=",g.stage_score)
	quit(1 if bad>0 else 0)
