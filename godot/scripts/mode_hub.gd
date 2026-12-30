class_name TireModeHub
extends ColorRect

# Integrated mode launcher. The campaign remains the main scene and the
# scene file check keeps iterative development builds safe.
const MODES=[
	["01","DESCENT","THE WORLD TOUR","Six increasingly extreme mountains. Earn tires, chase scores and master your line.","res://scenes/descent.tscn","#76d1a5"],
	["02","AVALANCHE","TIRE STORM","Plan the launch grid, unleash hundreds of tires and trigger chain reactions.","res://scenes/avalanche.tscn","#ff8b45"],
	["03","BOWLING","PRECISION IMPACT","Three racks of ten pins. Strike, spare and master moving targets.","res://scenes/tire_bowling.tscn","#f2ca78"],
	["04","CURLING","ICE TACTICS","Two-player tactical shots. Block, displace and own the centre.","res://scenes/tire_curling.tscn","#7fd0ef"],
	["05","CREATOR","CHAOS SANDBOX","Shape a hill, place targets and create your own challenge.","res://scenes/chaos_creator.tscn","#cc9ce7"],
	["06","TUTORIAL","THE TIRE LAB","Learn the launch controls and inspect the physical tire.","res://scenes/tire_lab.tscn","#b3bec8"],
	["07","DIZZY DERBY","DUMMY TUMBLE","Transparent tire, articulated foam passenger and spin challenges.","res://scenes/dizzy_derby.tscn","#ffb984"],
	["08","RING TOSS","EXTREME PRECISION","Loft a genuinely hollow carcass over a moving, smaller target.","res://scenes/ring_toss.tscn","#5fd3ec"],
	["09","TIRE GOLF","THE 18-HOLE TOUR","Aim for the green in minimum shots; manage bunkers and par.","res://scenes/tire_golf.tscn","#79d9a1"],
	["10","AVALANCHE ARTIST","ONE-TIRE DOMINO EFFECT","Start physical chains and maximize cascading destruction.","res://scenes/avalanche_artist.tscn","#f2c46b"],
	["11","SPEED DEMON","CHECKPOINT TIME TRIAL","Narrow downhill courses, ordered gates and local time records.","res://scenes/speed_demon.tscn","#e18ce2"],
	["12","FREE EXPLORATION","CHOOSE YOUR LAUNCH POINT","Explore the six mountains. Pick any tire and a safe starting spot anywhere. No career records.","res://scenes/descent_explore.tscn","#a6d9b8"]
]
# Static, authentic mode-art crops keep the live game paused behind the hub.
# Only visible/near-visible card images are loaded; no live offscreen 3D worlds.
const ART_ROOT:="res://assets/mode_hub/"
const ART=["career","avalanche","bowling","curling","creator","tutorial","dizzy","ring","golf","artist","speed","career"]
const GROUPS=[
	["PLAYGROUNDS","BUILD IT. BREAK IT. LEARN IT.",[11,1,4,5]],
	["PRECISION TRIALS","CONTROL THE LINE. OWN THE SCORE.",[2,3,7,8]],
	["ADRENALINE","CHAINS, SPINS AND PURE SPEED.",[6,9,10]]
]
const VISUAL_ORDER=[0,11,1,4,5,2,3,7,8,6,9,10]
const OBJECTIVES=["EARN YOUR COLLECTION","CHAIN REACTIONS","THREE TEN-PIN RACKS","OWN THE CENTRE","BUILD YOUR HILL","LEARN THE LAUNCH","DUMMY TUMBLE","LOFT THE RING","18-HOLE TOUR","CASCADE OBJECTS","BEAT THE CLOCK","NO CAREER RECORDS"]
# Concise original mode descriptions for the fixed existing header space.
const BRIEF=["Six mountains. Earn tires and chase scores.","Unleash hundreds of tires for chain reactions.","Three racks of ten pins. Strike or spare.","Two-player ice tactics. Own the centre.","Shape a hill, place targets and test a run.","Learn launch controls and inspect tires.","Spin an articulated passenger to score.","Loft a hollow tire over a moving target.","18 holes. Aim for the green under par.","One tire. Cascade physical destruction.","Ordered checkpoints. Beat local time.","Any tire, any safe start. No career records."]
const INK=Color("#0b121a")
const MIST=Color("#aebfca")
const ICE=Color("#a2e8fa")
const COPPER=Color("#ffab64")
var game:Node3D
var external_choose:Callable
var external_close:Callable
var display_font:Font=preload("res://assets/fonts/BebasNeue-Regular.ttf")
var cards:Array[Button]=[]
var section_grids:Array[GridContainer]=[]
var artwork:Array[Dictionary]=[]
var scroll:ScrollContainer
var shell:MarginContainer
var content:VBoxContainer
var masthead:Label
var hero:Button
var hero_art:TextureRect
var hero_title:Label
var hero_inner:VBoxContainer
var hero_desc:Label
var hero_cta:PanelContainer
var hero_shade:TextureRect
var hero_measure_pending:=false
var hero_base_height:=290.0
var back_button:Button
var open_usec:=0
var art_refresh_pending:=false
# Optional compact destination briefing. Existing cards and focus links
# remain the only actionable destinations; no additional preview worlds.
var destination_brief_review:=false
var destination_brief_active:=false
var destination_brief_index:=0
var destination_brief:PanelContainer
var destination_title:Label
var destination_detail:Label
var destination_captions:Dictionary={}
var destination_bottoms:Dictionary={}
var destination_names:Dictionary={}
var destination_brief_host:Control

