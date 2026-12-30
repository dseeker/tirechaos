extends SceneTree
## Actual un-emulated ScreenTouch/Drag on visible public Ring controls.
## Headless logical geometry is not physical iPad or browser evidence.
var checks:=0
var bad:=0
var expected:=false
var width:=720
var height:=400
var rows:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func check(v:bool,s:String)->void:
	checks+=1;bad+=int(not v);print("PASS " if v else "FAIL ",s)
func frames(n:=3)->void:
	for i in n:await process_frame
func touch(p:Vector2,index:int,pressed:bool,canceled:=false)->void:
	var e:=InputEventScreenTouch.new()
	e.position=p;e.index=index;e.pressed=pressed;e.canceled=canceled
	root.push_input(e,true)
	await frames(2)
func drag(p:Vector2,index:int,relative:Vector2)->void:
	var e:=InputEventScreenDrag.new()
	e.position=p;e.index=index;e.relative=relative
	root.push_input(e,true)
	await frames(2)
func visible_rect(c:Control)->Rect2:
	var r:=c.get_global_rect().intersection(root.get_visible_rect())
	var node:=c.get_parent()
	while node is Control:
		if node.clip_contents or node is ScrollContainer:r=r.intersection(node.get_global_rect())
		node=node.get_parent()
	return r
func tap(c:Control,index:=0)->bool:
	if not is_instance_valid(c) or not c.is_visible_in_tree():
		check(false,"actual visible touch target exists");return false
	var r:=visible_rect(c)
	print("TOUCH TARGET ",c.name," ",c.get_global_rect()," clipped ",r)
	if r.size.x<44 or r.size.y<44:
		check(false,"actual visible touch area >=44 logical units "+str(c.name));return false
	await touch(r.get_center(),index,true)
	await touch(r.get_center(),index,false)
	return true
func button(parent:Node,label:String)->Button:
	for n in parent.get_children():
		if n is Button and n.text==label:return n
		var nested:=button(n,label)
		if is_instance_valid(nested):return nested
	return null
func scroll_to(c:Control,scroll:ScrollContainer)->bool:
	for i in 12:
		if visible_rect(c).size.y>=44:return true
		var r:=visible_rect(scroll)
		if r.size.y<100:return false
		var sign_y:=1.0 if c.get_global_rect().position.y<r.position.y else -1.0
		var start:=r.get_center()
		var end:=start+Vector2(0,sign_y*r.size.y*.32)
		var before:=scroll.scroll_vertical
		await touch(start,9,true)
		await drag(end,9,end-start)
		await touch(end,9,false)
		print("TOUCH SCROLL ",i," ",before," -> ",scroll.scroll_vertical," target ",c.get_global_rect()," clipped ",visible_rect(c))
	return visible_rect(c).size.y>=44
func fits(c:Control,view:Rect2)->bool:
	return is_instance_valid(c) and c.is_visible_in_tree() and view.grow(1.).encloses(c.get_global_rect())
