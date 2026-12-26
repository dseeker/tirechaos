extends SceneTree
# Export actual already-pinned resource bytes for deterministic full-source derivation.
const DEM=preload("res://assets/elevation/swiss/swiss_dem_10m.res")
func _initialize()->void:
	var path:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):path=arg.trim_prefix("--out=")
	if path.is_empty() or DEM.dimensions!=Vector2i(1025,1025) or DEM.elevation_m.size()!=1050625:quit(2);return
	var f:=FileAccess.open(path,FileAccess.WRITE)
	if f==null:quit(3);return
	f.store_buffer(DEM.elevation_m.to_byte_array());f.close()
	print("Actual pinned Swiss DEM 10m posts exported ",DEM.elevation_m.size()," path=",path)
	quit()
