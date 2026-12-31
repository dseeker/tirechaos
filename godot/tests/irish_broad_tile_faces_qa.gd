extends SceneTree
## Actual production collision shape face arrays and exact transforms, not
## source-only recreated vectors. All twelve opening tiles, plus six remote.
func arg(key:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key+"="):return a.trim_prefix(key+"=")
	return ""
func _initialize()->void:call_deferred("run")
func run()->void:
	var arm:=arg("--broad-arm");var output:=arg("--capture-dir");var source:=arg("--source-sha")
	if arm not in ["positive","negative"] or output.is_empty() or source.length()!=40:quit(2);return
	if DirAccess.make_dir_recursive_absolute(output)!=OK:quit(2);return
	var p:=IrishRegionalTerrain.new();p.configure(0)
	if p.broad_landforms_active!=(arm=="positive") or p.near_landforms_active or not p.tributary_active or not p.bank_landforms_active or not p.opw_field_relief_active:quit(3);return
	var stream:=RegionalTerrainStream.new();root.add_child(stream)
	var body:=StaticBody3D.new();root.add_child(body);stream.collider=body;stream.profile=p
	var rows:Array=[]
	for ix:int in range(3):
		for iz:int in range(6):
			var k:=Vector2i(ix,iz);stream.coarse[k]=null;stream._activate(k)
			var shape:CollisionShape3D=stream.fine[k].shape
			if not shape.shape is ConcavePolygonShape3D:push_error("Not actual expected concave tile");quit(2);return
			var faces:PackedVector3Array=shape.shape.get_faces();var raw:PackedByteArray=faces.to_byte_array()
			var path:="tile_%d_%d.bin"%[k.x,k.y]
			var f:=FileAccess.open(output.path_join(path),FileAccess.WRITE)
			if f==null:quit(2);return
			f.store_buffer(raw);f.close()
			var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(raw)
			var o:=shape.global_position
			rows.append({"key":[k.x,k.y],"protected_opening":ix<2,"world_bounds":[o.x,o.z,o.x+160.,o.z+160.],"translation":[o.x,o.y,o.z],"identity_basis":shape.global_basis==Basis.IDENTITY,"faces":faces.size(),"sha256":hash.finish().hex_encode(),"shape_type":shape.shape.get_class(),"path":path})
	var result:Dictionary={"source_sha":source,"arm":arm,"broad_active":p.broad_landforms_active,"near_active":p.near_landforms_active,"rows":rows}
	var out:=FileAccess.open(output.path_join("tile_faces.json"),FileAccess.WRITE)
	if out==null:quit(2);return
	out.store_string(JSON.stringify(result));out.close();print("IRISH_BROAD_ACTUAL_TILE_FACES ",JSON.stringify(result));quit(0)
