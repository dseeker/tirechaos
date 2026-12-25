extends ColorRect
## Dedicated career UI; no legacy tire index shortcuts or powered practice bypass.
const Runtime=preload("res://scripts/career_runtime.gd")
const Progress=Runtime.Progress
const Art=Runtime.Art
var game:Node3D
var tire_grid:VBoxContainer
var stage_picker:OptionButton
var mode_picker:OptionButton
var overview:Label
var mode_note:Label
var rows:Array[Button]=[]
func _ready()->void:
	color=Color("#101b24")
	mouse_filter=Control.MOUSE_FILTER_STOP
	var margin:=MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["top","bottom","left","right"]: margin.add_theme_constant_override("margin_"+edge,36)
	add_child(margin)
	var contents:=VBoxContainer.new()
	contents.add_theme_constant_override("separation",10)
	margin.add_child(contents)
	var top:=HBoxContainer.new()
	contents.add_child(top)
	var title:=label("TIRE CHAOS  /  REALISTIC CAREER GARAGE",32,Color("#f5d397"))
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var back:=Button.new()
	back.text="RETURN  [Esc]"
	back.pressed.connect(hide)
	top.add_child(back)
	overview=label("",19,Color("#b2e9d8"))
	contents.add_child(overview)
	var controls:=HBoxContainer.new()
	controls.add_theme_constant_override("separation",15)
	contents.add_child(controls)
	mode_picker=OptionButton.new()
	for n in Runtime.MODES:mode_picker.add_item(n)
	mode_picker.item_selected.connect(func(_i:int):_refresh_stages())
	controls.add_child(mode_picker)
	stage_picker=OptionButton.new()
	for n in Progress.STAGE_NAMES:stage_picker.add_item(n)
	controls.add_child(stage_picker)
	var load_button:=Button.new()
	load_button.text="LOAD MOUNTAIN"
	load_button.pressed.connect(func():
		if game._career_set_stage(stage_picker.selected,mode_picker.selected):hide())
	controls.add_child(load_button)
	mode_note=label("Physical ladder • earn one optional equip in mastery • clean tour always power-free",15,Color("#99aeba"))
	contents.add_child(mode_note)
	var scroll:=ScrollContainer.new()
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	contents.add_child(scroll)
	tire_grid=VBoxContainer.new()
	tire_grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tire_grid.add_theme_constant_override("separation",6)
	scroll.add_child(tire_grid)
	for i in Progress.TIRE_IDS.size():
		var b:=Button.new()
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y=48
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():game._select_tire(i))
		tire_grid.add_child(b)
		rows.append(b)
	hide()
func label(s:String,size:int,c:Color)->Label:
	var l:=Label.new()
	l.text=s
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",c)
	return l
func toggle()->void:
	if visible:hide()
	else:
		refresh()
		show()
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
	overview.text="%d / 15 earned  •  Clean medals %d / 18  •  Mastery %s"%[p.available_tires().size(),p.clean_stars.reduce(func(a,b):return a+b,0),"OPEN" if p.mastery_unlocked() else "LOCKED"]
	mode_note.text="CLEAN TOUR • Complete all six at 2+ clean stars to earn mastery."
	if p.mastery_unlocked():
		mode_note.text="MASTERY • %d / %d equips earned • car+ only • select one in launch controls."%[p.earned_abilities().size(),Progress.ABILITY_IDS.size()]
	mode_picker.set_item_disabled(Progress.Mode.MASTERY,not p.mastery_unlocked())
	mode_picker.select(mode)
	stage_picker.select(game.biome)
	_refresh_stages()
	for i in rows.size():
		var id:String=Progress.TIRE_IDS[i]
		var s:=Art.lookup(id)
		var b:=rows[i]
		b.text="%02d   %s   ·   %s   ·   %.3f m OD   ·   %.2f kg   /   %s"%[i+1,s.name,s.size,float(s.radius)*2.0,float(s.mass),p.tire_gate_text(id)]
		if id==game.career.selected_id:b.text="▶ "+b.text
		b.disabled=game.state!="READY" or game.career.stage_choice>=0 or not p.can_select_tire_for_mode(id,mode)
