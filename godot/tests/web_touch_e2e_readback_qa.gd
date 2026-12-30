extends Node
## Temporary Web QA autoload only. Observes real controls and input; never
## sends an engine event, presses controls, changes state, or writes a save.
const SAMPLE_MS:=250
const MAX_HISTORY:=256
var enabled:=false
var next_sample:=0
var seq:=0
var input_seq:=0
var input_log:Array[Dictionary]=[]
const RAW_RECEIPT_HISTORY:=8
var raw_receipt_log:Array[Dictionary]=[]
var transition_log:Array[Dictionary]=[]
var counters:Dictionary={"touch_press":0,"touch_release":0,"touch_cancel":0,"touch_drag":0,"mouse_button":0,"key":0}
var prior_signature:Dictionary={}
var observer
var legacy_proof:=false
var atlas_proof:=false
const LegacySettingsActualProbe=preload("res://scripts/web_touch_legacy_settings_actual_probe_qa.gd")
const AtlasActualProbe=preload("res://scripts/web_atlas_modal_layout_probe_qa.gd")

class RawObserver extends Node:
	var sink:Node
	func _input(event:InputEvent)->void:
		if is_instance_valid(sink):sink.call("observe_input",event)

func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	enabled=OS.has_feature("web") and bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('qa') === '1' && new URLSearchParams(location.search).get('touch-e2e') === '1'"))
	set_process(enabled)
	if not enabled:return
	legacy_proof=bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('legacy-settings-proof') === '1'"))
	atlas_proof=bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('atlas-ui-proof') === '1'"))
	# Existing gameplay may accept an input before earlier tree nodes see it.
	# QA observer is a separate inert root child, last in input traversal.
	# Neither observer nor this autoload ever marks input handled.
	observer=RawObserver.new()
	observer.name="WebTouchE2ERawObserver"
	observer.process_mode=Node.PROCESS_MODE_ALWAYS
	observer.sink=self
	get_tree().root.add_child.call_deferred(observer)
	get_tree().scene_changed.connect(_observer_last)
	_observer_last.call_deferred()
	_publish_raw_receipt()

func _observer_last()->void:
	if is_instance_valid(observer) and observer.get_parent()==get_tree().root:get_tree().root.move_child.call_deferred(observer,-1)

func _vec2(v:Vector2)->Array:return [v.x,v.y]
func _transform(t:Transform2D)->Array:return [t.x.x,t.x.y,t.y.x,t.y.y,t.origin.x,t.origin.y]
func _rect_array(r:Rect2)->Array:return [r.position.x,r.position.y,r.size.x,r.size.y]
func _vec3(v:Vector3)->Array:return [v.x,v.y,v.z]
func _push(row:Dictionary)->void:
	input_log.append(row)
	if input_log.size()>MAX_HISTORY:input_log.pop_front()

func observe_input(event:InputEvent)->void:
	if not enabled:return
	var kind:=""
	var row:Dictionary={}
	if event is InputEventScreenTouch:
		kind="touch_cancel" if event.canceled else ("touch_press" if event.pressed else "touch_release")
		row={"index":event.index,"position":_vec2(event.position),"pressed":event.pressed,"canceled":event.canceled}
	elif event is InputEventScreenDrag:
		kind="touch_drag";row={"index":event.index,"position":_vec2(event.position),"relative":_vec2(event.relative)}
	elif event is InputEventMouseButton:
		kind="mouse_button";row={"pressed":event.pressed,"button":event.button_index}
	elif event is InputEventKey:
		kind="key";row={"pressed":event.pressed,"echo":event.echo}
	if kind.is_empty():return
	counters[kind]=int(counters[kind])+1
	input_seq+=1
	row.merge({"kind":kind,"seq":input_seq,"frame":Engine.get_process_frames(),"tick":Engine.get_physics_frames()})
	_push(row)
	# Receipt is published immediately in the raw observer, not on the
	# next full-frame UI sample which may wait behind a scene constructor.
	# It witnesses transport only; never signifies semantic completion.
	if event is InputEventScreenTouch:
		var receipt:=row.duplicate(true)
		receipt["engine_monotonic_ms"]=Time.get_ticks_msec()
		raw_receipt_log.append(receipt)
		if raw_receipt_log.size()>RAW_RECEIPT_HISTORY:raw_receipt_log.pop_front()
		_publish_raw_receipt()

