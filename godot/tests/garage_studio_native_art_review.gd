extends SceneTree
## Inactive four-arm native full Garage art review. Actual CareerGarage,
## actual SubViewport, actual controller input, explicit fixed yaw only for
## matched material/lighting review. No gameplay or save mutation.
const Runtime=preload("res://scripts/career_runtime.gd")
const Studio=preload("res://scripts/career_garage_studio.gd")
const Art=preload("res://scripts/career_tire_art.gd")
const C=preload("res://scripts/garage_studio_cyclorama_review.gd")
const R=preload("res://scripts/garage_studio_rubber_source_review.gd")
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
var class_rows:Array[Dictionary]=[]
var expected_light:=false
var expected_rubber:=false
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
	check(pixels.get_area()>0.0 and (not studio.detail_view_active or in_view.encloses(pixels)),"actual projection; explicit Detail fully in Studio "+label)
	check(subject.get_size()==studio.view.size,"actual Studio raster uses measured intrinsic viewport "+label)
	check(full.get_size()==root.size,"actual full GUI raster uses measured root window size "+label)
	# Only the separately labelled Studio background diagnostic hides the model;
	# the full GUI screenshot above always has the real model visible.
	studio.model.hide();await draw(8)
	var bg:Image=studio.view.get_texture().get_image()
	studio.model.show();await draw(8)
	var restored:Image=studio.view.get_texture().get_image()
	rows.append({"label":label,"arm":arm,"full":save_image(full,label+"-full"),"studio":save_image(subject,label+"-studio"),"background":save_image(bg,label+"-diagnostic-background"),"restored":save_image(restored,label+"-diagnostic-restored"),"root_window_size":v2(Vector2(root.size)),"logical_content_scale_size":v2(Vector2(root.content_scale_size)),"root_visible_rect":rect(root.get_visible_rect()),"studio_rect":rect(slot_rect),"studio_viewport_size":v2(viewport_size),"projected_tire_bbox_studio":rect(pixels),"camera_position":v3(studio.camera.position),"camera_forward":v3(-studio.camera.global_transform.basis.z),"camera_fov":studio.camera.fov,"mesh_size":v3(studio.model.mesh.get_aabb().size),"model_scale":v3(studio.model.scale),"model_rotation":v3(studio.model.rotation),"item":studio.item_id,"design":studio.design_id,"fitting":studio.fitting_level,"detail":studio.detail_view_active,"size_label":garage.hero_size.text})
func source_value_equal(a:Variant,b:Variant)->bool:
	if a is Texture2D and b is Texture2D:
		if not a.resource_path.is_empty():return a.resource_path==b.resource_path and a.get_size()==b.get_size()
		var ia:Image=a.get_image();var ib:Image=b.get_image()
		return is_instance_valid(ia) and is_instance_valid(ib) and ia.get_size()==ib.get_size() and ia.get_format()==ib.get_format() and ia.get_data()==ib.get_data()
	return a==b
