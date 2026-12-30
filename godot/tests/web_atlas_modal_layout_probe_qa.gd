extends RefCounted
## Passive read-back only for real exported Web QA. No controls constructed,
## no fake capability, state mutator, synthetic event, focus or game call.
## The external actual CDP touch route must enforce all gates after genuine
## UI actions. Native headless cannot qualify this Web foreground defect.
static func _rect(value:Rect2)->Array:
	return [value.position.x,value.position.y,value.size.x,value.size.y]

static func _clip(control:Control)->Rect2:
	if not is_instance_valid(control) or not control.is_visible_in_tree():return Rect2()
	var area:=control.get_global_rect().intersection(control.get_viewport().get_visible_rect())
	var parent:=control.get_parent()
	while is_instance_valid(parent):
		if parent is Control and (parent.clip_contents or parent is ScrollContainer):area=area.intersection(parent.get_global_rect())
		parent=parent.get_parent()
	return area

static func _control(c:Control)->Dictionary:
	if not is_instance_valid(c):return {"exists":false}
	return {"exists":true,"id":c.get_instance_id(),"visible":c.is_visible_in_tree(),"rect":_rect(c.get_global_rect()),"clip":_rect(_clip(c))}

static func _arrow_shape(button:Button)->Dictionary:
	if not is_instance_valid(button):return {"valid":false}
	var face:=button.get_theme_font("font")
	var text:=button.text
	var line:=TextLine.new()
	var glyphs:Array[Dictionary]=[]
	var index:=0
	var advance:=0.0
	var font_valid:=false
	if is_instance_valid(face) and line.add_string("→",face,button.get_theme_font_size("font_size")):
		glyphs=TextServerManager.get_primary_interface().shaped_text_get_glyphs(line.get_rid())
		for glyph in glyphs:
			var rid:RID=glyph.get("font_rid",RID())
			if rid.is_valid() and int(glyph.get("index",0))>0 and float(glyph.get("advance",0.0))>0.0:
				font_valid=true;index=int(glyph.index);advance=float(glyph.advance)
	return {"text":text,"ends_with_covered_arrow":text.ends_with("→"),"no_old_tofu_codepoint":not text.contains("▾"),"glyph_index":index,"advance":advance,"valid":font_valid}

static func snapshot(root:Window)->Dictionary:
	if not OS.has_feature("web") or not is_instance_valid(root):return {"actual_web":false}
	var web:Variant=root.get_node_or_null("WebStatus")
	var scene:=root.get_tree().current_scene
	if not is_instance_valid(web) or not bool(web.qa) or not is_instance_valid(scene):return {"actual_web":true,"qa":false}
	var bar:Control=web.bar
	var button:Button=bar.get_child(0) as Button if is_instance_valid(bar) and bar.get_child_count()>0 else null
	var settings:Variant=root.get_node_or_null("PlayerSettings")
	var visible_settings:bool=is_instance_valid(settings) and is_instance_valid(settings.panel) and settings.panel.is_visible_in_tree()
	var out:Dictionary={"actual_web":true,"qa":true,"atlas_owns_view":web.atlas_owns_view(scene),"settings_bar":_control(bar),"settings_entry":_control(button),"settings_visible":visible_settings}
	if not "exploration_panel" in scene:return out
	var atlas:Variant=scene.get("exploration_panel")
	if not is_instance_valid(atlas) or not (atlas is FreeExplorePanel) or not scene.is_ancestor_of(atlas):return out
	var panel:=atlas as FreeExplorePanel
	var choice_visible:=is_instance_valid(panel.choice_overlay) and panel.choice_overlay.is_visible_in_tree()
	out["atlas"]=_control(panel)
	out["choice_overlay_visible"]=choice_visible
	out["title"]=_control(panel.title_label)
	out["cancel"]=_control(panel.cancel_button)
	out["confirm"]=_control(panel.confirm_button)
	out["map"]=_control(panel.map)
	out["stage_choice"]=_control(panel.stage_picker.open_button)
	out["tire_choice"]=_control(panel.tire_picker.open_button)
	out["stage_arrow"]=_arrow_shape(panel.stage_picker.open_button)
	out["tire_arrow"]=_arrow_shape(panel.tire_picker.open_button)
	out["selected_stage"]=panel.stage_picker.selected
	out["selected_tire"]=panel.tire_picker.selected
	out["selected_point"]=[panel.map.selected.x,panel.map.selected.y]
	if "tire" in scene and is_instance_valid(scene.tire):
		out["body_id"]=scene.tire.get_instance_id()
		out["body_position"]=[scene.tire.position.x,scene.tire.position.y,scene.tire.position.z]
		out["body_frozen"]=scene.tire.freeze
	return out
