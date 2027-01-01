extends SceneTree
## Ordinary fresh READY real mature source trunk authority and geometric
## clearance. Actual physics space rays on transformed original source faces.
var failures:=0
var checks:=0
var game:Node3D
var world:MountainWorld
var native:=false
var output:=""
var controlled_probe:=false
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func _picture(cam:Camera3D,name:String,p:Vector2,q:Vector2)->Dictionary:
	RenderingServer.render_loop_enabled=false
	cam.global_position=Vector3(p.x,world.surface_fx_height(p.x,p.y)+2.2,p.y)
	cam.look_at(Vector3(q.x,world.surface_fx_height(q.x,q.y)+5.0,q.y));cam.fov=65.0
	world.sync_region(Vector3(p.x,world.surface_fx_height(p.x,p.y),p.y))
	var geo:=world.regional_upland_landscape
	geo.sync(cam.global_position,Vector3.ZERO,true)
	if is_instance_valid(geo.ground_ecology):geo.ground_ecology.sync(cam.global_position,true)
	if is_instance_valid(geo.living_meadow):geo.living_meadow._sync(p,true)
	for j in 3:await process_frame
	RenderingServer.render_loop_enabled=true
	for j in 2:
		await process_frame
		await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image();var filename:=output+"/"+name+".png"
	var ok:=image!=null and not image.is_empty() and image.save_png(filename)==OK
	ck(ok,"actual native "+name)
	RenderingServer.render_loop_enabled=false
	return {"name":name,"eye":[cam.global_position.x,cam.global_position.y,cam.global_position.z],"hash":FileAccess.get_sha256(filename) if ok else ""}
func _actual_tire_shapes(tire:TireDeformableBody)->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	for child:CollisionShape3D in tire.find_children("*","CollisionShape3D",true,false):
		if child.disabled or child.shape==null:continue
		out.append({"shape":child.shape,"local_pose":tire.global_transform.affine_inverse()*child.global_transform,"actual_source_shape_type":child.shape.get_class()})
	return out
func _probe_candidate(_woods:IrishPhysicalWoodlandCorridors,row:Dictionary,shapes:Array[Dictionary],tire:TireDeformableBody)->Dictionary:
	# Separate QA-only controlled solver actor, not altered career tire.
	# Pick a genuine registered source trunk face and unobstructed actual
	# collision-space approach, then let normal Jolt solver contact it.
	var body:=row.body as StaticBody3D;var col:=body.get_child(0) as CollisionShape3D
	var shape:=col.shape as ConcavePolygonShape3D;var points:=shape.get_faces()
	var p:Vector2=row.p;var h:=world.surface_fx_height(p.x,p.y);var space:=world.get_world_3d().direct_space_state
	var excluded:Array[RID]=[tire.get_rid()]
	var radius:float=tire.deformation.radius
	for t in int(points.size()/3):
		var j:=int(t)*3;var a:Vector3=col.global_transform*points[j];var b:Vector3=col.global_transform*points[j+1];var c:Vector3=col.global_transform*points[j+2]
		var mid:Vector3=(a+b+c)/3.0
		if mid.y-h<.65 or mid.y-h>1.45:continue
		var n:Vector3=(b-a).cross(c-a).normalized()
		if n.length_squared()<.8 or absf(n.y)>.35:continue
		var outward:=Vector3(n.x,0,n.z).normalized();var dir:Vector3=-outward
		var start:Vector3=mid+outward*(radius+.72);var basis:=Basis(dir,Vector3.UP,dir.cross(Vector3.UP).normalized())
		var pose:=Transform3D(basis,start)
		var ray:=PhysicsRayQueryParameters3D.create(start,mid-outward*.06,1,excluded);ray.hit_back_faces=true
		var hit:=space.intersect_ray(ray)
		if hit.get("collider")!=body or Vector3(hit.position).distance_to(mid)>.12:continue
		var clear:=true
		for source in shapes:
			var q:=PhysicsShapeQueryParameters3D.new();q.shape=source.shape;q.transform=pose*source.local_pose;q.collision_mask=tire.collision_mask;q.exclude=excluded;q.collide_with_bodies=true;q.collide_with_areas=false
			if not space.intersect_shape(q,1).is_empty():clear=false;break
		if clear:return {"id":row.id,"site":row.site,"body":body,"pose":pose,"approach":dir,"source_face":mid,"source_triangle":t,"ray_hit":hit.position}
	return {}
