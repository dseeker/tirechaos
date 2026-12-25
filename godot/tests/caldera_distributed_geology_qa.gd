extends SceneTree
# Real radial career scene; coverage QA moves the terrain reference only,
# never a rolling tire during natural launches. Source masks, physical
# placement and current target/voxel obstacles are checked.
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:bad+=1
	print(("PASS " if ok else "FAIL ")+label)
func ray(body:StaticBody3D,world:MountainWorld)->bool:
	var shape:CollisionShape3D=body.get_child(0)
	var physical:PackedVector3Array=(shape.shape as ConcavePolygonShape3D).get_faces()
	for i in range(0,physical.size()-2,57):
		var a:Vector3=shape.global_transform*physical[i]
		var b:Vector3=shape.global_transform*physical[i+1]
		var c:Vector3=shape.global_transform*physical[i+2]
		var mid:Vector3=(a+b+c)/3.0
		if mid.y<world.surface_fx_height(mid.x,mid.z)+.36:continue
		var n:Vector3=(b-a).cross(c-a).normalized()
		if n.length()<.5:continue
		var query:=PhysicsRayQueryParameters3D.create(mid+n*.16,mid-n*.16,1)
		query.hit_back_faces=true
		var result:=world.get_world_3d().direct_space_state.intersect_ray(query)
		if not result.is_empty() and result.collider==body:return true
	return false
