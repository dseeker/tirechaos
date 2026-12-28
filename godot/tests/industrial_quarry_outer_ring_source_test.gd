extends SceneTree
const Source=preload("res://scripts/industrial_quarry_source_preview.gd")
const Outer=preload("res://scripts/industrial_quarry_outer_ring_preview.gd")
func sha(v:Variant)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(var_to_bytes(v));return h.finish().hex_encode()
func _initialize()->void:
	var scene:=Node3D.new();root.add_child(scene)
	var body:=StaticBody3D.new();var shape:=CollisionShape3D.new();shape.shape=BoxShape3D.new();body.add_child(shape)
	var vis:=MeshInstance3D.new();vis.mesh=BoxMesh.new();body.add_child(vis);scene.add_child(body)
	var course:=IndustrialCourse.new();var m:=StandardMaterial3D.new();var result:=Source.build(scene,course.surface_height,course.surface_gradient,m,m,m,m);course.free()
	var args:=OS.get_cmdline_user_args();var expect_source:=Source.START in args and Source.Compact.FEATURE in args
	var expect_outer:=expect_source and Outer.FEATURE in args and Outer.NEGATIVE not in args and "--expect-invalid-outer" not in args
	assert(scene.find_children("*","CollisionObject3D",true,false).size()==1 and vis.visible and body.get_parent()==scene)
	assert((result!=null)==expect_source)
	var report:Dictionary={"source_active":expect_source,"outer_active":false,"old_faces":0,"new_faces":0,"shared":0,"old_arrays_sha":"","collision_objects":1}
	if result!=null:
		var old:MeshInstance3D=result.get_node("ExteriorSourceOnlyVisual")
		var ring:MeshInstance3D=result.get_node_or_null("MeasuredOuterSourceRingVisual")
		assert((ring!=null)==expect_outer)
		assert(result.get_meta("measured_outer_ring_active",false)==expect_outer)
		var a:=old.mesh.surface_get_arrays(0);report.old_arrays_sha=sha(a);report.old_faces=old.mesh.surface_get_array_index_len(0)/3
		assert(report.old_faces==504216)
		if ring!=null:
			assert(ring.get_meta("visual_only") and ring.material_override==old.material_override and ring.get_parent()==result)
			assert(ring.mesh.surface_get_array_index_len(0)==80600*3)
			var old_v:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var old_n:PackedVector3Array=a[Mesh.ARRAY_NORMAL];var new_a:=ring.mesh.surface_get_arrays(0);var new_v:PackedVector3Array=new_a[Mesh.ARRAY_VERTEX];var new_n:PackedVector3Array=new_a[Mesh.ARRAY_NORMAL]
			assert(new_v.size()==40200+1200)
			var count:=0
			for i in old_v.size():
				if absf(old_v[i].x)==3000.0 or absf(old_v[i].z)==3000.0:
					assert(new_v[count]==old_v[i] and new_n[count].distance_to(old_n[i])<=.0001);count+=1
			assert(count==1200)
			report.outer_active=true;report.new_faces=80600;report.shared=count
	print("QUARRY_OUTER_SOURCE ",JSON.stringify(report));quit(0)
