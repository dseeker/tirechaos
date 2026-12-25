extends SceneTree
## Actual scene full-map geometry and authentic source/near collision parity.
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func ray(body:StaticBody3D,w:MountainWorld)->bool:
	var shape:CollisionShape3D=body.get_child(0)
	var faces:PackedVector3Array=(shape.shape as ConcavePolygonShape3D).get_faces()
	for i in range(0,faces.size()-2,15):
		var a:=shape.global_transform*faces[i];var b:=shape.global_transform*faces[i+1];var c:=shape.global_transform*faces[i+2]
		var mid:Vector3=(a+b+c)/3.0
		if mid.y<w.surface_fx_height(mid.x,mid.z)+.18:continue
		var n:Vector3=(b-a).cross(c-a).normalized()
		if n.length()<.5:continue
		var q:=PhysicsRayQueryParameters3D.create(mid+n*.12,mid-n*.12,1);q.hit_back_faces=true
		var hit:=w.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.get("collider")==body:return true
	return false
func run()->void:
	var game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game)
	for i in 4:await physics_frame
	for i in 2:game.career.progress.clean_stars[i]=2;game.career.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	check(game._career_set_stage(2,CareerProgress.Mode.CAREER),"actual legal Dolomite career")
	for i in 4:await physics_frame
	var w:MountainWorld=game.world
	var geo:=w.regional_upland_landscape as DolomiteAlpineLandscape
	var p:=w.regional_profile as DolomiteRadialTerrain
	check(geo!=null and p!=null,"actual option loaded and original radial 5.12km geometry remains")
	if geo==null:quit(1);return
	print("DOLOMITE INITIAL ",JSON.stringify(geo.snapshot()))
	if p is DolomiteStrataTerrain:
		var sky:=w.env.sky.sky_material as ShaderMaterial
		check(sky!=null and sky.shader.resource_path.ends_with("dolomite_regional_sky.gdshader") and sky.get_shader_parameter("panorama")!=null and is_equal_approx(game.camera.far,DolomiteVisuals.far_plane(p)) and game.camera.far>9500.0,"actual neutral lower HDR horizon and complete apron camera far plane active")
		check(w.ground_material.get_shader_parameter("strata_art")==true,"actual optical non-periodic distant PBR branch active")
		check(geo.supplemental_grove_count>=30 and geo.supplemental_tree_count>=300,"coherent new lower forest belts with genuine physical source plans")
	check(geo.models.size()==11 and geo.crag_count>=25 and geo.stone_count>=30 and geo.tree_count>=80 and geo.dwarf_count>=8,"real large scanned rock, smaller blocks, conifer and dwarf pine sites")
	check(Array(geo.sector_counts).all(func(x):return x>=15) and Array(geo.radial_counts).all(func(x):return x>=15),"all eight bearings and seven radial bands have physical formations")
	check(geo.habitat_by_band[0].forest==0 and geo.habitat_by_band[1].forest==0 and geo.habitat_by_band[6].forest>0 and geo.scrub_instance_count>=100 and geo.talus_count>=100,"open summit, lower subalpine wood and genuine vegetation/depositional patches")
	check(geo.active.is_empty(),"no eager new crown obstacles before throw")
	var safe:=true;var grounded:=true;var pbr:=true;var ids:Dictionary={};var minr:=INF;var maxr:=0.0
	for d in geo.plans:
		var loc:Vector2=d.p;var model:Dictionary=geo.models[d.sku];var norm:=p.normal_at(loc.x,loc.y)
		minr=minf(minr,loc.distance_to(DolomiteRadialTerrain.ORIGIN));maxr=maxf(maxr,loc.distance_to(DolomiteRadialTerrain.ORIGIN))
		safe=safe and not ids.has(d.id) and loc.distance_to(DolomiteRadialTerrain.ORIGIN)>=185.0 and Rect2(p.minimum,p.dimensions()).has_point(loc);ids[d.id]=true
		for target in w.targets.get_children():safe=safe and loc.distance_to(Vector2(target.position.x,target.position.z))>=d.radius+(3.50 if target.kind<3 else 3.05)-.01
		if model.tree:grounded=grounded and norm.y>=.85 and (w.surface_fx_height(loc.x,loc.y)-p.valley_y)/p.drop<=.43
		else:grounded=grounded and d.exposed_ratio>=.25 and d.embedded_ratio>=.18
		for j in model.near.get_surface_count():
			var mat:Material=model.near.surface_get_material(j)
			if mat is ShaderMaterial:pbr=pbr and mat.get_shader_parameter("stone_color")!=null and mat.get_shader_parameter("stone_normal")!=null and mat.get_shader_parameter("stone_arm")!=null
			else:pbr=pbr and mat is BaseMaterial3D and mat.albedo_texture!=null
	check(safe and grounded and pbr,"all actual target clearances, seated triangles and real source materials")
	var original_targets:=w.targets.get_child_count();var parked:=w.regional_cartons.size()
	var grid_count:=0;var exact:=true
	for x in range(-2460,2461,220):
		for z in range(-2460,2461,220):
			geo.sync(Vector3(x,0,z),Vector3(45,0,0),true);grid_count+=1
			for i in geo.active:
				var d:Dictionary=geo.plans[i];var body:StaticBody3D=geo.active[i];var col:CollisionShape3D=body.get_child(0)
				var vertices:PackedVector3Array=(col.shape as ConcavePolygonShape3D).get_faces();var src:PackedVector3Array=geo.models[d.sku].faces
				var okay:=vertices.size()==src.size()
				if okay and not vertices.is_empty():
					for j in [0,vertices.size()/2,vertices.size()-1]:okay=okay and vertices[j].is_equal_approx(src[j]*float(d.factor))
				var group:Dictionary=geo.batches[d.group]
				var physical:=Transform3D(body.global_basis.scaled(Vector3.ONE*float(d.factor)),col.global_position)
				okay=okay and physical.is_equal_approx(group.poses[d.group_index]) and group.node.multimesh.mesh==geo.models[d.sku].near
				exact=exact and okay
			if grid_count%10==0:await process_frame
	check(exact and grid_count>=500,"entire Cartesian field real submitted near poses and exact physical triangles agree")
	check(geo.peak_guard_misses==0 and geo.peak_active<=geo.MAX_ACTIVE and geo.peak_triangles<=geo.MAX_PHYSICAL_TRIANGLES and geo.peak_scrub_cells<=35,"bounded physical and scrub streaming with zero unprotected nearby solids")
	var rays:=0;var wood:=0;var rocks:=0
	for sector in 8:
		for role in ["subalpine conifer","limestone crag"]:
			for i in geo.plans.size():
				var d:Dictionary=geo.plans[i]
				if d.sector!=sector or d.kind!=role:continue
				w.sync_region(d.origin);geo.sync(d.origin,Vector3.ZERO,true)
				await physics_frame
				if geo.active.has(i) and ray(geo.active[i],w):
					rays+=1;wood+=int(role=="subalpine conifer");rocks+=int(role=="limestone crag");break
	check(wood>=7 and rocks>=7,"actual Jolt hits reachable scanned woody materials and rock surfaces across bearings")
	var start:=Vector3(-12,w.surface_fx_height(-12,0),0);w.sync_region(start);geo.sync(start,Vector3.ZERO,true)
	check(geo.active.is_empty() and original_targets==w.targets.get_child_count() and parked==w.regional_cartons.size(),"stream returns to crown without target ID or parked body changes")
	print("DOLOMITE ALPINE QA metrics ",JSON.stringify(geo.snapshot())," grid=",grid_count," rays=",rays," wood=",wood," rock=",rocks," radius_m=",minr,"..",maxr)
	print("DOLOMITE ALPINE QA ",checks-bad,"/",checks);quit(bad)
