extends SceneTree
# Actual next-generation menu/garage, real input and independent Control
# bounds. No profile grants or scene/target substitutions.
var g:Node3D
var hub:TireModeHub
var nav:Node
var garage:Control
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label);if not ok:failures+=1
func frames(n:=6)->void:
	for i in n:await process_frame
func key(code:Key)->void:
	for pressed in [true,false]:
		var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=pressed;root.push_input(e,true);await process_frame
func click(c:Control)->void:
	var pos:=c.get_global_rect().get_center()
	var m:=InputEventMouseMotion.new();m.position=pos;m.global_position=pos;root.push_input(m,true);await process_frame
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new();e.position=pos;e.global_position=pos;e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0;e.pressed=pressed;root.push_input(e,true);await process_frame
func full(c:Control)->bool:
	if not is_instance_valid(c) or not c.is_visible_in_tree():return false
	var rect:=c.get_global_rect()
	var visible_rect:=rect.intersection(c.get_viewport().get_visible_rect())
	var parent:=c.get_parent()
	while is_instance_valid(parent):
		if parent is Control and (parent.clip_contents or parent is ScrollContainer):visible_rect=visible_rect.intersection(parent.get_global_rect())
		parent=parent.get_parent()
	return rect.has_area() and visible_rect.grow(.5).encloses(rect)
func layout(dim:Vector2i)->void:
	root.size=dim;root.content_scale_size=dim;await frames(10)
func hub_layout(dim:Vector2i)->void:
	await layout(dim)
	var cta:Control=hub.hero_cta
	var desc:Label=hub.hero_desc
	check(full(hub.hero) and full(desc) and full(cta),"complete initial hero description and PLAY CAREER CTA at "+str(dim))
	check(desc.text.ends_with("Everest.") and desc.get_theme_font_size("font_size")>=18 and cta.get_child(0).get_theme_font_size("font_size")>=23,"readable original full description and CTA copy at "+str(dim))
	check(desc.get_combined_minimum_size().y<=desc.size.y+.5 and hub.hero.get_global_rect().grow(.5).encloses(hub.hero_inner.get_global_rect()),"measured child minimum and anchored content fit card at "+str(dim))
	print("HUB ACTUAL GEOMETRY ",dim," hero=",hub.hero.get_global_rect()," content=",hub.hero_inner.get_global_rect()," description=",desc.get_global_rect()," cta=",cta.get_global_rect())
func garage_layout(dim:Vector2i)->void:
	await layout(dim)
	garage.hero_scroll.scroll_vertical=0;await frames()
	var studio:Control=garage.hero_studio if is_instance_valid(garage.hero_studio) else garage.hero_image
	check(garage.preview_tabs.all(func(t):return full(t)),"all three actual customization tabs initially visible at "+str(dim))
	check(full(garage.stage_picker) and garage.get_global_rect().grow(.5).encloses(garage.hero_column.get_global_rect()) and not garage.catalog_scroll.get_global_rect().intersects(garage.hero_scroll.get_global_rect()),"route and separate nonoverlapping scroll panes at "+str(dim))
	check(garage.rows.size()==15 and garage.inspected==0 and g.career.selected_id=="child_bike" and garage.hero_action.disabled,"initial collection and locked authorization at "+str(dim))
	check(garage.preview_panels[garage.active_preview_tab].is_visible_in_tree() and garage.preview_panels.filter(func(p):return p.visible).size()==1,"only active tab contents at "+str(dim))
	if dim.x>=1500 and dim.y>=800:
		check(full(garage.livery_buttons[0]) and full(garage.livery_buttons[1]) and full(garage.livery_buttons[2]) and full(garage.livery_apply),"stock/custom/elite and apply affordances first-fold reachable at "+str(dim))
		check(not garage.showroom_split.vertical and studio.size.x>=330 and studio.size.y>=(330. if dim.y>=850 else 240.) and full(studio),"actual full side-by-side showroom at "+str(dim))
	print("GARAGE ACTUAL GEOMETRY ",dim," tabs=",garage.hero_tabs.get_global_rect()," inspection viewport=",garage.hero_scroll.get_global_rect()," studio=",studio.get_global_rect()," panel=",garage.detail_column.get_global_rect()," split vertical=",garage.showroom_split.vertical)
func run()->void:
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	change_scene_to_file("res://scenes/descent_next_gen.tscn");await scene_changed;await frames(10)
	g=current_scene;nav=root.get_node("ModeNavigation");hub=nav.hub
	check(g.career.read_only,"isolated actual read-only career")
	await key(KEY_F8);await frames(10)
	check(nav.menu_open and paused and hub.visible and hub.hero.has_focus(),"real F8 opens focused paused Hub")
	var dims:Array[Vector2i]=[Vector2i(1600,900),Vector2i(1280,720),Vector2i(1280,800),Vector2i(1920,810),Vector2i(960,720)]
	for dim in dims:await hub_layout(dim)
	await hub_layout(Vector2i(1600,900))
	await click(hub.hero_cta);await frames(10)
	check(not nav.menu_open and not paused and current_scene==g,"actual mouse on visible PLAY CAREER CTA resumes same career")
	await key(KEY_G);await frames(10)
	garage=g.career_panel
	check(garage.visible and garage.active_preview_tab==0,"actual G opens garage with STYLE selected")
	for dim in dims:await garage_layout(dim)
	await garage_layout(Vector2i(1600,900))
	for i in [1,2,0]:
		await click(garage.preview_tabs[i]);await frames(6)
		check(garage.active_preview_tab==i and garage.preview_panels[i].is_visible_in_tree() and garage.preview_tabs.all(func(t):return full(t)),"actual pointer switches fixed tab "+str(i))
		check(garage.hero_metric_tags.all(func(t):return t.is_visible_in_tree()==(i==2)),"metrics confined to actual SPECS tab "+str(i))
		check(g.career.selected_id=="child_bike" and not garage._can_equip("adult_bike"),"tab cannot equip locked tire "+str(i))
	await click(garage.rows[1]);await frames(6)
	check(garage.inspected==1 and g.career.selected_id=="child_bike" and garage.hero_action.disabled,"actual locked tire remains inspect-only")
	await key(KEY_ESCAPE);await frames()
	check(not garage.visible,"Escape closes garage")
	await key(KEY_G);await frames()
	check(garage.visible and garage.active_preview_tab==0 and garage.inspected==0 and garage.preview_tabs.all(func(t):return full(t)),"reopen resets to selected tire and fixed visible STYLE tabs")
	check(garage.stage_picker.selected==0 and garage.stage_picker.is_item_disabled(1),"route authorization unchanged")
	print("RESPONSIVE INITIAL UI QA ",checks-failures,"/",checks," failures=",failures)
	quit(1 if failures>0 else 0)
