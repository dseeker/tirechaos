extends SceneTree
# Convert reproducible raw little-endian 10m surveyed posts to a compressed
# native Godot resource. The product is not an external binary dependency.
func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty():push_error("Provide path to verified swiss_10m_posts.f32");quit(1);return
	var bytes:=FileAccess.get_file_as_bytes(args[0])
	if bytes.size()!=1025*1025*4:push_error("Incorrect Swiss source post count");quit(1);return
	var res:Resource=load("res://scripts/swiss/swiss_elevation.gd").new()
	res.elevation_m=bytes.to_float32_array()
	var err:=ResourceSaver.save(res,"res://assets/elevation/swiss/swiss_dem_10m.res",ResourceSaver.FLAG_COMPRESS)
	print("Swiss native resource: ",err,", posts=",res.elevation_m.size())
	quit(err)
