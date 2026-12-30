extends SceneTree
## Actual public Hub via original navigation, real pointer/key, existing
## Control IDs and source artwork; no direct selection or game mutation.
const FEATURE:=&"menu_destination_brief"
var checks:=0
var bad:=0
var nav:Node
var hub:TireModeHub
var expect_on:=false
var capture:=""
var pref_phase:=""
var rows:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func check(v:bool,msg:String)->void:
	checks+=1;bad+=int(not v);print("PASS " if v else "FAIL ",msg)
func frames(n:=4)->void:
	for i in n:await process_frame
func fits(c:Control)->bool:
	return is_instance_valid(c) and c.is_visible_in_tree() and root.get_visible_rect().grow(.5).encloses(c.get_global_rect())
func move(p:Vector2)->void:
	var e:=InputEventMouseMotion.new();e.position=p;e.global_position=p;root.push_input(e,true);await frames(2)
func click(c:Control)->void:
	check(fits(c),"actual visible original click "+str(c.name))
	if not fits(c):return
	var p:=c.get_global_rect().get_center()
	await move(p)
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new();e.position=p;e.global_position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=pressed
		root.push_input(e,true);await frames(2)
func key(code:Key)->void:
	for pressed in [true,false]:
		var e:=InputEventKey.new();e.keycode=code;e.pressed=pressed
		root.push_input(e,true);await frames(2)
func rect(c:Control)->Array:
	var r:=c.get_global_rect()
	return [r.position.x,r.position.y,r.size.x,r.size.y]
func save_hash()->String:return FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
func set_view(width:int,height:int)->void:
	root.size=Vector2i(width,height);root.content_scale_size=Vector2i(width,height)
	await frames(8)