func run()->void:
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	for i in 6:g.career.progress.clean_stars[i]=2 if i<3 else 0
	check(g._career_set_stage(3,CareerProgress.Mode.CAREER),"legal actual radial Caldera stage")
	await physics_frame
	var w:MountainWorld=g.world
	var field:CalderaRockLandscape=w.caldera_rock_landscape
	var geo:CalderaDistributedGeology=field.distributed
	if geo==null:check(false,"distributed actual source loaded");quit(1);return
	var p:=w.regional_profile as CalderaRadialRegion
	check(geo.plans.size()>=105 and geo.plans.size()<=145,"genuine full-map substantial geologic plan")
	check(geo.sector_counts.size()==8 and Array(geo.sector_counts).all(func(x):return x>=12),"all eight geological bearings have detailed physical source sites")
	check(geo.band_counts.size()==9 and Array(geo.band_counts).all(func(x):return x>=10),"all nine radial bands from upper slopes to lower1900m")
	check(geo.active.is_empty(),"no new eager summit physics bodies")
	var ids:Dictionary={}
	var safe:=true;var grounded:=true;var pbr_ok:=true
	var minr:=INF;var maxr:=0.0
	for d in geo.plans:
		if ids.has(d.id):safe=false
		ids[d.id]=true
		var pos:Vector2=d.p
		minr=minf(minr,pos.distance_to(CalderaRadialRegion.CRATER));maxr=maxf(maxr,pos.distance_to(CalderaRadialRegion.CRATER))
		safe=safe and p.lava_signed_distance(pos.x,pos.y)>d.radius+2.9
		for sector in 8:
			var q:Vector2=pos+Vector2.from_angle(float(sector)*TAU/8.0)*float(d.radius)
			safe=safe and not p.is_lava(q.x,q.y)
		for target in w.targets.get_children():
			safe=safe and pos.distance_to(Vector2(target.position.x,target.position.z))>=d.radius+4.49
		for old in field.placements:
			safe=safe and pos.distance_to(old.p)>=d.radius+old.radius+1.99
		grounded=grounded and d.exposed_ratio>=.30 and d.embedded_ratio>=.15
		var batch:MultiMeshInstance3D=geo.batches[d.group].node
		var mat:BaseMaterial3D=batch.material_override
		pbr_ok=pbr_ok and mat.albedo_texture!=null and mat.normal_enabled and mat.normal_texture!=null and mat.roughness_texture!=null and mat.ao_enabled and mat.ao_texture!=null
	check(safe and minr>=200.0 and maxr>=1780.0 and maxr<=1900.0,"all actual geometry envelopes separate from lava, targets, old crags across complete radial range")
	check(grounded and pbr_ok,"real scan geometry embedded/exposed, all PBR maps bound")
	var original_targets:=w.targets.get_child_count()
	var parked:=w.regional_cartons.size()
	var grid_count:=0;var exact:=true
	# Sweep a 200m Cartesian grid over the complete playable radial disc,
	# forced reference-only diagnostic. No physical target/score injection.
	for x in range(-1900,1901,200):
		for z in range(-1900,1901,200):
			var q:=Vector2(x,z)
			if q.distance_to(CalderaRadialRegion.CRATER)>1830.0:continue
			geo.sync(Vector3(q.x,0,q.y),Vector3(70,0,0),true);grid_count+=1
			for i in geo.active:
				var d:Dictionary=geo.plans[i]
				var body:StaticBody3D=geo.active[i]
				var shape:CollisionShape3D=body.get_child(0)
				var verts:PackedVector3Array=(shape.shape as ConcavePolygonShape3D).get_faces()
				var src:PackedVector3Array=geo.faces[d.sku]
				var shape_ok:bool=verts.size()==src.size() and shape.position.is_equal_approx(d.move)
				if not verts.is_empty():
					for j in [0,verts.size()/2,verts.size()-1]:shape_ok=shape_ok and verts[j].is_equal_approx(src[j]*float(d.factor))
				var group:Dictionary=geo.batches[d.group]
				var batch:MultiMeshInstance3D=group.node
				# Dummy RenderingServer intentionally returns identity for
				# MultiMesh getters. Verify exact source render INPUT and
				# actual body transform here; native fixture separately reads
				# live renderer data (including after mesh LOD switch).
				var render_input:Transform3D=group.poses[d.group_index]
				var physical_pose:=Transform3D(body.global_basis.scaled(Vector3.ONE*float(d.factor)),shape.global_position)
				var mesh_ok:bool=batch.multimesh.mesh==geo.source[d.sku]
				var pose_ok:bool=render_input.is_equal_approx(d.render) and physical_pose.is_equal_approx(render_input)
				if DisplayServer.get_name()!="headless":
					var actual:=batch.global_transform*batch.multimesh.get_instance_transform(d.group_index)
					pose_ok=pose_ok and actual.is_equal_approx(render_input)
				if exact and not (shape_ok and mesh_ok and pose_ok):print("GRID EXACT FIRST MISMATCH shape=",shape_ok," mesh=",mesh_ok," pose=",pose_ok," physical=",physical_pose," expect=",d.render," id=",d.id)
				exact=exact and shape_ok and mesh_ok and pose_ok
			if grid_count%10==0:await process_frame
	check(grid_count>=250 and exact,"complete Cartesian grid verifies actual collision and exact near-render authoring inputs")
	check(geo.peak_active<=geo.MAX_ACTIVE and geo.peak_triangles<=geo.MAX_PHYSICAL_TRIANGLES and geo.peak_near_misses==0,"bounded live bodies/triangles with zero unprotected near macro sites")
	var rays:=0
	for sector in 8:
		var i:= -1
		for index in geo.plans.size():
			var d:Dictionary=geo.plans[index]
			if d.sector==sector and d.band>=5:i=index;break
		if i<0:continue
		var pose:Vector3=geo.plans[i].origin
		w.sync_region(pose)
		geo.sync(pose,Vector3.ZERO,true)
		await physics_frame
		if geo.active.has(i) and ray(geo.active[i],w):rays+=1
	check(rays>=7,"actual Jolt exposed scan triangle ray across lower eight sectors")
	var start:=Vector3(-12,w.surface_fx_height(-12,0),0)
	w.sync_region(start);geo.sync(start,Vector3.ZERO,true)
	check(geo.active.is_empty() and w.targets.get_child_count()==original_targets and w.regional_cartons.size()==parked,"stream recedes before summit, all scored target IDs/parked bodies intact")
	print("CALDERA DISTRIBUTED QA metrics ",JSON.stringify(geo.snapshot())," grid=",grid_count," rays=",rays," radial_m=",minr,"..",maxr)
	print("CALDERA DISTRIBUTED QA ",checks," checks, ",bad," failures")
	quit(1 if bad>0 else 0)