func measure(g:AdvancedTireTrials,label:String)->bool:
	var v:=root.get_visible_rect()
	var floor_size:float=root.get_node("ModeNavigation").touch_review.target_minimum()
	var reflow:=expected and v.size.x<900.
	var h:=g.timing_hud as GolfTimingHUD
	var dock:=g.trial_controls
	var names:=["aim","power","offset_minus","offset_plus","loft_input","loft_minus","loft_plus","charge","manual_launch"]
	var controls:Array[Control]=[h.aim_dial,h.power_meter,h.offset_minus,h.offset_plus,h.loft_input,h.loft_minus,h.loft_plus,h.charge_button,h.set_button]
	var all_inside:=fits(dock,v)
	var no_overlap:=true
	var rects:Dictionary={}
	for i in controls.size():
		var c:=controls[i]
		var r:=c.get_global_rect()
		all_inside=all_inside and fits(c,v) and dock.get_global_rect().grow(1.).encloses(r)
		rects[names[i]]=str(r)
		if expected:all_inside=all_inside and visible_rect(c).size.x>=floor_size and visible_rect(c).size.y>=floor_size
		for j in i:no_overlap=no_overlap and not r.grow(-.5).intersects(controls[j].get_global_rect().grow(-.5))
	var nav:Variant=root.get_node("ModeNavigation")
	var menu_clear:bool=fits(nav.main_menu_button,v) and not nav.main_menu_button.get_global_rect().intersects(dock.get_global_rect())
	var toggle:Control=nav.touch_review.get_node_or_null("TouchActionToggle")
	if is_instance_valid(toggle) and toggle.is_visible_in_tree():menu_clear=menu_clear and not toggle.get_global_rect().intersects(dock.get_global_rect())
	var actual_parent:=h.loft_box.get_parent()
	var stage_panel:=g.top_label.get_parent().get_parent() as Control
	var score_panel:=g.score_label.get_parent().get_parent() as Control
	var shell:=h.get_child(0) as PanelContainer
	print("RING ACTUAL RECT DETAIL ",JSON.stringify({"label":label,"viewport":str(v),"dock":str(dock.get_global_rect()),"stage_header":str(stage_panel.get_global_rect()),"score_header":str(score_panel.get_global_rect()),"stage_header_min":str(stage_panel.get_combined_minimum_size()),"score_header_min":str(score_panel.get_combined_minimum_size()),"timing_root":str(h.get_global_rect()),"timing_root_min":str(h.get_combined_minimum_size()),"timing_shell":str(shell.get_global_rect()),"timing_shell_min":str(shell.get_combined_minimum_size()),"target_floor":floor_size,"stage_title":str((g.top_label.get_parent().get_child(0) as Label).get_global_rect()),"stage_label":str(g.top_label.get_global_rect()),"hint":str(g.input_hint.get_global_rect()),"score_label":str(g.score_label.get_global_rect()),"record_label":str(g.record_label.get_global_rect())}))
	if expected:
		var required_height:=maxf(184.0 if reflow else 166.0,shell.get_combined_minimum_size().y)
		check(is_equal_approx(h.custom_minimum_size.y,required_height) and h.get_global_rect().grow(1.0).encloses(shell.get_global_rect()),"actual direct Ring root advertises and contains original shell minimum "+label)
	if reflow:
		var header_clear:bool=not stage_panel.get_global_rect().intersects(dock.get_global_rect()) and not score_panel.get_global_rect().intersects(dock.get_global_rect())
		var header_gap:=dock.get_global_rect().position.y-maxf(stage_panel.get_global_rect().end.y,score_panel.get_global_rect().end.y)
		check(header_clear and dock.size.y<=v.size.y*.64 and (v.size.y>420.0 or header_gap>=4.0),"actual compact dock leaves header separate with short-screen margin and bounds height "+label)
		check(g.ring_short_header_applied==(v.size.y<=420.0),"actual short-only decorative header scope "+label)
		check(h.offset_minus.size.x>=floor_size and h.offset_minus.size.y>=floor_size and h.offset_plus.size.x>=floor_size and h.offset_plus.size.y>=floor_size and h.loft_input.size.y>=floor_size and h.loft_minus.size.x>=floor_size and h.loft_minus.size.y>=floor_size and h.loft_plus.size.x>=floor_size and h.loft_plus.size.y>=floor_size and h.set_button.size.y>=floor_size and h.power_meter.size.y>=floor_size,"actual compact pointer minimum targets measured floor "+label)
		check(not h.loft_caption.visible and h.loft_input.prefix=="LOFT","actual compact input retains visible loft identification without a second heading row "+label)
	else:
		check(not g.ring_short_header_applied and h.loft_caption.visible and h.loft_input.prefix=="" and (h.custom_minimum_size.y>=166. if expected else h.custom_minimum_size.y==166.) and h.power_meter.custom_minimum_size.y>=62.,"actual original wide control layout restored "+label)
	check(h.ring_compact_reflow==reflow and actual_parent==(h.power_column if reflow else h.control_row),"actual independent responsive policy and real existing loft parent "+label)
	check(all_inside,"actual "+label+" all aim/power/offset/loft/charge/manual-launch targets inside viewport and dock")
	check(no_overlap and menu_clear,"actual "+label+" pointer targets separate and universal navigation safe")
	check(h.loft_input.size.y>=34. and h.loft_plus.size.x>=floor_size and h.loft_plus.size.y>=32. and h.set_button.size.y>=40. and h.charge_button.size.y>=55.,"actual "+label+" usable pointer target sizes")
	rows.append({"label":label,"actual_view":str(v),"actual_dock":str(dock.get_global_rect()),"controls":rects,"reflow":h.ring_compact_reflow,"inside":all_inside,"no_overlap":no_overlap,"menu_clear":menu_clear,"power":g.power,"aim":g.aim,"offset":g.offset,"loft":g.pitch,"state":g.state,"shot":g.shot})
	return all_inside and no_overlap and menu_clear
