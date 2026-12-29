extends RefCounted
## Explicit read-only QA of one ordinary player-controlled route. Never
## consume pointer events, set a Range's value, change focus, simulate a
## pointer, invoke launch, or write body/scoring/clock state.
const ROUTE:="destructive-0"
var press:Dictionary={}
var release:Dictionary={}
var armed:Dictionary={}
var error:=""
var event_seq:=0
var first_hit:Dictionary={}
var first_carton:Dictionary={}
var first_audio:Dictionary={}

func _v(p:Vector2)->Array:return [p.x,p.y]
func _normalized_rect(control:Control,vr:Rect2)->Array:
	var rect:=control.get_global_rect()
	return [(rect.position.x-vr.position.x)/vr.size.x,(rect.position.y-vr.position.y)/vr.size.y,rect.size.x/vr.size.x,rect.size.y/vr.size.y]
func _slider(control:HSlider,vr:Rect2)->Dictionary:
	return {"rect":_normalized_rect(control,vr),"value":control.value,"min":control.min_value,"max":control.max_value,"step":control.step,"visible":control.is_visible_in_tree(),"editable":control.editable}

func controls(scene:Node)->Dictionary:
	if not is_instance_valid(scene) or not "power_slider" in scene or not "aim_slider" in scene or not "career" in scene or not "tire" in scene:return {}
	var power:=scene.power_slider as HSlider
	var aim:=scene.aim_slider as HSlider
	if not is_instance_valid(power) or not is_instance_valid(aim) or not is_instance_valid(scene.tire) or scene.career==null or scene.state!="READY":return {}
	var vr:=scene.get_viewport().get_visible_rect()
	if vr.size.x<=0 or vr.size.y<=0:return {}
	return {"state":str(scene.state),"run_id":int(scene.run_id),"tick":int(scene.tick),"shots":int(scene.shots),"stage":int(scene.biome),"tire_id":str(scene.career.selected_id),"career_mode":int(scene.career.mode),"career_active":bool(scene.next_gen_career),"frozen":bool(scene.tire.freeze),"score":int(scene.stage_score),"hits":int(scene.career_hits.hits.size()),"actual_speed":float(scene.speed),"actual_aim_radians":float(scene.aim),"power":_slider(power,vr),"aim":_slider(aim,vr),"viewport":_v(vr.size)}

func _legal_source(c:Dictionary)->bool:
	return not c.is_empty() and c.state=="READY" and c.run_id==0 and c.tick==0 and c.shots==5 and c.stage==0 and c.tire_id=="child_bike" and c.career_mode==0 and c.career_active and c.frozen and c.score==0 and c.hits==0 and c.power.visible and c.power.editable and c.aim.visible and c.aim.editable and c.power.max==13.0 and c.aim.value==0.0 and c.actual_aim_radians==0.0
func _max_source(c:Dictionary)->bool:
	return _legal_source(c) and c.power.value==13.0 and c.actual_speed==13.0
func armed_valid(scene:Node)->bool:
	return error.is_empty() and not armed.is_empty() and _max_source(controls(scene))
func observe_pointer(scene:Node,event:InputEvent)->void:
	var button:=event as InputEventMouseButton
	if button==null or button.button_index!=MOUSE_BUTTON_LEFT or not error.is_empty():return
	# Only exact initial READY public UI route is eligible. No input
	# interception; unexpected clicks fail the observer, not the game.
	var c:=controls(scene)
	if c.is_empty():return
	if not armed.is_empty():error="unexpected pointer after route arm";return
	if not _legal_source(c):error="actual initial legal source control state mismatch";return
	var power:=scene.power_slider as HSlider
	var vr:=scene.get_viewport().get_visible_rect()
	if button.double_click or not power.get_global_rect().has_point(button.position):error="actual real pointer not inside measured power slider";return
	var p:Vector2=(button.position-vr.position)/vr.size
	var w:Dictionary={"process_frame":Engine.get_process_frames(),"physics_frame":Engine.get_physics_frames(),"button":int(button.button_index),"pressed":bool(button.pressed),"double_click":bool(button.double_click),"position_normalized":_v(p),"controls":c}
	if button.pressed:
		if not press.is_empty():error="duplicate actual power pointer press";return
		press=w
	else:
		if press.is_empty() or not release.is_empty() or press.position_normalized!=w.position_normalized or press.controls.power.rect!=w.controls.power.rect:error="actual power pointer release mismatch";return
		release=w

func arm_after_draw(scene:Node)->bool:
	if not error.is_empty():return false
	if not armed.is_empty():return armed_valid(scene)
	if press.is_empty() or release.is_empty():return false
	var c:=controls(scene)
	if not _max_source(c):error="actual public pointer did not select exact 13m/s aim0";return false
	if c.power.rect!=press.controls.power.rect:error="actual power control geometry changed";return false
	armed={"process_frame":Engine.get_process_frames(),"physics_frame":Engine.get_physics_frames(),"controls":c}
	return true

func input_witness()->Dictionary:
	return {"route":ROUTE,"press":press.duplicate(true),"release":release.duplicate(true),"armed":armed.duplicate(true),"error":error}

func observe_descent_event(kind:String,run:int,data:Dictionary,scene:Node)->void:
	# Called synchronously by the existing actual event observer, never
	# generating an event. Keep only the first accepted actual hit and its
	# same-source direct carton and adjacent material-audio witness.
	if armed.is_empty() or run!=1 or not is_instance_valid(scene) or not "tick" in scene:return
	event_seq+=1
	var row:Dictionary={"kind":kind,"run_id":run,"event_seq":event_seq,"process_frame":Engine.get_process_frames(),"physics_frame":Engine.get_physics_frames(),"tick":int(scene.tick),"data":data.duplicate(true)}
	if kind=="career_hit" and first_hit.is_empty():first_hit=row
	elif kind=="career_light_carton_impact" and not first_hit.is_empty() and first_carton.is_empty() and data.get("target")==first_hit.data.get("target"):first_carton=row
	elif kind=="audio_cue" and not first_carton.is_empty() and first_audio.is_empty() and event_seq==int(first_carton.event_seq)+1:first_audio=row

func contact_witness()->Dictionary:
	return {"first_hit":first_hit.duplicate(true),"first_carton":first_carton.duplicate(true),"first_audio":first_audio.duplicate(true)}