func _ready() -> void:
	destination_brief_review=ExperimentalFeatures.runtime_requested(&"menu_destination_brief")
	color=INK
	mouse_filter=Control.MOUSE_FILTER_STOP
	# Navigation's persistent CanvasLayer handles pause/resume; rendering
	# this purely 2D screen does not instantiate or tick any preview scene.
	process_mode=Node.PROCESS_MODE_ALWAYS
	set_process(false)
	cards.resize(MODES.size())
	shell=MarginContainer.new()
	shell.name="HubSafeArea"
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shell)
	var frame:=VBoxContainer.new()
	frame.add_theme_constant_override("separation",15)
	shell.add_child(frame)
	var header:=HBoxContainer.new()
	header.alignment=BoxContainer.ALIGNMENT_CENTER
	header.add_theme_constant_override("separation",17)
	frame.add_child(header)
	masthead=_label("TIRE CHAOS",50,Color("#f5f2e9"),true)
	header.add_child(masthead)
	var division:=ColorRect.new();division.color=COPPER
	division.custom_minimum_size=Vector2(3,34)
	division.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	division.mouse_filter=Control.MOUSE_FILTER_IGNORE
	header.add_child(division)
	var brand:=VBoxContainer.new()
	brand.add_theme_constant_override("separation",0)
	brand.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	header.add_child(brand)
	brand.add_child(_label("REFORGED",19,COPPER,true))
	brand.add_child(_label("SELECT DESTINATION",13,MIST))
	var space:=Control.new();space.size_flags_horizontal=Control.SIZE_EXPAND_FILL;space.mouse_filter=Control.MOUSE_FILTER_IGNORE
	header.add_child(space)
	if destination_brief_review:_build_destination_brief(space)
	back_button=Button.new()
	back_button.name="ReturnToGame"
	back_button.text="RETURN TO GAME   [ESC]"
	back_button.custom_minimum_size=Vector2(225,46)
	back_button.add_theme_font_override("font",display_font)
	back_button.add_theme_font_size_override("font_size",22)
	_skin_return(back_button)
	back_button.pressed.connect(func():
		if external_close.is_valid():external_close.call()
		else:hide())
	header.add_child(back_button)
	var rule:=ColorRect.new();rule.color=Color("#364654");rule.custom_minimum_size.y=1;rule.mouse_filter=Control.MOUSE_FILTER_IGNORE
	frame.add_child(rule)
	scroll=ScrollContainer.new()
	scroll.name="DestinationScroll"
	scroll.follow_focus=true
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
	scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	frame.add_child(scroll)
	var scrollbar:=scroll.get_v_scroll_bar()
	var rail:=StyleBoxFlat.new();rail.bg_color=Color("#19232c");rail.set_corner_radius_all(4)
	var grip:=StyleBoxFlat.new();grip.bg_color=Color("#6e808c");grip.set_corner_radius_all(4)
	scrollbar.add_theme_stylebox_override("scroll",rail)
	scrollbar.add_theme_stylebox_override("grabber",grip)
	scrollbar.value_changed.connect(func(_unused:float):_schedule_artwork())
	content=VBoxContainer.new()
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",18)
	scroll.add_child(content)
	_build_hero()
	for group in GROUPS:_build_group(group)
	var footer:=HBoxContainer.new()
	frame.add_child(footer)
	var controls:=_label("↑ ↓ ← →   SELECT     •     ENTER   PLAY     •     ESC   BACK",14,MIST)
	controls.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	footer.add_child(controls)
	footer.add_child(_label("%d MODES  /  LOCAL RECORDS"%MODES.size(),14,COPPER,true))
	_link_focus()
	resized.connect(_responsive_layout)
	visibility_changed.connect(_visibility)
	hide()
	_responsive_layout()

