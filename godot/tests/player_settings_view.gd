extends SceneTree
# Native UI-only capture, without pretending to render a gameplay scene.
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var settings:=root.get_node("PlayerSettings")
	settings.set_value("quality",0,false)
	if not is_equal_approx(root.scaling_3d_scale,0.6) or root.msaa_3d!=Viewport.MSAA_DISABLED:
		push_error("Performance profile did not apply to rendering viewport")
		quit(1)
		return
	settings.set_value("quality",1,false)
	if not is_equal_approx(root.scaling_3d_scale,0.8) or root.msaa_3d!=Viewport.MSAA_2X:
		push_error("Balanced profile did not apply")
		quit(1)
		return
	settings.set_value("quality",2,false)
	if not is_equal_approx(root.scaling_3d_scale,1.0) or root.msaa_3d!=Viewport.MSAA_4X:
		push_error("Cinematic profile did not apply")
		quit(1)
		return
	print("All 3 native viewport resolution/MSAA profiles validated")
	settings.toggle_menu()
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	var p:="user://settings-native.png"
	var img:=root.get_texture().get_image()
	var result:=img.save_png(p)
	print("Native UI capture: ",ProjectSettings.globalize_path(p)," (",result,")")
	quit(0 if result==OK else 1)
