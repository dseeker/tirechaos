extends ColorRect
## Premium career collection. Locked cards are inspectable, never selectable.
## The authoritative CareerRuntime still gates every equip and mountain.
const Runtime=preload("res://scripts/career_runtime.gd")
const Progress=Runtime.Progress
const Art=Runtime.Art
const Studio=preload("res://scripts/career_garage_studio.gd")
const DetailView=preload("res://scripts/garage_detail_view_review.gd")
const COPPER=Color("#efb276")
const ICE=Color("#9dd8ed")
const WHITE=Color("#f3f5f5")
const MUTED=Color("#9caab6")
const DISPLAY_FONT:Font=preload("res://assets/fonts/BebasNeue-Regular.ttf")
var game:Node3D
var detail_view_review:=false
var detail_view_active:=false
var true_scale_button:Button
var detail_view_button:Button
var detail_controller_armed:Button
var detail_controller_device:=-1
var view_mode_row:HBoxContainer
var hero_size_base:=""
var body_layout:HBoxContainer
var collection_column:VBoxContainer
var hero_scroll:ScrollContainer
var hero_content:VBoxContainer
var hero_column:VBoxContainer
var hero_header:VBoxContainer
var hero_tabs:HBoxContainer
var showroom_split:BoxContainer
var showroom_panel:PanelContainer
var detail_column:VBoxContainer
var layout_pending:=false
var native_safe_margin:MarginContainer
var _native_safe_area_pilot:=false
var _native_safe_layout_pending:=false
var _native_short_planned_extent:=Vector2.ZERO
const NativeSafePolicy=preload("res://scripts/native_touch_safe_area_policy.gd")
const NativeSafeOwner=preload("res://scripts/native_touch_safe_area_owner_review.gd")
var card_insets:Array[MarginContainer]=[]
var card_height_floor:=270.0
var preview_tabs:Array[Button]=[]
var preview_panels:Array[VBoxContainer]=[]
var active_preview_tab:=0
var tier_labels:Array[Label]=[]
var image_notes:Array[HBoxContainer]=[]
var color_chips:Array[Array]=[]
var footer_controls:BoxContainer
var touch_short_layout_requested:=false
var touch_short_layout_active:=false
var short_margin:MarginContainer
var short_contents:VBoxContainer
var short_breadcrumb:Label
var short_title:Label
var short_collection_title:Label
var short_collection_hint:Label
var short_footer_caption:Label
var short_load_button:Button
var short_back_button:Button
var short_mode_flags=Control.SIZE_FILL
var short_mode_overrun=TextServer.OVERRUN_NO_TRIMMING
var short_stage_overrun=TextServer.OVERRUN_NO_TRIMMING
var tire_grid:GridContainer
var stage_picker:OptionButton
var mode_picker:OptionButton
var overview:Label
var mode_note:Label
var rows:Array[Button]=[]
var thumbnails:Array[TextureRect]=[]
var representative_labels:Array[Label]=[]
var livery_buttons:Array[Button]=[]
var livery_title:Label
var livery_gate:Label
var livery_apply:Button
var preview_design:=0
var preview_tire_id:=""
var fitting_buttons:Array[Button]=[]
var fitting_title:Label
var fitting_gate:Label
var fitting_apply:Button
var fitting_preview:=0
var hero_metric_tags:Array[Label]=[]
var statuses:Array[Label]=[]
var hero_studio:SubViewportContainer
var hero_image:TextureRect
var hero_name:Label
var hero_rank:Label
var hero_gate:Label
var hero_size:Label
var hero_action:Button
var hero_gauges:Array[ProgressBar]=[]
var hero_numbers:Array[Label]=[]
var inspected:=-1
var catalog_scroll:ScrollContainer
var _gauge_tween:Tween
var _last_selected:=""
func label(s:String,size:int,c:Color)->Label:
	var l:=Label.new()
	l.text=s
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",c)
	return l
func display_label(s:String,size:int,c:Color)->Label:
	var l:=label(s,size,c);l.add_theme_font_override("font",DISPLAY_FONT);return l
func tier_for(i:int)->Dictionary:
	if i<4:return {"name":"LIGHT CLASS","color":Color("#92cee0")}
	if i<7:return {"name":"ROAD CLASS","color":Color("#8fd2a1")}
	if i<12:return {"name":"HEAVY CLASS","color":Color("#edb372")}
	return {"name":"LEGENDARY","color":Color("#c9a9ed")}
func style(bg:Color,border:=Color.TRANSPARENT,thick:=0,radius:=9)->StyleBoxFlat:
	var box:=StyleBoxFlat.new()
	box.bg_color=bg
	box.border_color=border
	box.set_border_width_all(thick)
	box.set_corner_radius_all(radius)
	box.content_margin_left=12
	box.content_margin_right=12
	box.content_margin_top=8
	box.content_margin_bottom=8
	return box
func button_skin(b:Button,primary:=false)->void:
	b.add_theme_stylebox_override("normal",style(Color("#b98054") if primary else Color("#22313c"),Color("#c99161") if primary else Color("#3d515f"),1,7))
	b.add_theme_stylebox_override("hover",style(Color("#dba572") if primary else Color("#354754"),COPPER,2,7))
	b.add_theme_stylebox_override("pressed",style(Color("#40535f"),ICE,2,7))
	b.add_theme_stylebox_override("focus",style(Color.TRANSPARENT,ICE,2,7))
	b.add_theme_stylebox_override("disabled",style(Color("#1a242d"),Color("#33434e"),1,7))
	b.add_theme_font_size_override("font_size",18)
	b.custom_minimum_size.y=42
	if primary:
		b.add_theme_color_override("font_color",Color("#111820"))
		b.add_theme_color_override("font_hover_color",Color("#111820"))
func texture(id:String,design_id:int=0)->Texture2D:
	var path:=Runtime.livery_thumbnail(id,design_id)
	if path.is_empty() or not ResourceLoader.exists(path):path="res://assets/career_tires/garage/"+id+".png"
	return load(path) if ResourceLoader.exists(path) else null
func has_design_thumbnail(id:String,design_id:int)->bool:
	var path:=Runtime.livery_thumbnail(id,design_id)
	return not path.is_empty() and ResourceLoader.exists(path)
func accent_for(id:String,design_id:int)->Color:
	var info:=Runtime.livery_preset(id,design_id)
	var c:Color=info.get("accent",Color("#a6afb7"));return c
