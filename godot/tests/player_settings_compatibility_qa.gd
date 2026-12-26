extends SceneTree
# Actual displayed GL Compatibility window and production settings UI.
# No gameplay stage, fake renderer flag or user profile is used.
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func frames(n:=6)->void:
	for i in n:await process_frame
func key(code:Key)->void:
	for pressed in [true,false]:
		var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=pressed
		Input.parse_input_event(e);await frames(2)
func choose_tier(control:OptionButton,index:int)->void:
	control.grab_focus();await key(KEY_ENTER)
	var popup:=control.get_popup()
	check(popup.visible,"actual keyboard opens quality dropdown tier %d"%index)
	if popup.visible:
		# The popup focus is setup, activation is the real keyboard event.
		popup.set_focused_item(index)
		await key(KEY_ENTER)
	await frames(5)
func run()->void:
	if DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="gl_compatibility":
		printerr("Actual non-headless GL Compatibility required");quit(2);return
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_size=Vector2i(1600,900)
	var game:=Node3D.new();root.add_child(game);current_scene=game
	var camera:=Camera3D.new();game.add_child(camera);camera.position=Vector3(0,1.5,4);camera.look_at(Vector3.ZERO);camera.current=true
	var cube:=MeshInstance3D.new();cube.mesh=BoxMesh.new();game.add_child(cube);cube.rotation.y=.35
	var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=Color("#e0c167");cube.material_override=mat
	await frames(10)
	var settings:=root.get_node("PlayerSettings")
	await key(KEY_F12)
	check(settings.panel.visible and paused,"actual F12 opens modal and pauses tiny gameplay scene")
	var quality:OptionButton=settings.controls["quality"]
	check(quality.item_count==3 and settings.max_quality_index()==2,"Compatibility exposes three actual fallback tiers")
	check(quality.get_item_text(0).contains("60%") and quality.get_item_text(1).contains("2× MSAA") and quality.get_item_text(2).contains("native") and quality.get_item_text(2).contains("4× MSAA") and not quality.get_item_text(2).contains("WebGL"),"actual native Compatibility options truthfully describe native render quality, not Web budget")
	for i in 3:
		await choose_tier(quality,i)
		check(settings.values.quality==i and quality.selected==i,"actual keyboard choice updates displayed and saved tier %d"%i)
		print("COMPATIBILITY_VIEWPORT tier=",i," scale=",root.scaling_3d_scale," msaa=",root.msaa_3d," taa=",root.use_taa)
		check(is_equal_approx(root.scaling_3d_scale,[.60,.80,1.0][i]) and root.msaa_3d==i and not root.use_taa,"actual GL renderer applies tier %d immediately"%i)
		await RenderingServer.frame_post_draw
	settings.load_settings()
	check(settings.values.quality==2 and root.scaling_3d_scale==1.0 and root.msaa_3d==Viewport.MSAA_4X,"actual saved high tier reloads correct renderer settings")
	await key(KEY_ESCAPE)
	check(not settings.panel.visible and not paused and current_scene==game,"Escape restores same game and prior pause")
	print("COMPAT SETTINGS QA ",checks-bad,"/",checks)
	quit(bad)
