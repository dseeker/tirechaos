extends SceneTree
# Actual Creator scene, actual dropdown/focused keyboard/pointer, physical launch.
# No force/position/score injection or calling launch directly.
const Runtime=preload("res://scripts/career_runtime.gd")
var checks:=0
var bad:=0
var game:ChaosCreator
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
func reveal(c:Control)->void:
	game.editor_scroll.ensure_control_visible(c);await frames(7)
func full(c:Control)->bool:
	return c.is_visible_in_tree() and root.get_visible_rect().grow(1).encloses(c.get_global_rect()) and game.editor_scroll.get_global_rect().grow(1).encloses(c.get_global_rect())
func choose(c:OptionButton,index:int)->void:
	await reveal(c);c.grab_focus();await key(KEY_ENTER);await frames(3)
	var popup:=c.get_popup()
	check(popup.visible and c.has_focus(),"actual tire dropdown keyboard focus and visible popup")
	await key(KEY_HOME)
	for attempt in 20:
		var old:=popup.get_focused_item()
		if old==index:break
		await key(KEY_DOWN if old<index else KEY_UP)
	check(popup.get_focused_item()==index,"actual dropdown keyboard selects requested tire row")
	await key(KEY_ENTER);await frames(4)
func slider(title:String)->HSlider:
	for child in game.find_children("*","HSlider",true,false):
		var i:int=child.get_index()
		if i>0:
			var prev:Node=child.get_parent().get_child(i-1)
			if prev is Label and prev.text.begins_with(title):return child
	return null
func label_for(s:HSlider)->Label:return s.get_parent().get_child(s.get_index()-1) as Label
func max_power(c:Control)->void:
	await reveal(c);check(full(c),"actual power control fully visible")
	var r:=c.get_global_rect()
	await click(Vector2(r.end.x-2,r.get_center().y))
func point_heading(c:Control,degree:float)->void:
	await reveal(c);check(full(c),"actual heading control fully visible")
	var r:=c.get_global_rect()
	if c is HSlider:
		await click(Vector2(lerpf(r.position.x+7,r.end.x-7,(degree+180.)/360.),r.get_center().y))
	else:
		var g:Vector3=c.call("_geometry")
		await click(r.position+Vector2(g.x,g.y)+Vector2(sin(deg_to_rad(degree)),-cos(deg_to_rad(degree)))*g.z*.8)
	await frames(2)
func snapshot(step:String,power_value:HSlider,heading_value:HSlider)->void:
	var data:Dictionary={"step":step,"tire_id":game.choice.selected_id,"power_model":game.power,"slider_value":power_value.value,"slider_max":power_value.max_value,"heading":game.heading,"heading_slider":heading_value.value,"launches":game.launches,"running":game.running,"layout":game.layout.size(),"mass":game.tire.mass if is_instance_valid(game.tire) else 0.}
	if is_instance_valid(game.tire):data["velocity"]=[game.tire.linear_velocity.x,game.tire.linear_velocity.y,game.tire.linear_velocity.z]
	print("CREATOR_LAUNCH_CONTROL ",JSON.stringify(data))
