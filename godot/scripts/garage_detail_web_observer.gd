extends RefCounted
## QA-only read-only browser augmentation. Merge one call into the actual
## composed branch's WebStatus ?qa=1 path; do not ship this fixture as runtime.
const Observer=preload("res://scripts/garage_detail_qa_observer.gd")
var last_signature:Array=[]
var last_snapshot:Dictionary={}
static func point(p:Vector2)->Array:return [p.x,p.y]
static func center(c:Control,clip:Rect2)->Array:
	if not is_instance_valid(c) or not c.is_visible_in_tree():return []
	var rect:=c.get_global_rect().intersection(clip)
	if rect.size.x<12. or rect.size.y<12.:return []
	return point(rect.get_center())
func sample(scene:Node,settings:Node)->Dictionary:
	var status:Dictionary={}
	if not is_instance_valid(scene):return status
	var view:=scene.get_viewport().get_visible_rect()
	status["viewport"]=[view.size.x,view.size.y]
	status["career_save_sha"]=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	if is_instance_valid(settings):
		status["reduced"]=bool(settings.values.get("reduce_motion",false))
		if is_instance_valid(settings.panel) and settings.panel.visible and settings.controls.has("reduce_motion"):
			status["reduce_button"]=center(settings.controls["reduce_motion"],view)
	if "career" in scene and is_instance_valid(scene.get("tire")) and scene.career!=null:
		var body:RigidBody3D=scene.tire
		status["game"]={"id":scene.career.selected_id,"score":scene.stage_score,"shots":scene.shots,"state":scene.state,"position":[body.global_position.x,body.global_position.y,body.global_position.z],"velocity":[body.linear_velocity.x,body.linear_velocity.y,body.linear_velocity.z]}
	if not ("career_panel" in scene) or not is_instance_valid(scene.career_panel) or not scene.career_panel.visible:return status
	var garage=scene.career_panel
	var cards:Dictionary={}
	var card_clip:Rect2=garage.catalog_scroll.get_global_rect().intersection(view)
	for i in garage.rows.size():
		var row:Button=garage.rows[i]
		var clipped:=row.get_global_rect().intersection(card_clip)
		if clipped.size.x>40. and clipped.size.y>minf(125.,row.size.y*.65):
			cards[CareerProgress.TIRE_IDS[i]]=point(clipped.get_center())
	status["cards"]=cards
	status["card_scroll"]=point(card_clip.get_center())
	status["card_scroll_value"]=garage.catalog_scroll.get_v_scroll_bar().value
	var hero_clip:Rect2=garage.hero_scroll.get_global_rect().intersection(view)
	status["hero_scroll"]=point(hero_clip.get_center())
	status["hero_scroll_value"]=garage.hero_scroll.get_v_scroll_bar().value
	status["inspected"]=CareerProgress.TIRE_IDS[garage.inspected] if garage.inspected>=0 else ""
	status["caption"]=garage.hero_size.text
	status["control_centers"]={}
	var controls:Dictionary=status["control_centers"]
	for i in garage.preview_tabs.size():
		controls[["style","fit_tab","spec_tab"][i]]=center(garage.preview_tabs[i],view)
	for i in garage.livery_buttons.size():controls["livery_"+str(i)]=center(garage.livery_buttons[i],hero_clip)
	for i in garage.fitting_buttons.size():controls["fitting_"+str(i)]=center(garage.fitting_buttons[i],hero_clip)
	if is_instance_valid(garage.showroom_scale_button):
		controls["scale"]=center(garage.showroom_scale_button,hero_clip)
		controls["detail"]=center(garage.showroom_detail_button,hero_clip)
		status["note"]=garage.showroom_view_note.text
		status["turn_visible"]=garage.showroom_turn_row.visible
		if garage.showroom_turn_row.visible:
			controls["turn_left"]=center(garage.showroom_turn_row.get_child(0),hero_clip)
			controls["turn_right"]=center(garage.showroom_turn_row.get_child(1),hero_clip)
	status["controls_present"]=is_instance_valid(garage.showroom_scale_button)
	if is_instance_valid(garage.hero_studio):
		var studio=garage.hero_studio
		if is_instance_valid(studio.model) and studio.model.mesh:
			# Actual Web single-frame showroom is stationary between public UI
			# changes. Reproject only when its mesh/material/fitment/camera/
			# viewport/model pose changes; never at every browser frame.
			var signature:Array=[studio.item_id,studio.design_id,studio.fitting_level,studio.detail_mode,studio.model.mesh.get_instance_id(),studio.model.material_override.get_instance_id() if studio.model.material_override else 0,studio.camera.transform,studio.model.transform,studio.view.size]
			if signature!=last_signature:
				last_signature=signature
				last_snapshot=Observer.snapshot(studio)
			status["studio"]=last_snapshot
	return status