func _ready()->void:
	detail_view_review=DetailView.enabled()
	touch_short_layout_requested=native_short_review_requested(OS.get_cmdline_user_args(),ExperimentalFeatures.runtime_requested(&"touch_first_controls"))
	color=Color("#101820")
	mouse_filter=Control.MOUSE_FILTER_STOP
	var margin:=MarginContainer.new()
	native_safe_margin=margin
	short_margin=margin
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["top","bottom","left","right"]:margin.add_theme_constant_override("margin_"+edge,30)
	add_child(margin)
	var contents:=VBoxContainer.new()
	short_contents=contents
	contents.add_theme_constant_override("separation",10)
	margin.add_child(contents)
	var top:=HBoxContainer.new()
	contents.add_child(top)
	var heading:=VBoxContainer.new()
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL;heading.size_flags_stretch_ratio=1.1
	top.add_child(heading)
	var breadcrumb:=label("TIRE CHAOS    /    CAREER COLLECTION",15,COPPER)
	breadcrumb.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	heading.add_child(breadcrumb)
	short_breadcrumb=breadcrumb
	heading.add_child(display_label("THE GARAGE",49,WHITE))
	short_title=heading.get_child(heading.get_child_count()-1) as Label
	overview=label("",19,ICE)
	overview.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	overview.size_flags_horizontal=Control.SIZE_EXPAND_FILL;overview.size_flags_stretch_ratio=.9
	overview.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	overview.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	top.add_child(overview)
	var back:=Button.new()
	short_back_button=back
	back.text=TouchCopyReview.label("RETURN  [Esc]","RETURN")
	button_skin(back)
	back.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	back.pressed.connect(close_panel)
	top.add_child(back)
	var stripe:=ColorRect.new()
	stripe.color=Color("#ae784e")
	stripe.custom_minimum_size.y=2
	contents.add_child(stripe)
	body_layout=HBoxContainer.new()
	body_layout.size_flags_vertical=Control.SIZE_EXPAND_FILL
	body_layout.add_theme_constant_override("separation",20)
	contents.add_child(body_layout)
	collection_column=VBoxContainer.new()
	var collection:=collection_column
	collection.size_flags_horizontal=Control.SIZE_EXPAND_FILL;collection.size_flags_stretch_ratio=.88
	body_layout.add_child(collection)
	collection.add_child(display_label("01   /   TIRE COLLECTION",23,ICE))
	short_collection_title=collection.get_child(collection.get_child_count()-1) as Label
	collection.add_child(label("Select an earned tire or inspect any locked class.",13,MUTED))
	short_collection_hint=collection.get_child(collection.get_child_count()-1) as Label
	catalog_scroll=ScrollContainer.new()
	catalog_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	catalog_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	catalog_scroll.follow_focus=true
	collection.add_child(catalog_scroll)
	tire_grid=GridContainer.new()
	tire_grid.columns=2
	tire_grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tire_grid.add_theme_constant_override("h_separation",10)
	tire_grid.add_theme_constant_override("v_separation",10)
	catalog_scroll.add_child(tire_grid)
	for i in Progress.TIRE_IDS.size():
		var spec:=Art.lookup(Progress.TIRE_IDS[i])
		var b:=Button.new()
		b.custom_minimum_size=Vector2(250,278)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.tooltip_text=spec.name
		button_skin(b)
		b.custom_minimum_size=Vector2(250,278)
		b.clip_contents=true
		b.pressed.connect(func():_inspect(i,true))
		tire_grid.add_child(b)
		rows.append(b)
		var inset:=MarginContainer.new()
		card_insets.append(inset)
		inset.mouse_filter=Control.MOUSE_FILTER_IGNORE
		b.add_child(inset)
		inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for edge in ["top","bottom","left","right"]:inset.add_theme_constant_override("margin_"+edge,9)
		var card:=VBoxContainer.new()
		card.mouse_filter=Control.MOUSE_FILTER_IGNORE
		card.add_theme_constant_override("separation",0)
		inset.add_child(card)
		var rank_line:=HBoxContainer.new();card.add_child(rank_line)
		var status:=label("",12,ICE);status.size_flags_horizontal=Control.SIZE_EXPAND_FILL;rank_line.add_child(status);statuses.append(status)
		var tier:=tier_for(i);var tier_label:=display_label(str(tier.name),15,tier.color);rank_line.add_child(tier_label);tier_labels.append(tier_label)
		var pic:=TextureRect.new()
		pic.mouse_filter=Control.MOUSE_FILTER_IGNORE
		pic.texture=texture(Progress.TIRE_IDS[i],1)
		pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.size_flags_vertical=Control.SIZE_EXPAND_FILL;pic.custom_minimum_size.y=175
		card.add_child(pic)
		thumbnails.append(pic)
		var art_note:=HBoxContainer.new();art_note.mouse_filter=Control.MOUSE_FILTER_IGNORE;card.add_child(art_note);image_notes.append(art_note)
		var palette:=Runtime.livery_preset(Progress.TIRE_IDS[i],1);var chips:Array[ColorRect]=[]
		for role in ["primary","secondary"]:
			var swatch:=ColorRect.new();swatch.color=palette.get(role,palette.get("accent",MUTED));swatch.custom_minimum_size=Vector2(13,12);swatch.size_flags_vertical=Control.SIZE_SHRINK_CENTER;swatch.mouse_filter=Control.MOUSE_FILTER_IGNORE;art_note.add_child(swatch);chips.append(swatch)
		color_chips.append(chips)
		var representative:=label("CUSTOM PREVIEW",11,accent_for(Progress.TIRE_IDS[i],1));representative.size_flags_horizontal=Control.SIZE_EXPAND_FILL;representative.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		art_note.add_child(representative);representative_labels.append(representative)
		var title:=display_label(spec.name.to_upper(),24,WHITE);title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;card.add_child(title)
		card.add_child(label("%s  ·  %.2f kg"%[spec.size,float(spec.mass)],13,MUTED))
		inset.minimum_size_changed.connect(_schedule_measured_layout)
	# Identity and customization tabs are fixed at the top of the right
	# column, outside its independently scrolling studio/customization body.
	hero_column=VBoxContainer.new()
	hero_column.name="GarageInspectionColumn"
	hero_column.size_flags_horizontal=Control.SIZE_EXPAND_FILL;hero_column.size_flags_stretch_ratio=1.12
	hero_column.add_theme_constant_override("separation",7)
	body_layout.add_child(hero_column)
	hero_header=VBoxContainer.new();hero_header.add_theme_constant_override("separation",1)
	hero_column.add_child(hero_header)
	var title_row:=HBoxContainer.new();title_row.add_theme_constant_override("separation",10);hero_header.add_child(title_row)
	hero_name=display_label("",42,WHITE);hero_name.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;hero_name.size_flags_horizontal=Control.SIZE_EXPAND_FILL;title_row.add_child(hero_name)
	hero_rank=display_label("",20,COPPER);hero_rank.size_flags_vertical=Control.SIZE_SHRINK_CENTER;title_row.add_child(hero_rank)
	hero_size=label("",15,MUTED);hero_size.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;hero_header.add_child(hero_size)
	if detail_view_review:
		view_mode_row=HBoxContainer.new();view_mode_row.name="GarageInspectionViewModes";view_mode_row.add_theme_constant_override("separation",6);hero_header.add_child(view_mode_row)
		true_scale_button=Button.new();true_scale_button.text="TRUE SCALE";button_skin(true_scale_button);true_scale_button.custom_minimum_size.y=34;true_scale_button.add_theme_font_size_override("font_size",15);true_scale_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;true_scale_button.tooltip_text="True scale: fixed human eye and lens, compare actual tire sizes";true_scale_button.pressed.connect(func():_set_detail_view(false));view_mode_row.add_child(true_scale_button)
		detail_view_button=Button.new();detail_view_button.text="DETAIL VIEW";button_skin(detail_view_button);detail_view_button.custom_minimum_size.y=34;detail_view_button.add_theme_font_size_override("font_size",15);detail_view_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;detail_view_button.tooltip_text="Explicit close-up for current tire only; scale not comparable";detail_view_button.pressed.connect(func():_set_detail_view(true));view_mode_row.add_child(detail_view_button)
		# The central top-modal adapter is the sole Joy-A authority when live.
		# Retain the independent Detail-only adapter when it is off or absent.
		var nav:=get_node_or_null("/root/ModeNavigation")
		if not is_instance_valid(nav) or not is_instance_valid(nav.controller_menu):
			for control in [true_scale_button,detail_view_button]:
				control.gui_input.connect(_detail_controller_input.bind(control))
				control.focus_exited.connect(_cancel_detail_controller.bind(control))
	hero_tabs=HBoxContainer.new();hero_tabs.name="GarageCustomizationTabs";hero_tabs.add_theme_constant_override("separation",6);hero_column.add_child(hero_tabs)
	for idx in 3:
		var tab:=Button.new();tab.text=["01  STYLE","02  FITTING","03  SPECS"][idx];button_skin(tab);tab.add_theme_font_override("font",DISPLAY_FONT);tab.add_theme_font_size_override("font_size",22);tab.size_flags_horizontal=Control.SIZE_EXPAND_FILL;tab.pressed.connect(func():_select_preview_tab(idx));hero_tabs.add_child(tab);preview_tabs.append(tab)
		var panel:=VBoxContainer.new();panel.add_theme_constant_override("separation",6);preview_panels.append(panel)
	hero_scroll=ScrollContainer.new()
	hero_scroll.name="GarageInspectionScroll"
	hero_scroll.custom_minimum_size.x=520;hero_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	hero_scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL;hero_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	hero_scroll.follow_focus=true;hero_column.add_child(hero_scroll)
	hero_content=VBoxContainer.new();var hero:=hero_content
	hero.size_flags_horizontal=Control.SIZE_EXPAND_FILL;hero.size_flags_vertical=Control.SIZE_EXPAND_FILL
	hero.add_theme_constant_override("separation",7)
	hero_scroll.add_child(hero)
	showroom_split=BoxContainer.new();showroom_split.name="GarageStudioDetailSplit";showroom_split.vertical=true
	showroom_split.add_theme_constant_override("separation",12)
	showroom_split.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	hero.add_child(showroom_split)
	showroom_panel=PanelContainer.new();showroom_panel.name="GarageShowroomBackdrop"
	showroom_panel.add_theme_stylebox_override("panel",style(Color("#243541"),Color("#425968"),1,8))
	showroom_panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL;showroom_panel.size_flags_stretch_ratio=1.1
	showroom_panel.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	showroom_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	showroom_split.add_child(showroom_panel)
	if DisplayServer.get_name()=="headless":
		hero_image=TextureRect.new()
		hero_image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		hero_image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hero_image.custom_minimum_size=Vector2(330,350)
		hero_image.size_flags_vertical=Control.SIZE_EXPAND_FILL
		showroom_panel.add_child(hero_image)
	else:
		hero_studio=Studio.new()
		if detail_view_review:hero_studio.detail_view_changed.connect(_studio_detail_changed)
		hero_studio.size_flags_vertical=Control.SIZE_EXPAND_FILL
		showroom_panel.add_child(hero_studio)
	detail_column=VBoxContainer.new();detail_column.name="GarageActiveCustomization"
	detail_column.size_flags_horizontal=Control.SIZE_EXPAND_FILL;detail_column.size_flags_stretch_ratio=.9
	detail_column.add_theme_constant_override("separation",8)
	showroom_split.add_child(detail_column)
	for panel in preview_panels:detail_column.add_child(panel)
	hero_scroll.resized.connect(_schedule_measured_layout)
	detail_column.minimum_size_changed.connect(_schedule_measured_layout)
	var style_panel:VBoxContainer=preview_panels[0]
	var fitting_panel:VBoxContainer=preview_panels[1]
	var stats_panel:VBoxContainer=preview_panels[2]
	var livery_header:=HBoxContainer.new();style_panel.add_child(livery_header)
	var livery_label:=label("LIVERY  /  COSMETIC ONLY",15,COPPER);livery_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;livery_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;livery_header.add_child(livery_label)
	livery_title=label("STOCK",15,ICE);livery_title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;livery_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;livery_title.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;livery_header.add_child(livery_title)
	var livery_row:=HBoxContainer.new();livery_row.add_theme_constant_override("separation",6);style_panel.add_child(livery_row)
	for design in [0,1,2]:
		var pick:=Button.new();pick.text=["STOCK","CUSTOM","ELITE"][design];button_skin(pick);pick.add_theme_font_size_override("font_size",16);pick.custom_minimum_size.y=38;pick.size_flags_horizontal=Control.SIZE_EXPAND_FILL;pick.pressed.connect(func():_preview_livery(design));livery_row.add_child(pick);livery_buttons.append(pick)
	livery_gate=label("",15,MUTED);livery_gate.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;livery_gate.custom_minimum_size.y=30;style_panel.add_child(livery_gate)
	livery_apply=Button.new();button_skin(livery_apply,true);livery_apply.custom_minimum_size.y=32;livery_apply.add_theme_font_size_override("font_size",15);livery_apply.pressed.connect(_apply_livery);style_panel.add_child(livery_apply)
	var fit_header:=HBoxContainer.new();fitting_panel.add_child(fit_header)
	var fit_label:=label("FITTING  /  RECORDLESS PRACTICE",15,COPPER);fit_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;fit_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;fit_header.add_child(fit_label)
	fitting_title=label("STOCK",15,ICE);fitting_title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;fitting_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;fitting_title.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;fit_header.add_child(fitting_title)
	var fit_row:=HBoxContainer.new();fit_row.add_theme_constant_override("separation",6);fitting_panel.add_child(fit_row)
	for level in [0,1,2]:
		var pick:=Button.new();pick.text=["STOCK","FITTING 01","FITTING 02"][level];button_skin(pick);pick.add_theme_font_size_override("font_size",16);pick.custom_minimum_size.y=38;pick.size_flags_horizontal=Control.SIZE_EXPAND_FILL;pick.pressed.connect(func():_preview_fitting(level));fit_row.add_child(pick);fitting_buttons.append(pick)
	fitting_gate=label("",15,MUTED);fitting_gate.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;fitting_gate.custom_minimum_size.y=42;fitting_panel.add_child(fitting_gate)
	fitting_apply=Button.new();button_skin(fitting_apply,true);fitting_apply.custom_minimum_size.y=32;fitting_apply.add_theme_font_size_override("font_size",15);fitting_apply.pressed.connect(_apply_fitting);fitting_panel.add_child(fitting_apply)
	for metric in ["MASS  /  LOG SCALE","DIAMETER","GRIP  /  GAME COMPOUND"]:
		var line:=HBoxContainer.new()
		var tag:=label(metric,13,MUTED)
		tag.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		line.add_child(tag);hero_metric_tags.append(tag)
		var number:=label("",16,WHITE)
		line.add_child(number)
		hero_numbers.append(number)
		stats_panel.add_child(line)
		var gauge:=ProgressBar.new()
		gauge.max_value=1
		gauge.show_percentage=false
		gauge.custom_minimum_size.y=7
		gauge.add_theme_stylebox_override("background",style(Color("#293743"),Color.TRANSPARENT,0,3))
		gauge.add_theme_stylebox_override("fill",style(COPPER if metric.begins_with("MASS") else ICE,Color.TRANSPARENT,0,3))
		stats_panel.add_child(gauge)
		hero_gauges.append(gauge)
	_select_preview_tab(0)
	hero_gate=label("",15,MUTED)
	hero_gate.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	hero_gate.custom_minimum_size.y=28
	detail_column.add_child(hero_gate)
	hero_action=Button.new()
	button_skin(hero_action,true)
	hero_action.pressed.connect(func():_inspect(inspected,true))
	detail_column.add_child(hero_action)
	var line:=HSeparator.new()
	contents.add_child(line)
	footer_controls=BoxContainer.new();footer_controls.vertical=false
	var controls:=footer_controls
	controls.add_theme_constant_override("separation",12)
	contents.add_child(controls)
	controls.add_child(display_label("NEXT DESCENT",22,COPPER))
	short_footer_caption=controls.get_child(controls.get_child_count()-1) as Label
	mode_picker=OptionButton.new()
	mode_picker.fit_to_longest_item=false
	for n in Runtime.MODES.slice(0,3):mode_picker.add_item(n)
	button_skin(mode_picker)
	mode_picker.item_selected.connect(func(_i:int):
		var recommended:int=game.career.progress.recommended_stage(mode_picker.selected)
		if recommended>=0:stage_picker.select(recommended)
		_refresh_stages();_refresh_fitting();_refresh_route_context())
	controls.add_child(mode_picker)
	short_mode_flags=mode_picker.size_flags_horizontal
	short_mode_overrun=mode_picker.text_overrun_behavior
	stage_picker=OptionButton.new()
	stage_picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	stage_picker.fit_to_longest_item=false
	for n in Progress.STAGE_NAMES:stage_picker.add_item(n)
	stage_picker.item_selected.connect(func(_i:int):_refresh_fitting();_refresh_route_context())
	button_skin(stage_picker)
	controls.add_child(stage_picker)
	short_stage_overrun=stage_picker.text_overrun_behavior
	var load_button:=Button.new()
	short_load_button=load_button
	load_button.text="LOAD MOUNTAIN  →"
	button_skin(load_button,true)
	load_button.pressed.connect(func():
		if game._career_set_stage(stage_picker.selected,mode_picker.selected):close_panel())
	controls.add_child(load_button)
	mode_note=label("",14,MUTED)
	mode_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	contents.add_child(mode_note)
	if detail_view_review:
		true_scale_button.focus_neighbor_right=detail_view_button.get_path();detail_view_button.focus_neighbor_left=true_scale_button.get_path()
		true_scale_button.focus_neighbor_bottom=preview_tabs[0].get_path();detail_view_button.focus_neighbor_bottom=preview_tabs[1].get_path()
		preview_tabs[0].focus_neighbor_top=true_scale_button.get_path();preview_tabs[1].focus_neighbor_top=detail_view_button.get_path()
		visibility_changed.connect(_detail_visibility_changed)
	resized.connect(_responsive_layout)
	if touch_short_layout_requested:get_viewport().size_changed.connect(_responsive_layout)
	_responsive_layout();hide()
	_prepare_hidden_native_short_layout()
