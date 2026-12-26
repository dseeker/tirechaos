extends SceneTree
# Focused layout and picker contract; native/Web user events are separate.
class Fixture extends Node3D:
	var state:="READY"
	func explore_stage_index()->int:return 0
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func layout(p:FreeExplorePanel,extent:Vector2)->void:
	p.size=extent;p._layout()
	for i in 4:await process_frame
func run()->void:
	var g:=Fixture.new();root.add_child(g)
	var p:=FreeExplorePanel.new();p.game=g;g.add_child(p);p.show()
	await layout(p,Vector2(1280,720))
	var bounds:=p.get_global_rect()
	check(bounds.encloses(p.zoom_slider.get_global_rect()) and bounds.encloses(p.fit_button.get_global_rect()),"1280x720 logical atlas zoom and full map accessible")
	check(bounds.encloses(p.cancel_button.get_global_rect()) and bounds.encloses(p.confirm_button.get_global_rect()),"1280x720 logical atlas return and confirm accessible")
	await layout(p,Vector2(960,540))
	bounds=p.get_global_rect()
	check(bounds.encloses(p.zoom_slider.get_global_rect()) and bounds.encloses(p.fit_button.get_global_rect()) and bounds.encloses(p.confirm_button.get_global_rect()),"960x540 logical map controls and confirmation accessible")
	await layout(p,Vector2(800,450))
	check(p.body.vertical and p.shell_scroll.get_v_scroll_bar().max_value>0 and p.controls_scroll.get_v_scroll_bar()!=null,"narrow atlas uses stacked layout and scrollable access rather than clipped controls")
	await layout(p,Vector2(1280,720))
	var picker:=p.tire_picker
	check(picker.item_count==15 and p.stage_picker.item_count==6,"full original career mountain and tire catalogue")
	var changes:Array[int]=[]
	picker.item_selected.connect(func(index):changes.append(index))
	picker.select(0);check(changes.is_empty() and picker.selected==0,"programmatic selection does not emit user choice")
	picker.open_button.pressed.emit();await process_frame
	check(is_instance_valid(p.choice_overlay) and p.choice_rows.size()==15,"same-layer list shows all tire options without native popup")
	p.choice_scroll.scroll_vertical=250;await process_frame
	check(picker.selected==0 and changes.is_empty(),"scrolling choice list never changes selection")
	p.choice_rows[14].pressed.emit();await process_frame
	check(picker.selected==14 and changes==[14] and not is_instance_valid(p.choice_overlay),"explicit item selects tire once and closes overlay")
	picker.previous_button.pressed.emit();await process_frame
	check(picker.selected==13 and changes==[14,13],"previous selection uses same exact choice signal")
	picker.disabled=true;picker.next_button.pressed.emit()
	check(picker.selected==13 and changes==[14,13],"disabled chooser cannot accept a selection")
	picker.disabled=false;picker.open_button.pressed.emit();await process_frame
	p.close();check(p.visible and not is_instance_valid(p.choice_overlay) and picker.selected==13,"Escape/back closes only open item list without changing selection")
	p.close();check(not p.visible,"next return closes atlas itself")
	print("FREE EXPLORATION RESPONSIVE QA ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
