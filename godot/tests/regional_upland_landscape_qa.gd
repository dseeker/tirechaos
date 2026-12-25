extends SceneTree
# Actual production career worlds and spatial reference sweeps; no tire
# pose/velocity or score manipulation during any natural gameplay test.
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;if not ok:bad+=1
	print(("PASS " if ok else "FAIL ")+label)
func ray(body:StaticBody3D,w:MountainWorld)->bool:
	var shape:CollisionShape3D=body.get_child(0)
	var physical:PackedVector3Array=(shape.shape as ConcavePolygonShape3D).get_faces()
	for i in range(0,physical.size()-2,15):
		var a:Vector3=shape.global_transform*physical[i]
		var b:Vector3=shape.global_transform*physical[i+1]
		var c:Vector3=shape.global_transform*physical[i+2]
		var mid:Vector3=(a+b+c)/3.0
		if mid.y<w.surface_fx_height(mid.x,mid.z)+.18:continue
		var n:Vector3=(b-a).cross(c-a).normalized()
		if n.length()<.5:continue
		var query:=PhysicsRayQueryParameters3D.create(mid+n*.12,mid-n*.12,1)
		query.hit_back_faces=true
		var result:=w.get_world_3d().direct_space_state.intersect_ray(query)
		if not result.is_empty() and result.collider==body:return true
	return false
func run()->void:
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	for i in 6:g.career.progress.clean_stars[i]=2 if i<1 else 0
	for stage in [0,1]:
		if stage>0:
			check(g._career_set_stage(stage,CareerProgress.Mode.CAREER),"legal actual Highland stage")
			await physics_frame
		var w:MountainWorld=g.world
		var geo:RegionalUplandLandscape=w.regional_upland_landscape
		var p:RegionalTerrainScale=w.regional_profile
		check(geo!=null and p!=null,"actual regional ecology automatically selected stage"+str(stage))
		if geo==null:quit(1);return
		check(geo.models.size()==(7 if "--no-mature-upland-woodland" in OS.get_cmdline_user_args() else (9 if "--regional-woodland-groves" in OS.get_cmdline_user_args() else 8)) and geo.scrub_sources.size()==2,"actual licensed source trunk/rock/scrub meshes loaded")
		check(geo.plans.size()>=45 and geo.scrub_instance_count>=100 and geo.type_counts.has("woodland") and geo.type_counts.has("weathered rock"),"full-map mixed habitat actual placements stage"+str(stage))
		check(Array(geo.band_counts).all(func(x):return x>=4) and Array(geo.side_counts).all(func(x):return x>=8),"all longitudinal bands and lateral sectors have macro detail stage"+str(stage))
		check(geo.active.is_empty(),"no new eager summit physics bodies")
		var ids:Dictionary={}
		var safe:=true;var ecology:=true;var mats:=true
		for d in geo.plans:
			if ids.has(d.id):safe=false
			ids[d.id]=true
			var loc:Vector2=d.p
			safe=safe and Rect2(p.minimum,p.dimensions()).has_point(loc) and loc.distance_to(RegionalUplandLandscape.START)>=185.0
			for target in w.targets.get_children():
				safe=safe and loc.distance_to(Vector2(target.position.x,target.position.z))>=d.radius+(3.50 if target.kind<3 else 3.05)-.01
			var model:Dictionary=geo.models[d.sku]
			var altitude:=clampf((w.surface_fx_height(loc.x,loc.y)-p.valley_y)/p.drop,0.0,1.35)
			if d.kind=="woodland":ecology=ecology and altitude<(.75 if stage==0 else .50) and p.normal_at(loc.x,loc.y).y>=.87
			if not model.tree:ecology=ecology and d.exposed_ratio>=.25 and d.embedded_ratio>=.18
			for j in model.near.get_surface_count():
				var material:=model.near.surface_get_material(j) as StandardMaterial3D
				mats=mats and material!=null and material.albedo_texture!=null
		check(safe and ecology and mats,"actual target clearance, lower woodland/rock habitat and original material maps stage"+str(stage))
		var original_targets:=w.targets.get_child_count()
		var parked:=w.regional_cartons.size()
		var grid_count:=0;var exact:=true
		var step:=140 if stage==0 else 210
		for x in range(int(p.minimum.x)+70,int(p.maximum.x),step):
			for z in range(int(p.minimum.y)+70,int(p.maximum.y),step):
				var pos:=Vector3(x,0,z)
				geo.sync(pos,Vector3(45,0,0),true);grid_count+=1
				for i in geo.active:
					var d:Dictionary=geo.plans[i]
					var body:StaticBody3D=geo.active[i]
					var col:CollisionShape3D=body.get_child(0)
					var vertices:PackedVector3Array=(col.shape as ConcavePolygonShape3D).get_faces()
					var src:PackedVector3Array=geo.models[d.sku].faces
					var okay:=vertices.size()==src.size()
					if okay and not vertices.is_empty():
						for j in [0,vertices.size()/2,vertices.size()-1]:okay=okay and vertices[j].is_equal_approx(src[j]*float(d.factor))
					var group:Dictionary=geo.batches[d.group]
					var physical:=Transform3D(body.global_basis.scaled(Vector3.ONE*float(d.factor)),col.global_position)
					okay=okay and physical.is_equal_approx(group.poses[d.group_index]) and group.node.multimesh.mesh==geo.models[d.sku].near
					exact=exact and okay
				if grid_count%10==0:await process_frame
		check(exact and grid_count>=50,"actual full terrain grid source/collider and submitted native pose agreement stage"+str(stage))
		check(geo.peak_guard_misses==0 and geo.peak_active<=geo.MAX_ACTIVE and geo.peak_triangles<=geo.MAX_PHYSICAL_TRIANGLES and geo.peak_scrub_cells<=35,"bounded physical and scrub streaming with zero unprotected nearby solids stage"+str(stage))
		var rays:=0
		for branch in 3:
			for role in ["woodland","weathered rock"]:
				for i in geo.plans.size():
					var d:Dictionary=geo.plans[i];var loc:Vector2=d.p
					var side:=clampi(floori((loc.y-p.minimum.y)/p.dimensions().y*3.0),0,2)
					if side!=branch or d.kind!=role:continue
					var pos:Vector3=d.origin
					w.sync_region(pos);geo.sync(pos,Vector3.ZERO,true)
					await physics_frame
					if geo.active.has(i) and ray(geo.active[i],w):rays+=1;break
		check(rays>=5,"actual Jolt hits reachable scanned wood and rock surfaces across bearings stage"+str(stage))
		var start:=Vector3(-12,w.surface_fx_height(-12,0),0)
		w.sync_region(start);geo.sync(start,Vector3.ZERO,true)
		check(geo.active.is_empty() and original_targets==w.targets.get_child_count() and parked==w.regional_cartons.size(),"stream returned to summit; actual scored IDs and parked bodies unchanged")
		print("UPLAND REGION QA metrics ",JSON.stringify(geo.snapshot())," grid=",grid_count," rays=",rays)
	print("REGIONAL UPLAND QA ",checks," checks, ",bad," failures")
	quit(1 if bad>0 else 0)
