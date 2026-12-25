extends ColorRect
## Premium career collection. Locked cards are inspectable, never selectable.
## The authoritative CareerRuntime still gates every equip and mountain.
const Runtime=preload("res://scripts/career_runtime.gd")
const Progress=Runtime.Progress
const Art=Runtime.Art
const Studio=preload("res://scripts/career_garage_studio.gd")
const COPPER=Color("#efb276")
const ICE=Color("#9dd8ed")
const WHITE=Color("#f3f5f5")
const MUTED=Color("#9caab6")
var game:Node3D
var tire_grid:GridContainer
var stage_picker:OptionButton
var mode_picker:OptionButton
var overview:Label
var mode_note:Label
var rows:Array[Button]=[]
var thumbnails:Array[TextureRect]=[]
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
func texture(id:String)->Texture2D:
	var path:="res://assets/career_tires/garage/"+id+".png"
	return load(path) if ResourceLoader.exists(path) else null
func _ready()->void:
	color=Color("#101820")
	mouse_filter=Control.MOUSE_FILTER_STOP
	var margin:=MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["top","bottom","left","right"]:margin.add_theme_constant_override("margin_"+edge,30)
	add_child(margin)
	var contents:=VBoxContainer.new()
	contents.add_theme_constant_override("separation",10)
	margin.add_child(contents)
	var top:=HBoxContainer.new()
	contents.add_child(top)
	var heading:=VBoxContainer.new()
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	top.add_child(heading)
	heading.add_child(label("TIRE CHAOS    /    CAREER COLLECTION",15,COPPER))
	heading.add_child(label("THE GARAGE",40,WHITE))
	overview=label("",19,ICE)
	overview.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	top.add_child(overview)
	var back:=Button.new()
	back.text="RETURN  [Esc]"
	button_skin(back)
	back.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	back.pressed.connect(hide)
	top.add_child(back)
	var stripe:=ColorRect.new()
	stripe.color=Color("#ae784e")
	stripe.custom_minimum_size.y=2
	contents.add_child(stripe)
	var body:=HBoxContainer.new()
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",22)
	contents.add_child(body)
	var collection:=VBoxContainer.new()
	collection.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	body.add_child(collection)
	collection.add_child(label("01   /   COLLECTION   ·   SELECT OR INSPECT",18,MUTED))
	catalog_scroll=ScrollContainer.new()
	catalog_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	catalog_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	catalog_scroll.follow_focus=true
	collection.add_child(catalog_scroll)
	tire_grid=GridContainer.new()
	tire_grid.columns=3
	tire_grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tire_grid.add_theme_constant_override("h_separation",10)
	tire_grid.add_theme_constant_override("v_separation",10)
	catalog_scroll.add_child(tire_grid)
	for i in Progress.TIRE_IDS.size():
		var spec:=Art.lookup(Progress.TIRE_IDS[i])
		var b:=Button.new()
		b.custom_minimum_size=Vector2(265,208)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.tooltip_text=spec.name
		button_skin(b)
		b.custom_minimum_size=Vector2(265,208)
		b.pressed.connect(func():_inspect(i,true))
		tire_grid.add_child(b)
		rows.append(b)
		var inset:=MarginContainer.new()
		inset.mouse_filter=Control.MOUSE_FILTER_IGNORE
		b.add_child(inset)
		inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for edge in ["top","bottom","left","right"]:inset.add_theme_constant_override("margin_"+edge,9)
		var card:=VBoxContainer.new()
		card.mouse_filter=Control.MOUSE_FILTER_IGNORE
		card.add_theme_constant_override("separation",0)
		inset.add_child(card)
		var status:=label("",13,ICE)
		card.add_child(status)
		statuses.append(status)
		var pic:=TextureRect.new()
		pic.mouse_filter=Control.MOUSE_FILTER_IGNORE
		pic.texture=texture(Progress.TIRE_IDS[i])
		pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.size_flags_vertical=Control.SIZE_EXPAND_FILL
		card.add_child(pic)
		thumbnails.append(pic)
		card.add_child(label(spec.name.to_upper(),18,WHITE))
		card.add_child(label("%s   ·   %.2f kg"%[spec.size,float(spec.mass)],13,MUTED))
	for i in rows.size():
		if i>=3:rows[i].focus_neighbor_top=rows[i-3].get_path()
		if i+3<rows.size():rows[i].focus_neighbor_bottom=rows[i+3].get_path()
		if i%3>0:rows[i].focus_neighbor_left=rows[i-1].get_path()
		if i%3<2:rows[i].focus_neighbor_right=rows[i+1].get_path()
	var hero:=VBoxContainer.new()
	hero.custom_minimum_size.x=455
	hero.add_theme_constant_override("separation",6)
	body.add_child(hero)
	hero_rank=label("",16,COPPER)
	hero.add_child(hero_rank)
	hero_name=label("",29,WHITE)
	hero.add_child(hero_name)
	hero_size=label("",15,MUTED)
	hero.add_child(hero_size)
	if OS.has_feature("web") or DisplayServer.get_name()=="headless":
		hero_image=TextureRect.new()
		hero_image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		hero_image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hero_image.custom_minimum_size.y=280
		hero_image.size_flags_vertical=Control.SIZE_EXPAND_FILL
		hero.add_child(hero_image)
	else:
		hero_studio=Studio.new()
		hero_studio.size_flags_vertical=Control.SIZE_EXPAND_FILL
		hero.add_child(hero_studio)
	for metric in ["MASS  /  LOG SCALE","DIAMETER","GRIP  /  GAME COMPOUND"]:
		var line:=HBoxContainer.new()
		var tag:=label(metric,13,MUTED)
		tag.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		line.add_child(tag)
		var number:=label("",16,WHITE)
		line.add_child(number)
		hero_numbers.append(number)
		hero.add_child(line)
		var gauge:=ProgressBar.new()
		gauge.max_value=1
		gauge.show_percentage=false
		gauge.custom_minimum_size.y=7
		gauge.add_theme_stylebox_override("background",style(Color("#293743"),Color.TRANSPARENT,0,3))
		gauge.add_theme_stylebox_override("fill",style(COPPER if metric.begins_with("MASS") else ICE,Color.TRANSPARENT,0,3))
		hero.add_child(gauge)
		hero_gauges.append(gauge)
	hero_gate=label("",15,MUTED)
	hero_gate.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	hero_gate.custom_minimum_size.y=42
	hero.add_child(hero_gate)
	hero_action=Button.new()
	button_skin(hero_action,true)
	hero_action.pressed.connect(func():_inspect(inspected,true))
	hero.add_child(hero_action)
	var line:=HSeparator.new()
	contents.add_child(line)
	var controls:=HBoxContainer.new()
	controls.add_theme_constant_override("separation",12)
	contents.add_child(controls)
	controls.add_child(label("02   /   NEXT DESCENT",18,COPPER))
	mode_picker=OptionButton.new()
	for n in Runtime.MODES:mode_picker.add_item(n)
	button_skin(mode_picker)
	mode_picker.item_selected.connect(func(_i:int):_refresh_stages())
	controls.add_child(mode_picker)
	stage_picker=OptionButton.new()
	stage_picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	stage_picker.fit_to_longest_item=false
	for n in Progress.STAGE_NAMES:stage_picker.add_item(n)
	button_skin(stage_picker)
	controls.add_child(stage_picker)
	var load_button:=Button.new()
	load_button.text="LOAD MOUNTAIN  →"
	button_skin(load_button,true)
	load_button.pressed.connect(func():
		if game._career_set_stage(stage_picker.selected,mode_picker.selected):hide())
	controls.add_child(load_button)
	mode_note=label("",14,MUTED)
	contents.add_child(mode_note)
	hide()
