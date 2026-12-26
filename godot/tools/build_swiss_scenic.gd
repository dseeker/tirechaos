extends SceneTree
func _initialize()->void:
	var bytes:=FileAccess.get_file_as_bytes(OS.get_cmdline_user_args()[0])
	if bytes.size()!=193*193*4:quit(1);return
	var resource:Resource=load("res://scripts/swiss/swiss_elevation.gd").new()
	resource.origin_m=Vector2(-15200,-15520);resource.spacing_m=160.;resource.dimensions=Vector2i(193,193);resource.elevation_m=bytes.to_float32_array()
	quit(ResourceSaver.save(resource,"res://assets/elevation/swiss/swiss_scenic_160m.res",ResourceSaver.FLAG_COMPRESS))
