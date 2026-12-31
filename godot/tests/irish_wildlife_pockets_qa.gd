extends SceneTree
## Actual ordinary READY source wildlife witness. Never launch, touch score,
## teleport any actor, call impact handlers or inject terrain/life clock.
var game:Node3D
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func v(p:Vector3)->Array:return [p.x,p.y,p.z]
func tf(t:Transform3D)->Array:return [v(t.basis.x),v(t.basis.y),v(t.basis.z),v(t.origin)]
func digest(bytes:PackedByteArray)->String:
	var ctx:=HashingContext.new();ctx.start(HashingContext.HASH_SHA256);ctx.update(bytes);return ctx.finish().hex_encode()
func actual_shape(target:DescentTarget)->CollisionShape3D:
	for child in target.get_children():
		if child is CollisionShape3D and not child.disabled and child.shape is BoxShape3D:return child
	return null
func target_snapshot(t:DescentTarget)->Dictionary:
	var shapes:Array[Dictionary]=[]
	for child in t.find_children("*","CollisionShape3D",true,false):
		var c:=child as CollisionShape3D
		if c==null or c.disabled or c.shape==null:continue
		var owner:=c.get_parent() as CollisionObject3D
		if owner==null or owner.collision_layer==0:continue
		var mesh:=c.shape.get_debug_mesh()
		shapes.append({"class":c.shape.get_class(),"world":tf(c.global_transform),"box_size":v(c.shape.size) if c.shape is BoxShape3D else [],"bounds":v(mesh.get_aabb().size) if mesh!=null else []})
	return {"id":t.target_id,"kind":t.kind,"pose":tf(t.global_transform),"layer":t.collision_layer,"mask":t.collision_mask,"light_mass":t.career_light_mass,"prop_id":t.prop_catalog_id,"shapes":shapes,
		"actual_animal_mass":t.physical_animal_mass() if t.kind>=3 else null,"actual_graze_origin":v(t.graze_origin) if t.kind>=3 else null,"actual_clip":t.animal_clip if t.kind>=3 else ""}
func originals()->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	for node in game.world.targets.get_children():
		var t:=node as DescentTarget
		if t!=null and not t.target_id.begins_with("B0-HABITAT-WILD-"):out.append(target_snapshot(t))
	out.sort_custom(func(a,b):return String(a.id)<String(b.id))
	return out