func _publish_raw_receipt()->void:
	var packet:Dictionary={"schema":1,"seq":input_seq,"rows":raw_receipt_log,"counters":counters}
	# A fresh frozen object per event, including nested rows and positions.
	JavaScriptBridge.eval("(()=>{const freeze=o=>{if(o&&typeof o==='object'){Object.values(o).forEach(freeze);Object.freeze(o);}return o;};window.__tireChaosTouchE2ERawReceipt=freeze("+JSON.stringify(packet)+");})()",true)

func _member(node:Variant,key:String)->Variant:
	if node is Object and is_instance_valid(node) and key in node:return node.get(key)
	return null

func _primitive(value:Variant)->Variant:
	if value is bool or value is int or value is float or value is String:return value
	if value is StringName:return str(value)
	if value is Array or value is Dictionary:return value.size()
	return null

func _rect(c:Control)->Rect2:
	var transform:=c.get_global_transform_with_canvas()
	var points:Array[Vector2]=[transform*Vector2.ZERO,transform*Vector2(c.size.x,0),transform*Vector2(0,c.size.y),transform*c.size]
	var lo:=points[0];var hi:=points[0]
	for p in points:lo=lo.min(p);hi=hi.max(p)
	return Rect2(lo,hi-lo)

func _norm(r:Rect2,vr:Rect2)->Array:
	return [(r.position.x-vr.position.x)/vr.size.x,(r.position.y-vr.position.y)/vr.size.y,r.size.x/vr.size.x,r.size.y/vr.size.y]

func _clip(c:Control,vr:Rect2)->Rect2:
	var result:=_rect(c).intersection(vr)
	var parent:=c.get_parent()
	while is_instance_valid(parent):
		if parent is Control and (parent.clip_contents or parent is ScrollContainer):result=result.intersection(_rect(parent))
		parent=parent.get_parent()
	return result

func _record(c:Control,vr:Rect2)->Dictionary:
	if not is_instance_valid(c) or not c.is_inside_tree() or c.get_viewport()!=get_tree().root:return {}
	var rect:=_rect(c);var clipped:=_clip(c,vr)
	var enabled_now:=c.is_visible_in_tree() and c.mouse_filter!=Control.MOUSE_FILTER_IGNORE
	if c is BaseButton:enabled_now=enabled_now and not c.disabled
	if c is Slider or c is SpinBox:enabled_now=enabled_now and c.editable
	if c is LineEdit:enabled_now=enabled_now and c.editable
	var layer:=0;var parent:Node=c
	while is_instance_valid(parent):
		if parent is CanvasLayer:layer=parent.layer;break
		parent=parent.get_parent()
	var row:Dictionary={"instance_id":c.get_instance_id(),"path":str(c.get_path()),"name":str(c.name),"class":c.get_class(),"layer":layer,"visible":c.is_visible_in_tree(),"enabled":enabled_now,"rect_uv":_norm(rect,vr),"clip_uv":_norm(clipped,vr),"fully_visible":vr.encloses(rect) and clipped.is_equal_approx(rect),"actual_mouse_filter":int(c.mouse_filter),"size_engine":_vec2(c.size)}
	if c is Button:row["text"]=c.text
	if c is Label:row["text"]=c.text
	if c is BaseButton:row["button_pressed"]=c.button_pressed
	if c is FreeExploreMap:
		var local_rect:Rect2=c.image_rect
		var tx:Transform2D=c.get_global_transform_with_canvas()
		var a:Vector2=tx*local_rect.position
		var b:Vector2=tx*local_rect.end
		row["map_image_uv"]=_norm(Rect2(a,b-a),vr)
		row["map_image_clip_uv"]=_norm(Rect2(a,b-a).intersection(clipped),vr)
	if c is Range:row.merge({"value":c.value,"min":c.min_value,"max":c.max_value,"step":c.step})
	if c is OptionButton:
		row["selected"]=c.selected
		var items:Array[Dictionary]=[]
		for i in c.item_count:items.append({"index":i,"text":c.get_item_text(i),"disabled":c.is_item_disabled(i)})
		row["items"]=items
	if c is ScrollContainer:
		row["scroll"]=[c.scroll_horizontal,c.scroll_vertical]
		var bar:VScrollBar=(c as ScrollContainer).get_v_scroll_bar()
		row["actual_vertical_scrollbar"]={"maximum":bar.max_value,"page":bar.page,"value":bar.value,"capacity":maxf(0.0,bar.max_value-bar.page),"visible":bar.is_visible_in_tree(),"mode":int((c as ScrollContainer).vertical_scroll_mode)}
	return row