func verify_class(id:String,design:int)->Dictionary:
	var mat:=studio.model.material_override as ShaderMaterial
	var original:=Runtime.livery_material(Art.lookup(id),design)
	check(is_instance_valid(mat) and mat.shader==(R.REVIEW_SHADER if expected_rubber else original.shader),"actual selected Studio shader for "+id)
	check(bool(mat.get_shader_parameter("source_art_v2")) and bool(original.get_shader_parameter("source_art_v2")) and original.shader.resource_path==R.ORIGINAL_PATH,"actual current source-v2 and untouched gameplay shader "+id)
	var texture_rows:Dictionary={}
	for p in ["scan_color","scan_normal","scan_arm","photo_residual","class_photo_residual","tread_atlas","side_atlas"]:
		var tex:=mat.get_shader_parameter(p) as Texture2D
		check(is_instance_valid(tex) and tex.get_width()>0 and tex.get_height()>0 and source_value_equal(tex,original.get_shader_parameter(p)),"actual source texture identity "+id+" "+p)
		if is_instance_valid(tex):texture_rows[p]={"path":tex.resource_path,"size":v2(Vector2(tex.get_size()))}
	if design>0:
		var livery_tex:=mat.get_shader_parameter("livery_masks") as Texture2D
		check(is_instance_valid(livery_tex) and source_value_equal(livery_tex,original.get_shader_parameter("livery_masks")),"actual source livery mask retained "+id)
		if is_instance_valid(livery_tex):texture_rows["livery_masks"]={"path":livery_tex.resource_path,"size":v2(Vector2(livery_tex.get_size()))}
	var count:=0
	for line in original.shader.code.split("\n"):
		if not line.begins_with("uniform "):continue
		var p:=String(line.split(" ",false)[2]).split(":")[0].split("=")[0].trim_suffix(";")
		check(source_value_equal(mat.get_shader_parameter(p),original.get_shader_parameter(p)),"actual unchanged material uniform "+id+" "+p);count+=1
	var box:AABB=studio.model.mesh.get_aabb()
	check(studio.model.scale==Vector3.ONE and absf(box.position.y+studio.model.position.y-Studio.FLOOR_Y)<.00001,"actual physical-sized supported rubber "+id)
	check(studio.rubber_source_review_active==expected_rubber and studio.cyclorama_review_active==expected_light,"actual independent flags "+id)
	return {"id":id,"design":design,"shader":mat.shader.resource_path,"gameplay_shader":original.shader.resource_path,"source_art_v2":bool(mat.get_shader_parameter("source_art_v2")),"textures":texture_rows,"all_uniforms":count,"source_art_profile":str(mat.get_shader_parameter("source_art_profile")),"compound_roughness":mat.get_shader_parameter("compound_roughness"),"compound_albedo":v3(mat.get_shader_parameter("compound_albedo")),"mesh_size":v3(box.size),"model_scale":v3(studio.model.scale),"camera_position":v3(studio.camera.position),"camera_forward":v3(-studio.camera.global_transform.basis.z),"camera_fov":studio.camera.fov}