func _build_hero()->void:
	var mode:Array=MODES[0]
	hero=_new_card(0,Color("#dcaa7a"),290.0)
	hero.name="CareerHero"
	content.add_child(hero)
	hero_art=_attach_art(hero,0,true)
	hero_shade=_gradient_rect(hero,true)
	hero_shade.name="CareerShade"
	hero_inner=VBoxContainer.new()
	var inner:=hero_inner
	inner.name="CareerHeroContent"
	inner.mouse_filter=Control.MOUSE_FILTER_IGNORE
	inner.add_theme_constant_override("separation",4)
	hero.add_child(inner)
	inner.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	inner.anchor_right=.62
	inner.offset_left=32;inner.offset_top=16;inner.offset_right=-18;inner.offset_bottom=274
	var eyebrow:=_label("01  /  CAREER CAMPAIGN",19,COPPER,true)
	inner.add_child(eyebrow)
	hero_title=_label("OWN THE DESCENT",62,Color("#fff7e9"),true)
	inner.add_child(hero_title)
	var line:=_label("6 MOUNTAINS    /    15 EARNABLE TIRES",19,ICE,true)
	inner.add_child(line)
	hero_desc=_label("Choose your line. Unleash the tire. Conquer the world's wildest terrain, from rolling hills to Everest.",19,Color("#e0e6e9"))
	hero_desc.name="CareerDescription"
	hero_desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	inner.add_child(hero_desc)
	var gap:=Control.new();gap.mouse_filter=Control.MOUSE_FILTER_IGNORE;gap.size_flags_vertical=Control.SIZE_EXPAND_FILL
	inner.add_child(gap)
	hero_cta=PanelContainer.new()
	var cta:=hero_cta
	cta.name="PlayCareerCTA"
	cta.mouse_filter=Control.MOUSE_FILTER_IGNORE
	cta.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	var box:=StyleBoxFlat.new();box.bg_color=COPPER;box.set_corner_radius_all(4)
	box.content_margin_left=24;box.content_margin_right=24;box.content_margin_top=6;box.content_margin_bottom=6
	cta.add_theme_stylebox_override("panel",box)
	inner.add_child(cta)
	cta.add_child(_label("PLAY CAREER   ▶",25,INK,true))
	inner.minimum_size_changed.connect(_schedule_hero_measure)
	inner.resized.connect(_schedule_hero_measure)
	hero_desc.minimum_size_changed.connect(_schedule_hero_measure)
	_focus_outline(hero,ICE)