func _add(out:Dictionary,key:String,value:Variant,vr:Rect2)->void:
	if value is Control:
		var row:=_record(value,vr)
		if not row.is_empty():out[key]=row

func _fields(scene:Node,nav:Node,vr:Rect2)->Dictionary:
	var controls:Dictionary={}
	for k in ["main_menu_button","resume_button","restart_button","choose_button"]:_add(controls,"nav/"+k,_member(nav,k),vr)
	var hub:Variant=_member(nav,"hub")
	_add(controls,"hub/scroll",_member(hub,"scroll"),vr)
	_add(controls,"hub/back",_member(hub,"back_button"),vr)
	var cards:Variant=_member(hub,"cards")
	if cards is Array:
		for card in cards:
			if card is Control:_add(controls,"hub/"+str(card.name),card,vr)
	for k in ["garage_button","launch_button","shot_button","aim_slider","angle_slider","power_slider","extra_slider","offset_slider","reset_button","map_menu","select_course","input_hint","controls","help_label","hints"]:_add(controls,"scene/"+k,_member(scene,k),vr)
	var garage:Variant=_member(scene,"career_panel")
	for k in ["hero_action","stage_picker","mode_picker","catalog_scroll","hero_scroll","true_scale_button","detail_view_button","short_load_button","short_back_button"]:_add(controls,"garage/"+k,_member(garage,k),vr)
	var tires:Variant=_member(garage,"rows")
	if tires is Array:
		for i in mini(tires.size(),CareerProgress.TIRE_IDS.size()):_add(controls,"garage/tire/"+CareerProgress.TIRE_IDS[i],tires[i],vr)
	var timing:Variant=_member(scene,"timing_hud")
	for k in ["aim_dial","power_meter","set_button","charge_button","offset_minus","offset_plus","loft_input","loft_minus","loft_plus"]:_add(controls,"timing/"+k,_member(timing,k),vr)
	var explore:Variant=_member(scene,"exploration_panel")
	for k in ["map","stage_picker","stage_button","tire_picker","confirm_button","cancel_button"]:_add(controls,"explore/"+k,_member(explore,k),vr)
	# Actual geographic and Atlas controls are scene-owned, read-only aliases.
	var stage_choice:Variant=_member(explore,"stage_picker")
	_add(controls,"explore/stage_open",_member(stage_choice,"open_button"),vr)
	var tire_choice:Variant=_member(explore,"tire_picker")
	_add(controls,"explore/tire_open",_member(tire_choice,"open_button"),vr)
	var overlay:Variant=_member(explore,"choice_overlay")
	if overlay is Control and overlay.is_visible_in_tree():
		for button in overlay.find_children("*","Button",true,false):
			if button.text.begins_with("BACK"):_add(controls,"explore/choice_back",button,vr)
	if explore is FreeExplorePanel:
		for label in explore.find_children("*","Label",true,false):
			if label.text.begins_with("Every mountain and tire is available here."):_add(controls,"explore/intro",label,vr)
	_add(controls,"explore/choice_scroll",_member(explore,"choice_scroll"),vr)
	var choice_rows:Variant=_member(explore,"choice_rows")
	if choice_rows is Array:
		for i in choice_rows.size():_add(controls,"explore/choice_row/"+str(i),choice_rows[i],vr)
	var scale_panel:Variant=_member(scene,"exploration_launch_panel")
	if not is_instance_valid(scale_panel):scale_panel=_member(scene,"launch_panel")
	for k in ["aim_slider","power_slider","launch_button","reset_button","camera_button","garage_button","tire_picker","tip"]:_add(controls,"scale_launch/"+k,_member(scale_panel,k),vr)
	var swiss_career_panel:Variant=_member(scene,"career_touch_launch_panel")
	for k in ["ridge_picker","aim_slider","power_slider","launch_button","return_button","tire_picker","configuration_scroll"]:_add(controls,"swiss_career_launch/"+k,_member(swiss_career_panel,k),vr)
	var settings:=get_node_or_null("/root/PlayerSettings")
	var web_status:=get_node_or_null("/root/WebStatus")
	var web_bar:Variant=_member(web_status,"bar")
	if web_bar is Control and web_bar.get_child_count()>0:_add(controls,"settings/web_entry",web_bar.get_child(0),vr)
	for k in ["return_button","experimental_button","experimental_back","experimental_reset","touch_settings_scroll","experimental_scroll"]:_add(controls,"settings/"+k,_member(settings,k),vr)
	var setting_controls:Variant=_member(settings,"controls")
	if setting_controls is Dictionary:
		for k in setting_controls:_add(controls,"settings/value/"+str(k),setting_controls[k],vr)
	var experiment_controls:Variant=_member(settings,"experimental_controls")
	if experiment_controls is Dictionary:
		for k in experiment_controls:_add(controls,"settings/experiment/"+str(k),experiment_controls[k],vr)
	var tabs:Variant=_member(settings,"touch_experimental_tabs")
	if tabs is Array:
		for i in tabs.size():_add(controls,"settings/category/"+str(i),tabs[i],vr)
	var touch:Variant=_member(nav,"touch_review")
	if touch is Node:
		_add(controls,"touch/actions",touch.get_node_or_null("TouchActionToggle"),vr)
	# Generic visible buttons/sliders/scroll targets for actual scene-owned
	# choice sheets and action labels. No calls to their pressed methods.
	for c:Control in get_tree().root.find_children("*","Control",true,false):
		if not c.is_visible_in_tree() or not (c is BaseButton or c is Slider or c is ScrollContainer or c is SpinBox):continue
		var row:=_record(c,vr)
		if not row.is_empty():controls["path/"+str(c.get_path())]=row
	return controls