func file_state(path:String)->String:return FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "absent"
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out_dir=a.trim_prefix("--capture-dir=")
		if a.begins_with("--art-arm="):arm=a.trim_prefix("--art-arm=")
	if out_dir.is_empty() or arm not in ["stock","light","rubber","both"] or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan":printerr("Exact inactive Studio review requires actual Forward+ Vulkan window, capture dir and art arm");quit(2);return
	expected_light=arm in ["light","both"];expected_rubber=arm in ["rubber","both"]
	check(C.requested(OS.get_cmdline_user_args())==expected_light and R.requested(OS.get_cmdline_user_args())==expected_rubber,"exact independent art-arm switches")
	check(bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)),"actual physical exposure units")
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size=Vector2i(960,540);root.content_scale_size=Vector2i(1600,900);await frames()
	game=FixtureGame.new();game.scene_file_path="res://scenes/descent_next_gen.tscn";game.career.setup(true);root.add_child(game);current_scene=game
	var layer:=CanvasLayer.new();game.add_child(layer);garage=load("res://scripts/career_garage.gd").new();garage.game=game;game.career_panel=garage;layer.add_child(garage);garage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);garage.toggle();await frames(8)
	var nav:=root.get_node("ModeNavigation");check(is_instance_valid(nav.controller_menu),"actual central input ownership")
	check(garage.detail_view_review and is_instance_valid(garage.hero_studio),"actual native Garage Detail widgets and live 3D Studio")
	if fails:quit(1);return
	studio=garage.hero_studio;studio.auto_orbit=false;studio.angle=0.;studio._pose();await draw(8)
	var source_scene:Node=studio.view.get_child(0)
	check(studio.view.transparent_bg!=expected_light,"actual transparent stock or opaque physical cyclorama")
	check(studio.primary_key.visible!=expected_light and studio.contact_key.visible!=expected_light,"actual original lights visibility is exclusive")
	check(is_instance_valid(source_scene.get_node_or_null("GarageStudioCyclorama"))==expected_light,"actual optional scene geometry")
	for name in ["GarageStudioWarmKey","GarageStudioCoolRim","GarageStudioNeutralFill"]:check((source_scene.get_node_or_null(name) is AreaLight3D)==expected_light,"actual optional area lamp "+name)
	var original:Dictionary=game.career.spec().duplicate(true);var id:String=game.career.selected_id
	var before_save:=file_state(Runtime.Progress.SAVE_PATH);var before_settings:=file_state("user://tirechaos-settings.cfg")
	check(id=="child_bike" and studio.item_id==id and studio.fitting_level==0,"actual initial child stock model")
	var a:Button=garage.true_scale_button;var b:Button=garage.detail_view_button
	for control in [a,b]:
		check(not control.gui_input.is_connected(garage._detail_controller_input.bind(control)),"central only Joy-A ownership "+control.text)
		check(control.is_visible_in_tree() and root.get_visible_rect().encloses(control.get_global_rect()),"actual view button visible "+control.text)
	check(garage.rows.size()==Art.LOOK_IDS.size() and garage.rows.size()==15,"actual complete fifteen-tire Garage gallery")
	for i in Art.LOOK_IDS.size():
		if i>0:await enter(garage.rows[i]);await frames(2)
		var tire_id:String=Art.LOOK_IDS[i]
		studio.angle=0.;studio._pose()
		check(garage.inspected==i and studio.item_id==tire_id and studio.fitting_level==0 and not studio.detail_view_active,"actual keyboard-inspected stock class "+tire_id)
		check(studio.camera.position==Studio.HUMAN_EYE and is_equal_approx(studio.camera.fov,Studio.HUMAN_FOV),"actual fixed eye and lens "+tire_id)
		var row:=verify_class(tire_id,0)
		if expected_light:
			check(is_instance_valid(studio.cyclorama_optics) and is_equal_approx(studio.cyclorama_optics.exposure_aperture,8.) and is_equal_approx(studio.cyclorama_optics.exposure_shutter_speed,100.) and is_equal_approx(studio.cyclorama_optics.exposure_sensitivity,280.) and is_equal_approx(studio.cyclorama_optics.frustum_focus_distance,studio.camera.position.distance_to(studio.target_center)),"actual fixed physical exposure and focus "+tire_id)
		var capture_class:=tire_id in ["child_bike","luxury_car","ultra_mining_truck"]
		if capture_class:await capture(tire_id+"-true")
		await activate(b);check(garage.detail_view_active and studio.detail_view_active and garage.hero_size.text.contains("NOT SCALE COMPARABLE"),"actual focused A opens labeled Detail "+tire_id)
		check(studio.model.scale==Vector3.ONE and is_equal_approx(studio.camera.fov,Studio.HUMAN_FOV) and studio.camera.position!=Studio.HUMAN_EYE,"actual inspection changes camera only "+tire_id)
		if expected_light:check(is_equal_approx(studio.cyclorama_optics.frustum_focus_distance,studio.camera.position.distance_to(studio.target_center)),"actual close focal distance "+tire_id)
		row["detail_camera_position"]=v3(studio.camera.position);row["detail_camera_forward"]=v3(-studio.camera.global_transform.basis.z)
		if capture_class:await capture(tire_id+"-detail")
		if tire_id=="luxury_car":
			await enter(garage.livery_buttons[2]);await frames(3)
			check(garage.preview_design==2 and studio.design_id==2 and studio.detail_view_active and garage.livery_apply.disabled,"actual locked second livery independent Detail preview")
			row["livery_preview"]=verify_class(tire_id,2);await capture(tire_id+"-livery2-detail")
			await enter(garage.livery_buttons[0]);await frames(3)
			check(garage.preview_design==0 and studio.design_id==0 and studio.detail_view_active,"actual stock preview restored without equipping")
		await activate(a);check(not studio.detail_view_active and studio.camera.position==Studio.HUMAN_EYE,"actual focused A restores exact fixed eye "+tire_id)
		if tire_id=="child_bike":await capture(tire_id+"-restored")
		class_rows.append(row)
	check(studio.model.scale==Vector3.ONE and studio.camera.global_transform.basis.z.y<0.,"giant seen from same human eye looking up")
	check(game.career.selected_id==id and game.career.spec()==original and game.career.fitting_preference_for()==0 and game.career.livery_for()==0,"no authoritative equip, physics, fitting or livery changes")
	var after_save:=file_state(Runtime.Progress.SAVE_PATH);var after_settings:=file_state("user://tirechaos-settings.cfg")
	check(before_save==after_save and before_settings==after_settings,"actual career/settings bytes unchanged")
	var report:={"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info(),"arm":arm,"actual_native_window":true,"fixed_yaw_diagnostic":true,"checks":checks,"failures":fails,"rows":rows,"classes":class_rows,"cyclorama":studio.cyclorama_review_active,"rubber":studio.rubber_source_review_active,"save_before":before_save,"save_after":after_save,"settings_before":before_settings,"settings_after":after_settings}
	var f:=FileAccess.open(out_dir.path_join("report.json"),FileAccess.WRITE);f.store_string(JSON.stringify(report,"\t")+"\n");f.close()
	print("GARAGE STUDIO NATIVE ART QA %d assertions, %d failures"%[checks,fails]);quit(int(fails>0))