func state_values(g:AdvancedTireTrials)->Array:return [g.power,g.aim,g.offset,g.pitch,g.state,g.shot,g.score]
func set_view(w:int,h:int)->void:
	root.content_scale_size=Vector2i(w,h)
	root.size=Vector2i(w,h)
	await frames(9)
func finish(g:AdvancedTireTrials,save_before:String)->void:
	var after:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	check(save_before==after,"ordinary career save bytes unchanged")
	print("RING COMPACT ACTUAL ",JSON.stringify({"width":width,"height":height,"expected":expected,"rows":rows,"actual_result":g.last_result if is_instance_valid(g) else {},"checks":checks,"failures":bad,"native_raster_proven":false}))
	quit(int(bad>0))

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if "--execute-ring-compact-touch-qa" not in args or OS.get_environment("TOUCH_JOURNEY_ISOLATED")!="1":
		quit(2);return
	for a in args:
		if a.begins_with("--ring-touch-width="):width=int(a.trim_prefix("--ring-touch-width="))
		if a.begins_with("--ring-touch-height="):height=int(a.trim_prefix("--ring-touch-height="))
	expected="--ring-compact-loft-hud" in args and "--no-ring-compact-loft-hud" not in args
	var narrow:=GolfTimingHUD.ring_touch_target_minima(44.,true)
	var enlarged:=GolfTimingHUD.ring_touch_target_minima(72.,true)
	var wide:=GolfTimingHUD.ring_touch_target_minima(44.,false)
	check(narrow.power_y==54. and narrow.manual_y==44. and narrow.offset==Vector2(44,44),"compact original base retained for logical44")
	check(enlarged.power_y>=72. and enlarged.manual_y>=72. and enlarged.charge_y>=72. and enlarged.offset.x>=72. and enlarged.offset.y>=72. and enlarged.loft_step.x>=72. and enlarged.loft_step.y>=72. and enlarged.loft_input.x>=72. and enlarged.loft_input.y>=72.,"larger measured floor never reduced by compact policy")
	check(wide.power_y==62. and wide.loft_input.x==170. and wide.loft_step.x==80.,"wide restoration retains original bases")
	check(ExperimentalFeatures.runtime_requested(&"ring_compact_loft_hud")==expected,"exact startup Ring feature scope and negative")
	var nav:Variant=root.get_node("ModeNavigation")
	check(ExperimentalFeatures.runtime_requested(&"touch_first_controls") and is_instance_valid(nav.touch_review) and not Input.emulate_mouse_from_touch and not Input.emulate_touch_from_mouse,"actual direct touch profile, no emulated input")
	var before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	if bad>0:finish(null,before);return
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	await set_view(width,height)
	check(root.get_visible_rect().size==Vector2(width,height),"actual requested logical viewport")
	if change_scene_to_file("res://scenes/tire_lab.tscn")!=OK:check(false,"real menu scene");finish(null,before);return
	await scene_changed;await frames(6)
	if not await tap(nav.main_menu_button):finish(null,before);return
	check(nav.hub.visible and paused,"actual raw touch opens public Hub")
	var card:Control=nav.hub.cards[7]
	if not await scroll_to(card,nav.hub.scroll) or not await tap(card):check(false,"actual raw scroll and tap reach Ring card");finish(null,before);return
	var g:AdvancedTireTrials=null
	for i in 300:
		await process_frame
		if current_scene is AdvancedTireTrials and current_scene.scene_file_path=="res://scenes/ring_toss.tscn":g=current_scene as AdvancedTireTrials;break
	if g==null:check(false,"actual Ring scene loaded");finish(g,before);return
	await frames(12)
	var h:=g.timing_hud as GolfTimingHUD
	check(g.state==AdvancedTireTrials.State.AIM and h.is_visible_in_tree() and not h.set_button.disabled and not g.launch_button.visible and g.power==g.power_slider.min_value and g.aim==0. and g.offset==0.,"actual minimum-power manual start")
	if not measure(g,"initial"):
		check(false,"no hidden control selection on inherited narrow RED");finish(g,before);return
	check(h.ring_touch_reflow_visited==(expected and width<900),"no compact target normalization outside actual visited active reflow (wide shell sizing is separate)")
	var initial:=state_values(g)
	if not await tap(h.loft_plus):finish(g,before);return
	check(g.pitch==float(initial[3])+1. and g.shot==0,"actual raw loft plus, no launch")
	if not await tap(h.loft_minus):finish(g,before);return
	check(g.pitch==float(initial[3]),"actual raw loft minus")
	if not await tap(h.offset_plus):finish(g,before);return
	check(g.offset>0.,"actual raw offset plus")
	if not await tap(h.offset_minus):finish(g,before);return
	check(is_zero_approx(g.offset),"actual raw offset minus centered")
	for i in 50:
		if g.pitch>=55.:break
		if not await tap(h.loft_plus):finish(g,before);return
	check(absf(g.pitch-55.)<.01 and absf(h.loft_input.value-55.)<.01,"actual raw loft sets 55 degrees")
	var r:=h.power_meter.get_global_rect()
	var fraction:=(10.75-h.power_min)/(h.power_max-h.power_min)
	var p:=r.position+Vector2(5.+fraction*(r.size.x-10.),r.size.y*.5)
	if not visible_rect(h.power_meter).has_point(p):check(false,"actual power target clipped");finish(g,before);return
	await touch(p,0,true);await touch(p,0,false)
	check(absf(g.power-10.75)<.01 and absf(h.power_value-10.75)<.01 and g.state==AdvancedTireTrials.State.AIM and g.shot==0,"actual raw authoritative power value and no auto launch")
	var intended:=state_values(g)
	if expected and width<900:
		var ids:=[h.loft_input.get_instance_id(),h.loft_plus.get_instance_id(),h.set_button.get_instance_id()]
		await set_view(960,540)
		check(measure(g,"resized-wide") and not h.ring_compact_reflow and state_values(g)==intended,"actual widening restores layout and values without launch")
		await set_view(width,height)
		check(measure(g,"resized-narrow") and state_values(g)==intended and ids==[h.loft_input.get_instance_id(),h.loft_plus.get_instance_id(),h.set_button.get_instance_id()],"same real controls survive narrow reflow")
	if bad>0:finish(g,before);return
	var launch_rect:=visible_rect(h.set_button)
	if launch_rect.size.x<44 or launch_rect.size.y<44:check(false,"actual visible launch target");finish(g,before);return
	await touch(launch_rect.get_center(),0,true)
	check(g.shot==0 and g.state==AdvancedTireTrials.State.AIM,"press alone does not release a tire")
	await touch(launch_rect.get_center(),0,false)
	check(g.state==AdvancedTireTrials.State.RUNNING and g.shot==1 and is_instance_valid(g.tire),"actual raw release accepted exactly one natural Ring toss")
	for i in 1800:
		await physics_frame
		if g.state==AdvancedTireTrials.State.RESULT:break
	check(g.state==AdvancedTireTrials.State.RESULT and g.last_result.get("landed",false) and g.last_result.distance<.20 and g.last_result.combo==1 and g.last_result.points==100 and g.score==100,"actual natural physical encirclement and score100 once")
	check(visible_rect(g.launch_button).size.y>=44 and not g.launch_button.disabled,"actual visible result Next")
	finish(g,before)
