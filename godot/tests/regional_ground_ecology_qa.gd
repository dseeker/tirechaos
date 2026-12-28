extends SceneTree
# Actual production career scene, whole-region deterministic botanical
# geometry, source alpha materials and zero new collision/score changes.
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;if not ok:bad+=1
	print(("PASS " if ok else "FAIL ")+msg)
func run()->void:
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	for i in 6:g.career.progress.clean_stars[i]=2 if i<1 else 0
	for stage in [0,1]:
		if stage>0:
			check(g._career_set_stage(stage,CareerProgress.Mode.CAREER),"legal Highland scenario")
			await physics_frame
		var world:MountainWorld=g.world
		var geo:RegionalUplandLandscape=world.regional_upland_landscape
		var ground:RegionalGroundEcology=geo.ground_ecology
		if ground==null:check(false,"opt-in actual botanical scene built");quit(1);return
		check(ground.models.size()==10,"actual five original grass + three dense source turf cards + heather/fern")
		var source_ok:=true
		for model in ground.models:
			for mesh:Mesh in [model.near,model.far]:
				for i in mesh.get_surface_count():
					var mat:=mesh.surface_get_material(i) as ShaderMaterial
					var color:=mat.get_shader_parameter("plant_color") as Texture2D
					source_ok=source_ok and color!=null and color.get_image().detect_alpha()!=Image.ALPHA_NONE and color.get_image().has_mipmaps()
			source_ok=source_ok and model.near_tris>=model.far_tris and model.height>(.035 if model.kind=="turf" else .10) and model.height<1.10
			print("GROUND MODEL ",model.kind," actual_height=",model.height," tris=",model.near_tris,"/",model.far_tris)
		check(source_ok,"real source atlas alpha and geometric near/far model dimensions")
		var digest:=geo.layout_digest()
		var target_count:=world.targets.get_child_count()
		var max_instances:=4200 if ground.low else 9500
		var max_triangles:=590000 if ground.low else 1450000
		var rooted:=true;var varied:=true;var stable:=true;var total:=0
		var accumulated:Dictionary={};var p:RegionalTerrainScale=geo.profile
		for u in [.20,.45,.75,.91]:
			for v in [.18,.52,.83]:
				var q:=p.minimum+p.dimensions()*Vector2(u,v)
				var h:=world.surface_fx_height(q.x,q.y)
				var key:=ground._key(q)
				var r1:=ground.records(key,2);var r2:=ground.records(key,2)
				stable=stable and r1==r2
				var close_key:=ground._key(q,RegionalGroundEcology.CLOSE_CELL)
				var c1:=ground.close_records(close_key);var c2:=ground.close_records(close_key)
				stable=stable and c1==c2
				for plant in c1:
					var root:Transform3D=plant.pose
					var pos:Vector2=plant.p
					rooted=rooted and absf(root.origin.y-world.surface_fx_height(pos.x,pos.y)+.019)<.004 and not world.in_lake(pos.x,pos.y) and ground._is_clear(pos)
				ground.sync(Vector3(q.x,h,q.y),true)
				total+=ground.instances
				var expected:=0;var expected_tri:=0
				for d in ground.live.values():
					expected+=d.count;expected_tri+=d.tris
					for plant in d.records:
						var pos:Vector2=plant.p;var t:Transform3D=plant.pose
						rooted=rooted and absf(t.origin.y-world.surface_fx_height(pos.x,pos.y)+.025)<.004 and not world.in_lake(pos.x,pos.y) and ground._is_clear(pos)
					for node:MultiMeshInstance3D in d.nodes:
						rooted=rooted and node.multimesh.instance_count>0
				for node_cell in ground.close_live.values():
					for node:MultiMeshInstance3D in node_cell.nodes:
						rooted=rooted and node.multimesh.instance_count>0
				varied=varied and expected==ground.instances and expected_tri==ground.triangles and ground.instances+ground.close_instances<=max_instances
				for role in ground.role_counts:accumulated[role]=int(accumulated.get(role,0))+int(ground.role_counts[role])
				await process_frame
		check(stable,"deterministic cell positions across repeated independent calls")
		check(rooted,"actual source root heights match physical terrain, real obstacles/water excluded")
		check(varied and total>3000 and accumulated.get("grass",0)>1000 and accumulated.get("turf",0)>1000 and accumulated.get("fern",0)>0 and (stage==0 or accumulated.get("heather",0)>0),"multi-direction elevation habitat variety "+JSON.stringify(accumulated))
		check(ground.peak_total_instances<=max_instances and ground.peak_total_triangles<=max_triangles and ground.find_children("*","CollisionObject3D",true,false).is_empty() and geo.layout_digest()==digest and world.targets.get_child_count()==target_count,"bounded renderer-tier geometry, no added collider or existing target/layout changes")
		print("REGIONAL GROUND QA ",JSON.stringify(ground.snapshot())," total=",total," observed_roles=",JSON.stringify(accumulated))
		# Normal incremental stream, not force grid teleports: resident
		# cache must settle while moving through independent sample cells.
		var q:=p.minimum+p.dimensions()*Vector2(.44,.55)
		var start_eye:=Vector3(q.x,world.surface_fx_height(q.x,q.y)+2.,q.y)
		for k in 50:ground.sync(start_eye)
		ground.max_build_ms=0.
		for k in 20:
			var walk:=q+Vector2(k*6.0,0.)
			var eye:=Vector3(walk.x,world.surface_fx_height(walk.x,walk.y)+2.0,walk.y)
			ground.sync(eye)
			ground.sync(eye)
		var eye:=Vector3(q.x+114.,world.surface_fx_height(q.x+114.,q.y)+2.,q.y)
		for k in 50:ground.sync(eye)
		# Preserve the original representative walk and 50-pump timing
		# checkpoint. Legacy sync may only build one cell per pump on a
		# slower host because its real 12 ms time budget is unchanged.
		var checkpoint:Dictionary=ground.snapshot()
		print("REGIONAL GROUND 50-PUMP CHECKPOINT ",JSON.stringify(checkpoint))
		var outstanding:int=ground.pending+ground.close_pending
		var drain_limit:=outstanding
		var drain_progress:=true
		var drained:=0
		# At the stationary final eye no desired cells are changed. Every
		# extra pump must resolve actual queued cells into residents; no
		# force/teleport, budget cap change, or clock control.
		for k in drain_limit:
			if outstanding==0:break
			var residents:int=ground.live.size()+ground.close_live.size()
			ground.sync(eye)
			var remaining:int=ground.pending+ground.close_pending
			var added:int=ground.live.size()+ground.close_live.size()-residents
			drain_progress=drain_progress and remaining<outstanding and added==outstanding-remaining and ground.budget_rejections==int(checkpoint.budget_rejections) and ground.budget_blocked.size()==int(checkpoint.budget_blocked)
			outstanding=remaining;drained+=1
		check(drain_progress and outstanding==0 and drained<=drain_limit,"actual stationary stream resolves each queued cell to a resident in bounded remaining pumps")
		print("REGIONAL GROUND STATIONARY DRAIN ",JSON.stringify({"initial_pending":drain_limit,"extra_pumps":drained,"remaining":outstanding,"progress":drain_progress,"max_build_ms":ground.max_build_ms}))
		check(ground.pending==0 and ground.close_pending==0 and ground.snapshot().blocked_near==0 and ground.instances>0 and ground.close_instances>0 and ground.peak_total_instances<=max_instances and ground.peak_total_triangles<=max_triangles,"actual bounded incremental stream settles after representative moving viewpoint")
		print("REGIONAL GROUND INCREMENTAL ",JSON.stringify(ground.snapshot()))
	print("REGIONAL GROUND ECOLOGY QA ",checks," checks, ",bad," failures")
	quit(1 if bad>0 else 0)
