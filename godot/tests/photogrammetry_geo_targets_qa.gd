extends SceneTree
## Exact production Swiss/Everest target _spawn() on their real terrain
## sources. No fabricated topography, no complete scene construction.
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
	if ok:passed+=1;print("PASS ",label)
	else:failed+=1;push_error("FAIL "+label)
func _initialize()->void:call_deferred("_run")
func _site(world:Node,minimum:float,maximum:float,origin:Vector2,span:float)->Vector2:
	for z in range(1,48):
		for x in range(1,48):
			var p:=origin+Vector2(x,z)*span/48.
			var h:float=world.absolute_elevation(p.x,p.y)
			var n:Vector3=world.normal_at(p.x,p.y)
			if h>minimum and h<maximum and n.y>.78 and n.y<.995:return p
	return Vector2.INF
func _scan_id(asset:String,stage:int,altitude:float,prefix:String)->String:
	var palette:=PhotogrammetryDetail.provider_palette(stage,altitude)
	for i in 200:
		var id:=prefix+"-%03d"%i
		if palette[posmod(id.hash(),palette.size())].asset==asset:return id
	return ""

func _witness(body:RigidBody3D,terrain:Node,spec:Dictionary,expected:String,score:int,flag:bool)->void:
	check(body.get_meta("target_id")==spec.id and body.get_meta("target_category")=="rock" and int(body.get_meta("base_points"))==score and is_equal_approx(body.mass,float(spec.mass)),"production "+str(body.name)+" target ID / category / score / mass unchanged")
	check(body.freeze and body.collision_layer==2 and body.collision_mask==5 and body.is_in_group("everest_nextgen_target"),"production park/stream/collision semantics unchanged")
	if not flag:
		check(body.get_child(0) is CollisionShape3D and (body.get_child(0) as CollisionShape3D).shape is SphereShape3D and not body.has_meta("scan_asset"),"legacy sphere remains when feature not requested")
		return
	check(body.has_meta("scan_asset") and body.get_meta("scan_asset")==expected and body.get_node_or_null("PhotographicRock")!=null,"real "+expected+" source used by production target")
	var collision:=body.get_node_or_null("ScanConvexHull") as CollisionShape3D
	if collision==null:check(false,"missing source hull");return
	var shape:=collision.shape as ConvexPolygonShape3D
	var max_radius:=0.;var min_seat:=INF
	for v in shape.points:
		max_radius=maxf(max_radius,v.length())
		var q:Vector3=body.transform*v
		min_seat=minf(min_seat,q.y-float(terrain.height(q.x,q.z)))
	print("REAL SOURCE ",str(body.name)," elevation_m=",terrain.absolute_elevation(body.position.x,body.position.z)," max_radius_m=",max_radius," minimum_seat_gap_m=",min_seat," hull_points=",shape.points.size())
	check(max_radius<=float(spec.radius)+.0001 and absf(min_seat-.022)<.002,"production scan collider fits original sphere and seats on exact terrain samples")
	var visual:=body.get_node("PhotographicRock") as MeshInstance3D
	var bound:=visual.transform*visual.mesh.get_aabb()
	var hull_bound:=AABB(shape.points[0],Vector3.ZERO)
	for v in shape.points:hull_bound=hull_bound.expand(v)
	check(bound.position.distance_to(hull_bound.position)<.004 and bound.size.distance_to(hull_bound.size)<.004,"production physics extent matches actual visible source geometry")
	var mat:=visual.mesh.surface_get_material(0) as StandardMaterial3D
	check(mat!=null and mat.albedo_texture!=null and mat.normal_texture!=null and mat.roughness_texture!=null,"production target has actual PBR source maps")