func _select_preview_tab(index:int)->void:
	if index<0 or index>=preview_panels.size():return
	var changed:=active_preview_tab!=index
	active_preview_tab=index
	for i in preview_panels.size():
		preview_panels[i].visible=i==index
		preview_tabs[i].add_theme_stylebox_override("normal",style(Color("#40505b") if i==index else Color("#202b35"),COPPER if i==index else Color("#3d515f"),2 if i==index else 1,7))
	if changed and is_instance_valid(hero_scroll):hero_scroll.scroll_vertical=0
	_schedule_measured_layout()
static func native_short_review_requested(args:PackedStringArray,touch_active:bool)->bool:
	return touch_active and "--native-garage-short-layout-review" in args and "--no-native-garage-short-layout-review" not in args and "--no-garage-touch-short-layout" not in args

static func short_layout_for(extent:Vector2,requested:bool)->bool:
	return requested and extent.is_finite() and extent.x>0.0 and extent.y>0.0 and extent.x<1000.0 and extent.y<560.0

func _responsive_layout()->void:
	if not is_instance_valid(tire_grid) or not is_instance_valid(hero_scroll):return
	# While the real native owner is active, only its prepared/settled safe
	# extent may alter compact layout; root resize cannot steal authority.
	if _native_safe_area_pilot and touch_short_layout_requested:
		_schedule_native_safe_layout()
		return
	var layout_size:=native_safe_margin.size if _native_safe_area_pilot and is_instance_valid(native_safe_margin) else size
	if _native_safe_area_pilot and (layout_size.x<=10.0 or layout_size.y<=10.0):return
	_responsive_layout_for(layout_size,get_viewport().get_visible_rect().size)

