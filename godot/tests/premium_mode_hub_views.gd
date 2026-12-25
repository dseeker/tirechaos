extends SceneTree
## Genuine menu views over a real paused Avalanche scene, using existing
## navigation controls. No fake screenshot overlay or score injection.
var output:="/tmp/tc-mode-hub-native/screens"
var nav:Node
var hub:TireModeHub
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func snap(name:String)->void:
	RenderingServer.render_loop_enabled=true
	for i in 2:await process_frame;await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	print("MENU VIEW ",name," actual framebuffer=",image.get_size()," saved=",image.save_png(output.path_join(name+".png")))
	RenderingServer.render_loop_enabled=false
func click(ctrl:Control)->void:
	var p:=ctrl.get_global_rect().get_center()
	var motion:=InputEventMouseMotion.new();motion.position=p;motion.global_position=p;root.push_input(motion,true)
	await process_frame
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new();e.position=p;e.global_position=p;e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0;e.pressed=pressed;root.push_input(e,true)
		await process_frame
func run()->void:
	if DisplayServer.get_name()=="headless":quit(2);return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	change_scene_to_file("res://scenes/avalanche.tscn")
	await scene_changed
	await ticks(30)
	nav=root.get_node("ModeNavigation");hub=nav.hub
	await click(nav.main_menu_button)
	for i in 4:await process_frame
	if not hub.visible or not paused:push_error("actual menu failed to open");quit(2);return
	await snap("01-career-hero")
	hub.cards[10].grab_focus()
	for i in 5:await process_frame
	hub.scroll.ensure_control_visible(hub.cards[10])
	for i in 4:await process_frame
	await snap("02-all-trials-scroll")
	# Return actual button (not a fake nav state).
	await click(hub.back_button)
	for i in 3:await process_frame
	if nav.menu_open or paused:push_error("actual return failed");quit(2);return
	print("NATIVE MENU returned to same ",current_scene.scene_file_path)
	quit()
