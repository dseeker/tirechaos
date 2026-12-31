extends SceneTree
## Actual ordinary READY ramp geometry readback. No launch, score or
## terrain mutation. Central shape and ring plan compared independently.
const CompositePolicy=preload("res://tests/irish_composite_qa_policy.gd")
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
# Conservative actual collider AABB vs exact shoulder triangle footprint;
# include vertical interval before declaring an overlap of physical solids.
func triangle_rect_overlap(a:Vector3,b:Vector3,c:Vector3,lo:Vector3,hi:Vector3)->bool:
	var tri:Array[Vector2]=[Vector2(a.x,a.z),Vector2(b.x,b.z),Vector2(c.x,c.z)]
	var rect:Array[Vector2]=[Vector2(lo.x,lo.z),Vector2(lo.x,hi.z),Vector2(hi.x,lo.z),Vector2(hi.x,hi.z)]
	var axes:Array[Vector2]=[Vector2.RIGHT,Vector2.DOWN]
	for i in 3:
		var e:=tri[(i+1)%3]-tri[i]
		if e.length_squared()>1e-8:axes.append(e.orthogonal().normalized())
	for axis in axes:
		var tmin:=INF;var tmax:=-INF;var rmin:=INF;var rmax:=-INF
		for point in tri:tmin=minf(tmin,point.dot(axis));tmax=maxf(tmax,point.dot(axis))
		for point in rect:rmin=minf(rmin,point.dot(axis));rmax=maxf(rmax,point.dot(axis))
		if tmax<rmin or rmax<tmin:return false
	return true

func footprint_audit(ramp:StaticBody3D,faces:PackedVector3Array)->Dictionary:
	var projected:Array[Dictionary]=[]
	var vertical:Array[Dictionary]=[]
	var missing:Array[String]=[]
	var examined:=0
	var animals:=0
	for node in game.world.targets.get_children():
		var target:=node as DescentTarget
		if target==null:continue
		for component in target.find_children("*","CollisionShape3D",true,false):
			var shape:=component as CollisionShape3D
			if shape==null or shape.disabled or shape.shape==null:continue
			var owner:=shape.get_parent() as CollisionObject3D
			if owner==null or owner.collision_layer==0:continue
			examined+=1
			if target.kind>=3:animals+=1
			var mesh:Mesh=shape.shape.get_debug_mesh()
			if mesh==null:missing.append(target.target_id);continue
			var box:=mesh.get_aabb()
			var lo:=Vector3(INF,INF,INF)
			var hi:=Vector3(-INF,-INF,-INF)
			for i in 8:
				var p:=ramp.to_local(shape.global_transform*box.get_endpoint(i))
				lo=lo.min(p);hi=hi.max(p)
			var planar:=false
			var volume:=false
			for i in range(0,faces.size(),3):
				var aa:=faces[i];var bb:=faces[i+1];var cc:=faces[i+2]
				if not triangle_rect_overlap(aa,bb,cc,lo,hi):continue
				planar=true
				var ymin:=minf(aa.y,minf(bb.y,cc.y));var ymax:=maxf(aa.y,maxf(bb.y,cc.y))
				if ymin<=hi.y+.02 and ymax>=lo.y-.02:volume=true;break
			if planar:
				var hit:Dictionary={"id":target.target_id,"kind":target.kind,"shape_class":shape.shape.get_class(),"ramp_local_aabb":[v(lo),v(hi)],"vertical_overlap":volume}
				projected.append(hit)
				if volume:vertical.append(hit)
	var ring_overlap:Array[String]=[]
	for ring in game.challenges.rings:
		var center:Vector3=ramp.to_local(ring.center)
		var normal:Vector3=(ramp.global_basis.inverse()*Vector3(ring.normal)).normalized()
		var intersects:=false
		for i in range(0,faces.size(),3):
			var tri:Array[Vector3]=[faces[i],faces[i+1],faces[i+2]]
			var pts:Array[Vector3]=[]
			for j in 3:
				var a:=tri[j];var b:=tri[(j+1)%3]
				var da:float=(a-center).dot(normal);var db:float=(b-center).dot(normal)
				if absf(da)<.0001:pts.append(a)
				if da*db<0.:pts.append(a.lerp(b,da/(da-db)))
			for point in pts:
				if point.distance_to(center)<=CampaignChallenges.RING_RADIUS+.02:intersects=true
			for j in range(pts.size()):
				for k in range(j+1,pts.size()):
					var closest:=Geometry3D.get_closest_point_to_segment(center,pts[j],pts[k])
					if closest.distance_to(center)<=CampaignChallenges.RING_RADIUS+.02:intersects=true
			if intersects:break
		if intersects:ring_overlap.append(String(ring.id))
	return {"actual_target_shapes_examined":examined,"actual_animal_shapes_examined":animals,"missing_actual_shape_geometry":missing,"projected_target_aabb_overlaps":projected,
		"possible_vertical_target_overlap":vertical,"actual_ring_plane_disc_overlap":ring_overlap}