func _build_group(group:Array)->void:
	var section:=VBoxContainer.new()
	section.add_theme_constant_override("separation",10)
	content.add_child(section)
	var bar:=HBoxContainer.new();bar.add_theme_constant_override("separation",12)
	section.add_child(bar)
	var accent:=ColorRect.new();accent.color=COPPER;accent.custom_minimum_size=Vector2(3,28);accent.mouse_filter=Control.MOUSE_FILTER_IGNORE
	accent.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	bar.add_child(accent)
	bar.add_child(_label(group[0],28,Color("#e9edf0"),true))
	var stretch:=Control.new();stretch.size_flags_horizontal=Control.SIZE_EXPAND_FILL;stretch.mouse_filter=Control.MOUSE_FILTER_IGNORE
	bar.add_child(stretch)
	bar.add_child(_label(group[1],14,MIST,true))
	var grid:=GridContainer.new()
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	grid.columns=group[2].size()
	grid.add_theme_constant_override("h_separation",14)
	grid.add_theme_constant_override("v_separation",14)
	section.add_child(grid)
	section_grids.append(grid)
	for index in group[2]:
		var mode:Array=MODES[index]
		var tint:=Color(mode[5])
		var button:=_new_card(index,tint,205.0)
		grid.add_child(button)
		_attach_art(button,index,false)
		_gradient_rect(button,false)
		var upper:=_label(mode[0]+"   /   "+mode[2],16,tint,true)
		button.add_child(upper);upper.position=Vector2(13,10)
		var bottom:=HBoxContainer.new()
		bottom.mouse_filter=Control.MOUSE_FILTER_IGNORE
		button.add_child(bottom)
		bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		bottom.offset_left=14;bottom.offset_right=-14;bottom.offset_top=-56;bottom.offset_bottom=-9
		var titles:=VBoxContainer.new();titles.mouse_filter=Control.MOUSE_FILTER_IGNORE;titles.size_flags_horizontal=Control.SIZE_EXPAND_FILL;titles.add_theme_constant_override("separation",-3)
		bottom.add_child(titles)
		var name_label:=_label(mode[1],31,Color("#f5f4ed"),true);name_label.clip_text=true;name_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		titles.add_child(name_label)
		var caption:=_label("SELECT MODE",12,Color("#c4d2d8"))
		titles.add_child(caption)
		if destination_brief_review:
			caption.name="DestinationObjective"
			destination_captions[index]=caption
			destination_bottoms[index]=bottom
			destination_names[index]=name_label
		var arrow:=_label("▶",23,tint,true);arrow.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		bottom.add_child(arrow)
		_focus_outline(button,ICE)

func _new_card(index:int,accent:Color,min_height:float)->Button:
	var data:Array=MODES[index]
	var b:=Button.new()
	b.name="Destination_%02d"%(index+1)
	b.text=data[1] # Accessible semantic label; visual typography is authored below.
	b.tooltip_text=data[3]
	b.disabled=not ResourceLoader.exists(data[4])
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.custom_minimum_size=Vector2(185,min_height)
	b.clip_contents=true
	for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_disabled_color"]:
		b.add_theme_color_override(key,Color.TRANSPARENT)
	for state in ["normal","hover","pressed","disabled","focus"]:
		var style:=StyleBoxFlat.new();style.bg_color=Color("#182630")
		style.border_color=accent.darkened(.45);style.set_border_width_all(1)
		b.add_theme_stylebox_override(state,style)
	b.pressed.connect(func():choose(data[4]))
	b.focus_entered.connect(func():_reveal_focus(b))
	if destination_brief_review:
		b.focus_entered.connect(func():_destination_select(index))
		b.mouse_entered.connect(func():_destination_select(index))
		b.mouse_exited.connect(func():_destination_mouse_exit(index))
	cards[index]=b
	return b

func _attach_art(button:Button,index:int,is_hero:bool)->TextureRect:
	var art:=TextureRect.new()
	art.name="AuthenticModeImage"
	art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	button.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bleed:=13.0 if is_hero else 1.0
	art.offset_left=-bleed;art.offset_top=-bleed;art.offset_right=bleed;art.offset_bottom=bleed
	artwork.append({"rect":art,"card":button,"path":ART_ROOT+ART[index]+".webp","index":index})
	return art

func _gradient_rect(button:Button,is_hero:bool)->TextureRect:
	var g:=Gradient.new()
	if is_hero:
		g.offsets=PackedFloat32Array([0.0,.37,.66,1.0])
		g.colors=PackedColorArray([Color(.025,.045,.065,.98),Color(.025,.045,.065,.91),Color(.04,.065,.08,.23),Color(.04,.065,.08,.03)])
	else:
		g.offsets=PackedFloat32Array([0.0,.35,.62,1.0])
		g.colors=PackedColorArray([Color(.02,.035,.05,.54),Color(.02,.035,.05,.13),Color(.02,.035,.05,.43),Color(.02,.035,.05,.97)])
	var t:=GradientTexture2D.new();t.gradient=g;t.width=128;t.height=128
	t.fill_from=Vector2.ZERO;t.fill_to=Vector2(1,0) if is_hero else Vector2(0,1)
	var overlay:=TextureRect.new();overlay.texture=t;overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	overlay.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;overlay.stretch_mode=TextureRect.STRETCH_SCALE
	button.add_child(overlay);overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return overlay