func _responsive_layout_for(layout_size:Vector2,compact_extent:Vector2)->void:
	if not is_instance_valid(tire_grid) or not is_instance_valid(hero_scroll):return
	var w:=layout_size.x if layout_size.x>10. else 1600.;var h:=layout_size.y if layout_size.y>10. else 900.
	_apply_short_touch_layout(short_layout_for(compact_extent,touch_short_layout_requested))
	overview.add_theme_font_size_override("font_size",15 if touch_short_layout_active else (19 if w>=1200. else 17))
	var columns:=3 if w>=1860. else (2 if w>=980. else 1)
	tire_grid.columns=columns
	hero_scroll.custom_minimum_size.x=clampf(w*.34,350.,540.)
	hero_column.custom_minimum_size.x=hero_scroll.custom_minimum_size.x
	var available:=maxf(190.,w-(24. if touch_short_layout_active else 60.)-(10. if touch_short_layout_active else 20.)-hero_scroll.custom_minimum_size.x)
	var card_width:=clampf((available-10.*float(columns-1)-18.)/float(columns),175.,292.)
	card_height_floor=270. if h>=760. else 232.
	for i in rows.size():
		rows[i].custom_minimum_size=Vector2(card_width,card_height_floor)
		thumbnails[i].custom_minimum_size.y=170. if h>=760. else 136.
		rows[i].focus_neighbor_left=rows[i-1].get_path() if i%columns>0 else NodePath()
		rows[i].focus_neighbor_right=rows[i+1].get_path() if i%columns<columns-1 and i+1<rows.size() else preview_tabs[0].get_path()
		rows[i].focus_neighbor_top=rows[i-columns].get_path() if i>=columns else NodePath()
		rows[i].focus_neighbor_bottom=rows[i+columns].get_path() if i+columns<rows.size() else NodePath()
	# Actual available scroll height is measured after header/tab layout.
	# Maintain the generous standard studio but avoid cropped pedestal on
	# short wide canvases; narrow stacks keep the full scrollable studio.
	if not is_instance_valid(showroom_split):return
	if footer_controls:footer_controls.vertical=w<900. and not touch_short_layout_active
	for tab in preview_tabs:
		if inspected>=0 and inspected<rows.size():tab.focus_neighbor_left=rows[inspected].get_path()
	_schedule_measured_layout()

