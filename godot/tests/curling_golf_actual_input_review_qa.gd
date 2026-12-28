extends SceneTree
# Actual shared timing widget pointer, keyboard focus, deliberate physics.
# No solver, score, position or result injection. Recordless isolated captures.
var checks:=0
var bad:=0
var game:Node
var review:=false
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func frames(n:=6)->void:
	for i in n:await process_frame
func click(p:Vector2)->void:
	var m:=InputEventMouseMotion.new();m.position=p;m.global_position=p;root.push_input(m,true);await frames(2)
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new();e.position=p;e.global_position=p;e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0;e.pressed=pressed;root.push_input(e,true);await frames(1)
func key(code:Key)->void:
	for pressed in [true,false]:
		var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=pressed;root.push_input(e,true);await frames(2)
func full(c:Control)->bool:return c.is_visible_in_tree() and root.get_visible_rect().grow(1).encloses(c.get_global_rect())
func open_mode(path:String)->void:
	if is_instance_valid(game):root.remove_child(game);game.queue_free();await frames(2)
	game=load(path).instantiate();root.add_child(game);current_scene=game;await frames(8)
func ready()->void:
	var h:GolfTimingHUD=game.timing_hud
	var launch_before:int=game.shot
	check(game.state==0 and game.power==game.power_slider.min_value and game.aim==0. and game.offset==0. and h.power_value==game.power and h.angle_value==0. and h.launch_enabled,"actual initial/retry minimum and neutral input, shared meter/dial agree")
	for i in 120:await physics_frame
	check(game.shot==launch_before and game.state==0,"actual one-second untouched ready state never auto-launches")
	check(full(h.power_meter) and full(h.aim_dial) and full(h.set_button) and full(game.choice.picker),"actual power meter, dial, tire selector and manual launch fully visible")
func select_power(value:float)->void:
	var h:GolfTimingHUD=game.timing_hud;var p:=h.power_meter.get_global_rect()
	await click(Vector2(p.position.x+5.+(p.size.x-10.)*inverse_lerp(h.power_min,h.power_max,value),p.get_center().y))
	check(absf(game.power-value)<.13 and game.power==h.power_value,"actual pointer sets requested exact physical power")
func select_aim(value:float)->void:
	var h:GolfTimingHUD=game.timing_hud
	var d:=h.aim_dial;var rect:=d.get_global_rect();var g:Vector3=d.call("_geometry")
	var f:=inverse_lerp(h.angle_min,h.angle_max,value)
	var a:=lerpf(-PI*1.5 if d.full_circle else -PI,PI*.5 if d.full_circle else 0.,f)
	await click(rect.position+Vector2(g.x,g.y)+Vector2(cos(a),sin(a))*g.z*.8)
	check(absf(game.aim-value)<.26 and game.aim==h.angle_value,"actual dial sets deliberate physical heading")
func choose_tire(index:int)->void:
	var c:OptionButton=game.choice.picker;c.grab_focus();await key(KEY_ENTER);await frames(3)
	var pop:=c.get_popup();check(pop.visible,"actual tire popup opened by focused keyboard")
	await key(KEY_HOME)
	for i in 20:
		var old:=pop.get_focused_item()
		if old==index:break
		await key(KEY_DOWN if old<index else KEY_UP)
	check(pop.get_focused_item()==index,"actual tire popup focuses selected row")
	await key(KEY_ENTER);await frames(3)
func shot(tag:String)->void:
	var h:GolfTimingHUD=game.timing_hud;var n:int=game.shot;var desired:float=game.power;var aim:float=game.aim
	await click(h.set_button.get_global_rect().get_center());await frames(1)
	check(game.state==1 and game.shot==n+1,"actual pointer manual launch creates exactly one physical shot")
	check(not h.visible and game.choice.picker.disabled,"actual running controls hidden and tire picker disabled")
	for i in 4200:
		await physics_frame
		if game.state==2:break
	check(game.state==2,"actual natural terminal without result injection")
	var label:Label=game.hint_label if game is TireTrials else game.info_label
	print("ACTUAL_MODE_SHOT ",JSON.stringify({"mode":"curling" if game is TireTrials else "golf","tag":tag,"power":desired,"aim":aim,"result":game.last_result,"hint":label.text,"hint_visible":label.is_visible_in_tree()}))
func next_shot()->void:
	var b:Button=game.shot_button if game is TireTrials else game.launch_button
	check(full(b),"actual settled Next/Continue visible");await click(b.get_global_rect().get_center());await frames(4)