func _focus_outline(button:Button,tint:Color)->void:
	var border:=Panel.new();border.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var style:=StyleBoxFlat.new();style.bg_color=Color.TRANSPARENT;style.border_color=tint;style.set_border_width_all(3)
	border.add_theme_stylebox_override("panel",style)
	button.add_child(border);border.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);border.hide()
	button.focus_entered.connect(func():border.show())
	button.focus_exited.connect(func():border.visible=button.is_hovered())
	button.mouse_entered.connect(func():border.show())
	button.mouse_exited.connect(func():border.visible=button.has_focus())

func _skin_return(button:Button)->void:
	for state in ["normal","hover","pressed","focus"]:
		var style:=StyleBoxFlat.new();style.bg_color=Color("#1b2b35") if state=="normal" else Color("#36505b")
		style.border_color=ICE if state=="focus" else Color("#657d8a");style.set_border_width_all(2 if state=="focus" else 1);style.set_corner_radius_all(4)
		button.add_theme_stylebox_override(state,style)

func _link_focus()->void:
	var ordered:Array[Control]=[back_button]
	for i in VISUAL_ORDER:ordered.append(cards[i])
	for i in ordered.size():
		var item:=ordered[i]
		item.focus_next=item.get_path_to(ordered[(i+1)%ordered.size()])
		item.focus_previous=item.get_path_to(ordered[posmod(i-1,ordered.size())])
	# Explicit directional grid, rebuilt whenever responsive columns change.
	# Every arrow destination stays in the visible hub, including first
	# Free Exploration card (previous top/down shortcut skipped it).
	var rows:Array=[[back_button],[hero]]
	for group_index in GROUPS.size():
		var indices:Array=GROUPS[group_index][2]
		var columns:=maxi(1,section_grids[group_index].columns)
		for start in range(0,indices.size(),columns):
			var row:Array=[]
			for i in range(start,mini(start+columns,indices.size())):row.append(cards[indices[i]])
			rows.append(row)
	for r in rows.size():
		var row:Array=rows[r]
		for c in row.size():
			var item:Control=row[c]
			var above:Array=rows[maxi(0,r-1)]
			var below:Array=rows[mini(rows.size()-1,r+1)]
			var normalized:float=float(c)/maxf(1.,row.size()-1)
			item.focus_neighbor_left=item.get_path_to(row[maxi(0,c-1)])
			item.focus_neighbor_right=item.get_path_to(row[mini(row.size()-1,c+1)])
			item.focus_neighbor_top=item.get_path_to(above[roundi(normalized*float(above.size()-1))])
			item.focus_neighbor_bottom=item.get_path_to(below[roundi(normalized*float(below.size()-1))])

func _responsive_layout()->void:
	if not is_instance_valid(shell):return
	var width:=size.x
	if width<1.0:width=get_viewport_rect().size.x
	var margin:=36 if width>=1200.0 else 20
	for edge in ["left","right"]:shell.add_theme_constant_override("margin_"+edge,margin)
	for edge in ["top","bottom"]:shell.add_theme_constant_override("margin_"+edge,18)
	masthead.add_theme_font_size_override("font_size",50 if width>=1200.0 else 39)
	hero_title.add_theme_font_size_override("font_size",62 if width>=1300.0 else (53 if width>=1000.0 else 44))
	hero_base_height=290.0 if width>=1200.0 else 265.0
	hero_inner.anchor_right=.62 if width>=1250.0 else (.73 if width>=900.0 else .94)
	var shade:GradientTexture2D=hero_shade.texture
	if width<900.0:
		shade.gradient.offsets=PackedFloat32Array([0.0,.62,.91,1.0])
		shade.gradient.colors=PackedColorArray([Color(.025,.045,.065,.98),Color(.025,.045,.065,.93),Color(.04,.065,.08,.80),Color(.04,.065,.08,.45)])
	else:
		shade.gradient.offsets=PackedFloat32Array([0.0,.40,.73,1.0])
		shade.gradient.colors=PackedColorArray([Color(.025,.045,.065,.98),Color(.025,.045,.065,.91),Color(.04,.065,.08,.37),Color(.04,.065,.08,.03)])
	_schedule_hero_measure()
	for i in section_grids.size():
		var preferred:int=GROUPS[i][2].size()
		section_grids[i].columns=preferred if width>=1250.0 else (mini(2,preferred) if width>=760.0 else 1)
	for i in range(1,cards.size()):
		cards[i].custom_minimum_size.y=205 if width>=1200.0 else 178
	_update_destination_layout(width)
	_link_focus()
	_schedule_artwork()

