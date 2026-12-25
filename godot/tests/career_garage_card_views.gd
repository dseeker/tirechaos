extends SceneTree
# Bake all 15 distinct actual tire meshes into small reusable card textures.
# Normalized display scale; physical dimensions on garage gauges remain real.
const Studio=preload("res://scripts/career_garage_studio.gd")
const Progress=preload("res://scripts/career_progress.gd")
func _initialize()->void:call_deferred("run")
func run()->void:
	var path:=""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):path=a.trim_prefix("--capture-dir=")
	if path.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(path)
	var studio:=Studio.new()
	root.add_child(studio)
	studio.size=Vector2(448,320)
	studio.auto_orbit=false
	studio.camera.fov=32
	studio.pedestal.hide()
	studio.ring.hide()
	studio.camera.look_at(Vector3.ZERO)
	for id in Progress.TIRE_IDS:
		studio.display_tire(id)
		for frame in 3:
			await process_frame
			await RenderingServer.frame_post_draw
		var img:=studio.view.get_texture().get_image()
		# Fixed common crop, no rescaling or synthetic model: all cards same
		# normalized diameter and photographic studio framing.
		img=img.get_region(Rect2i(77,10,294,294))
		if img.save_png(path.path_join(id+".png"))!=OK:quit(1);return
		print("CARD_RENDER ",id," ",img.get_size())
	quit()