func run()->void:
	root.size=Vector2i(1280,720);root.content_scale_size=root.size
	var active_expected:bool="--creator-launch-controls-review" in OS.get_cmdline_user_args() and "--no-creator-launch-controls-review" not in OS.get_cmdline_user_args()
	var saved_hash:=""
	if active_expected:
		# Isolated writable fixture only. Creator may load, never write it.
		var profile:=Runtime.Progress.new();profile.save_profile()
		saved_hash=FileAccess.get_sha256(Runtime.Progress.SAVE_PATH)
	game=load("res://scenes/chaos_creator.tscn").instantiate()
	root.add_child(game);current_scene=game;await frames(8)
	var args:=OS.get_cmdline_user_args()
	var active:bool="--creator-launch-controls-review" in args and "--no-creator-launch-controls-review" not in args
	var developer:bool="--dev-trial-tires" in args
	var id:="ultra_mining_truck" if developer else "child_bike"
	var index:=Runtime.Progress.TIRE_IDS.find(id)+1
	var pow:=slider("POWER / M/S")
	var aim:=slider("HEADING / DEG")
	check(is_instance_valid(pow) and is_instance_valid(aim),"actual legacy Range model remains available")
	check(game.power==2.0 and game.heading==0.0 and game.choice.selected_id.is_empty() and not game.running,"neutral/minimum intentional launch startup")
	var meter:Control=game.find_child("CreatorPowerMeter",true,false) if active else pow
	var dial:Control=game.find_child("CreatorAimDial",true,false) if active else aim
	check(is_instance_valid(meter) and is_instance_valid(dial),"actual visible launch controls exist")
	await choose(game.choice.picker,index)
	check(game.choice.selected_id==id and game.legacy_picker.disabled,"actual real tire picker changes selected class and disables legacy selector")
	var spec:Dictionary=game.selected_spec()
	var cap:float=spec.max_launch_speed
	check(is_equal_approx(pow.max_value,cap if active else 14.),"actual selected-tire displayed maximum follows review or exact old behavior")
	await max_power(meter);await frames(3)
	check(is_equal_approx(game.power,cap if active else 14.) and is_equal_approx(pow.value,game.power),"actual maximum pointer updates real model before launch")
	if active:check(label_for(pow).text.contains("%.1f / %.1f MAX"%[cap,cap]),"actual visible readout displays physical max and selected exact speed")
	await point_heading(dial,30.)
	check(absf(game.heading-30.)<3.0 and is_equal_approx(game.heading,aim.value),"actual heading input updates exact model")
	var before_heading:float=game.heading
	check(game.add_object(0,4,0),"legal editor crate placement")
	snapshot("before",pow,aim)
	await click(game.launch_button.get_global_rect().get_center());await frames(2)
	check(game.running and game.launches==1 and game.layout.size()==1 and is_instance_valid(game.tire),"actual fixed launch footer starts one real body without adding props")
	check(is_equal_approx(game.tire.mass,float(spec.mass)) and is_equal_approx(game.power,cap),"actual physical selected tire mass and launch cap")
	check(absf(game.tire.linear_velocity.x)>0.1 and signf(game.tire.linear_velocity.z)==signf(before_heading),"real launch initially moves in commanded lateral direction")
	check(is_equal_approx(pow.value,game.power)==active,"active visible power matches actual physical release; old mismatch witnessed otherwise")
	check(not game.editor_scroll.visible,"running always hides tools")
	if active:
		var old_power:float=game.power;var old_heading:float=game.heading
		await key(KEY_LEFT);await key(KEY_RIGHT)
		check(game.choice.picker.disabled and not bool(meter.get("enabled")) and not bool(dial.get("enabled")) and game.power==old_power and game.heading==old_heading,"actual running keyboard and hidden controls cannot change launch power/aim/tire")
	snapshot("launched",pow,aim)
	await click(game.launch_button.get_global_rect().get_center());await frames(4)
	check(not game.running and game.editor_scroll.visible and game.layout.size()==1,"actual Stop restores editor and preserves layout")
	await choose(game.choice.picker,0)
	check(game.choice.selected_id.is_empty() and not game.legacy_picker.disabled and is_equal_approx(pow.max_value,14.),"actual legacy tire switch restores full range")
	check(is_equal_approx(pow.value,game.power)==active,"reselect legacy never keeps stale display in active mode")
	snapshot("legacy-restored",pow,aim)
	if active:
		check(not pow.visible and not aim.visible and meter.visible and dial.visible,"only shared meter/dial displayed; old slider models hidden")
		for dimensions in [Vector2i(960,540),Vector2i(1920,810)]:
			root.content_scale_size=dimensions;root.size=dimensions;await frames(6)
			await reveal(meter);check(full(meter),"actual meter reachable at "+str(dimensions))
			await reveal(dial);check(full(dial),"actual dial reachable at "+str(dimensions))
		await reveal(meter);meter.grab_focus();var prior:float=game.power;await key(KEY_LEFT);check(game.power<prior and is_equal_approx(game.power,pow.value),"actual meter keyboard decrement updates physical power")
		await reveal(dial);dial.grab_focus();var old:float=game.heading;await key(KEY_RIGHT);check(game.heading>old and is_equal_approx(game.heading,aim.value),"actual dial keyboard increment updates physical aim")
		await point_heading(dial,-120.);check(absf(game.heading+120.)<2.0,"actual full-circle rear-left heading")
		check(game.choice.recordless() if developer else not game.choice.recordless(),"existing developer record policy unchanged")
		check(game.tire_choice_label.text.contains("RECORD"),"actual Creator recordless label remains visible")
		var intent:float=game.power
		await click(game.launch_button.get_global_rect().get_center());await frames(2)
		check(game.running and game.launches==2 and game.power==intent and game.tire.linear_velocity.x<0. and game.tire.linear_velocity.z<0.,"second actual manual launch uses displayed legacy speed and rear-left direction")
		await click(game.launch_button.get_global_rect().get_center());await frames(3)
		check(not game.running and game.layout.size()==1,"second actual Stop preserves editor layout")
		if developer:
			for i in range(1,Runtime.Progress.TIRE_IDS.size()+1):
				await choose(game.choice.picker,i)
				var limit:float=game.selected_spec().max_launch_speed
				check(is_equal_approx(pow.max_value,limit) and label_for(pow).text.contains("%.1f MAX"%limit),"actual every tire selection displays its exact cap "+game.choice.selected_id)
		check(saved_hash.length()==64 and FileAccess.get_sha256(Runtime.Progress.SAVE_PATH)==saved_hash,"actual Creator selection/launch/stop never modifies isolated existing career save")
	snapshot("final",pow,aim)
	print("CREATOR LAUNCH CONTROLS QA %d assertions, %d failures"%[checks,bad]);quit(1 if bad>0 else 0)