func _apply_short_touch_layout(active:bool)->void:
	if touch_short_layout_active==active:return
	touch_short_layout_active=active
	# Layout and ornamental typography only. The original picker/load/
	# Return nodes and their callbacks never move, duplicate or change.
	for edge in ["top","bottom","left","right"]:
		var compact_margin:=8 if edge in ["top","bottom"] else 12
		short_margin.add_theme_constant_override("margin_"+edge,compact_margin if active else 30)
	short_contents.add_theme_constant_override("separation",2 if active else 10)
	body_layout.add_theme_constant_override("separation",10 if active else 20)
	hero_column.add_theme_constant_override("separation",3 if active else 7)
	hero_header.add_theme_constant_override("separation",0 if active else 1)
	footer_controls.add_theme_constant_override("separation",8 if active else 12)
	short_breadcrumb.visible=not active
	short_collection_hint.visible=not active
	short_footer_caption.visible=not active
	short_title.add_theme_font_size_override("font_size",34 if active else 49)
	short_collection_title.add_theme_font_size_override("font_size",18 if active else 23)
	hero_name.add_theme_font_size_override("font_size",26 if active else 42)
	hero_rank.add_theme_font_size_override("font_size",16 if active else 20)
	hero_size.add_theme_font_size_override("font_size",13 if active else 15)
	mode_note.add_theme_font_size_override("font_size",13 if active else 14)
	for tab in preview_tabs:tab.add_theme_font_size_override("font_size",18 if active else 22)
	for button in [short_back_button,short_load_button,mode_picker,stage_picker]:
		button.add_theme_font_size_override("font_size",16 if active else 18)
	mode_picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL if active else short_mode_flags
	mode_picker.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS if active else short_mode_overrun
	stage_picker.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS if active else short_stage_overrun

# The card's anchored MarginContainer does not size its Button ancestor.
# Measure actual typography/art minimums; never hide the tire name/spec.
# The wide detail panel also measures its real controls before choosing
# a side-by-side studio. Narrow canvases keep tabs fixed and scroll.
func _schedule_measured_layout()->void:
	if layout_pending or not is_inside_tree() or not is_instance_valid(showroom_split):return
	layout_pending=true
	call_deferred("_measure_inspection")
func _measure_inspection()->void:
	layout_pending=false
	if not is_inside_tree() or not is_instance_valid(showroom_split):return
	for i in rows.size():
		var h:=maxf(card_height_floor,ceilf(card_insets[i].get_combined_minimum_size().y+2.))
		if absf(rows[i].custom_minimum_size.y-h)>.5:rows[i].custom_minimum_size.y=h
	var needed:=showroom_panel.get_combined_minimum_size().x+detail_column.get_combined_minimum_size().x+float(showroom_split.get_theme_constant("separation"))+18.
	var side_by_side:=hero_scroll.size.x>=maxf(690.,needed)
	if showroom_split.vertical==side_by_side:showroom_split.vertical=not side_by_side
	var studio_index:=0 if side_by_side else 1
	if showroom_panel.get_index()!=studio_index:showroom_split.move_child(showroom_panel,studio_index)
	var preferred:=clampf(size.y*.375,330.,390.)
	var style_box:StyleBox=showroom_panel.get_theme_stylebox("panel")
	var padding:=style_box.get_margin(SIDE_TOP)+style_box.get_margin(SIDE_BOTTOM)
	var wanted:=minf(preferred,maxf(210.,hero_scroll.size.y-padding-2.)) if side_by_side else preferred
	if hero_studio and absf(hero_studio.custom_minimum_size.y-wanted)>.5:hero_studio.custom_minimum_size.y=wanted
	if detail_view_review and detail_view_active and hero_studio and not hero_studio.detail_view_active:
		detail_view_active=false;_refresh_detail_indicator()
	if hero_image and absf(hero_image.custom_minimum_size.y-wanted)>.5:hero_image.custom_minimum_size.y=wanted

func _studio_detail_changed(enabled:bool)->void:
	detail_view_active=enabled;_refresh_detail_indicator()
func _detail_visibility_changed()->void:
	if not is_visible_in_tree():_clear_detail_controller();_set_detail_view(false)
func _clear_detail_controller()->void:
	detail_controller_armed=null;detail_controller_device=-1
