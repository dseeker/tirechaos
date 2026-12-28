extends SceneTree
## Actual source+outer ring scene assembly, native headless. No launch or physics manipulation.
func _initialize()->void:call_deferred("run")
func shape_data(s:Shape3D)->Array:
	if s is BoxShape3D:return [s.get_class(),s.size]
	if s is SphereShape3D:return [s.get_class(),s.radius]
	if s is CylinderShape3D:return [s.get_class(),s.radius,s.height]
	if s is CapsuleShape3D:return [s.get_class(),s.radius,s.height]
	if s is ConcavePolygonShape3D:return [s.get_class(),s.get_faces()]
	if s is ConvexPolygonShape3D:return [s.get_class(),s.points]
	return [s.get_class()]
func sha(v:Variant)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(var_to_bytes(v));return h.finish().hex_encode()
func run()->void:
	var lab:Node3D=load("res://scenes/tire_lab.tscn").instantiate();root.add_child(lab)
	await process_frame
	var yard:IndustrialCourse=lab.arena
	var expected:= "--review-quarry-source" in OS.get_cmdline_user_args() and "--review-quarry-compact-yard" in OS.get_cmdline_user_args()
	assert(yard.get_meta("quarry_source_preview_active",false)==expected)
	var static_hashes:Array[String]=[];var rigid_hashes:Array[String]=[];var static_count:=0;var rigid_count:=0;var visible_support_count:=0
	for b in yard.find_children("*","CollisionObject3D",true,false):
		var shapes:Array=[]
		for c in b.get_children():
			if c is CollisionShape3D:shapes.append([c.transform,c.disabled,shape_data(c.shape)])
		var values:Array=[b.get_class(),b.collision_layer,b.collision_mask,b.transform,shapes]
		if b is StaticBody3D:
			static_count+=1
			var visual:Array=[]
			for c in b.get_children():
				if c is MeshInstance3D:visual.append([c.visible,c.transform,c.mesh.get_aabb()]);if c.visible:visible_support_count+=1
			values.append(visual);static_hashes.append(sha(values))
		elif b is RigidBody3D:
			rigid_count+=1
			# Physics can begin settling between scene startup and this frame.
			# Static collision and visible support tested exactly. Rigid shape,
			# mass, layer and target placement source remain independently sampled.
			rigid_hashes.append(sha([b.get_class(),b.collision_layer,b.collision_mask,b.mass,shapes]))
	static_hashes.sort();rigid_hashes.sort()
	var source:MeshInstance3D=yard.find_child("ExteriorSourceOnlyVisual",true,false)
	var old:MeshInstance3D=yard.find_child("ExteriorYardShoulderRenderOnly",true,false)
	assert((source!=null)==expected and (old!=null)!=expected)
	var ring:MeshInstance3D=yard.find_child("MeasuredOuterSourceRingVisual",true,false)
	var expect_outer:=expected and "--review-quarry-measured-outer-ring" in OS.get_cmdline_user_args() and "--no-review-quarry-measured-outer-ring" not in OS.get_cmdline_user_args() and "--expect-invalid-outer" not in OS.get_cmdline_user_args()
	assert((ring!=null)==expect_outer)
	if ring!=null:assert(ring.get_meta("visual_only") and ring.mesh.surface_get_array_index_len(0)==80600*3 and ring.find_children("*","CollisionObject3D",true,false).is_empty())
	var report:Dictionary={"active":expected,"outer_active":expect_outer,"outer_faces":ring.mesh.surface_get_array_index_len(0)/3 if ring else 0,"static_count":static_count,"static_fingerprint":sha(static_hashes),"rigid_count":rigid_count,"rigid_shape_mass_fingerprint":sha(rigid_hashes),"support_visible_meshes":visible_support_count,"target_count":yard.targets.size(),"placements_hash":sha(yard.placements),"camera_far":lab.camera.far,"exterior_source_faces":source.mesh.surface_get_array_index_len(0)/3 if source else 0}
	print("QUARRY_OUTER_ASSEMBLY ",JSON.stringify(report));lab.queue_free();await process_frame;quit(0)