func toggle()->void:
	if visible:hide()
	else:
		inspected=-1
		show()
		refresh()
		rows[inspected].grab_focus()
		catalog_scroll.ensure_control_visible(rows[inspected])
func _can_equip(id:String)->bool:
	return game.state=="READY" and game.career.stage_choice<0 and game.shots>=game.MAX_SHOTS and game.career.progress.can_select_tire_for_mode(id,game.career.mode)
func _inspect(index:int,equip:bool)->void:
	if index<0 or index>=rows.size():return
	inspected=index
	var id:String=Progress.TIRE_IDS[index]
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
		thumbnails[i].modulate=Color.WHITE if earned else Color(.76,.80,.85,.96)
		b.tooltip_text=p.tire_gate_text(id)
	if inspected<0:inspected=Progress.TIRE_IDS.find(selected)
	var id:String=Progress.TIRE_IDS[inspected]
	var s:=Art.lookup(id)
	hero_name.text=s.name.to_upper()
	hero_rank.text="%02d  /  %s"%[inspected+1,"LEGENDARY MASTERY" if inspected>=12 else ("HEAVY CAREER" if inspected>=6 else "EARLY CAREER")]
	hero_size.text="%s   ·   %.3f m width"%[s.size,float(s.width)]
	if hero_studio and is_visible_in_tree():hero_studio.display_tire(id)
	if hero_image:hero_image.texture=texture(id)
	hero_numbers[0].text="%.2f kg"%float(s.mass)
	hero_numbers[1].text="%.3f m"% (float(s.radius)*2.0)
	hero_numbers[2].text="%.2f μ"%Runtime.FRICTION[inspected]
	var targets:=[log(float(s.mass)/.36+1.0)/log(4700.0/.36+1.0),float(s.radius)*2.0/4.0,Runtime.FRICTION[inspected]/1.1]
	if _gauge_tween:_gauge_tween.kill()
	var settings:=get_node_or_null("/root/PlayerSettings")
	if settings and bool(settings.values.get("reduce_motion",false)):
		for i in targets.size():hero_gauges[i].value=clampf(targets[i],0,1)
	else:
		_gauge_tween=create_tween().set_parallel(true)
		for i in targets.size():_gauge_tween.tween_property(hero_gauges[i],"value",clampf(targets[i],0,1),.23).set_trans(Tween.TRANS_CUBIC)
	var equipped:=id==selected
	var earned:=p.can_select_tire(id)
	hero_gate.text=p.tire_gate_text(id)
	if earned and not _can_equip(id) and not equipped:hero_gate.text="Available between runs in eligible modes" if p.developer_sandbox else "Earned • available between runs in eligible modes"
	hero_action.text="✓  EQUIPPED" if equipped else ("EQUIP TIRE" if _can_equip(id) else ("UNAVAILABLE IN THIS MODE" if earned else "LOCKED  /  EARN TO EQUIP"))
	hero_action.disabled=equipped or not _can_equip(id)
