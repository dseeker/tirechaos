extends SceneTree
## Inactive exact-source native *full UI* review fixture. Actual CareerGarage,
## actual SubViewport, actual controller input, explicit fixed yaw only to make
## before/after raster comparison fair. No gameplay or save mutation.
const Runtime=preload("res://scripts/career_runtime.gd")
const Studio=preload("res://scripts/career_garage_studio.gd")
class FixtureGame extends Node3D:
	var career:=Runtime.new()
	var career_panel:Control
	var state:="READY"
	var shots:=5
	const MAX_SHOTS:=5
	var biome:=0
	func _select_tire(i:int)->void:career.select(i)
	func _career_set_stage(s:int,m:int)->bool:biome=s;return career.set_mode(m)
	func _apply_career_livery()->void:pass
	func _apply_career_fitting()->void:pass
	func _unhandled_input(e:InputEvent)->void:
		if is_instance_valid(career_panel) and career_panel.visible and e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_G,KEY_F8,KEY_ESCAPE]:career_panel.hide()
var checks:=0
var fails:=0
var game:FixtureGame
var garage:Control
var studio:SubViewportContainer
var out_dir:=""
var arm:=""
var rows:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;fails+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func frames(n:=3)->void:
	for i in n:await process_frame
func draw(n:=8)->void:
	for i in n:await RenderingServer.frame_post_draw
func edge(down:bool)->void:
	var e:=InputEventJoypadButton.new();e.device=0;e.button_index=JOY_BUTTON_A;e.pressed=down;e.pressure=1. if down else 0.
	root.push_input(e,true);await process_frame
func activate(button:Button)->void:
	button.grab_focus();await frames();await edge(true);await edge(false);await frames()
func enter(button:Button)->void:
	button.grab_focus();await frames()
	for down in [true,false]:
		var e:=InputEventKey.new();e.keycode=KEY_ENTER;e.physical_keycode=KEY_ENTER;e.pressed=down;root.push_input(e,true);await process_frame
	await frames()
func v2(v:Vector2)->Array:return [v.x,v.y]
func v3(v:Vector3)->Array:return [v.x,v.y,v.z]
func rect(r:Rect2)->Dictionary:return {"position":v2(r.position),"size":v2(r.size)}
func box_pixels()->Rect2:
	var box:AABB=studio.model.mesh.get_aabb()
	var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF)
	for i in 8:
		var p:Vector3=studio.model.global_transform*box.get_endpoint(i)
		if studio.camera.is_position_behind(p):return Rect2()
		var point:Vector2=studio.camera.unproject_position(p);lo=lo.min(point);hi=hi.max(point)
	return Rect2(lo,hi-lo)
func save_image(im:Image,label:String)->Dictionary:
	if not is_instance_valid(im) or im.is_empty():check(false,"actual image exists "+label);return {}
	var path:=out_dir.path_join(label+".png");var ok:=im.save_png(path)==OK
	check(ok and FileAccess.file_exists(path),"actual PNG "+label)
	return {"path":label+".png","sha256":FileAccess.get_sha256(path),"size":v2(Vector2(im.get_size()))}