func _world_probes(scene:Node,vr:Rect2,controls:Dictionary)->Array[Dictionary]:
	var probes:Array[Dictionary]=[]
	var file:String=scene.scene_file_path
	var avalanche:bool=file=="res://scenes/avalanche.tscn" and _member(scene,"phase")=="PLANNING"
	var creator:bool=file=="res://scenes/chaos_creator.tscn" and _member(scene,"running")==false
	if not avalanche and not creator:return probes
	var cam:Camera3D=_member(scene,"camera") as Camera3D
	if not is_instance_valid(cam):return probes
	var constants:Dictionary=scene.get_script().get_script_constant_map()
	for u:float in [.35,.42,.50,.58,.65]:
		for v:float in [.32,.40,.48,.56,.64]:
			var covered:=false
			for c:Dictionary in controls.values():
				if not c.visible or not c.enabled:continue
				var q:Array=c.clip_uv
				if Rect2(q[0],q[1],q[2],q[3]).has_point(Vector2(u,v)):covered=true;break
			if covered:continue
			var screen:=vr.position+Vector2(u,v)*vr.size
			if avalanche:
				# Actual source pointer and site-validation helpers are read-only.
				# They perform the same ray/grid/budget tests as the real touch.
				if not scene.has_method("_pointer_site") or not scene.has_method("_valid_site") or not scene.has_method("_hud_covers"):continue
				if scene.call("_hud_covers",screen):continue
				var site:Vector2=scene.call("_pointer_site",screen)
				if site.is_finite() and bool(scene.call("_valid_site",site,scene.brush)):probes.append({"uv":[u,v],"source":"actual read-only storm pointer/site validation","site":_vec2(site)})
			else:
				var p:Vector3=cam.project_ray_origin(screen);var direction:Vector3=cam.project_ray_normal(screen)
				var result:Dictionary=cam.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p,p+direction*150.,1))
				if result.is_empty():continue
				var hit:Vector3=result.position
				if not constants.has_all(["START_X","X_MAX","Z_MIN","Z_MAX","MAX_OBJECTS"]):continue
				if hit.x>=float(constants.START_X)+2. and hit.x<=float(constants.X_MAX)-2. and hit.z>=float(constants.Z_MIN)+1. and hit.z<=float(constants.Z_MAX)-1. and scene.layout.size()<int(constants.MAX_OBJECTS):probes.append({"uv":[u,v],"source":"actual creator terrain ray, source bounds and object cap","site":_vec3(hit)})
			if probes.size()>=4:return probes
	return probes