func _controlled_source_probe(woods:IrishPhysicalWoodlandCorridors)->Array[Dictionary]:
	var source_tire:=game.tire as TireDeformableBody;var shapes:=_actual_tire_shapes(source_tire);var records:Array[Dictionary]=[];var used_sites:Dictionary={}
	ck(not shapes.is_empty() and source_tire.mass>0.0,"actual ordinary source tire collision resources and mass")
	for row:Dictionary in woods.roots:
		if records.size()>=2:break
		if used_sites.has(int(row.site)):continue
		var candidate:=_probe_candidate(woods,row,shapes,source_tire)
		if candidate.is_empty():continue
		var probe:=TireDeformableBody.new();probe.name="QASourceWoodlandProbe";probe.freeze=true
		probe.mass=source_tire.mass;probe.inertia=source_tire.inertia;probe.gravity_scale=source_tire.gravity_scale;probe.linear_damp=source_tire.linear_damp;probe.angular_damp=source_tire.angular_damp
		probe.linear_damp_mode=source_tire.linear_damp_mode;probe.angular_damp_mode=source_tire.angular_damp_mode;probe.center_of_mass_mode=source_tire.center_of_mass_mode;probe.center_of_mass=source_tire.center_of_mass
		probe.physics_material_override=source_tire.physics_material_override;probe.collision_layer=source_tire.collision_layer;probe.collision_mask=source_tire.collision_mask
		probe.continuous_cd=source_tire.continuous_cd;probe.contact_monitor=true;probe.max_contacts_reported=maxi(16,source_tire.max_contacts_reported)
		probe.deformation.configure(game.effective_spec(),game.tire_index)
		for source in shapes:
			var c:=CollisionShape3D.new();c.shape=source.shape;c.transform=source.local_pose;probe.add_child(c)
		world.add_child(probe);probe.global_transform=candidate.pose
		var velocity:Vector3=candidate.approach*8.0
		probe.freeze=false;probe.sleeping=false;probe.linear_velocity=velocity
		var best:Dictionary={};var other_contacts:=0
		for tick in 90:
			await physics_frame
			for hit:Dictionary in probe.surface_manifolds:
				if hit.collider==candidate.body and float(hit.impulse)>.00001:
					if best.is_empty() or float(hit.impulse)>float(best.actual_impulse_ns):
						best={"actual_tick":tick,"actual_impulse_ns":hit.impulse,"actual_point":[hit.point.x,hit.point.y,hit.point.z],"actual_incoming":[hit.incoming.x,hit.incoming.y,hit.incoming.z],"actual_after":[hit.velocity.x,hit.velocity.y,hit.velocity.z],"actual_incoming_along":Vector3(hit.incoming).dot(candidate.approach),"actual_after_along":Vector3(hit.velocity).dot(candidate.approach),"actual_contact_ms":float(hit.dt)*1000.0,"actual_collider":str(hit.collider.name)}
				elif hit.collider!=world.surface:other_contacts+=1
			if not best.is_empty():break
		var got:=not best.is_empty() and String(best.actual_collider)==String(candidate.id) and float(best.actual_impulse_ns)>.0001 and float(best.actual_incoming_along)>1.0 and float(best.actual_incoming_along)-float(best.actual_after_along)>.05
		records.append({"actual_tree_id":candidate.id,"actual_site":candidate.site,"actual_source_triangle":candidate.source_triangle,"actual_source_face":[candidate.source_face.x,candidate.source_face.y,candidate.source_face.z],"actual_source_shape_types":shapes.map(func(x):return x.actual_source_shape_type),"actual_mass_kg":probe.mass,"actual_initial_speed_mps":velocity.length(),"actual_source_contact":best,"actual_unrelated_contacts":other_contacts,"passed_direct_solver":got})
		used_sites[int(row.site)]=true
		world.remove_child(probe);probe.queue_free();await physics_frame
	ck(records.size()==2 and bool(records[0].passed_direct_solver) and bool(records[1].passed_direct_solver),"two separate actual woodland source tree solver contacts with positive impulse and measured tire response")
	return records

