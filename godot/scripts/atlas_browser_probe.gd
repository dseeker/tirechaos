extends Node
## Diagnostic-only read-only QA observer in actual exported Web game.
## No scene, input, physics, save or career mutation.
var elapsed:=0.0
func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	if not OS.has_feature("web") or not bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('qa') === '1'")):set_process(false)
func rect(c:Control)->Array:
	if not is_instance_valid(c):return []
	var v:=get_viewport().get_visible_rect()
	var r:=c.get_global_rect()
	return [(r.position.x-v.position.x)/v.size.x,(r.position.y-v.position.y)/v.size.y,r.size.x/v.size.x,r.size.y/v.size.y]
func _process(delta:float)->void:
	elapsed+=delta
	if elapsed<.15:return
	elapsed=0.0
	var g:=get_tree().current_scene
	if not is_instance_valid(g):return
	var n:=get_node_or_null("/root/ModeNavigation")
	var data:Dictionary={"scene":g.scene_file_path,"renderer":RenderingServer.get_current_rendering_method(),"atlas":false,"hub":false}
	if is_instance_valid(n) and is_instance_valid(n.hub):
		data["hub"]=n.hub.visible
		data["explore_card"]=rect(n.hub.cards[11])
		data["hub_scroll"]=rect(n.hub.scroll)
		data["main_menu"]=rect(n.main_menu_button)
	if "exploration_panel" in g and is_instance_valid(g.exploration_panel):
		var p:Node=g.exploration_panel
		data["atlas"]=p.visible;data["stage"]=int(g.call("explore_stage_index"));data["read_only"]=g.career.read_only
		data["career_id"]=g.career.selected_id
		data["position"]=[g.tire.position.x,g.tire.position.y,g.tire.position.z]
		data["tire"]=p.tire_picker.selected;data["tire_count"]=p.tire_picker.item_count;data["mountain"]=p.stage_picker.selected
		data["tire_button"]=rect(p.tire_picker.open_button);data["previous"]=rect(p.tire_picker.previous_button)
		data["stage_button"]=rect(p.stage_picker.open_button);data["load"]=rect(p.stage_button)
		data["confirm"]=rect(p.confirm_button);data["return"]=rect(p.cancel_button)
		data["zoom"]=rect(p.zoom_slider);data["fit"]=rect(p.fit_button);data["zoom_value"]=p.map.zoom
		data["controls_scroll"]=rect(p.controls_scroll)
		data["chooser"]=is_instance_valid(p.choice_overlay)
		if data["chooser"]:
			data["choice_scroll"]=rect(p.choice_scroll);data["scroll_value"]=p.choice_scroll.scroll_vertical
			var rows:Array=[]
			for row in p.choice_rows:rows.append(rect(row))
			data["rows"]=rows
	JavaScriptBridge.eval("window.__atlasQa="+JSON.stringify(data))