func run()->void:
	root.size=Vector2i(1280,720);root.content_scale_size=root.size
	review="--curling-score-feedback-review" in OS.get_cmdline_user_args() and "--no-curling-score-feedback-review" not in OS.get_cmdline_user_args()
	await open_mode("res://scenes/tire_curling.tscn");await ready();await shot("neutral-minimum")
	check(game.last_result.points==0 and game.last_result.distance>10.,"curling neutral minimum demonstrably not a free score")
	if review:check(game.hint_label.text.contains("STONE 0") and game.hint_label.text.contains("A +0") and game.hint_label.text.contains("B +0") and game.hint_label.text.contains("A LEAD SWING +0"),"actual neutral miss explains zero net score")
	await open_mode("res://scenes/tire_curling.tscn")
	await select_power(7.25);await shot("A-centre")
	var initial:Array=game.curling_score.duplicate();var stone:RigidBody3D=game.active_tire;var first_pos:=stone.position
	check(initial[0]==100 and initial[1]==0,"deliberate physical 7.25m/s A earns true centre")
	if review:check(game.hint_label.text.contains("STONE 100") and game.hint_label.text.contains("A +100") and game.hint_label.text.contains("B +0") and game.hint_label.text.contains("A LEAD SWING +100"),"actual centre result explains scoring and lead change")
	await next_shot();await ready();check(game.player==1 and game.stones.size()==1,"actual hot-seat handoff retains opposing scored stone")
	await select_power(8.);await shot("B-collision")
	check(stone.position.distance_to(first_pos)>.25 and game.curling_score==game._calculate_curling_scores(),"B genuinely displaces A, totals derived from physical ring positions")
	print("CURLING_TACTICAL_DELTA ",JSON.stringify({"before":initial,"after":game.curling_score,"active_stone_points":game.last_result.points,"hint":game.hint_label.text,"visible":game.hint_label.is_visible_in_tree()}))
	if review:
		check(game.hint_label.text.contains("STONE 100") and game.hint_label.text.contains("A -80") and game.hint_label.text.contains("B +100") and game.hint_label.text.contains("B LEAD SWING +180"),"actual collision result shows opposing loss, own gain and physical lead swing")
		for dimensions in [Vector2i(960,540),Vector2i(1280,720),Vector2i(1920,810)]:
			root.content_scale_size=dimensions;root.size=dimensions;await frames(6)
			var a:Control=game.hint_label;var b:Control=game.shot_button;var dock:Control=game.dock_panel
			check(full(a) and full(b) and dock.get_global_rect().grow(1.).encloses(a.get_global_rect()) and not a.get_global_rect().intersects(b.get_global_rect()),"actual two-line tactical feedback and Next fully visible without overlap "+str(dimensions))
			print("CURLING_SCORE_FEEDBACK_GEOMETRY ",JSON.stringify({"canvas":[dimensions.x,dimensions.y],"hint":[a.size.x,a.size.y],"dock":[dock.size.x,dock.size.y],"visible":full(a),"next_visible":full(b)}))
		root.content_scale_size=Vector2i(1280,720);root.size=root.content_scale_size;await frames(5)
	await next_shot();await choose_tire(1);check(game.choice.selected_id=="child_bike" and game.power==game.power_slider.min_value,"curling actual ordinary tire selection without pre-launch movement")
	if review:check(game.curling_score==[20,100] and not game.hint_label.is_visible_in_tree(),"Next retains real totals and hides stale result feedback")
	await open_mode("res://scenes/tire_golf.tscn");await ready();await shot("neutral-minimum")
	check(not game.last_result.reached and game.last_result.points==0,"golf neutral minimum demonstrably cannot auto-solve off-axis green")
	await open_mode("res://scenes/tire_golf.tscn");await select_power(9.);await select_aim(6.5);await shot("deliberate-green")
	check(game.last_result.reached and game.hole_strokes==1 and game.last_result.points>0,"deliberate physical aim reaches actual off-axis green")
	await next_shot();await ready();await choose_tire(1);check(game.choice.selected_id=="child_bike" and game.power_slider.max_value==13. and game.timing_hud.power_max==13.,"golf actual ordinary tire selection and shared meter min/cap")
	print("CURLING GOLF REAL INPUT QA %d assertions, %d failures"%[checks,bad]);quit(1 if bad>0 else 0)