# The hero is a Button with independently anchored art and copy. A VBox
# inside a Button does not propagate its combined minimum to its parent.
# Measure the real wrapped copy and CTA once container layout has settled.
func _schedule_hero_measure()->void:
	if hero_measure_pending or not is_inside_tree() or not is_instance_valid(hero_inner):return
	hero_measure_pending=true
	call_deferred("_measure_hero_content")
func _measure_hero_content()->void:
	hero_measure_pending=false
	if not is_inside_tree() or not is_instance_valid(hero_inner):return
	var wanted:=maxf(hero_base_height,ceilf(hero_inner.get_combined_minimum_size().y+34.))
	if absf(hero.custom_minimum_size.y-wanted)>.5:hero.custom_minimum_size.y=wanted
	# Top-anchored content uses the measured card budget, never stale offsets
	# from a minimum larger than the prior fixed Button height.
	if absf(hero_inner.offset_bottom-(wanted-16.))>.5:hero_inner.offset_bottom=wanted-16.

func _visibility()->void:
	if not is_inside_tree() or not is_instance_valid(scroll):return
	set_process(visible)
	if visible:
		hero.grab_focus()
		open_usec=Time.get_ticks_usec()
		_destination_select(0)
		scroll.scroll_vertical=0
		_schedule_hero_measure()
		_schedule_artwork()
	else:
		content.modulate=Color.WHITE
		if destination_brief_review:_reset_destination_art()

func _reveal_focus(button:Button)->void:
	if not is_inside_tree():return
	await get_tree().process_frame
	if not is_inside_tree():return
	if visible and is_instance_valid(scroll) and is_instance_valid(button) and button.is_inside_tree() and button.has_focus():
		scroll.ensure_control_visible(button)
	_schedule_artwork()

func _schedule_artwork()->void:
	if art_refresh_pending or not visible or not is_inside_tree():return
	art_refresh_pending=true
	# Let Godot container layout settle before evaluating visible rectangles.
	await get_tree().process_frame
	if not is_inside_tree():
		art_refresh_pending=false
		return
	_refresh_artwork()

func _refresh_artwork()->void:
	art_refresh_pending=false
	if not visible or not is_instance_valid(scroll):return
	var visible_area:=scroll.get_global_rect().grow(48)
	for entry in artwork:
		var rect:TextureRect=entry.rect;var card:Button=entry.card
		if rect.texture==null and visible_area.intersects(card.get_global_rect()) and ResourceLoader.exists(entry.path):
			rect.texture=load(entry.path)

func _process(_delta:float)->void:
	if not visible:return
	var settings:=get_node_or_null("/root/PlayerSettings")
	var reduce:bool=is_instance_valid(settings) and settings.values.get("reduce_motion",false)
	var t:=float(Time.get_ticks_usec()-open_usec)/1000000.0
	var drift:=0.0 if reduce else sin(t*.16)*7.0
	if is_instance_valid(hero_art):
		hero_art.offset_left=-13.0+drift;hero_art.offset_right=13.0+drift
	content.modulate.a=1.0 if reduce else lerpf(.88,1.0,smoothstep(0.0,.18,t))
	if destination_brief_active:_update_destination_art(_delta,reduce)

# Use the original flexible header spacer, not an extra footer row.
# It cannot take vertical space from the original scrolling art or Return.
func _build_destination_brief(host:Control)->void:
	destination_brief_host=host
	# Original spacer is still the Header's same expand-fill Control;
	# optional child is clipped to its real allocation, no container minimum.
	host.clip_contents=true
	destination_brief=PanelContainer.new()
	destination_brief.name="DestinationBrief"
	destination_brief.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var style:=StyleBoxFlat.new();style.bg_color=Color("#14212b")
	style.border_color=COPPER.darkened(.2);style.border_width_left=3
	style.content_margin_left=11;style.content_margin_right=11
	style.content_margin_top=3;style.content_margin_bottom=3
	style.set_corner_radius_all(3)
	destination_brief.add_theme_stylebox_override("panel",style)
	host.add_child(destination_brief)
	destination_brief.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	destination_brief.offset_top=3.;destination_brief.offset_bottom=-3.
	var row:=VBoxContainer.new();row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",1)
	row.alignment=BoxContainer.ALIGNMENT_CENTER
	destination_brief.add_child(row)
	destination_title=_label("",18,COPPER,true)
	destination_title.clip_text=true
	destination_title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(destination_title)
	destination_detail=_label("",14,Color("#e0e6e9"))
	destination_detail.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	destination_detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	destination_detail.max_lines_visible=2
	destination_detail.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(destination_detail)
	destination_brief.hide()
	_destination_select(0)

