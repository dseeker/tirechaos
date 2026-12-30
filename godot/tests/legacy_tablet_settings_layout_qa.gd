extends SceneTree
## Actual engine geometry and original-control-only unit fixture.
## Native headless cannot prove dedicated Web activation or real CSS touch.
const Layout=preload("res://scripts/legacy_tablet_settings_layout.gd")
var checks:=0
var failures:=0
var callbacks:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func run()->void:
	check(Layout.requested_for(true,false,true),"dedicated touch-capable Web legacy only when direct touch not requested")
	check(not Layout.requested_for(true,true,true) and not Layout.requested_for(false,true,true) and not Layout.requested_for(false,false,true),"dedicated active-direct and ordinary/native do not opt into legacy layout")
	check(not Layout.requested_for(true,false,false),"dedicated mouse-only visual review retains original layout")
	check(not Layout.requested_for(true,false,true,true),"explicit diagnostic negative preserves original legacy geometry")
	check(not Layout.active() and Layout.actual_touch_points()==0,"native actual runtime has no browser capability or dedicated Web legacy layout")
	var measured:=Transform2D(Vector2(1.475,0),Vector2(0,1.474444),Vector2(0,157))
	var witness:=Layout.from_geometry(measured,Vector2(1180,820),Vector2(2360,1640))
	check(witness.qualified and is_equal_approx(witness.css_per_logical,.737222) and witness.minimum_logical==63.0,"actual official source-scale geometry requires 63 logical with snap margin")
	check(30.0*witness.css_per_logical<44.0 and witness.minimum_logical*witness.css_per_logical>=46.0,"reported old 30 logical fails; computed minimum clears CSS target")
	var shifted:=measured;shifted.origin=Vector2(300,120)
	check(Layout.from_geometry(shifted,Vector2(1180,820),Vector2(2360,1640))==witness,"actual letterbox translation does not change length")
	var portrait:=Layout.from_geometry(Transform2D(Vector2(1.0,0),Vector2(0,1.0),Vector2.ZERO),Vector2(820,1180),Vector2(1640,2360))
	check(portrait.qualified and portrait.minimum_logical==92.0,"larger backing relative to actual CSS scales logical targets")
	var skewed:=Layout.from_geometry(Transform2D(Vector2(1,0),Vector2(.6,1),Vector2.ZERO),Vector2(800,600),Vector2(800,600))
	check(skewed.qualified and skewed.css_per_logical<1.0 and skewed.minimum_logical>46.0,"conservative shortest principal scale for shear")
	check(not Layout.from_geometry(Transform2D.IDENTITY,Vector2.ZERO,Vector2(100,100)).qualified and not Layout.from_geometry(Transform2D.IDENTITY,Vector2(800,600),Vector2.ZERO).qualified,"invalid zero geometry unqualified")
	check(not Layout.from_geometry(Transform2D(Vector2.ZERO,Vector2(0,1),Vector2.ZERO),Vector2(800,600),Vector2(800,600)).qualified,"singular transform unqualified")
	var was_mouse:=Input.emulate_mouse_from_touch
	var was_touch:=Input.emulate_touch_from_mouse
	var container:=VBoxContainer.new()
	root.add_child(container)
	var entry:=Button.new();entry.text="SETTINGS";entry.custom_minimum_size=Vector2(78,30)
	entry.pressed.connect(func():callbacks+=1)
	container.add_child(entry)
	var slider:=HSlider.new();slider.custom_minimum_size=Vector2(255,32);slider.step=.01;slider.value=.5
	slider.value_changed.connect(func(_value:float):callbacks+=1)
	container.add_child(slider)
	var option:=OptionButton.new();option.custom_minimum_size=Vector2(330,42);option.add_item("Performance");option.add_item("Balanced");option.add_item("Full quality")
	option.item_selected.connect(func(_i:int):callbacks+=1)
	container.add_child(option)
	var check_button:=CheckButton.new();check_button.custom_minimum_size=Vector2(140,46)
	check_button.toggled.connect(func(_on:bool):callbacks+=1)
	container.add_child(check_button)
	var label:=Label.new();label.custom_minimum_size=Vector2(7,9);container.add_child(label)
	var ids:=[entry.get_instance_id(),slider.get_instance_id(),option.get_instance_id(),check_button.get_instance_id()]
	check(is_equal_approx(slider.value,.5) and callbacks==0,"fixture real slider supports intended fractional initial state before layout")
	var selected_before:=option.selected
	Layout.apply_tree(container,float(witness.minimum_logical))
	await process_frame
	check(entry.custom_minimum_size==Vector2(78,63) and slider.custom_minimum_size==Vector2(255,63) and option.custom_minimum_size==Vector2(330,63) and check_button.custom_minimum_size==Vector2(140,63),"actual original Control nodes grow only where required")
	check(option.get_popup().get_theme_constant("v_separation")>=63 and option.item_count==3,"actual original popup row hit spacing grows, item count remains")
	check(label.custom_minimum_size==Vector2(7,9),"non-interactive labels unchanged")
	Layout.apply_tree(container,float(portrait.minimum_logical))
	await process_frame
	check(entry.custom_minimum_size==Vector2(92,92) and check_button.custom_minimum_size==Vector2(140,92),"actual resized CSS target updates original controls")
	Layout.apply_tree(container,44.0)
	await process_frame
	check(entry.custom_minimum_size==Vector2(78,44) and slider.custom_minimum_size==Vector2(255,44) and option.custom_minimum_size==Vector2(330,44) and check_button.custom_minimum_size==Vector2(140,46),"actual larger CSS surface restores original allowable minima")
	check(option.get_popup().get_theme_constant("v_separation")>=44 and callbacks==0 and is_equal_approx(slider.value,.5) and option.selected==selected_before and not check_button.button_pressed,"actual layout changes never invoke original input/persistence signals")
	check(ids==[entry.get_instance_id(),slider.get_instance_id(),option.get_instance_id(),check_button.get_instance_id()] and entry.get_signal_connection_list("pressed").size()==1,"same original controls and callbacks")
	check(Input.emulate_mouse_from_touch==was_mouse and Input.emulate_touch_from_mouse==was_touch,"actual input emulation unchanged")
	print("LEGACY TABLET SETTINGS GEOMETRY QA ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