func _state(scene:Node,nav:Node)->Dictionary:
	var s:Dictionary={"scene":scene.scene_file_path,"scene_instance_id":scene.get_instance_id(),"paused":get_tree().paused,"time_scale":Engine.time_scale,"physics_tick":Engine.get_physics_frames(),"frame":Engine.get_process_frames(),"renderer":RenderingServer.get_current_rendering_method(),"physics_engine":ProjectSettings.get_setting("physics/3d/physics_engine"),"physics_hz":Engine.physics_ticks_per_second}
	for k in ["state","phase","run_id","shots","shot","attempt","attempts","running","active","launches","released","hits","stage_score","score","bowling_score","curling_score","distance","total_path","path_m","current_speed","camera_choice","camera_view","biome","power","aim","heading","touch_site_index","touch_world_index","layout","budget_used","shots_left","launch_serial","path_length","elapsed","physical_hits","hit_ids","selected_tire_id","score_base","score_final","last_record_saved","preview_mode","tire_count"]:
		var value:Variant=_primitive(_member(scene,k))
		if value!=null:s[k]=value
	if scene.scene_file_path=="res://scenes/avalanche.tscn":
		var storm_layout:Variant=_member(scene,"layout")
		if storm_layout is Array:s["actual_avalanche_layout_sha256"]=JSON.stringify(storm_layout).sha256_text()
	var tire:Variant=_member(scene,"tire")
	if not is_instance_valid(tire):tire=_member(scene,"active_tire")
	if tire is Node3D:
		s["body_position"]=_vec3(tire.global_position);s["body_instance_id"]=tire.get_instance_id()
		if tire is RigidBody3D:s["body_velocity"]=_vec3(tire.linear_velocity);s["body_frozen"]=tire.freeze
	var world:Variant=_member(scene,"world")
	if is_instance_valid(world):s["world_instance_id"]=world.get_instance_id()
	var career:Variant=_member(scene,"career")
	if is_instance_valid(career):
		s["career_selected_tire"]=career.selected_id
		s["career_mode"]=career.mode
		s["career_read_only"]=career.read_only
		s["career_save_sha256"]=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else ""
	var ledger:Variant=_member(scene,"career_hits")
	if is_instance_valid(ledger):s["career_unique_hits"]=ledger.hits.size()
	var cam:Variant=_member(scene,"camera")
	if not is_instance_valid(cam):cam=_member(scene,"director")
	if cam is Camera3D:
		s["camera_position"]=_vec3(cam.global_position);s["camera_fov"]=cam.fov
		for k in ["manual","manual_view","view","shot"]:
			var v:Variant=_primitive(_member(cam,k))
			if v!=null:s["camera_"+k]=v
	var garage:Variant=_member(scene,"career_panel")
	if is_instance_valid(garage):s["garage_visible"]=garage.visible;s["garage_inspected"]=garage.inspected;s["garage_short_layout_active"]=_member(garage,"touch_short_layout_active")
	var hub:Variant=_member(nav,"hub")
	if is_instance_valid(hub):s["hub_visible"]=hub.visible
	var timing:Variant=_member(scene,"timing_hud")
	if is_instance_valid(timing):
		for k in ["charging","angle_value","power_value","offset_value","launch_enabled"]:
			var v:Variant=_primitive(_member(timing,k))
			if v!=null:s["timing_"+k]=v
	var explore:Variant=_member(scene,"exploration_panel")
	if is_instance_valid(explore):
		s["explore_visible"]=explore.visible
		var stage_choice:Variant=_member(explore,"stage_picker")
		if stage_choice is FreeExploreChoice:
			var choices:Array[String]=[]
			for i in stage_choice.item_count:choices.append(stage_choice.get_item_text(i))
			var active_choice:Variant=_member(explore,"active_choice")
			var overlay:Variant=_member(explore,"choice_overlay")
			s["explore_stage_choice"]={"selected":stage_choice.selected,"items":choices,"list_open":is_instance_valid(overlay) and active_choice==stage_choice}
		var tire_choice:Variant=_member(explore,"tire_picker")
		if tire_choice is FreeExploreChoice:
			var names:Array[String]=[]
			for i in tire_choice.item_count:names.append(tire_choice.get_item_text(i))
			var active_tire_choice:Variant=_member(explore,"active_choice")
			var tire_overlay:Variant=_member(explore,"choice_overlay")
			s["explore_tire_choice"]={"selected":tire_choice.selected,"items":names,"list_open":is_instance_valid(tire_overlay) and active_tire_choice==tire_choice}
	if scene.scene_file_path in ["res://scenes/swiss_nextgen_stage.tscn","res://scenes/everest_nextgen_stage.tscn"]:
		var constants:Dictionary=scene.get_script().get_script_constant_map()
		s["actual_geographic_stage"]=int(constants.get("STAGE",-1))
		var counts:Variant=_member(scene,"event_counts")
		if counts is Dictionary:s["actual_geographic_launch_events"]=int(counts.get("launch",0))
	var settings:=get_node_or_null("/root/PlayerSettings")
	if is_instance_valid(settings):
		s["settings_category"]=_member(settings,"touch_experimental_category")
		s["settings_values"]=_member(settings,"values")
		if settings.has_method("experimental_persistence_snapshot"):s["settings_persistence"]=settings.experimental_persistence_snapshot()
		s["settings_file_sha256"]=FileAccess.get_sha256("user://tirechaos-settings.cfg") if FileAccess.file_exists("user://tirechaos-settings.cfg") else ""
	s["actual_render_scale_3d"]=get_tree().root.scaling_3d_scale
	s["actual_userfs_persistent"]=OS.is_userfs_persistent()
	if is_instance_valid(explore):
		var map_control:FreeExploreMap=_member(explore,"map") as FreeExploreMap
		if is_instance_valid(map_control):
			s["map"]={"zoom":map_control.zoom,"center":_vec2(map_control.center),"selected":_vec2(map_control.selected) if map_control.selected.is_finite() else null,"launch_point":_vec2(map_control.launch_point) if map_control.launch_point.is_finite() else null,"view_bounds":_rect_array(map_control.view_bounds),"full_bounds":_rect_array(map_control.full_bounds),"touch_primary":map_control.touch_primary,"touch_secondary":map_control.touch_secondary,"pinch_anchor_world":_vec2(map_control.pinch_anchor_world),"actual_gesture_rebuilds":map_control.actual_gesture_rebuilds}
	var touch:Variant=_member(nav,"touch_review")
	if is_instance_valid(touch) and touch.has_method("snapshot"):s["touch_adapter"]=touch.snapshot()
	s["actual_input_mouse_from_touch"]=Input.emulate_mouse_from_touch
	s["actual_input_touch_from_mouse"]=Input.emulate_touch_from_mouse
	return s

