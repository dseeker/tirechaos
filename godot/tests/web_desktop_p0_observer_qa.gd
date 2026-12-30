extends RefCounted
## Explicit ordinary Web QA only. No inputs, mutation, JS setter, or game
## control callbacks. Actual original controls/parents and physical readback.
static func rect(r:Rect2)->Array:
	return [r.position.x,r.position.y,r.size.x,r.size.y]
static func vec(v:Vector3)->Array:
	return [v.x,v.y,v.z]
static func prop(o:Object,key:String)->Variant:
	return o.get(key) if is_instance_valid(o) and key in o else null
static func control(c:Variant,vr:Rect2)->Dictionary:
	if not is_instance_valid(c) or not c is Control:return {"exists":false}
	var node:=c as Control
	var bounds:=node.get_global_rect()
	var visible:=node.is_visible_in_tree()
	var clipped:=bounds.intersection(vr) if visible else Rect2()
	var parents:Array[String]=[]
	var p:=node.get_parent()
	while p!=null:
		if p is Control:
			parents.append(str(p.get_path()))
			if p.clip_contents:clipped=clipped.intersection(p.get_global_rect())
		p=p.get_parent()
	var result:Dictionary={"exists":true,"id":node.get_instance_id(),"path":str(node.get_path()),"parent":str(node.get_parent().get_path()),"parents":parents,"visible":visible,"bounds":rect(bounds),"clipped":rect(clipped),"fully_visible":visible and vr.encloses(bounds) and clipped.is_equal_approx(bounds),"mouse_filter":node.mouse_filter}
	if node is BaseButton:result["enabled"]=not node.disabled
	if node is Range:
		result["range"]=[node.min_value,node.max_value,node.step,node.value]
		if node is Slider:result["enabled"]=node.editable
	if node is Label:result["text"]=node.text
	return result
static func body(b:Variant)->Dictionary:
	if not is_instance_valid(b) or not b is RigidBody3D:return {"exists":false}
	var tire:=b as RigidBody3D
	return {"exists":true,"id":tire.get_instance_id(),"position":vec(tire.global_position),"velocity":vec(tire.linear_velocity),"spin":vec(tire.angular_velocity),"frozen":tire.freeze,"mass":tire.mass}
static func snapshot(scene:Node,viewport:Viewport)->Dictionary:
	var vr:=viewport.get_visible_rect()
	var xf:=viewport.get_final_transform()
	var out:Dictionary={"scene_id":scene.get_instance_id(),"viewport":rect(vr),"transform":[xf.x.x,xf.x.y,xf.y.x,xf.y.y,xf.origin.x,xf.origin.y],"controls":{},"state":prop(scene,"state"),"aim":prop(scene,"aim"),"power":prop(scene,"power"),"career_speed":prop(scene,"speed"),"pitch":prop(scene,"pitch"),"shot":prop(scene,"shot"),"score":prop(scene,"score"),"bowling_score":prop(scene,"bowling_score"),"stage_score":prop(scene,"stage_score"),"run_id":prop(scene,"run_id"),"top_speed":prop(scene,"top_speed"),"camera_choice":prop(scene,"camera_choice"),"mode":prop(scene,"mode"),"last_result":prop(scene,"last_result")}
	var controls:Dictionary=out.controls
	var tire:Variant=prop(scene,"tire")
	if not is_instance_valid(tire):tire=prop(scene,"active_tire")
	out["body"]=body(tire)
	for key in ["power_slider","aim_slider","angle_slider","offset_slider","loft_input","launch_button","shot_button","launch_controls","timing_button","timing_meter","trial_controls","dock_panel","trial_status","dock_tire_row"]:
		controls[key]=control(prop(scene,key),vr)
	var instrument:Variant=prop(scene,"career_launch_instrument")
	out["instrument_active"]=prop(scene,"career_launch_layout_active")==true
	controls["instrument"]=control(instrument,vr)
	for key in ["angle","power","heading","energy"]:controls["instrument_"+key]=control(prop(instrument,key),vr) if is_instance_valid(instrument) else {"exists":false}
	if is_instance_valid(instrument):
		var angle:Variant=prop(instrument,"angle")
		var power:Variant=prop(instrument,"power")
		out["instrument_bindings"]={"angle_original":is_instance_valid(angle) and prop(angle,"source")==prop(scene,"aim_slider"),"power_original":is_instance_valid(power) and prop(power,"source")==prop(scene,"power_slider"),"radial":prop(angle,"radial") if is_instance_valid(angle) else null}
	var stock:Variant=prop(scene,"career_stock_layout")
	out["stock_reflow"]=prop(stock,"applied")==true if is_instance_valid(stock) else false
	controls["stock_compact"]=control(prop(stock,"compact"),vr) if is_instance_valid(stock) else {"exists":false}
	var timing:Variant=prop(scene,"timing_hud")
	controls["timing_hud"]=control(timing,vr)
	out["ring_reflow"]=prop(timing,"ring_compact_reflow")==true if is_instance_valid(timing) else false
	for key in ["aim_dial","power_meter","set_button","charge_button","loft_input","loft_minus","loft_plus","loft_box","control_row","power_column","aim_column","action_column"]:
		controls["timing_"+key]=control(prop(timing,key),vr) if is_instance_valid(timing) else {"exists":false}
	if is_instance_valid(timing):
		out["timing_ranges"]={"power_min":prop(timing,"power_min"),"power_max":prop(timing,"power_max"),"power_value":prop(timing,"power_value"),"angle_value":prop(timing,"angle_value"),"offset":prop(timing,"offset_value")}
	var rail:Variant=prop(scene,"live_trial_hud")
	controls["trial_rail"]=control(rail,vr)
	out["trial_rail_active"]=prop(rail,"active")==true if is_instance_valid(rail) else false
	if is_instance_valid(rail):
		out["trial_rail"]={"speed":str(rail.speed_label.text),"peak":str(rail.peak_label.text),"camera":str(rail.camera_label.text),"objective":str(rail.objective_label.text),"ratio":rail.speed_bar.value,"input_ignored":rail.mouse_filter==Control.MOUSE_FILTER_IGNORE}
	return out
