class_name FreeExploreChoice
extends HBoxContainer
## Atlas-only picker: no native PopupMenu or window focus dependency.
## Preserve OptionButton's programmatic select/item_selected semantics.
signal item_selected(index:int)
signal list_requested(choice:FreeExploreChoice)
var items:Array[String]=[]
var metadata:Array=[]
var item_count:int:
	get:return items.size()
var selected:=-1
var disabled:=false:
	set(value):
		disabled=value
		_refresh()
var previous_button:Button
var open_button:Button
var next_button:Button

func _ready()->void:
	add_theme_constant_override("separation",6)
	previous_button=_make_button("‹",Vector2(42,44));add_child(previous_button)
	open_button=_make_button("Choose",Vector2(120,44));open_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;open_button.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;add_child(open_button)
	next_button=_make_button("›",Vector2(42,44));add_child(next_button)
	previous_button.tooltip_text="Previous choice"
	next_button.tooltip_text="Next choice"
	previous_button.pressed.connect(func():_step(-1))
	next_button.pressed.connect(func():_step(1))
	open_button.pressed.connect(func():if not disabled:list_requested.emit(self))
	_refresh()
func _make_button(caption:String,minimum:Vector2)->Button:
	var b:=Button.new();b.text=caption;b.custom_minimum_size=minimum;b.focus_mode=Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size",19)
	for state in ["normal","hover","pressed","focus","disabled"]:
		var box:=StyleBoxFlat.new();box.bg_color=Color("#22343f") if state in ["normal","disabled"] else Color("#354e55")
		box.border_color=Color("#b7cfc9") if state=="focus" else Color("#4c6871")
		box.set_border_width_all(2 if state=="focus" else 1);box.set_corner_radius_all(7)
		if state=="disabled":box.bg_color=Color("#19232c");box.border_color=Color("#344149")
		b.add_theme_stylebox_override(state,box)
	return b
func add_item(title:String)->void:
	items.append(title);metadata.append(null)
	if selected<0:selected=0
	_refresh()
func set_item_metadata(index:int,value:Variant)->void:
	if index>=0 and index<item_count:metadata[index]=value
func get_item_metadata(index:int)->Variant:
	return metadata[index] if index>=0 and index<item_count else null
func get_item_text(index:int)->String:
	return items[index] if index>=0 and index<item_count else ""
func select(index:int)->void:
	if index>=0 and index<item_count:selected=index
	elif index==-1:selected=-1
	_refresh()
func choose(index:int)->void:
	if disabled or index<0 or index>=item_count:return
	if selected==index:return
	select(index);item_selected.emit(index)
func _step(delta:int)->void:
	if item_count>0:choose(posmod(selected+delta,item_count))
func _refresh()->void:
	if not is_instance_valid(open_button):return
	open_button.disabled=disabled or item_count==0;previous_button.disabled=disabled or item_count<2;next_button.disabled=previous_button.disabled
	# Open the full Atlas list, not a native dropdown. This exact arrow is
	# in the already bundled UI font coverage; the old ▾ was not.
	open_button.text=("%s  →"%get_item_text(selected)) if selected>=0 else "Choose"
	open_button.tooltip_text=("%s (%d / %d). Open the full list."%[get_item_text(selected),selected+1,item_count]) if selected>=0 else "Open the full list."
