extends SceneTree
# Direct audited source-data/mesh validation. Actual game rendering and
# legal player motion are independently tested in native A/B.
func _initialize()->void:
	call_deferred("run")
func run()->void:
	var parent:=Node3D.new();root.add_child(parent)
	var m:=TajogaiteHistoricalIslandExterior.install(parent)
	var mesh:=parent.get_node_or_null("TajogaiteHistoricalIslandExterior") as MeshInstance3D
	var ok:=mesh!=null and int(m.get("triangles",0))==52615 and int(m.get("collision_nodes",-1))==0 and bool(m.get("eruption_rectangle_excluded",false)) and bool(m.get("vertical_datum_uncertain",false))
	if mesh!=null:
		var arr:Array=mesh.mesh.surface_get_arrays(0)
		var verts:PackedVector3Array=arr[Mesh.ARRAY_VERTEX];var indices:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
		ok=ok and verts.size()==26811 and indices.size()==52615*3
		var b:=PackedFloat32Array()
		for q in verts:b.append_array(PackedFloat32Array([q.x,q.y,q.z]))
		var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(b.to_byte_array())
		m["actual_vertex_count"]=verts.size();m["actual_index_count"]=indices.size();m["actual_vertex_sha256"]=hash.finish().hex_encode()
	print("TAJ_ISLAND_MESH ",JSON.stringify(m))
	print(("PASS " if ok else "FAIL ")+"exact source geometry and distinct historical exterior without collisions")
	parent.queue_free();await process_frame
	quit(0 if ok else 1)
