extends SceneTree
# Real native settings controls and persisted preference, UI-only.
var output:=""
func _initialize()->void:call_deferred("run")
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
	var s:=root.get_node("PlayerSettings")
	if bool(s.values.get("film_look",true)):quit(2);return
	s.toggle_menu()
	var toggle:CheckButton=s.controls["film_look"]
	for i in 3:await process_frame
	var vr:=root.get_visible_rect()
	if not vr.has_point(toggle.get_global_rect().get_center()):printerr("Film setting outside actual viewport");quit(3);return
	toggle.button_pressed=true
	for i in 3:await process_frame
	if not bool(s.values.get("film_look",false)):quit(4);return
	s.values.clear();s.load_settings()
	if not bool(s.values.get("film_look",false)):quit(5);return
	if not output.is_empty():
		await RenderingServer.frame_post_draw
		var im:=root.get_texture().get_image()
		if im==null or im.is_empty() or im.save_png(output.path_join("native-film-settings-preview.png"))!=OK:quit(6);return
	s.restore_defaults()
	if bool(s.values.get("film_look",true)) or toggle.button_pressed:quit(7);return
	s.toggle_menu()
	if paused or s.panel.visible:quit(8);return
	print("NATIVE FILM SETTINGS exact visible toggle, persistent reload, restore defaults and unpause PASS")
	quit(0)