func run()->void:
	var arm:="stock"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--wildlife-pocket-arm="):arm=a.trim_prefix("--wildlife-pocket-arm=")
	var expected:=arm=="positive"
	check(arm in ["stock","positive","negative"] and OS.get_environment("IRISH_WILDLIFE_QA_ISOLATED")=="1" and "irish-wildlife-qa" in OS.get_environment("XDG_DATA_HOME"),"actual isolated disposable wildlife geometry witness")
	check(not FileAccess.file_exists("user://descent_career_v2.cfg") and not FileAccess.file_exists("user://tirechaos-settings.cfg"),"actual fresh profile")
	if failures>0:quit(2);return
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game)
	for i in 12:await physics_frame
	if not is_instance_valid(game.world) or not is_instance_valid(game.tire):check(false,"actual Ireland stage loaded");quit(2);return
	check(game.next_gen_career and game.biome==0 and game.state=="READY" and game.career.mode==0 and game.career.selected_id=="child_bike" and game.world.regional_profile is IrishRegionalTerrain and not game.world.regional_profile is IrishMappedTerrain,"actual ordinary child Ireland READY")
	check(game.world.regional_profile.rolling_meadows_active and ExperimentalFeatures.runtime_requested(&"irish_wildlife_pockets")==expected and ExperimentalFeatures.cli_decision(&"irish_wildlife_pockets")==(null if arm=="stock" else expected),"actual independent wildlife flag and common rolling geography")
	var original_before:=originals()
	var new_animals:Array[DescentTarget]=[]
	var rows:Dictionary={}
	var species:Dictionary={}
	var pockets:Dictionary={}
	var bands:Dictionary={}
	var sides:Dictionary={}
	for node in game.world.targets.get_children():
		var a:=node as DescentTarget
		if a==null or not a.target_id.begins_with("B0-HABITAT-WILD-"):continue
		new_animals.append(a)
		var shape:=actual_shape(a)
		var existing:bool=game.world.wildlife.has(a)
		var valid:bool=a.kind in [3,4,5,6,7,8] and a.collision_layer==2 and a.collision_mask==(4|8) and existing and a.has_meta("irish_wildlife_pocket") and is_instance_valid(shape) and is_instance_valid(a.animal_model) and is_instance_valid(a.animal_animation) and is_instance_valid(a.animal_skeleton)
		check(valid,"actual licensed physical skeletal actor "+a.target_id)
		if not valid:continue
		check((shape.shape as BoxShape3D).size.is_equal_approx(DescentTarget.ANIMAL_SIZES[a.kind-3]) and absf(a.physical_animal_mass()-(680. if a.kind==3 else float(DescentTarget.ANIMAL_MASSES[a.kind-3])))<.001,"actual unchanged physical proxy and mass "+a.target_id)
		var path:String="res://assets/models/"+DescentTarget.ANIMAL_MODELS[a.kind-3]+".glb"
		check(a.animal_model.scene_file_path==path and a.animal_animation.has_animation(DescentTarget.ANIMAL_MOVE[a.kind-3]),"actual licensed source path and gait clip "+a.target_id)
		var origin:Vector3=(a.get_parent() as Node3D).to_global(a.graze_origin)
		var site:=Vector2(origin.x,origin.z)
		check(site.x>=44. and site.x<=1121. and not IrishStarterHardClearance.intersects(site,IrishWildlifePockets.footprint(a.kind)),"actual entire animal gait outside protected launch "+a.target_id)
		species[str(a.kind)]=true;pockets[str(a.get_meta("irish_wildlife_pocket"))]=true
		bands["near" if site.x<200. else ("middle" if site.x<800. else "far")]=true
		sides["south" if site.y<0. else "north"]=true
		rows[a.target_id]={"id":a.target_id,"kind":a.kind,"physical_mass_kg":a.physical_animal_mass(),"box":v((shape.shape as BoxShape3D).size),"source":path,
			"origin":v(origin),"pocket":int(a.get_meta("irish_wildlife_pocket")),"actual_samples":0,"max_motion_m":0.,"min_ground_normal_y":1.,"min_water_distance":INF,
			"actual_shape_overlap_count":0,"wet_samples":0,"clips":{},"actual_poses":{},"max_source_footprint_m":IrishWildlifePockets.footprint(a.kind),"first_overlap":[]}
	if expected:
		check(new_animals.size()>=18 and new_animals.size()<=IrishWildlifePockets.MAX_ADDED and species.size()==6 and pockets.size()>=8 and bands.size()==3 and sides.size()==2,"actual diverse broad near/middle/far two-flank wildlife density")
	else:check(new_animals.is_empty(),"stock/explicit negative no extra animals")
	var start_tick:=Engine.get_physics_frames()
	# One complete real 16-second existing gait cycle in ordinary READY.
	# Query actual physical proxy with all other physical shapes; exclude
	# only itself and supporting terrain. No mutation of world or tide.
	for frame in range(1,16*Engine.physics_ticks_per_second+1):
		await physics_frame
		if frame%12!=0:continue
		for a in new_animals:
			if not rows.has(a.target_id):continue
			var row:Dictionary=rows[a.target_id]
			var p:=a.global_position
			var origin:=Vector3(row.origin[0],row.origin[1],row.origin[2])
			var displacement:=Vector2(p.x-origin.x,p.z-origin.z).length()
			row.actual_samples=int(row.actual_samples)+1
			row.max_motion_m=maxf(float(row.max_motion_m),displacement)
			row.min_ground_normal_y=minf(float(row.min_ground_normal_y),game.world.normal_at(p.x,p.z).y)
			row.min_water_distance=minf(float(row.min_water_distance),game.world.lake_distance(p.x,p.z))
			if game.world.in_lake(p.x,p.z) or game.world.surface_kind(p.x,p.z) not in ["GRASS","DIRT"]:row.wet_samples=int(row.wet_samples)+1
			row.clips[a.animal_clip]=true
			var skeleton:=a.animal_skeleton
			var bones:Array=[]
			for i in mini(32,skeleton.get_bone_count()):bones.append(tf(skeleton.get_bone_pose(i)))
			row.actual_poses[digest(var_to_bytes(bones))]=true
			var shape:=actual_shape(a)
			if not is_instance_valid(shape):row.actual_shape_overlap_count=int(row.actual_shape_overlap_count)+1;continue
			var query:=PhysicsShapeQueryParameters3D.new();query.shape=shape.shape;query.transform=shape.global_transform
			query.exclude=[a.get_rid(),game.world.surface.get_rid()];query.collision_mask=1|2;query.collide_with_bodies=true;query.collide_with_areas=false
			var hits:Array[Dictionary]=game.world.get_world_3d().direct_space_state.intersect_shape(query,8)
			if not hits.is_empty():
				row.actual_shape_overlap_count=int(row.actual_shape_overlap_count)+1
				if row.first_overlap.is_empty():
					for hit in hits:row.first_overlap.append(String(hit.collider.name))
	if expected:
		for id in rows:
			var r:Dictionary=rows[id]
			check(r.actual_samples==160 and r.max_motion_m>.10 and r.max_motion_m<r.max_source_footprint_m and r.clips.size()>=2 and r.actual_poses.size()>1,"actual source gait cycle and skeletal motion "+id)
			check(r.actual_shape_overlap_count==0 and r.wet_samples==0 and r.min_water_distance>=1.32 and r.min_ground_normal_y>=.85,"actual shape clear throughout genuine dry gait "+id)
			r["actual_pose_count"]=r.actual_poses.size();r.erase("actual_poses")
	var original_after:=originals()
	check(game.world.target_count==original_before.size()+new_animals.size() and game.world.wildlife.size()==original_before.filter(func(r):return int(r.kind)>=3).size()+new_animals.size(),"actual additive target and existing wildlife accounting")
	check(game.state=="READY" and game.tire.freeze and game.career_hits.hits.is_empty() and game.career_hits.launches==0 and game.stage_score==0 and not FileAccess.file_exists("user://tirechaos-settings.cfg"),"actual READY no score, launch or settings mutation")
	print("IRISH_WILDLIFE_POCKETS_READY "+JSON.stringify({"arm":arm,"expected":expected,"actual_elapsed_solver_ticks":Engine.get_physics_frames()-start_tick,"checks":checks,"failures":failures,"original_before":original_before,"original_after":original_after,"added":new_animals.size(),"species":species.keys(),"pockets":pockets.keys(),"bands":bands.keys(),"sides":sides.keys(),"actual_actors":rows}))
	game.trace.close()
	quit(0 if failures==0 else 1)