func _refresh_stages()->void:
	var mode:=mode_picker.selected
	var p:Runtime.Progress=game.career.progress
	var first:=-1
	for i in Progress.STAGE_IDS.size():
		var available:bool=p.stage_available(i,mode)
		stage_picker.set_item_disabled(i,not available)
		if available and first<0:first=i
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
		stage_picker.set_item_text(i,row)
	if first>=0 and stage_picker.is_item_disabled(stage_picker.selected):
		stage_picker.select(p.recommended_stage(mode))
func refresh()->void:
	var p:Runtime.Progress=game.career.progress
	var mode:int=game.career.mode
	overview.text="%02d / 15 EARNED   ·   %02d / 18 CLEAN MEDALS"%[p.available_tires().size(),p.clean_stars.reduce(func(a,b):return a+b,0)]
	mode_note.text="CLEAN TOUR • Complete all six at 2+ clean stars to earn mastery."
	if p.mastery_unlocked():
		mode_note.text="MASTERY • %d / %d equips earned • car+ only • select one in launch controls."%[p.earned_abilities().size(),Progress.ABILITY_IDS.size()]
	if p.developer_sandbox:
		overview.text="DEV MODE  ·  ALL 15 TIRES  /  6 MOUNTAINS"
		mode_note.text="TEST SANDBOX • No career awards or local records. Type CHAOSDEV again here to restore your real career."
	mode_picker.set_item_disabled(Progress.Mode.CAREER,p.developer_sandbox)
	mode_picker.set_item_disabled(Progress.Mode.MASTERY,p.developer_sandbox or not p.mastery_unlocked())
	mode_picker.set_item_text(Progress.Mode.PRACTICE,"DEV SANDBOX (no records)" if p.developer_sandbox else Runtime.MODES[Progress.Mode.PRACTICE])
	mode_picker.select(mode)
	stage_picker.select(game.biome)
	_refresh_stages()
	if inspected<0 or _last_selected!=game.career.selected_id:inspected=Progress.TIRE_IDS.find(game.career.selected_id)
	_last_selected=game.career.selected_id
	_refresh_cards()