func _notification(what:int)->void:
	if what in [NOTIFICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:_clear_detail_controller()
func _cancel_detail_controller(control:Button)->void:
	if detail_controller_armed==control:_clear_detail_controller()
func _detail_controller_input(event:InputEvent,control:Button)->void:
	# Godot's project built-in ui_accept maps keyboard only. Scope A to these
	# two visible, focused inspection controls; never remap gameplay/menu input.
	if not event is InputEventJoypadButton or event.button_index!=JOY_BUTTON_A:return
	if not is_visible_in_tree() or not control.is_visible_in_tree() or not control.has_focus() or control.disabled:return
	control.accept_event()
	if event.pressed:
		detail_controller_armed=control;detail_controller_device=event.device
	elif detail_controller_armed==control and detail_controller_device==event.device:
		_clear_detail_controller()
		_set_detail_view(control==detail_view_button)
	else:_clear_detail_controller()
func _set_detail_view(enabled:bool)->void:
	if not detail_view_review:return
	if enabled and inspected<0:return
	if hero_studio and not hero_studio.set_detail_view(enabled):enabled=false
	detail_view_active=enabled
	_refresh_detail_indicator()
func _refresh_detail_indicator()->void:
	if not detail_view_review or not is_instance_valid(hero_size):return
	hero_size.text=hero_size_base+("  •  DETAIL VIEW / NOT SCALE COMPARABLE" if detail_view_active else "  •  TRUE SCALE / FIXED EYE")
	if is_instance_valid(true_scale_button):
		true_scale_button.add_theme_stylebox_override("normal",style(Color("#40505b") if not detail_view_active else Color("#202b35"),COPPER if not detail_view_active else Color("#3d515f"),2 if not detail_view_active else 1,7))
		detail_view_button.add_theme_stylebox_override("normal",style(Color("#40505b") if detail_view_active else Color("#202b35"),COPPER if detail_view_active else Color("#3d515f"),2 if detail_view_active else 1,7))
func _prepare_hidden_native_short_layout()->void:
	# No actual input on this hidden modal and no registered offset owner.
	# Choose compact from the prospective physical safe extent before show.
	if not touch_short_layout_requested or visible or _native_safe_area_pilot or not OS.has_feature("ios") or DisplayServer.get_name()=="headless":return
	var nav:Variant=get_node_or_null("/root/ModeNavigation")
	if not is_instance_valid(nav) or not nav.native_safe_review_requested():return
	var policy:=NativeSafePolicy.for_ios_window(get_tree().root)
	var extent:Vector2=policy.logical_safe_inward.size if bool(policy.safe_valid) else policy.logical_visible.size
	if not extent.is_finite() or extent.x<=0.0 or extent.y<=0.0:return
	_responsive_layout_for(extent,extent)
	# Restore the *original* full-rect anchor baseline while still hidden;
	# never write safe offsets or change an already registered owner.
	native_safe_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func native_short_prepare_before_fit(policy:Dictionary,next:Dictionary)->bool:
	# Called only by the actual registered Garage owner after its existing
	# native cancellation. No other Control or offset is mutated here.
	if not _native_safe_area_pilot or not touch_short_layout_requested or not OS.has_feature("ios") or DisplayServer.get_name()=="headless" or not bool(policy.get("actual_ios_api_queried",false)):return false
	var nav:Variant=get_node_or_null("/root/ModeNavigation")
	if not is_instance_valid(nav) or not nav.native_safe_surface_current("garage",native_safe_margin,self,get_tree().current_scene):return false
	var extent:=NativeSafeOwner.prospective_extent(policy,next.offsets)
	if not extent.is_finite() or extent.x<=0.0 or extent.y<=0.0:return false
	_native_short_planned_extent=extent
	# Smaller layout must be selected BEFORE the owner's fit/minimum gate.
	# Restoring stock wide minima waits until new actual offsets are applied.
	if short_layout_for(extent,true):_responsive_layout_for(extent,extent)
	_schedule_native_safe_layout()
	return true

func set_native_safe_area_pilot(active:bool)->void:
	if active and not OS.has_feature("ios"):return
	if not is_instance_valid(native_safe_margin) or _native_safe_area_pilot==active:return
	_native_safe_area_pilot=active
	_native_short_planned_extent=Vector2.ZERO
	if active:
		if not native_safe_margin.resized.is_connected(_schedule_native_safe_layout):native_safe_margin.resized.connect(_schedule_native_safe_layout)
	else:
		if native_safe_margin.resized.is_connected(_schedule_native_safe_layout):native_safe_margin.resized.disconnect(_schedule_native_safe_layout)
	_responsive_layout()

func _schedule_native_safe_layout()->void:
	if not _native_safe_area_pilot or _native_safe_layout_pending:return
	_native_safe_layout_pending=true
	_apply_native_safe_layout.call_deferred()

func _apply_native_safe_layout()->void:
	_native_safe_layout_pending=false
	if not _native_safe_area_pilot:return
	if not touch_short_layout_requested:
		_responsive_layout()
		return
	# Only the owner's exact settled projected extent may restore wide layout.
	if _native_short_planned_extent.x<=0.0 or _native_short_planned_extent.y<=0.0:return
	var viewport:=get_viewport().get_visible_rect().size
	var actual:=viewport+Vector2(native_safe_margin.offset_right-native_safe_margin.offset_left,native_safe_margin.offset_bottom-native_safe_margin.offset_top)
	if not actual.is_equal_approx(_native_short_planned_extent):return
	_responsive_layout_for(actual,actual)
	var nav:Variant=get_node_or_null("/root/ModeNavigation")
	if is_instance_valid(nav):nav.native_garage_layout_settled(self)

func close_panel()->void:
	if OS.has_feature("ios"):
		var nav:Variant=get_node_or_null("/root/ModeNavigation")
		if is_instance_valid(nav):nav.native_career_garage_before_hide(self)
	hide()
	if OS.has_feature("ios"):
		var nav:Variant=get_node_or_null("/root/ModeNavigation")
		if is_instance_valid(nav):nav.native_career_garage_closed(self)

func toggle()->void:
	if visible:close_panel()
	else:
		inspected=-1;preview_tire_id="";_select_preview_tab(0)
		if OS.has_feature("ios"):
			var nav:Variant=get_node_or_null("/root/ModeNavigation")
			if is_instance_valid(nav):nav.native_career_garage_before_show(self)
		_prepare_hidden_native_short_layout()
		show()
		refresh()
		hero_scroll.scroll_vertical=0
		_schedule_measured_layout()
		rows[inspected].grab_focus()
		catalog_scroll.ensure_control_visible(rows[inspected])
		if OS.has_feature("ios"):
			var nav:Variant=get_node_or_null("/root/ModeNavigation")
			if is_instance_valid(nav):nav.native_career_garage_opened(self)
func _can_equip(id:String)->bool:
	return game.state=="READY" and game.career.stage_choice<0 and game.shots>=game.MAX_SHOTS and game.career.progress.can_select_tire_for_mode(id,game.career.mode)
func _inspect(index:int,equip:bool)->void:
	if index<0 or index>=rows.size():return
	inspected=index
	for tab in preview_tabs:tab.focus_neighbor_left=rows[index].get_path()
	var id:String=Progress.TIRE_IDS[index]
	if preview_tire_id!=id:
		if detail_view_review:_set_detail_view(false)
		preview_tire_id=id;preview_design=game.career.livery_for(id);fitting_preview=game.career.fitting_preference_for(id)
	if equip and _can_equip(id) and id!=game.career.selected_id:game._select_tire(index)
	_refresh_cards()
func _refresh_cards()->void:
	var p:Runtime.Progress=game.career.progress
	var selected:String=game.career.selected_id
	for i in rows.size():
		var id:String=Progress.TIRE_IDS[i]
		var earned:=p.can_select_tire(id)
		var equipped:=id==selected
		var b:=rows[i]
		var tint:=COPPER if equipped else (ICE if earned else MUTED)
		statuses[i].text="%02d   /   %s"%[i+1,"EQUIPPED" if equipped else ("TEST UNLOCKED" if p.developer_sandbox and earned else ("EARNED" if earned else "LOCKED"))]
		statuses[i].add_theme_color_override("font_color",tint)
		b.add_theme_stylebox_override("normal",style(Color("#303644") if inspected==i else Color("#202b35"),tint if inspected==i or equipped else Color("#354550"),2 if inspected==i or equipped else 1,9))
		thumbnails[i].texture=texture(id,1)
		thumbnails[i].modulate=Color.WHITE
		representative_labels[i].text=(str(Runtime.livery_preset(id,1).get("name","CUSTOM")).to_upper()+" • CUSTOM PREVIEW") if has_design_thumbnail(id,1) else "STOCK IMAGE • COLOR SWATCH"
		representative_labels[i].add_theme_color_override("font_color",accent_for(id,1))
		b.tooltip_text=p.tire_gate_text(id)
	if inspected<0:inspected=Progress.TIRE_IDS.find(selected)
	var id:String=Progress.TIRE_IDS[inspected]
	var s:=Art.lookup(id)
	hero_name.text=s.name.to_upper()
	var tier:=tier_for(inspected)
	hero_rank.text="%02d  /  %s"%[inspected+1,tier.name];hero_rank.add_theme_color_override("font_color",tier.color)
	hero_size.text="%s  •  %.3f m diameter  •  %.2f kg  •  %.3f m width"%[s.size,2.*float(s.radius),float(s.mass),float(s.width)]
	if detail_view_review:hero_size_base=hero_size.text;_refresh_detail_indicator()
	elif is_instance_valid(hero_studio):hero_size.text+="  •  TRUE SCALE / FIXED EYE"
	if preview_tire_id!=id:
		if detail_view_review:_set_detail_view(false)
		preview_tire_id=id;preview_design=game.career.livery_for(id);fitting_preview=game.career.fitting_preference_for(id)
	_refresh_livery()
	_refresh_fitting()
	var equipped:=id==selected
	var earned:=p.can_select_tire(id)
	hero_gate.text=p.tire_gate_text(id)
	if earned and not _can_equip(id) and not equipped:hero_gate.text="Available between runs in eligible modes" if p.developer_sandbox else "Earned • available between runs in eligible modes"
	hero_action.text="✓  EQUIPPED" if equipped else ("EQUIP TIRE" if _can_equip(id) else ("UNAVAILABLE IN THIS MODE" if earned else "LOCKED  /  EARN TO EQUIP"))
	hero_action.disabled=equipped or not _can_equip(id)
func _preview_livery(design_id:int)->void:
	if inspected<0 or design_id not in [0,1,2]:return
	preview_design=design_id;_select_preview_tab(0);_refresh_livery()
func _can_apply_livery(id:String,design_id:int)->bool:
	return game.state=="READY" and game.career.attempt_serial<0 and (game.career.progress.can_select_tire_for_mode(id,game.career.mode) or (game.career.developer_livery_preview and game.career.read_only)) and game.career.livery_available(id,design_id)
func _apply_livery()->void:
	if inspected<0:return
	var id:String=Progress.TIRE_IDS[inspected]
	if not _can_apply_livery(id,preview_design):return
	if game.career.choose_livery(id,preview_design):
		if id==game.career.selected_id and game.has_method("_apply_career_livery"):game._apply_career_livery()
		_refresh_livery()
func _refresh_livery()->void:
	if inspected<0:return
	var id:String=Progress.TIRE_IDS[inspected];var selected_design:int=game.career.livery_for(id)
	var info:=Runtime.livery_preset(id,preview_design)
	if hero_studio and is_visible_in_tree():hero_studio.display_tire(id,preview_design,fitting_preview)
	if hero_image:hero_image.texture=texture(id,preview_design)
	livery_title.text=str(info.get("name","STOCK")).to_upper()
	livery_title.add_theme_color_override("font_color",accent_for(id,preview_design))
	for i in livery_buttons.size():
		var available:bool=game.career.livery_available(id,i)
		var pick:=livery_buttons[i];pick.text=["STOCK","CUSTOM","ELITE"][i]+(" ✓" if i==selected_design else ("  🔒" if not available else ""))
		var color_t:=accent_for(id,i)
		pick.add_theme_stylebox_override("normal",style(Color("#30414c") if i==preview_design else Color("#202b35"),color_t if i==preview_design else Color("#3d515f"),2 if i==preview_design else 1,7))
		pick.tooltip_text=game.career.progress.livery_gate_text(id,i)+TouchCopyReview.label("  •  Click to inspect","  •  Tap to inspect")
	livery_gate.text=game.career.progress.livery_gate_text(id,preview_design)
	if game.career.developer_livery_preview and game.career.read_only:livery_gate.text="DEV PREVIEW • no saved record or unlock"
	if not game.career.progress.can_select_tire_for_mode(id,game.career.mode):livery_gate.text+="  •  Tire locked"
	livery_apply.text="✓  LIVERY EQUIPPED" if preview_design==selected_design else ("APPLY LIVERY" if _can_apply_livery(id,preview_design) else "PREVIEW ONLY  /  LOCKED")
	livery_apply.disabled=preview_design==selected_design or not _can_apply_livery(id,preview_design)

func _preview_fitting(level:int)->void:
	if inspected<0 or level not in [0,1,2]:return
	fitting_preview=level;_select_preview_tab(1);_refresh_fitting()
func _can_save_fitting(id:String,level:int)->bool:
	return game.state=="READY" and game.career.attempt_serial<0 and (game.career.progress.can_select_tire_for_mode(id,game.career.mode) or (game.career.developer_livery_preview and game.career.read_only)) and game.career.fitting_preference_available(id,level)
func _apply_fitting()->void:
	if inspected<0:return
	var id:String=Progress.TIRE_IDS[inspected]
	if _can_save_fitting(id,fitting_preview) and game.career.choose_fitting_preference(id,fitting_preview):
		if id==game.career.selected_id and game.has_method("_apply_career_fitting"):game._apply_career_fitting()
		_refresh_fitting()
func _refresh_fitting()->void:
	if inspected<0:return
	var id:String=Progress.TIRE_IDS[inspected];var saved:int=game.career.fitting_preference_for(id)
	var choices:Array=Runtime.Fittings.level_catalog(id)
	if choices.size()!=3:return
	var detail:Dictionary=choices[fitting_preview]
	if hero_studio and is_visible_in_tree():hero_studio.display_tire(id,preview_design,fitting_preview)
	fitting_title.text=str(detail.label).to_upper()
	for i in fitting_buttons.size():
		var allowed:bool=game.career.fitting_preference_available(id,i);var pick:=fitting_buttons[i]
		pick.text=["STOCK","FITTING 01","FITTING 02"][i]+(" ✓" if i==saved else ("  🔒" if not allowed else ""))
		pick.tooltip_text=str(choices[i].label)+" • "+str(choices[i].desc)+TouchCopyReview.label(" • Click to inspect"," • Tap to inspect")
		pick.add_theme_stylebox_override("normal",style(Color("#30414c") if i==fitting_preview else Color("#202b35"),COPPER if i==fitting_preview else Color("#3d515f"),2 if i==fitting_preview else 1,7))
	var gate:="Stock • factory neutral" if fitting_preview==0 else ("Earned • recordless practice only" if game.career.fitting_preference_available(id,fitting_preview) else "Locked • earn 2+ clean stars on all six mountains")
	if game.career.developer_livery_preview and game.career.read_only:gate="DEV PREVIEW • read-only, no career grant"
	var grip_text:=PackedStringArray()
	for surface in detail.grip:grip_text.append("%s ×%.2f"%[surface,float(detail.grip[surface])])
	fitting_gate.text=gate+"  •  "+str(detail.desc)+( "\n"+"  ·  ".join(grip_text) if not grip_text.is_empty() else "")
	fitting_apply.text=("✓  PREFERENCE SAVED" if fitting_preview==saved else ("SAVE FITTING CHOICE" if _can_save_fitting(id,fitting_preview) else "PREVIEW ONLY  /  LOCKED"))
	fitting_apply.disabled=fitting_preview==saved or not _can_save_fitting(id,fitting_preview)
	_update_fitting_stats(id,detail)
func _update_fitting_stats(id:String,detail:Dictionary)->void:
	var s:=Art.lookup(id);var mass:=float(s.mass)*(1.+float(detail.mass_fraction));var surface:String=["GRASS","GRASS","BASALT","BASALT","POWDER","ICE"][clampi(stage_picker.selected if stage_picker.selected>=0 else int(game.biome),0,5)]
	var grip:float=Runtime.FRICTION[inspected]*float(detail.grip.get(surface,1.))
	hero_metric_tags[0].text="MASS  /  "+("FITTING PREVIEW" if fitting_preview!=0 else "LOG SCALE")
	hero_metric_tags[2].text="GRIP  /  %s%s"%[surface," PREVIEW" if fitting_preview!=0 else ""]
	hero_numbers[0].text="%.2f kg"%mass
	hero_numbers[1].text="%.3f m"%(float(s.radius)*2.0)
	hero_numbers[2].text="%.2f μ"%grip
	var targets:=[log(mass/.36+1.0)/log(4700.0/.36+1.0),float(s.radius)*2.0/4.0,grip/1.1]
	if _gauge_tween:_gauge_tween.kill()
	var settings:=get_node_or_null("/root/PlayerSettings")
	if settings and bool(settings.values.get("reduce_motion",false)):
		for i in targets.size():hero_gauges[i].value=clampf(targets[i],0,1)
	else:
		_gauge_tween=create_tween().set_parallel(true)
		for i in targets.size():_gauge_tween.tween_property(hero_gauges[i],"value",clampf(targets[i],0,1),.23).set_trans(Tween.TRANS_CUBIC)

func _refresh_stages()->void:
	var mode:=mode_picker.selected
	var p:Runtime.Progress=game.career.progress
	var first:=-1
	var recommended:int=p.recommended_stage(mode)
	for i in Progress.STAGE_IDS.size():
		var available:bool=p.stage_available(i,mode)
		stage_picker.set_item_disabled(i,not available)
		if available and first<0:first=i
		# Practice shares clean-tour suggestions, not the record/medal ledger.
		if mode==Progress.Mode.PRACTICE:
			var practice_row:String=Progress.STAGE_NAMES[i]+"   ·  NO RECORDS"
			if available and i==recommended:practice_row+=("  ·  SUGGESTED START" if p.developer_sandbox else "  ·  CLEAN TOUR SUGGESTION")
			stage_picker.set_item_text(i,practice_row)
			continue
		var stars:int=(p.mastery_stars if mode==Progress.Mode.MASTERY else p.clean_stars)[i]
		var row:String=Progress.STAGE_NAMES[i]+"   "+"★".repeat(stars)+"☆".repeat(3-stars)
		var prefix:String=("mastery" if mode==Progress.Mode.MASTERY else "clean")+":"+Progress.STAGE_IDS[i]+":"
		var hits:=0
		var speed:=0
		var ten:=false
		for key in p.records:
			if not String(key).begins_with(prefix):continue
			var saved:Dictionary=p.records[key]
			hits=maxi(hits,int(saved.get("best_hits",0)))
			speed=maxi(speed,int(saved.get("best_speed_kmh",0)))
			ten=ten or bool(saved.get("ten_hit_badge",false))
		if hits>0 or speed>0:row+="  ·  %d HITS / %d KM/H"%[hits,speed]
		if ten:row+="  ·  10-HIT ✓"
		if available and i==recommended:row+="  ·  RECOMMENDED"
		stage_picker.set_item_text(i,row)
	if first>=0 and (stage_picker.selected<0 or stage_picker.is_item_disabled(stage_picker.selected)):
		stage_picker.select(recommended if recommended>=0 else first)
func _route_mode_name(mode:int)->String:
	if mode==Progress.Mode.PRACTICE:return "DEV SANDBOX" if game.career.progress.developer_sandbox else "PRACTICE"
	return String(Runtime.MODES[clampi(mode,0,Runtime.MODES.size()-1)]).to_upper()

func _refresh_route_context()->void:
	if not is_instance_valid(mode_note) or mode_picker.selected<0 or stage_picker.selected<0:return
	var p:Runtime.Progress=game.career.progress
	var next:int=mode_picker.selected
	var live:int=game.career.mode
	var actual_route:=clampi(int(game.biome),0,Progress.STAGE_NAMES.size()-1)
	var next_route:=clampi(stage_picker.selected,0,Progress.STAGE_NAMES.size()-1)
	var guidance:="CLEAN TOUR • Mastery unlocked. Clean runs use stock fitting." if p.mastery_unlocked() else "CLEAN TOUR • Complete all six at 2+ clean stars to earn mastery."
	if next==Progress.Mode.MASTERY:
		guidance="MASTERY • %d / %d equips earned • car+ only • select one in launch controls."%[p.earned_abilities().size(),Progress.ABILITY_IDS.size()]
	elif next==Progress.Mode.PRACTICE:
		guidance="NO AWARDS OR RECORDS. Load Mountain applies selection."
		if p.developer_sandbox:guidance="NO AWARDS OR RECORDS. Type CHAOSDEV here to restore your real career."
	mode_note.text="LIVE: %s / %s  •  NEXT: %s / %s  •  %s"%[_route_mode_name(live),String(Progress.STAGE_NAMES[actual_route]).to_upper(),_route_mode_name(next),String(Progress.STAGE_NAMES[next_route]).to_upper(),guidance]
	mode_note.tooltip_text=mode_note.text

func refresh(preserve_route:=false)->void:
	var p:Runtime.Progress=game.career.progress
	var mode:int=game.career.mode
	var route:int=game.garage_route_selection() if game.has_method("garage_route_selection") else int(game.biome)
	# Tire inspection/equip refreshes the collection but must not overwrite
	# a player's already chosen route/mode before pressing LOAD MOUNTAIN.
	if preserve_route and mode_picker.selected>=0 and p.stage_available(stage_picker.selected,mode_picker.selected):
		mode=mode_picker.selected;route=stage_picker.selected
	overview.text="%02d / 15 EARNED   ·   %02d / 18 CLEAN MEDALS"%[p.available_tires().size(),p.clean_stars.reduce(func(a,b):return a+b,0)]
	if p.developer_sandbox:
		overview.text="DEV MODE  ·  ALL 15 TIRES  /  6 MOUNTAINS"
	mode_picker.set_item_disabled(Progress.Mode.CAREER,p.developer_sandbox)
	mode_picker.set_item_disabled(Progress.Mode.MASTERY,p.developer_sandbox or not p.mastery_unlocked())
	mode_picker.set_item_text(Progress.Mode.PRACTICE,"DEV SANDBOX (no records)" if p.developer_sandbox else Runtime.MODES[Progress.Mode.PRACTICE])
	mode_picker.select(mode)
	stage_picker.select(route)
	_refresh_stages()
	_refresh_route_context()
	if inspected<0 or _last_selected!=game.career.selected_id:
		inspected=Progress.TIRE_IDS.find(game.career.selected_id);preview_tire_id=""
	_last_selected=game.career.selected_id
	_refresh_cards()
