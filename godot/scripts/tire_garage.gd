class_name TireGarage
extends ColorRect

# Resizable, usable 10-card garage overlay; locked cards remain visible with
# earn conditions. Clicking a card selects it in the actual game.
var game: Node3D
var grid: GridContainer
var title: Label
var cards: Array[Button]=[]
var card_labels: Array[Label]=[]

func _ready() -> void:
	color=Color(0.02,0.035,0.05,0.90)
	mouse_filter=Control.MOUSE_FILTER_STOP
	var margin:=MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["top","bottom"]: margin.add_theme_constant_override("margin_"+side,36)
	for side in ["left","right"]: margin.add_theme_constant_override("margin_"+side,50)
	add_child(margin)
	var column:=VBoxContainer.new()
	column.add_theme_constant_override("separation",10)
	margin.add_child(column)
	var bar:=HBoxContainer.new()
	column.add_child(bar)
	title=Label.new()
	title.text="TIRE GARAGE"
	title.add_theme_font_size_override("font_size",28)
	title.add_theme_color_override("font_color",Color("#ff793e"))
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	bar.add_child(title)
	var close:=Button.new()
	close.text="BACK TO MOUNTAIN"
	close.pressed.connect(hide)
	bar.add_child(close)
	var info:=Label.new()
	info.text="Earn tires by clearing stages. Practice gives you the complete roster. Select a tire for the next launch."
	info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	column.add_child(info)
	var scroll:=ScrollContainer.new()
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	grid=GridContainer.new()
	grid.columns=5
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",10)
	scroll.add_child(grid)
	for i in TireSpec.SPECS.size():
		var card:=Button.new()
		card.custom_minimum_size=Vector2(130,178)
		card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		card.text=""
		card.pressed.connect(func():
			game._select_tire(i)
			hide())
		grid.add_child(card)
		cards.append(card)
		var data:=VBoxContainer.new()
		data.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		data.offset_left=10
		data.offset_right=-10
		data.offset_top=10
		data.offset_bottom=-8
		data.mouse_filter=Control.MOUSE_FILTER_IGNORE
		card.add_child(data)
		var ring:=GarageTireEmblem.new()
		ring.index=i
		ring.custom_minimum_size=Vector2(64,54)
		ring.mouse_filter=Control.MOUSE_FILTER_IGNORE
		data.add_child(ring)
		var label:=Label.new()
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size",13)
		label.mouse_filter=Control.MOUSE_FILTER_IGNORE
		data.add_child(label)
		card_labels.append(label)
	hide()

func toggle() -> void:
	if visible:
		hide()
	elif game.state=="READY":
		refresh()
		show()

func refresh() -> void:
	if not is_instance_valid(title): return
	title.text="TIRE GARAGE  •  %d / 10 EARNED"%game.unlocked.size() if not game.practice_mode else "PRACTICE GARAGE  •  ALL TEN"
	for i in cards.size():
		var available:bool=game._tire_available(i)
		var selected:bool=game.tire_index==i
		var accent:=Color(TireSpec.ACCENTS[i])
		var card:=cards[i]
		var spec:Dictionary=TireSpec.SPECS[i]
		card.disabled=not available
		card_labels[i].text="%s\n%.0f kg  ·  Ø %.2f m\n%s\n%s"%[spec.name.to_upper(),spec.mass,spec.radius*2.0,TireSpec.DESCRIPTION[i],"SELECTED" if selected else ("AVAILABLE" if available else "CLEAR STAGE %d"%TireSpec.UNLOCK_STAGE[i])]
		card_labels[i].modulate=Color.WHITE if available else Color("#8f9da4")
		for s in ["normal","hover","pressed","disabled","focus"]:
			var style:=StyleBoxFlat.new()
			style.bg_color=Color("#152633") if available else Color("#102029")
			if s=="hover" or s=="pressed": style.bg_color=Color("#244456")
			style.border_color=accent if selected or s=="hover" else accent.darkened(0.5 if available else 0.75)
			style.set_border_width_all(3 if selected else 1)
			style.set_corner_radius_all(8)
			card.add_theme_stylebox_override(s,style)

class GarageTireEmblem extends Control:
	var index:int
	func _draw() -> void:
		var col:=Color(TireSpec.ACCENTS[index])
		var c:=Vector2(size.x*0.5,26)
		var r:=23.0
		draw_circle(c,r,Color("#060c12"))
		draw_arc(c,r-4,0,TAU,48,col.darkened(0.3),7,true)
		draw_arc(c,11,0,TAU,48,col,2,true)
		var tread:float=TireSpec.SPECS[index].tread
		for j in 16:
			var a:=TAU*j/16.0
			var dir:=Vector2(cos(a),sin(a))
			if tread>0: draw_line(c+dir*16,c+dir*23+dir.orthogonal()*2,col,2,true)