func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--woodland-dir="):output=a.trim_prefix("--woodland-dir=")
		if a=="--woodland-direct-probe":controlled_probe=true
	native=DisplayServer.get_name()!="headless"
	ck(not controlled_probe or not native,"controlled direct source solver probe is separate headless QA only")
	if failures>0:quit(1);return
	if native:RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);current_scene=game
	for j in 12:await physics_frame
	world=game.world
	ck(game.state=="READY" and game.next_gen_career and game.biome==0 and game.career.selected_id=="child_bike" and game.stage_score==0,"actual ordinary child tire READY")
	var before_tire:Vector3=game.tire.global_position
	var expected:=ExperimentalFeatures.runtime_requested(&"irish_physical_woodland_corridors")
	var woods:=world.get_node_or_null("IrishPhysicalWoodlandCorridors") as IrishPhysicalWoodlandCorridors
	ck(expected==is_instance_valid(woods),"actual independent authoritative late woodland only if effective")
	var geo:=world.regional_upland_landscape
	var original_names:=PackedStringArray()
	var body_count:=0;var new_bodies:=0
	for child in world.find_children("*","CollisionObject3D",true,false):
		body_count+=1
		if is_instance_valid(woods) and woods.is_ancestor_of(child):new_bodies+=1
		else:original_names.append(str(world.get_path_to(child)))
	original_names.sort()
	var rays:=0;var source_exact:=0;var grounded:=0;var min_spacing:=INF;var root_rows:Array=[];var groups:=0
	var snap:Dictionary={}
	if expected and is_instance_valid(woods):
		snap=woods.snapshot();groups=int(snap.groves)
		ck(woods.roots.size()>=12 and woods.roots.size()<=woods.MAX_TREES and new_bodies==woods.roots.size() and groups>=3,"bounded real mature group bodies all registered at READY")
		ck(snap.wood_triangles<=woods.MAX_WOOD_TRIANGLES,"bounded actual authoritative source triangle count")
		var space:=world.get_world_3d().direct_space_state
		for i in woods.roots.size():
			var d:Dictionary=woods.roots[i]
			var actor:=d.body as StaticBody3D
			var shape_node:=actor.get_child(0) as CollisionShape3D
			var shape:=shape_node.shape as ConcavePolygonShape3D
			var points:=shape.get_faces()
			var exact:=points.size()==woods.faces.size()
			if exact:
				for j in points.size():
					if points[j].distance_to(woods.faces[j]*float(d.factor))>.00001:exact=false;break
			if exact:source_exact+=1
			var p:Vector2=d.p;var h:=world.surface_fx_height(p.x,p.y)
			if not world.in_lake(p.x,p.y) and absf(float(d.origin.y)-h)<=.35 and p.x>=48.0 and (p.x>=160.0 or absf(p.y)>=63.0):grounded+=1
			for j in i:min_spacing=minf(min_spacing,p.distance_to(woods.roots[j].p))
			var hit:=false
			for triangle in points.size()/3:
				var k:=triangle*3
				var a:Vector3=shape_node.global_transform*points[k]
				var b:Vector3=shape_node.global_transform*points[k+1]
				var c:Vector3=shape_node.global_transform*points[k+2]
				var mid:Vector3=(a+b+c)/3.0
				if mid.y-h<.3 or mid.y-h>3.0:continue
				var normal:= (b-a).cross(c-a).normalized()
				if normal.length_squared()<.8:continue
				var query:=PhysicsRayQueryParameters3D.create(mid+normal*.055,mid-normal*.055,1)
				query.hit_back_faces=true
				var result:=space.intersect_ray(query)
				if result.get("collider")==actor:
					hit=true;rays+=1;break
			root_rows.append({"id":d.id,"actual_shape_exact":exact,"actual_source_ray":hit,"actual_ground_offset":d.origin.y-h,"p":[p.x,p.y]})
		ck(source_exact==new_bodies and rays==new_bodies and grounded==new_bodies and min_spacing>=3.0,"every actual source wood exact, direct trunk ray and ground/spacing witness")
	else:ck(new_bodies==0,"stock and explicit negative add no actual wood")
	var direct_probes:Array=[]
	if controlled_probe:
		if expected and is_instance_valid(woods):direct_probes=await _controlled_source_probe(woods)
		else:ck(false,"controlled probe requires actual positive source woodland")
		ck(game.state=="READY" and game.tire.global_position==before_tire and game.stage_score==0 and game.career_hits.hits.is_empty(),"controlled separate test actor never changes actual career tire/score")
	var native_render_exact:=0
	if native and expected and is_instance_valid(woods):
		var probe_mm:=MultiMesh.new();probe_mm.transform_format=MultiMesh.TRANSFORM_3D;probe_mm.mesh=BoxMesh.new();probe_mm.instance_count=1;probe_mm.set_instance_transform(0,Transform3D(Basis.IDENTITY,Vector3(2.5,7.25,-3.0)))
		ck(probe_mm.get_instance_transform(0).origin==Vector3(2.5,7.25,-3.0) and not probe_mm.buffer.is_empty(),"actual nonidentity native driver woodland render buffer")
		for group_index in woods.groves.size():
			var group:Dictionary=woods.groves[group_index];var render_group:Dictionary=woods.current_groups[group_index]
			var node:MultiMeshInstance3D=render_group.node;var mm:=node.multimesh
			if mm.instance_count!=group.indices.size() or mm.buffer.is_empty() or (mm.mesh!=woods.mesh_near and mm.mesh!=woods.mesh_far):continue
			for local in mm.instance_count:
				var row:Dictionary=woods.roots[group.indices[local]];var actual_pose:Transform3D=node.global_transform*mm.get_instance_transform(local)
				if actual_pose.is_equal_approx(row.render):native_render_exact+=1
		ck(native_render_exact==new_bodies,"every visible mature tree has exact actual registered source render root transform")
	var preview:Array=[]
	if native:
		DirAccess.make_dir_recursive_absolute(output)
		RenderingServer.render_loop_enabled=true
		await process_frame;await RenderingServer.frame_post_draw
		var img:=root.get_texture().get_image();ck(img!=null and img.save_png(output+"/00-actual-ready.png")==OK,"actual native unchanged READY")
		RenderingServer.render_loop_enabled=false
		game.set_process(false);game.set_physics_process(false)
		var cam:=game.camera as Camera3D
		cam.set_process(false);cam.set_physics_process(false);cam.make_current()
		for layer in game.find_children("*","CanvasLayer",true,false):layer.visible=false
		for site in [[Vector2(70,-85),Vector2(92,-95)],[Vector2(90,86),Vector2(108,105)],[Vector2(280,IrishRegionalTerrain.MEADOWS.river_center(292.0)+10.0),Vector2(292,IrishRegionalTerrain.MEADOWS.river_center(292.0)+23.0)],[Vector2(900,-155),Vector2(925,-180)]]:
			preview.append(await _picture(cam,"inspection-grove-"+str(preview.size()),site[0],site[1]))
		ck(game.tire.global_position==before_tire and game.stage_score==0,"inspection camera only no gameplay pose/score changes")
	print("IRISH_PHYSICAL_WOODLAND_QA "+JSON.stringify({"flag":expected,"actual_body_count":body_count,"new_bodies":new_bodies,"original_body_names_sha256":JSON.stringify(Array(original_names)).sha256_text(),"original_layout_digest":geo.layout_digest(),"source_exact":source_exact,"source_direct_rays":rays,"grounded_roots":grounded,"min_new_trunk_distance_m":min_spacing if is_finite(min_spacing) else 0.0,"groups":groups,"roots":root_rows,"woodland":snap,"inspection":preview,"actual_native_render_roots":native_render_exact,"controlled_probe_only":controlled_probe,"actual_direct_solver_probes":direct_probes,"checks":checks,"failures":failures}))
	game.trace.close();quit(1 if failures>0 else 0)