func run()->void:
	var arm:="stock"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ramp-shoulder-arm="):arm=a.trim_prefix("--ramp-shoulder-arm=")
	check(arm in ["stock","positive","negative"] and OS.get_environment("IRISH_RAMP_QA_ISOLATED")=="1" and "irish-ramp-qa" in OS.get_environment("XDG_DATA_HOME"),"actual isolated disposable geometry witness")
	check(not FileAccess.file_exists("user://descent_career_v2.cfg") and not FileAccess.file_exists("user://tirechaos-settings.cfg"),"actual fresh saved profile")
	if failures>0:quit(2);return
	game=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game)
	for i in 12:await physics_frame
	if not is_instance_valid(game.world) or not is_instance_valid(game.tire) or not is_instance_valid(game.challenges.ramp):
		check(false,"actual real READY terrain and existing skill ramp");quit(2);return
	var expected:=arm=="positive"
	check(game.next_gen_career and game.biome==0 and game.state=="READY" and game.world.regional_profile is IrishRegionalTerrain and not game.world.regional_profile is IrishMappedTerrain and game.world.regional_profile.rolling_meadows_active==expected,"actual composite rolling field READY")
	check(game.career.mode==0 and game.career.selected_id=="child_bike" and not game.career.progress.developer_sandbox and ExperimentalFeatures.runtime_requested(&"irish_starter_flat_cartons")==expected,"actual clean low tire and composite flat pack policy")
	check(ExperimentalFeatures.runtime_requested(&"irish_starter_ramp_shoulders")==expected,"actual requested ramp policy")
	var composite:=CompositePolicy.receipt(game,arm)
	check(bool(composite.valid),"actual full composite requested policy and world geometry")
	var ramp:StaticBody3D=game.challenges.ramp
	check(ramp.name=="SkillJumpRamp" and ramp.is_in_group("trick_ramp") and ramp.collision_layer==1 and ramp.collision_mask==(4|8),"original actual physical ramp identity")
	var core_shape:CollisionShape3D=null
	var core_visual:MeshInstance3D=null
	for c in ramp.get_children():
		if c is CollisionShape3D and c.shape is ConvexPolygonShape3D and core_shape==null:core_shape=c
		if c is MeshInstance3D and core_visual==null:core_visual=c
	check(is_instance_valid(core_shape) and is_instance_valid(core_visual),"original central physical convex wedge and visual")
	if not is_instance_valid(core_shape) or not is_instance_valid(core_visual):quit(2);return
	var physical_points:Array=[]
	for point in (core_shape.shape as ConvexPolygonShape3D).points:physical_points.append(v(point))
	var core:Dictionary={"position":v(ramp.global_position),"transform":tf(ramp.global_transform),"physical_shape_transform":tf(core_shape.global_transform),
		"physical_points":physical_points,"visual_faces_sha256":digest(var_to_bytes(core_visual.mesh.get_faces()))}
	var rings:Array[Dictionary]=[]
	for ring in game.challenges.rings:rings.append({"id":ring.id,"center":v(ring.center),"normal":v(ring.normal),"sequence":ring.sequence})
	check(game.challenges.air_centers.size()==5 and game.challenges.ground_centers.size()==3 and rings.size()==8,"all original five aerial and three ground physical ring gates")
	var collision:=ramp.get_node_or_null("SkillRampShouldersCollision") as CollisionShape3D
	var visual:=ramp.get_node_or_null("SkillRampShouldersVisual") as MeshInstance3D
	var receipt:Dictionary={}
	var original_carton:=game.world.targets.get_node_or_null("B0-SITE-05") as DescentTarget
	check(is_instance_valid(original_carton) and is_instance_valid(original_carton.light_body) and original_carton.light_body.freeze,"actual original authored frozen B0-SITE-05 carton retained")
	var carton_receipt:Dictionary={}
	if is_instance_valid(original_carton) and is_instance_valid(original_carton.light_body):
		var body:=original_carton.light_body
		var shape_points:Array[Dictionary]=[]
		for component in body.find_children("*","CollisionShape3D",true,false):
			var c:=component as CollisionShape3D
			if c==null or c.shape==null or c.disabled:continue
			shape_points.append({"class":c.shape.get_class(),"local_transform":tf(c.transform),"geometry":digest(var_to_bytes(c.shape.get_debug_mesh().get_faces())),"actual_box_size":v(c.shape.size) if c.shape is BoxShape3D else []})
		var seat:float=game.world.surface_fx_height(original_carton.global_position.x,original_carton.global_position.z)
		var reseat:Variant=original_carton.get_meta("irish_starter_ramp_carton_reseated",{})
		carton_receipt={"id":original_carton.target_id,"body":String(body.name),"position":v(original_carton.global_position),"body_position":v(body.global_position),"body_local_transform":tf(body.transform),"ground_y":seat,"seat_offset_m":original_carton.global_position.y-seat,
			"kind":original_carton.kind,"mass":body.mass,"recipe":body.physical_recipe,"dimensions":v(body.physical_dimensions),"shape_points":shape_points,"reseat":reseat}
		if expected:
			check(body.physical_recipe=="starter_flat_pack" and absf(body.mass-.080)<.001 and body.physical_dimensions.is_equal_approx(Vector3(.44,.07,.68)),"actual original authored carton retains intended low physical recipe")
			if not reseat.is_empty():
				check(reseat is Dictionary and bool(reseat.get("moved",false)) and reseat.get("id","")=="B0-SITE-05" and original_carton.global_position.distance_to(Vector3(reseat.original[0],reseat.original[1],reseat.original[2]))>=2.0,"actual single authored carton moved outside shoulder footprint")
				check(absf(float(carton_receipt.seat_offset_m)-float(reseat.get("seat_offset_m",-INF)))<.001 and body.global_position.distance_to(original_carton.to_global(body.position))<.001,"actual retained frozen rigid body follows reseated ground transform")
			else:check(true,"actual original authored carton did not need reseat; independent clearance still mandatory")
		else:
			check(reseat is Dictionary and reseat.is_empty(),"stock/negative original carton never relocated")
			check(body.physical_recipe=="standard_carton" and absf(body.mass-.180)<.001 and body.physical_dimensions.is_equal_approx(Vector3(.44,.16,.68)),"actual original stock physical carton")
	var actual_rays:Array[Dictionary]=[]
	if expected:
		check(is_instance_valid(collision) and is_instance_valid(visual) and ramp.has_meta("irish_starter_ramp_shoulders"),"actual physical and visible shoulder exists")
		if is_instance_valid(collision) and is_instance_valid(visual) and collision.shape is ConcavePolygonShape3D and visual.mesh is ArrayMesh:
			var pf:PackedVector3Array=(collision.shape as ConcavePolygonShape3D).get_faces()
			var vf:PackedVector3Array=visual.mesh.get_faces()
			check(pf.size()>0 and pf.size()%3==0 and pf==vf,"actual physical and visual triangle arrays exactly equal")
			check(collision.global_transform.is_equal_approx(visual.global_transform),"actual physical and visual transforms match")
			check(PhysicsServer3D.body_get_shape_count(ramp.get_rid())==2,"central plus actual shoulder shape on same real body")
			var m:Dictionary=ramp.get_meta("irish_starter_ramp_shoulders")
			var normal_min:=1.
			for i in range(0,pf.size(),3):
				var n:Vector3=(pf[i+2]-pf[i]).cross(pf[i+1]-pf[i]).normalized()
				normal_min=minf(normal_min,n.y)
			check(normal_min>=.78 and absf(normal_min-float(m.actual_min_top_normal_y))<.0002,"actual collision top triangle slope measured, no vertical side-wall triangles")
			var gap:=0.
			for point in m.actual_boundary_points:
				var q:Vector3=ramp.to_global(point)
				gap=maxf(gap,absf(q.y-game.world.surface_fx_height(q.x,q.z)))
			check(gap<=.020 and absf(gap-float(m.actual_max_lip_gap_m))<.0002,"actual outer lip geometry seated to physical terrain")
			# Query actual collider at fixed surface triangle centres, avoiding
			# embedded points where ordinary terrain already supports tire.
			var attempted:=0
			var matched:=0
			for i in range(0,pf.size(),21):
				if i+2>=pf.size():break
				var q:Vector3=ramp.to_global((pf[i]+pf[i+1]+pf[i+2])/3.)
				var ground:float=game.world.surface_fx_height(q.x,q.z)
				if q.y-ground<.045:continue
				attempted+=1
				var query:=PhysicsRayQueryParameters3D.create(q+Vector3.UP*.6,q-Vector3.UP*.025,1,[game.tire.get_rid()])
				var hit:Dictionary=game.world.get_world_3d().direct_space_state.intersect_ray(query)
				var valid:bool=not hit.is_empty() and hit.collider==ramp and absf(hit.position.y-q.y)<.003 and hit.normal.y>.65
				if valid:matched+=1
				actual_rays.append({"expected_point":v(q),"terrain_y":ground,"actual_ramp":valid,"actual_y":hit.position.y if not hit.is_empty() else null,"actual_normal":v(hit.normal) if not hit.is_empty() else null})
			check(attempted>=6 and matched==attempted,"actual physical ramp surface ray matches visible triangle above terrain")
			var footprint:=footprint_audit(ramp,pf)
			check(int(footprint.actual_target_shapes_examined)>0 and int(footprint.actual_animal_shapes_examined)>0 and footprint.missing_actual_shape_geometry.is_empty(),"actual target and animal collider footprint inspected")
			check(footprint.possible_vertical_target_overlap.is_empty() and footprint.actual_ring_plane_disc_overlap.is_empty(),"conservative actual shoulder geometry clear of target/animal solid AABBs and ring discs")
			receipt={"actual_footprint":footprint,"actual_triangles":pf.size()/3,"physical_face_sha256":digest(var_to_bytes(pf)),"visual_face_sha256":digest(var_to_bytes(vf)),
				"actual_min_top_normal_y":normal_min,"actual_lip_gap_m":gap,"actual_rays":actual_rays,"actual_ray_attempts":attempted,"actual_ray_matches":matched,
				"front_wing_width":m.actual_front_wing_width_m,"wing_width":m.actual_wing_width_m,"apron":m.actual_apron_length_m,"body_shape_count":PhysicsServer3D.body_get_shape_count(ramp.get_rid())}
		else:check(false,"actual expected shoulder collision and visual classes")
	else:
		check(not is_instance_valid(collision) and not is_instance_valid(visual) and not ramp.has_meta("irish_starter_ramp_shoulders") and PhysicsServer3D.body_get_shape_count(ramp.get_rid())==1,"stock/explicit negative original central-only actual ramp")
	check(game.tire.freeze and game.career_hits.hits.is_empty() and game.stage_score==0 and game.career_hits.launches==0,"actual read-only READY no launch/score/hit changes")
	var candidate_diagnostics:Variant=ramp.get_meta("irish_starter_ramp_shoulders_candidates",[])
	if expected:check(candidate_diagnostics is Array and not candidate_diagnostics.is_empty(),"actual candidate diagnostic recorded even if all fail closed")
	var out:Dictionary={"arm":arm,"expected":expected,"actual_composite_policy":composite,"central":core,"rings":rings,"original_carton":carton_receipt,"receipt":receipt,"candidate_diagnostics":candidate_diagnostics,"checks":checks,"failures":failures}
	print("IRISH_RAMP_SHOULDER_READY "+JSON.stringify(out))
	game.trace.close()
	quit(0 if failures==0 else 1)
