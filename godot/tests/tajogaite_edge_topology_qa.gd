extends SceneTree
# Actual runtime topology function over exact verified source geometry.
func _initialize()->void:
	var path:=TajogaiteScenicHalo.ROOT+"halo2022-mesh.bin"
	var raw:=FileAccess.get_file_as_bytes(path).decompress(32976,FileAccess.COMPRESSION_DEFLATE)
	var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(raw)
	if raw.size()!=32976 or hash.finish().hex_encode()!=TajogaiteScenicHalo.RAW_SHA:
		print("FAIL exact source bytes");quit(2);return
	var m:=TajogaiteScenicHalo._boundary_coverage(raw.to_float32_array())
	m.erase("alpha")
	print("TAJ_EDGE_TOPOLOGY ",JSON.stringify(m))
	var ok:=int(m.boundary_edges)==168 and int(m.unique_vertices)==543 and int(m.nonmanifold_edges)==0 and int(m.faded_vertices)==222 and absf(float(m.min_opacity)-.18)<.00001 and absf(float(m.max_opacity)-1.)<.00001
	print(("PASS " if ok else "FAIL ")+"exact source topology, nonzero visible boundary, no fake geometry")
	quit(0 if ok else 1)
