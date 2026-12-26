extends SceneTree
## Authored physical parity and actual art binding on ordinary Tire Lab entry.
## Run both with/without --industrial-reference-art. No screenshots in headless.
var checks:=0
var fails:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:fails+=1
	print(("PASS " if ok else "FAIL ")+label)
func _digest(v:Variant)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(var_to_bytes(v));return h.finish().hex_encode()
func _physics_signature(yard:IndustrialCourse)->Dictionary:
	var statics:Array=[]
	for body in yard.find_children("*","StaticBody3D",true,false):
		var shape:CollisionShape3D=body.find_children("*","CollisionShape3D",true,false)[0]
		var kind:=shape.shape.get_class();var data:Variant=null
		if shape.shape is BoxShape3D:data=shape.shape.size
		elif shape.shape is ConcavePolygonShape3D:data=shape.shape.get_faces()
		statics.append([body.transform,body.collision_layer,body.collision_mask,shape.transform,kind,data])
	var targets:Array=[]
	for t in yard.targets:
		var shape:CollisionShape3D=t.get_child(0);var data:Variant=null
		if shape.shape is BoxShape3D:data=shape.shape.size
		elif shape.shape is CylinderShape3D:data=Vector2(shape.shape.radius,shape.shape.height)
		elif shape.shape is ConvexPolygonShape3D:data=shape.shape.points
		targets.append([t.target_kind,t.mass,t.points,t.displacement_threshold,t.collision_layer,t.collision_mask,shape.shape.get_class(),data,t.physics_material_override.friction,t.physics_material_override.bounce])
	return {"statics":statics.size(),"static_digest":_digest(statics),"targets":targets.size(),"target_digest":_digest(targets),"placement_digest":_digest(yard.placements)}
func run()->void:
	var lab=load("res://scenes/tire_lab.tscn").instantiate();root.add_child(lab)
	for i in 12:await physics_frame
	var yard:IndustrialCourse=lab.arena
	var expected:=IndustrialReferenceArt.allowed()
	check(lab.full_course and yard.targets.size()==89 and yard.reference_art_enabled==expected,"ordinary expanded tutorial uses selected art profile and 89 actual physical targets")
	var sig:=_physics_signature(yard);print("INDUSTRIAL REFERENCE PHYSICS ",JSON.stringify(sig))
	check(yard.ground_shader.get_shader_parameter("reference_weathering")==expected,"selected ground weathering shader uniform, not hidden stage bypass")
	var error:=0.0;var hits:=0
	for x in [-12.,42.,109.,176.,264.]:
		for z in [-6.,-2.,0.,2.,6.]:
			var y:=yard.surface_height(x,z);var q:=PhysicsRayQueryParameters3D.create(Vector3(x,y+3,z),Vector3(x,y-3,z),1);var h:=yard.get_world_3d().direct_space_state.intersect_ray(q)
			if not h.is_empty():hits+=1;error=maxf(error,absf(h.position.y-y))
	check(hits==25 and error<.002,"25 real five-section terrain physics rays agree with exact retained support")
	var visual:=yard.road.get_child(1) as MeshInstance3D;var collider:=yard.road.get_child(0) as CollisionShape3D
	check(visual.mesh.get_faces()==collider.shape.get_faces(),"actual ground mesh and collider triangle coordinates identical")
	var refs:=get_nodes_in_group(IndustrialReferenceArt.GROUP)
	if expected:
		var art:IndustrialReferenceArt=yard.reference_art
		var c:=art.counts;print("INDUSTRIAL REFERENCE ART ",JSON.stringify(c)," sections=",art.sectors)
		var all_sectors:=true
		for n in art.sectors:all_sectors=all_sectors and n>0
		check(c.gantry==5 and c.container==11 and c.warehouse==4 and c.exterior_shed==6 and c.small_props>=20 and all_sectors,"all five actual districts use substantial landmarks and small prop kits")
		check(c.corrugated_triangles>10000 and c.corrugated_triangles<60000,"real trapezoidal siding geometry is substantive and bounded")
		var batches:=0;var instances:=0;var corrugated:=0;var corrugation_has_depth:=true;var corrugation_materials:=true;var only_visual:=true
		for n in refs:
			only_visual=only_visual and n is GeometryInstance3D and n.find_children("*","CollisionObject3D",true,false).is_empty()
			if n is MultiMeshInstance3D:
				batches+=1;instances+=n.multimesh.instance_count
			elif n is MeshInstance3D and ("Corrugation" in str(n.name) or "Clerestory" in str(n.name) or "PierCladding" in str(n.name)):
				corrugated+=1;var a: AABB=n.mesh.get_aabb()
				corrugation_has_depth=corrugation_has_depth and a.size.z>.040 and a.size.z<.060
				corrugation_materials=corrugation_materials and n.mesh.surface_get_material(0) is StandardMaterial3D and n.mesh.surface_get_material(0).normal_enabled
		check(only_visual,"all authored additions are actual render-only geometry without child colliders")
		check(batches==c.batch_nodes and instances==c.batched_boxes and batches<=36 and instances>=250,"actual bounded material/district MultiMesh grouping instead of thousands of draws")
		check(corrugated>=45 and corrugation_has_depth and corrugation_materials,"actual corrugation has measured 4-6cm relief and scan normal maps")
		var merged_nodes:=0;var merged_pieces:=0;var merge_exact:=true
		for n in refs:
			if n is MeshInstance3D and n.has_meta("source_box_pieces"):
				merged_nodes+=1;var p:int=n.get_meta("source_box_pieces");merged_pieces+=p
				merge_exact=merge_exact and n.mesh.get_faces().size()==p*36
		check(merge_exact and merged_nodes==c.merged_box_meshes and merged_pieces==c.merged_box_pieces and merged_pieces>500 and merged_nodes<130,"actual merged drawn box triangles retain all source structural pieces with much lower node budget")
		var found:=false
		for t in yard.targets:
			if t.target_kind!="timber pallet":continue
			var boards:=t.find_children("ReferencePalletTopBoard*","MeshInstance3D",true,false)
			var blocks:=t.find_children("ReferencePalletWoodBlock*","MeshInstance3D",true,false)
			var runners:=t.find_children("ReferencePalletBottomRunner*","MeshInstance3D",true,false)
			var nails:=t.find_children("ReferencePalletNail*","MeshInstance3D",true,false)
			if boards.size()==1 and blocks.size()==1 and runners.size()==1 and nails.size()==1:
				var m:StandardMaterial3D=boards[0].material_override
				var actual:bool=boards[0].mesh.get_faces().size()==5*36 and blocks[0].mesh.get_faces().size()==9*36 and runners[0].mesh.get_faces().size()==3*36 and nails[0].get_meta("source_nails")==15 and nails[0].mesh.get_faces().size()==nails[0].get_meta("source_triangles")*3
				found=actual and m.albedo_texture!=null and m.normal_enabled and m.roughness_texture!=null and m.uv1_triplanar and not m.uv1_world_triplanar
			break
		check(found,"actual movable pallet has 17 structural wooden elements, 15 nails, local scanned PBR")
	else:check(refs.is_empty() and yard.reference_art==null,"legacy art remains unchanged with opt-in absent")
	check(yard.targets.all(func(t):return not t.counted and not t.touched) and lab.score==0,"art setup cannot score or trigger physical contact")
	print("INDUSTRIAL REFERENCE QA ",checks-fails,"/",checks," failures=",fails," max_ray_m=",error)
	lab.queue_free();await process_frame;quit(1 if fails else 0)