func snap(name:String)->void:
	if capture.is_empty():return
	await process_frame;await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	check(im!=null and not im.is_empty() and im.get_size()==root.size,"actual native post-draw image "+name)
	if im==null or im.is_empty():return
	var file:=capture.path_join(name+".png")
	check(im.save_png(file)==OK,"actual native PNG")
	rows.append({"name":name,"size":[im.get_width(),im.get_height()],"sha256":FileAccess.get_sha256(file),"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name()})
func text_fits(c:Label)->bool:
	var font:=c.get_theme_font("font")
	var pixels:=font.get_string_size(c.text,HORIZONTAL_ALIGNMENT_LEFT,-1,c.get_theme_font_size("font_size")).x
	return pixels<=c.size.x+.5
func inspect(w:int,h:int)->void:
	await set_view(w,h)
	var effective:=expect_on and w>=960 and h>=540
	check(hub.destination_brief_active==effective,"actual optional responsive activation %dx%d"%[w,h])
	check(fits(hub.back_button) and fits(hub.scroll) and hub.cards.size()==12 and hub.artwork.size()==12,"original destinations and Return within viewport")
	if effective:
		check(fits(hub.destination_brief) and hub.destination_brief.mouse_filter==Control.MOUSE_FILTER_IGNORE and hub.destination_brief.get_global_rect().size.y<=76. and hub.destination_brief_host.get_global_rect().encloses(hub.destination_brief.get_global_rect()),"compact noninteractive actual briefing inside original header spacer")
		check(hub.destination_brief.get_global_rect().encloses(hub.destination_title.get_global_rect()) and hub.destination_brief.get_global_rect().encloses(hub.destination_detail.get_global_rect()) and text_fits(hub.destination_title) and hub.destination_detail.get_line_count()<=2,"actual full header text within same header height")
		check(not hub.scroll.get_global_rect().intersects(hub.destination_brief.get_global_rect()) and not hub.back_button.get_global_rect().intersects(hub.destination_brief.get_global_rect()),"brief leaves original scrolling art and Return clear")
		for index in hub.destination_captions:
			var c:Label=hub.destination_captions[index]
			check(c.text==TireModeHub.OBJECTIVES[index] and c.get_theme_font_size("font_size")==14 and c.mouse_filter==Control.MOUSE_FILTER_IGNORE,"actual original card objective "+str(index))
			var card:Button=hub.cards[int(index)]
			var title:Label=hub.destination_names[index]
			check(card.get_global_rect().grow(.5).encloses(c.get_global_rect()) and card.get_global_rect().grow(.5).encloses(title.get_global_rect()) and text_fits(c) and text_fits(title),"actual full title and caption fit original card "+str(index))
			check(card.tooltip_text.is_empty(),"active no duplicate floating tooltip "+str(index))
			if w>=1280 and h>=720 and int(index) in [11,1,4,5]:
				check(hub.scroll.get_global_rect().grow(.5).encloses(c.get_global_rect()) and hub.scroll.get_global_rect().grow(.5).encloses(title.get_global_rect()),"actual first visible playground card title and objective fully visible "+str(index))
	else:
		check(not is_instance_valid(hub.destination_brief) or not hub.destination_brief.visible,"default/negative/narrow original footer")
		if is_instance_valid(hub.destination_brief):
			for c in hub.destination_captions.values():check(c.text=="SELECT MODE" and c.get_theme_font_size("font_size")==12,"actual narrow original caption")
		for i in hub.cards.size():check(hub.cards[i].tooltip_text==TireModeHub.MODES[i][3],"original tooltip restored when inactive")
	var graph:Array=[]
	var ordered:Array[Control]=[hub.back_button]
	for idx in TireModeHub.VISUAL_ORDER:ordered.append(hub.cards[idx])
	for i in ordered.size():
		var c:=ordered[i]
		var n:=ordered[(i+1)%ordered.size()]
		var p:=ordered[posmod(i-1,ordered.size())]
		check(c.get_node(c.focus_next)==n and c.get_node(c.focus_previous)==p,"same original Tab graph")
		graph.append({"path":str(c.get_path()),"next":str(c.focus_next),"previous":str(c.focus_previous)})
	rows.append({"viewport":[w,h],"effective":effective,"hero":rect(hub.hero),"scroll":rect(hub.scroll),"back":rect(hub.back_button),"brief":rect(hub.destination_brief) if effective else [],"graph":graph,"brief_host":rect(hub.destination_brief_host) if effective else [],"full_visible_labels":true if effective else null})
	await snap("hub-%dx%d"%[w,h])
func finish(before:String)->void:
	check(save_hash()==before,"ordinary career save bytes unchanged")
	var report:Dictionary={"checks":checks,"failures":bad,"expected_on":expect_on,"actual_native":DisplayServer.get_name()!="headless","headless_layout_only":DisplayServer.get_name()=="headless","rows":rows}
	if not capture.is_empty():
		var f:=FileAccess.open(capture.path_join("actual.json"),FileAccess.WRITE)
		if f!=null:f.store_string(JSON.stringify(report,"\t")+"\n")
	print("MENU DESTINATION BRIEF ACTUAL ",JSON.stringify(report))
	quit(int(bad>0))
func preference(settings:Node,before:String,policy:Dictionary)->void:
	var known:=pref_phase in ["fresh","on","negative","disable","off"]
	var saved:=pref_phase in ["on","negative","disable"]
	var runtime:=pref_phase in ["on","disable"]
	check(known and policy.available and not policy.default_on and policy.saved==saved and policy.runtime_effective==runtime,"actual persisted restart phase")
	if bad>0:finish(before);return
	if pref_phase in ["on","off"]:
		check(not policy.pending_restart,"actual next startup applies saved choice")
		finish(before);return
	var unrelated:Dictionary=settings.values.duplicate(true)
	if change_scene_to_file("res://scenes/tire_lab.tscn")!=OK:finish(before);return
	await scene_changed;await frames(6)
	await key(KEY_F12)
	check(settings.panel.visible and paused,"actual original Settings")
	await click(settings.experimental_button)
	check(settings.experimental_visible,"actual original Experimental controls")
	var c:CheckButton=settings.experimental_controls[String(FEATURE)]
	settings.experimental_scroll.ensure_control_visible(c);await frames(6)
	check(settings.experimental_scroll.get_global_rect().encloses(c.get_global_rect()),"actual checkbox fully visible")
	if pref_phase=="negative":
		check(c.disabled and policy.cli_locked,"actual explicit negative locks original checkbox")
		await click(c)
		check(settings.experimental_values[String(FEATURE)] and not ExperimentalFeatures.runtime_requested(FEATURE),"actual saved ON retained despite explicit negative")
	else:
		check(not c.disabled,"actual checkbox available")
		await click(c)
		var changed:Dictionary=ExperimentalFeatures.status(FEATURE,settings.experimental_values)
		check(changed.saved==(pref_phase=="fresh") and changed.runtime_effective==runtime and changed.pending_restart,"saved choice changes, active session remains latched")
		var cfg:=ConfigFile.new()
		check(cfg.load("user://tirechaos-settings.cfg")==OK and bool(cfg.get_value("experimental",String(FEATURE),not changed.saved))==changed.saved,"actual ConfigFile persisted exact choice")
	check(settings.values==unrelated,"unrelated preferences unchanged")
	finish(before)
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if "--execute-menu-destination-brief-qa" not in args or OS.get_environment("XDG_DATA_HOME").is_empty() or not OS.get_environment("XDG_DATA_HOME").contains("menu-brief-qa"):quit(2);return
	expect_on="--menu-destination-brief-qa-expect-on" in args
	for a in args:
		if a.begins_with("--capture-dir="):capture=a.trim_prefix("--capture-dir=")
		if a.begins_with("--menu-brief-qa-pref-phase="):pref_phase=a.trim_prefix("--menu-brief-qa-pref-phase=")
	if not capture.is_empty():
		if DisplayServer.get_name()=="headless" or DirAccess.dir_exists_absolute(capture) or DirAccess.make_dir_recursive_absolute(capture)!=OK:quit(2);return
		check(RenderingServer.get_current_rendering_method()=="forward_plus" and RenderingServer.get_current_rendering_driver_name()=="vulkan","actual native Forward+ capture renderer")
	var before:=save_hash()
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	await set_view(1600,900)
	var settings:=root.get_node("PlayerSettings")
	var policy:=ExperimentalFeatures.status(FEATURE,settings.experimental_values)
	if not pref_phase.is_empty():
		await preference(settings,before,policy);return
	check(policy.available and not policy.default_on and policy.runtime_effective==expect_on and settings.experimental_controls.has(String(FEATURE)),"actual registered saved startup/default/negative policy")
	check(not ExperimentalFeatures.requested(FEATURE,PackedStringArray(["--menu-destination-brief","--no-menu-destination-brief"]),true),"explicit negative wins")
	if change_scene_to_file("res://scenes/tire_lab.tscn")!=OK:finish(before);return
	await scene_changed;await frames(5)
	nav=root.get_node("ModeNavigation");hub=nav.hub
	var original:=current_scene
	check(hub.destination_brief_review==expect_on,"actual original Hub feature state")
	await click(nav.main_menu_button)
	check(nav.menu_open and paused and hub.visible and current_scene==original,"actual Main Menu pauses same scene")
	for size_ in [Vector2i(1600,900),Vector2i(1280,720),Vector2i(960,540),Vector2i(720,400)]:await inspect(size_.x,size_.y)
	await set_view(1280,720)
	# Genuine original Back then F8 reopens at original hero/Tab graph.
	await click(hub.back_button)
	check(not nav.menu_open and not paused and current_scene==original,"actual original Back resumes exact game")
	await key(KEY_F8);check(hub.cards[0].has_focus() and hub.visible,"actual keyboard entry original hero")
	await key(KEY_TAB);check(hub.cards[11].has_focus(),"original first Tab reaches Free Exploration")
	if expect_on:
		check(hub.destination_brief_index==11 and hub.destination_title.text.ends_with("FREE EXPLORATION") and hub.destination_detail.text==TireModeHub.BRIEF[11],"actual focused source destination description")
	await key(KEY_TAB);check(hub.cards[1].has_focus(),"original second Tab Avalanche")
	if expect_on:
		check(hub.destination_brief_index==1 and hub.destination_detail.text==TireModeHub.BRIEF[1],"actual keyboard destination briefing")
		var other:=hub.cards[4].get_global_rect().intersection(hub.scroll.get_global_rect())
		check(other.has_area(),"visible actual Creator pointer hover")
		if other.has_area():
			await move(other.get_center());await frames(12)
			check(hub.destination_brief_index==4 and hub.destination_detail.text==TireModeHub.BRIEF[4] and hub.cards[1].has_focus(),"actual hover previews without changing focus or selection")
			var art:TextureRect=hub.artwork.filter(func(e):return e.index==4)[0].rect
			check(art.texture!=null and art.offset_right>1.0 and art.offset_right<=9.001,"actual bounded crop motion of existing art")
			settings.set_value("reduce_motion",true,false);await frames(5)
			check(is_equal_approx(art.offset_right,1.) and is_equal_approx(hub.hero_art.offset_left,-13.),"actual Reduce Motion immediately restores original crop")
			await snap("hub-creator-brief-comfort")
			settings.set_value("reduce_motion",false,false);await frames(3)
	# Actual keyboard Tabs through original visible controls; no grab_focus.
	for i in 12:
		if hub.cards[2].has_focus():break
		await key(KEY_TAB)
	check(hub.cards[2].has_focus(),"actual original Tab reaches Bowling")
	if expect_on:check(hub.destination_brief_index==2 and hub.destination_detail.text==TireModeHub.BRIEF[2],"focus changes briefing after pointer hover")
	await snap("hub-bowling-brief")
	await key(KEY_ENTER)
	for i in 300:
		await process_frame
		if is_instance_valid(current_scene) and current_scene.scene_file_path=="res://scenes/tire_bowling.tscn" and not nav.pending_scene_change:break
	check(current_scene.scene_file_path=="res://scenes/tire_bowling.tscn" and not paused,"actual original destination dispatch to Bowling")
	var bowl:=current_scene
	await key(KEY_F8);await key(KEY_ESCAPE)
	check(current_scene==bowl and not paused and not hub.visible,"actual return from Hub to same mode")
	finish(before)
