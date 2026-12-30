extends RefCounted
## QA-only passive observation of the actual dedicated Web Settings route.
## Never creates a menu/control, injects input, emits a signal, sets a value,
## changes quality or writes a save. Called only by the explicit Web QA reader.
const TARGET_CSS:=44.0

static func _array(r:Rect2)->Array:
	return [r.position.x,r.position.y,r.size.x,r.size.y]

static func _rect(control:Control)->Rect2:
	var transform:=control.get_global_transform_with_canvas()
	var points:Array[Vector2]=[transform*Vector2.ZERO,transform*Vector2(control.size.x,0),transform*Vector2(0,control.size.y),transform*control.size]
	var lo:=points[0];var hi:=points[0]
	for point in points:lo=lo.min(point);hi=hi.max(point)
	return Rect2(lo,hi-lo)

static func _clipped(control:Control,viewport_rect:Rect2)->Rect2:
	var result:=_rect(control).intersection(viewport_rect)
	var parent:=control.get_parent()
	while is_instance_valid(parent):
		if parent is Control and (parent.clip_contents or parent is ScrollContainer):result=result.intersection(_rect(parent))
		parent=parent.get_parent()
	return result

static func _geometry(root:Window)->Dictionary:
	var raw:Variant=JavaScriptBridge.eval("(()=>{const c=document.getElementById('canvas')||document.querySelector('canvas');if(!c)return '';const r=c.getBoundingClientRect();const v=window.visualViewport;return JSON.stringify({canvas:[r.left,r.top,r.width,r.height],backing:[c.width,c.height],visual:v?[v.offsetLeft,v.offsetTop,v.width,v.height]:[0,0,window.innerWidth,window.innerHeight],touchPoints:Number(navigator.maxTouchPoints)||0});})()")
	if not raw is String or raw.is_empty():return {"qualified":false}
	var data:Variant=JSON.parse_string(raw)
	if not data is Dictionary or not data.get("canvas") is Array or not data.get("backing") is Array or not data.get("visual") is Array:return {"qualified":false}
	if data.canvas.size()!=4 or data.backing.size()!=2 or data.visual.size()!=4:return {"qualified":false}
	var canvas:=Rect2(float(data.canvas[0]),float(data.canvas[1]),float(data.canvas[2]),float(data.canvas[3]))
	var backing:=Vector2(float(data.backing[0]),float(data.backing[1]))
	var visual:=Rect2(float(data.visual[0]),float(data.visual[1]),float(data.visual[2]),float(data.visual[3]))
	var transform:=root.get_final_transform()
	var result:=LegacyTabletSettingsLayout.from_geometry(transform,canvas.size,backing)
	if not result.qualified or not canvas.has_area() or not visual.has_area():return {"qualified":false,"touch_points":int(data.get("touchPoints",0))}
	var scale:=canvas.size/backing
	var axis_aligned:bool=absf(transform.x.y)<.00001 and absf(transform.y.x)<.00001 and transform.x.x>0.0 and transform.y.y>0.0
	return {"qualified":true,"axis_aligned":axis_aligned,"canvas":canvas,"visual":visual,"backing":backing,"transform":transform,"factor":scale,"css_per_logical":result.css_per_logical,"minimum_logical":result.minimum_logical,"touch_points":int(data.get("touchPoints",0))}

static func _css(logical:Rect2,geometry:Dictionary)->Rect2:
	var canvas:Rect2=geometry.canvas
	var transform:Transform2D=geometry.transform
	var factor:Vector2=geometry.factor
	var points:Array[Vector2]=[logical.position,logical.position+Vector2(logical.size.x,0),logical.position+Vector2(0,logical.size.y),logical.end]
	var low:=canvas.position+(transform*points[0])*factor
	var high:=low
	for point in points:
		var css:=canvas.position+(transform*point)*factor
		low=low.min(css);high=high.max(css)
	return Rect2(low,high-low)

static func _count(node:Object,signal_name:StringName)->int:
	return node.get_signal_connection_list(signal_name).size() if node.has_signal(signal_name) else 0

static func _record(control:Control,viewport_rect:Rect2,geometry:Dictionary)->Dictionary:
	if not is_instance_valid(control) or not control.is_inside_tree() or control.get_viewport()!=control.get_tree().root:return {}
	var logical:=_rect(control)
	var clipped:=_clipped(control,viewport_rect)
	var visible:bool=control.is_visible_in_tree()
	var enabled:bool=visible and control.mouse_filter!=Control.MOUSE_FILTER_IGNORE
	if control is BaseButton:enabled=enabled and not control.disabled
	if control is Slider:enabled=enabled and control.editable
	var css:=Rect2();var clipped_css:=Rect2()
	if geometry.get("qualified",false):
		css=_css(logical,geometry)
		var canvas:Rect2=geometry.canvas
		var visual:Rect2=geometry.visual
		clipped_css=_css(clipped,geometry).intersection(canvas).intersection(visual)
	var target44:bool=visible and geometry.get("qualified",false) and geometry.get("axis_aligned",false) and clipped_css.size.x>=TARGET_CSS and clipped_css.size.y>=TARGET_CSS
	var row:Dictionary={"id":control.get_instance_id(),"path":str(control.get_path()),"parent":str(control.get_parent().get_path()),"class":control.get_class(),"visible":visible,"enabled":enabled,"logical":_array(logical),"clipped_logical":_array(clipped),"css":_array(css),"clipped_css":_array(clipped_css),"visible_44_css":target44,"actionable_44_css":target44 and enabled,"full_logical":clipped.is_equal_approx(logical),"pressed_callbacks":_count(control,&"pressed"),"toggled_callbacks":_count(control,&"toggled"),"value_callbacks":_count(control,&"value_changed"),"item_selected_callbacks":_count(control,&"item_selected")}
	if control is Button:row["text"]=control.text;row["button_pressed"]=control.button_pressed
	if control is OptionButton:row["selected"]=control.selected;row["item_count"]=control.item_count;row["popup_visible"]=control.get_popup().visible
	if control is ScrollContainer:
		var bar:VScrollBar=(control as ScrollContainer).get_v_scroll_bar()
		row["scroll_vertical"]=control.scroll_vertical
		row["scroll_capacity"]=maxf(0.0,bar.max_value-bar.page)
	return row