func _update_destination_layout(width:float)->void:
	if not destination_brief_review or not is_instance_valid(destination_brief):return
	var height:=size.y if size.y>1. else get_viewport_rect().size.y
	var active:=width>=960. and height>=540.
	# Actual 960 header spacer is only 54px tall; its two-line panel has
	# measured minimum 53px. Remove decorative inset only at this size.
	# Apply on every width change even while the feature remains active.
	destination_brief.offset_top=0. if width<1200. else 3.
	destination_brief.offset_bottom=0. if width<1200. else -3.
	if active==destination_brief_active:return
	destination_brief_active=active
	destination_brief.visible=active
	for index in destination_captions:
		var caption:Label=destination_captions[index]
		var bottom:HBoxContainer=destination_bottoms[index]
		caption.text=OBJECTIVES[index] if active else "SELECT MODE"
		caption.clip_text=active
		caption.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS if active else TextServer.OVERRUN_NO_TRIMMING
		caption.add_theme_font_size_override("font_size",14 if active else 12)
		# Both original title and useful caption fit inside the image;
		# move the content upward, not the button/scroll geometry.
		bottom.offset_top=-76. if active else -56.
		bottom.offset_bottom=-15. if active else -9.
	for i in cards.size():
		# Active header already reports the destination. Avoid the old
		# duplicate floating tooltip obscuring another illustrated card.
		cards[i].tooltip_text="" if active else MODES[i][3]
	if not active:_reset_destination_art()

func _destination_select(index:int)->void:
	if not destination_brief_review or index<0 or index>=MODES.size():return
	destination_brief_index=index
	if not is_instance_valid(destination_title) or not is_instance_valid(destination_detail):return
	var mode:Array=MODES[index]
	destination_title.text=mode[0]+"  /  "+mode[1]
	destination_title.add_theme_color_override("font_color",Color(mode[5]))
	destination_detail.text=BRIEF[index]

func _destination_mouse_exit(index:int)->void:
	if destination_brief_index!=index:return
	var focus:=get_viewport().gui_get_focus_owner()
	var next:=cards.find(focus)
	_destination_select(next if next>=0 else 0)

func _reset_destination_art()->void:
	for entry in artwork:
		if int(entry.index)==0:continue # existing hero drift remains original
		var art:TextureRect=entry.rect
		art.offset_left=-1.;art.offset_top=-1.;art.offset_right=1.;art.offset_bottom=1.

func _update_destination_art(delta:float,reduce:bool)->void:
	# Bounded crop zoom on the already-loaded gameplay still, clipped
	# within its original Button. No transform of control geometry or input.
	var alpha:=1.0 if reduce else 1.-exp(-9.*maxf(0.,delta/maxf(Engine.time_scale,.01)))
	var visible_area:=scroll.get_global_rect()
	for entry in artwork:
		var index:int=entry.index
		if index==0:continue
		var art:TextureRect=entry.rect;var card:Button=entry.card
		var selected:=index==destination_brief_index and (card.is_hovered() or card.has_focus())
		var target:=9. if selected and not reduce and art.texture!=null and visible_area.intersects(card.get_global_rect()) else 1.
		var bleed:=lerpf(art.offset_right,target,alpha)
		art.offset_left=-bleed;art.offset_top=-bleed;art.offset_right=bleed;art.offset_bottom=bleed

func toggle() -> void:
	visible=not visible

func choose(path:String) -> void:
	if not ResourceLoader.exists(path): return
	if external_choose.is_valid():
		external_choose.call(path)
		return
	if path=="res://scenes/descent.tscn" and game!=null:
		hide()
		return
	Engine.time_scale=1.0
	get_tree().change_scene_to_file(path)

func _label(s:String,pts:int,col:Color,display:=false) -> Label:
	var label:=Label.new()
	label.text=s
	label.add_theme_font_size_override("font_size",pts)
	label.add_theme_color_override("font_color",col)
	if display: label.add_theme_font_override("font",display_font)
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return label
