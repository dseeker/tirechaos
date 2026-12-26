extends SceneTree
# Real mode UI trees without world/physics construction, to test layout
# safely while a separate exclusive large-world QA is running. Synthetic
# result strings are display fixtures only, never gameplay or records.
class BowlUI extends TireTrials:
	var input_launches:=0
	func _ready()->void:
		choice.configure(PackedStringArray(["--capture-mode"]));_build_ui();_refresh_ui()
	func _physics_process(_dt:float)->void:pass
	func _process(_dt:float)->void:pass
	func launch()->bool:input_launches+=1;return true
class RingUI extends AdvancedTireTrials:
	var input_launches:=0
	func _ready()->void:
		choice.configure(PackedStringArray(["--capture-mode"]));_build_ui();pitch=extra_slider.min_value;_update_ui()
	func _physics_process(_dt:float)->void:pass
	func _process(_dt:float)->void:pass
	func launch()->bool:input_launches+=1;return true
var passed:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(c:bool,m:String)->void:
	passed+=int(c);failed+=int(not c);print(("PASS " if c else "FAIL ")+m)
func frames(n:=5)->void:
	for i in n:await process_frame
func click(p:Vector2)->void:
	var mm:=InputEventMouseMotion.new();mm.position=p;mm.global_position=p;root.push_input(mm,true);await frames(2)
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new();e.position=p;e.global_position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=pressed;root.push_input(e,true);await frames(2)
func key_phase(code:Key,pressed:bool)->void:
	var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=pressed;root.push_input(e,true);await frames(2)
func key(code:Key)->void:
	await key_phase(code,true);await key_phase(code,false)
func contained(c:Control,p:Rect2)->bool:return p.grow(1.).encloses(c.get_global_rect())
func run()->void:
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	for logical_w in [1600,1280,960]:
		root.content_scale_size=Vector2i(logical_w,900);root.size=Vector2i(1280,720) if logical_w==1600 else Vector2i(logical_w,720)
		for ring in [false,true]:
			var g=RingUI.new() if ring else BowlUI.new()
			if ring:g.mode=AdvancedTireTrials.Mode.RING
			else:g.mode=TireTrials.Mode.BOWLING
			root.add_child(g);await frames(12)
			var h:Control=g.timing_hud
			var dock:PanelContainer=g.trial_controls if ring else g.dock_panel
			var d:=dock.get_global_rect();var v:=root.get_visible_rect();var tag:="%s %d"%["Ring" if ring else "Bowling",logical_w]
			print("RECT ",tag," logical=",v," physical=",root.size," dock=",d," aim=",h.aim_dial.get_global_rect()," offset=",h.offset_row.get_global_rect()," power=",h.power_meter.get_global_rect()," set=",h.set_button.get_global_rect())
			check(contained(dock,v) and d.size.x<=minf(v.size.x-30.,1101.) and d.size.y<=240.,tag+" compact ready panel inside viewport")
			check(h.aim_dial.size.y>=70. and h.aim_dial.size.x<=270. and h.offset_row.size.x<=250.,tag+" larger aim and clustered offset")
			check(contained(h.set_button,d) and contained(h.charge_button,d) and not h.set_button.get_global_rect().intersects(h.power_meter.get_global_rect()),tag+" launch controls visible and separate")
			check(g.power==g.power_slider.min_value and g.aim==0.,tag+" no new assisted defaults")
			if ring:
				check(g.loft_input==h.loft_input and g.loft_input.size.y>=40. and contained(h.loft_plus,d),tag+" integrated readable loft controls")
				await click(h.loft_plus.get_global_rect().get_center());check(g.pitch==g.extra_slider.min_value+1.,tag+" real pointer loft increment")
			var old_aim:float=g.aim
			await click(h.aim_dial.get_global_rect().get_center()+Vector2(32.,-19.));check(g.aim>old_aim,tag+" real pointer aim on enlarged dial")
			old_aim=g.aim;h.aim_dial.grab_focus();await key(KEY_LEFT);check(g.aim<old_aim,tag+" keyboard aim on focused dial")
			await click(h.offset_plus.get_global_rect().get_center());check(g.offset>0.,tag+" real pointer offset")
			await click(h.power_meter.get_global_rect().get_center());check(g.power>g.power_slider.min_value,tag+" real pointer power input")
			await click(h.set_button.get_global_rect().get_center());check(g.input_launches==1,tag+" one actual UI launch request")
			h.set_button.grab_focus();await key(KEY_ENTER);print("KEY LAUNCH ",tag," count=",g.input_launches," focus=",root.gui_get_focus_owner());check(g.input_launches==2,tag+" keyboard launch from focused action")
			h.charge_button.grab_focus();await key_phase(KEY_SPACE,true)
			check(h.charging and g.input_launches==2,tag+" keyboard hold starts charge without premature launch")
			await key_phase(KEY_SPACE,false);check(not h.charging and g.input_launches==3,tag+" keyboard release requests exactly one shot")
			# Display fixture only; no simulation or scores are changed.
			if ring:
				g.tire=RigidBody3D.new();g.state=AdvancedTireTrials.State.RUNNING;g._update_ui()
			else:g.state=TireTrials.State.ROLLING;g._refresh_ui()
			await frames(8);d=dock.get_global_rect();print("RUN RECT ",tag," ",d," hud visible=",h.visible)
			check(d.size.y<=85. and d.size.x<=730. and not h.visible,tag+" slim in-play dock with controls hidden")
			if ring:
				g.state=AdvancedTireTrials.State.RESULT;g.last_result={"reason":"RING LANDED","points":100};g._update_ui()
			else:
				g.state=TireTrials.State.RESULT;g.last_result={"strike":true,"spare":false,"pins":10,"points":300,"total":10};g._refresh_ui()
			await frames(8);d=dock.get_global_rect();var next:Button=g.launch_button if ring else g.shot_button
			check(d.size.y<=96. and d.size.x<=770. and contained(next,d),tag+" compact result with visible next")
			if ring:g.tire.free();g.tire=null
			root.remove_child(g);g.queue_free();await frames()
	print("COMPACT HUD LAYOUT ",passed,"/",passed+failed);quit(failed)