static func _add(rows:Dictionary,key:String,control:Variant,viewport_rect:Rect2,geometry:Dictionary)->void:
	if control is Control:
		var row:=_record(control,viewport_rect,geometry)
		if not row.is_empty():rows[key]=row

static func snapshot(root:Window)->Dictionary:
	if not OS.has_feature("web"):return {}
	if not bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('qa') === '1' && new URLSearchParams(location.search).get('touch-e2e') === '1'")):return {}
	var settings:Variant=root.get_node_or_null("PlayerSettings")
	var web_status:Variant=root.get_node_or_null("WebStatus")
	var navigation:Variant=root.get_node_or_null("ModeNavigation")
	if not is_instance_valid(settings) or not is_instance_valid(web_status) or not is_instance_valid(navigation) or not is_instance_valid(settings.panel):return {}
	var viewport_rect:=root.get_visible_rect()
	var geometry:=_geometry(root)
	var targets:Dictionary={}
	var web_entry:Control
	if is_instance_valid(web_status.bar) and web_status.bar.get_child_count()==1 and web_status.bar.get_child(0) is Control:web_entry=web_status.bar.get_child(0)
	_add(targets,"settings/web_entry",web_entry,viewport_rect,geometry)
	_add(targets,"settings/experimental_button",settings.experimental_button,viewport_rect,geometry)
	_add(targets,"settings/return",settings.return_button,viewport_rect,geometry)
	_add(targets,"settings/settings_scroll",settings.touch_settings_scroll,viewport_rect,geometry)
	_add(targets,"settings/experimental_scroll",settings.experimental_scroll,viewport_rect,geometry)
	_add(targets,"settings/experimental_reset",settings.experimental_reset,viewport_rect,geometry)
	_add(targets,"settings/experimental_back",settings.experimental_back,viewport_rect,geometry)
	for i in settings.touch_experimental_tabs.size():_add(targets,"settings/category/"+str(i),settings.touch_experimental_tabs[i],viewport_rect,geometry)
	for key in settings.experimental_controls:_add(targets,"settings/experiment/"+str(key),settings.experimental_controls[key],viewport_rect,geometry)
	for key in settings.controls:
		var control:Variant=settings.controls[key]
		if control is BaseButton or control is Slider:_add(targets,"settings/control/"+str(key),control,viewport_rect,geometry)
	var footer:=settings.panel.find_child("LegacyTabletSettingsFooter",true,false) as HBoxContainer
	_add(targets,"settings/legacy_footer",footer,viewport_rect,geometry)
	var same_footer:bool=is_instance_valid(footer) and footer.get_child_count()==2 and settings.experimental_button.get_parent()==footer and settings.return_button.get_parent()==footer
	var scene:=root.get_tree().current_scene
	var public_geometry:Dictionary={"qualified":geometry.get("qualified",false),"touch_points":geometry.get("touch_points",0),"axis_aligned":geometry.get("axis_aligned",false)}
	if public_geometry.qualified:
		var transform:Transform2D=geometry.transform
		var backing:Vector2=geometry.backing
		public_geometry.merge({"canvas":_array(geometry.canvas),"visual":_array(geometry.visual),"backing":[backing.x,backing.y],"root_final_transform":[transform.x.x,transform.x.y,transform.y.x,transform.y.y,transform.origin.x,transform.origin.y],"css_per_logical":geometry.css_per_logical,"minimum_logical":geometry.minimum_logical})
	var preferences:Dictionary=settings.experimental_snapshot()
	var persistence:Dictionary=settings.experimental_persistence_snapshot()
	return {"schema":1,"frame":Engine.get_process_frames(),"viewport":_array(viewport_rect),"geometry":public_geometry,"dedicated":WebProfile.ipad_full_quality_active(),"legacy_layout_active":LegacyTabletSettingsLayout.active(),"legacy_entry_same_original":is_instance_valid(web_entry) and web_entry==web_status.legacy_settings_target,"legacy_fixed_footer_same_originals":same_footer,"actual_direct_adapter_present":is_instance_valid(navigation.touch_review),"actual_mouse_from_touch":Input.emulate_mouse_from_touch,"actual_touch_from_mouse":Input.emulate_touch_from_mouse,"actual_direct_requested":ExperimentalFeatures.runtime_requested(&"touch_first_controls"),"actual_render_scale":root.scaling_3d_scale,"actual_quality":int(settings.values["quality"]),"actual_settings_visible":settings.panel.visible,"actual_experimental_visible":settings.panel.visible and settings.experimental_visible,"actual_category":settings.touch_experimental_category,"actual_paused":root.get_tree().paused,"actual_scene_id":scene.get_instance_id() if is_instance_valid(scene) else -1,"actual_touch_preference":preferences.get("touch_first_controls",{}),"actual_persistence":persistence,"career_save_sha256":FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "absent","targets":targets}