func capture(label:String)->void:
	await draw(8)
	var slot_rect:=studio.get_global_rect();var viewport_size:=Vector2(studio.view.size)
	var subject:Image=studio.view.get_texture().get_image();var full:Image=root.get_texture().get_image()
	var pixels:=box_pixels();var in_view:=Rect2(Vector2.ZERO,viewport_size)
	check(pixels.get_area()>0.0 and in_view.encloses(pixels),"whole actual tire projected inside Studio "+label)
	check(subject.get_size()==studio.view.size,"actual Studio raster uses measured intrinsic viewport "+label)
	check(full.get_size()==root.size,"actual full GUI raster uses measured root window size "+label)
	# Only the separately labelled Studio background diagnostic hides the model;
	# the full GUI screenshot above always has the real model visible.
	studio.model.hide();await draw(8)
	var bg:Image=studio.view.get_texture().get_image()
	studio.model.show();await draw(8)
	var restored:Image=studio.view.get_texture().get_image()
	rows.append({"label":label,"arm":arm,"full":save_image(full,label+"-full"),"studio":save_image(subject,label+"-studio"),"background":save_image(bg,label+"-diagnostic-background"),"restored":save_image(restored,label+"-diagnostic-restored"),"root_window_size":v2(Vector2(root.size)),"logical_content_scale_size":v2(Vector2(root.content_scale_size)),"root_visible_rect":rect(root.get_visible_rect()),"studio_rect":rect(slot_rect),"studio_viewport_size":v2(viewport_size),"projected_tire_bbox_studio":rect(pixels),"camera_position":v3(studio.camera.position),"camera_forward":v3(-studio.camera.global_transform.basis.z),"camera_fov":studio.camera.fov,"mesh_size":v3(studio.model.mesh.get_aabb().size),"model_scale":v3(studio.model.scale),"model_rotation":v3(studio.model.rotation),"item":studio.item_id,"design":studio.design_id,"fitting":studio.fitting_level,"detail":studio.detail_view_active,"size_label":garage.hero_size.text})
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out_dir=a.trim_prefix("--capture-dir=")
		if a.begins_with("--review-arm="):arm=a.trim_prefix("--review-arm=")
	if out_dir.is_empty() or arm not in ["central","fallback"] or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan":printerr("Exact inactive native review requires actual Forward+ Vulkan window, capture dir and arm");quit(2);return
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size=Vector2i(960,540);root.content_scale_size=Vector2i(1600,900);await frames()
	game=FixtureGame.new();game.scene_file_path="res://scenes/descent_next_gen.tscn";game.career.setup(true);root.add_child(game);current_scene=game
	var layer:=CanvasLayer.new();game.add_child(layer);garage=load("res://scripts/career_garage.gd").new();garage.game=game;game.career_panel=garage;layer.add_child(garage);garage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);garage.toggle();await frames(8)
	var nav:=root.get_node("ModeNavigation");check(is_instance_valid(nav.controller_menu)==(arm=="central"),"actual central adapter matches selected review arm")
	check(garage.detail_view_review and is_instance_valid(garage.hero_studio),"actual native Garage Detail widgets and live 3D Studio, never headless fallback")
	if fails:quit(1);return
	studio=garage.hero_studio;studio.auto_orbit=false;studio.angle=0.0;studio._pose();await draw(8)
	var original:Dictionary=game.career.spec().duplicate(true);var id:String=game.career.selected_id
	check(id=="child_bike" and studio.item_id==id and studio.fitting_level==0,"actual initial child bicycle stock model")
	check(studio.camera.position==Studio.HUMAN_EYE and is_equal_approx(studio.camera.fov,Studio.HUMAN_FOV) and not studio.detail_view_active,"actual initial fixed-eye True Scale")
	var a:Button=garage.true_scale_button;var b:Button=garage.detail_view_button
	for control in [a,b]:
		check(control.gui_input.is_connected(garage._detail_controller_input.bind(control))==(arm=="fallback"),"one Joy-A path only "+control.text)
		check(control.is_visible_in_tree() and root.get_visible_rect().encloses(control.get_global_rect()),"actual view button entirely visible in measured logical viewport "+control.text)
	await capture("01-true-scale")
	await activate(b);check(garage.detail_view_active and studio.detail_view_active and garage.hero_size.text.contains("NOT SCALE COMPARABLE"),"actual focused A opens labeled Detail View")
	check(studio.camera.position!=Studio.HUMAN_EYE and is_equal_approx(studio.camera.fov,Studio.HUMAN_FOV),"Detail camera moves but lens stays fixed")
	await capture("02-detail")
	await activate(a);check(not garage.detail_view_active and not studio.detail_view_active and studio.camera.position==Studio.HUMAN_EYE,"actual focused A restores fixed eye")
	await capture("03-restored")
	# Actual locked final tire inspection, no equip. The native GUI shows both
	# ends of the same fixed human-eye perspective, not artificially normalized.
	check(garage.rows.size()==15,"actual full fifteen-tire Garage gallery")
	await enter(garage.rows[garage.rows.size()-1]);await draw(8)
	check(garage.inspected==14 and studio.item_id!="child_bike" and not studio.detail_view_active,"actual locked final tire inspected in True Scale")
	check(studio.camera.position==Studio.HUMAN_EYE and is_equal_approx(studio.camera.fov,Studio.HUMAN_FOV) and studio.camera.global_transform.basis.z.y<0.0,"same standing eye and fixed lens now looking up at giant")
	var giant:Dictionary={"full":save_image(root.get_texture().get_image(),"04-giant-true-scale-full"),"studio":save_image(studio.view.get_texture().get_image(),"04-giant-true-scale-studio"),"camera_position":v3(studio.camera.position),"camera_forward":v3(-studio.camera.global_transform.basis.z),"camera_fov":studio.camera.fov,"mesh_size":v3(studio.model.mesh.get_aabb().size),"model_scale":v3(studio.model.scale),"item":studio.item_id,"size_label":garage.hero_size.text,"detail":studio.detail_view_active}
	check(studio.model.scale==Vector3.ONE and game.career.selected_id==id and game.career.spec()==original and game.career.fitting_preference_for()==0 and game.career.livery_for()==0,"true unchanged authoritative tire, spec, livery, fittings and unit model scale")
	var report:={"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info(),"arm":arm,"actual_native_window":true,"fixed_yaw_diagnostic":true,"checks":checks,"failures":fails,"rows":rows,"giant":giant}
	var f:=FileAccess.open(out_dir.path_join("report.json"),FileAccess.WRITE);f.store_string(JSON.stringify(report,"\t")+"\n");f.close()
	print("GARAGE DETAIL NATIVE GUI QA %d assertions, %d failures"%[checks,fails]);quit(int(fails>0))