func _run()->void:
	var flag:=PhotogrammetryDetail.allowed()
	var swiss:=SwissTerrain.new();root.add_child(swiss)
	var sw:=SwissTargetField.new();sw.world=swiss;sw.visual=true;swiss.add_child(sw)
	var p:=_site(swiss,1250.,1700.,SwissTerrain.DEM.origin_m,10240.)
	check(p.is_finite(),"real Swiss lowland site on documented altitude and slope")
	var spec:={"id":"SWISS-SCAN-TEST-01","category":"rock","recipe":"","position":p,"radius":.7,"mass":18.0}
	var b:=sw._spawn(spec);_witness(b,swiss,spec,"rock_moss_set_02",420,flag)
	var nonrock:=spec.duplicate();nonrock.id="SWISS-CRATE-TEST";nonrock.category="chalet_crate"
	var c:=sw._spawn(nonrock)
	check(not c.has_meta("scan_asset") and (c.get_child(0) as CollisionShape3D).shape is BoxShape3D,"Swiss crates retain their own production collision recipe")
	if flag:
		p=_site(swiss,2050.,2550.,SwissTerrain.DEM.origin_m,10240.)
		check(p.is_finite(),"real Swiss exposed high-altitude source site")
		spec.position=p;spec.radius=.9;spec.mass=65.0
		spec.id=_scan_id("boulder_01",4,swiss.absolute_elevation(p.x,p.y),"SWISS-BARE")
		b=sw._spawn(spec);_witness(b,swiss,spec,"boulder_01",420,true)
	swiss.queue_free()
	var everest:=EverestTerrain.new();root.add_child(everest)
	var ev:=EverestTargetField.new();ev.world=everest;ev.visual=true;everest.add_child(ev)
	p=_site(everest,6500.,8000.,EverestTerrain.DEM.origin_m,7680.)
	check(p.is_finite(),"real Everest source site at high exposed altitude and slope")
	spec.id="EVEREST-SCAN-TEST-01";spec.position=p;spec.radius=1.5;spec.mass=120.0
	if flag:
		var source_ids:Array[String]=[]
		for asset in ["rock_09","boulder_01","rock_07"]:
			spec.id=_scan_id(asset,5,everest.absolute_elevation(p.x,p.y),"EVEREST-SCAN")
			b=ev._spawn(spec);_witness(b,everest,spec,asset,500,true)
			source_ids.append(str(b.get_meta("scan_asset","")))
		check(source_ids==["rock_09","boulder_01","rock_07"],"actual Everest production target field uses all three authentic bare-rock silhouettes")
	else:
		b=ev._spawn(spec);_witness(b,everest,spec,"rock_09",500,false)
	ev.magnetic_mode=true
	spec.id="EVEREST-MAGNET-TEST"
	b=ev._spawn(spec)
	check(not b.has_meta("scan_asset") and (b.get_child(0) as CollisionShape3D).shape is SphereShape3D,"explicit magnetic mastery mode preserves original shape path")
	everest.queue_free()
	# Exercise exact regional source helper plus the real streamed fine tile
	# entry path without constructing the full terrain scene.
	if flag:
		var w:=MountainWorld.new()
		w.biome=1;w.regional_profile=RegionalTerrainScale.new();w.regional_profile.configure(1)
		root.add_child(w);w.add_child(w.targets);w.add_child(w.debris)
		var stream:=RegionalTerrainStream.new();stream.world=w;stream.profile=w.regional_profile
		w.add_child(stream)
		var found:=false
		for k in [Vector2i(3,3),Vector2i(7,4),Vector2i(8,3),Vector2i(10,4)]:
			var group:=Node3D.new();stream.add_child(group)
			var origin:=stream._origin(k)
			stream._local_scatter(k,group)
			var tile_count:=0
			var tile_triangles:=0
			for n in group.get_children():
				if n is MultiMeshInstance3D and str(n.name).begins_with("PhotoClasts_"):
					found=true;tile_count+=n.multimesh.instance_count
					tile_triangles+=n.multimesh.mesh.get_faces().size()/3*n.multimesh.instance_count
					check(n.multimesh.instance_count<=PhotogrammetryDetail.MAX_SCATTER_PER_TILE,"actual regional stream assigns a bounded real photo-ground batch")
			check(tile_count<=PhotogrammetryDetail.MAX_SCATTER_PER_TILE and tile_triangles<=PhotogrammetryDetail.MAX_SCATTER_TRIANGLES_PER_TILE,"complete tile respects authored instance and triangle cap")
		check(found,"production streamed tile path produces authentic terrain microdetail across real locations")
		w.queue_free()
	await process_frame
	print("PHOTOGRAMMETRY GEO QA ",passed,"/",passed+failed," enabled=",flag)
	quit(0 if failed==0 else 1)