func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now<next_sample:return
	next_sample=now+SAMPLE_MS
	var scene:=get_tree().current_scene
	if not is_instance_valid(scene):return
	var vr:=get_tree().root.get_visible_rect()
	if vr.size.x<1. or vr.size.y<1.:return
	var nav:=get_node_or_null("/root/ModeNavigation")
	var state:=_state(scene,nav)
	var signature:Dictionary={}
	for k in ["scene_instance_id","world_instance_id","state","phase","run_id","shot","attempt","launches","released","shots_left","launch_serial","body_instance_id","actual_geographic_launch_events","stage_score","score","career_unique_hits","camera_choice","camera_view","camera_manual","hub_visible","garage_visible","explore_visible"]:
		if state.has(k):signature[k]=state[k]
	if signature!=prior_signature:
		transition_log.append({"frame":Engine.get_process_frames(),"tick":Engine.get_physics_frames(),"actual":signature})
		if transition_log.size()>MAX_HISTORY:transition_log.pop_front()
		prior_signature=signature
	seq+=1
	var controls:=_fields(scene,nav,vr)
	var root:=get_tree().root
	var packet:Dictionary={"schema":2,"seq":seq,"viewport_engine":[vr.position.x,vr.position.y,vr.size.x,vr.size.y],"viewport_final_transform":_transform(root.get_final_transform()),"viewport_screen_transform":_transform(root.get_screen_transform()),"viewport_window_backing":[root.size.x,root.size.y],"state":state,"controls":controls,"world_probes":_world_probes(scene,vr,controls),"input_counters":counters,"input_history":input_log,"state_history":transition_log}
	if legacy_proof:packet["legacy_settings_actual"]=LegacySettingsActualProbe.snapshot(root)
	if atlas_proof:packet["atlas_actual"]=AtlasActualProbe.snapshot(root)
	JavaScriptBridge.eval("window.__tireChaosTouchE2EReadback="+JSON.stringify(packet),true)
