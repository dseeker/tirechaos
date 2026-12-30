extends SceneTree
## Actual original native Career Garage short-layout/return/route proof.
## Prior history is explicit in-memory read-only fixture, not user unlock.
const SWISS:="res://scenes/swiss_nextgen_stage.tscn"
const Garage=preload("res://scripts/career_garage.gd")
const SafeOwner=preload("res://scripts/native_touch_safe_area_owner_review.gd")
const CAREER:="res://scenes/descent_next_gen.tscn"
var checks:=0
var failures:=0
var dims:=Vector2i(1280,720)
var arm:="positive"
var nav:Variant
var review:Variant
var raw_actions:=0
var raw_swipes:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func frames(n:=4)->void:
	for i in n:await process_frame
func touch(p:Vector2,index:int,pressed:bool,canceled:=false)->void:
	var event:=InputEventScreenTouch.new()
	event.position=p;event.index=index;event.pressed=pressed;event.canceled=canceled
	root.push_input(event,true)
	await frames(2)
func drag(p:Vector2,index:int,relative:Vector2)->void:
	var event:=InputEventScreenDrag.new()
	event.position=p;event.index=index;event.relative=relative
	root.push_input(event,true)
	await frames(2)
func visible_rect(c:Control)->Rect2:
	if not is_instance_valid(c) or not c.is_visible_in_tree():return Rect2()
	var area:=c.get_global_rect().intersection(root.get_visible_rect())
	var parent:=c.get_parent()
	while is_instance_valid(parent):
		if parent is Control and (parent.clip_contents or parent is ScrollContainer):area=area.intersection(parent.get_global_rect())
		parent=parent.get_parent()
	return area
func safe(c:Control)->bool:
	var area:=visible_rect(c)
	return area.size.x>=44.0 and area.size.y>=44.0
func full(c:Control)->bool:
	return safe(c) and visible_rect(c).is_equal_approx(c.get_global_rect())
func reveal(c:Control)->bool:
	if not is_instance_valid(c) or not c.is_visible_in_tree():return false
	var scrollers:Array[ScrollContainer]=[]
	var parent:=c.get_parent()
	while is_instance_valid(parent):
		if parent is ScrollContainer:scrollers.append(parent)
		parent=parent.get_parent()
	for attempt in 30:
		if safe(c):return true
		var moved:=false
		for scroll in scrollers:
			var r:=visible_rect(scroll)
			if r.size.y<56.0:continue
			var target:=c.get_global_rect()
			if r.intersection(target).size.y>=44.0:continue
			var direction:=1.0 if target.get_center().y<r.get_center().y else -1.0
			var start:=r.get_center()-Vector2(0,direction*r.size.y*.30)
			var end:=r.get_center()+Vector2(0,direction*r.size.y*.30)
			var before:=scroll.scroll_vertical
			await touch(start,8,true);await drag(end,8,end-start);await touch(end,8,false)
			raw_swipes+=1
			print("SWISS TOUCH SCROLL ",before," -> ",scroll.scroll_vertical," target ",c.name," visible ",visible_rect(c))
			if scroll.scroll_vertical!=before:moved=true;break
		if not moved:return false
	return safe(c)
func tap(c:Control)->bool:
	if not await reveal(c):
		check(false,"actual reachable visible 44-logical touch target "+str(c.name if is_instance_valid(c) else "missing"));return false
	var r:=visible_rect(c)
	print("SWISS TOUCH TARGET ",c.name," actual ",c.get_global_rect()," clipped ",r)
	await touch(r.get_center(),0,true);await touch(r.get_center(),0,false);raw_actions+=1
	return true
func button(parent:Node,text:String,exact:=false)->Button:
	if not is_instance_valid(parent):return null
	for node in parent.get_children():
		if node is Button and (node.text==text if exact else node.text.contains(text)):return node
		var nested:=button(node,text,exact)
		if is_instance_valid(nested):return nested
	return null
func wait_scene(path:String)->bool:
	for i in 240:
		if is_instance_valid(current_scene) and current_scene.scene_file_path==path:
			await frames(8);return true
		await process_frame
	check(false,"actual scene entered "+path);return false
func option(c:OptionButton,index:int)->bool:
	if not await tap(c):return false
	var sheet:Control=review.get_node_or_null("TouchChoiceSheet")
	check(is_instance_valid(sheet),"actual original option uses direct-touch choice sheet")
	if not is_instance_valid(sheet):return false
	var text:=("✓  " if index==c.selected else "")+c.get_item_text(index)
	var row:=button(sheet,text,true)
	check(is_instance_valid(row) and not row.disabled,"actual original choice row available "+text)
	if not is_instance_valid(row) or row.disabled:return false
	if not await tap(row):return false
	check(c.selected==index,"actual original OptionButton selected through raw touch")
	return c.selected==index
func slider(c:Slider,ratio:float)->bool:
	if not await reveal(c):
		check(false,"actual original slider reachable");return false
	var r:=visible_rect(c)
	var point:=r.position+Vector2(r.size.x*ratio,r.size.y*.5)
	await touch(point,1,true);await touch(point,1,false);raw_actions+=1
	return true
func saved_hash()->String:return FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "absent"
func fixture_profile()->CareerRuntime:
	var runtime:=CareerRuntime.new()
	runtime.read_only=true
	# Existing swiss_campaign_bridge QA's exact in-memory prior-history
	# input. No current/future award, no disk writes, no unlocked user save.
	for i in range(4):
		runtime.progress.clean_stars[i]=2
		runtime.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	runtime.progress.selected_tire="suv";runtime.selected_id="suv"
	return runtime
func garage_geometry(garage:Variant)->Dictionary:
	var stage_picker:Control=garage.stage_picker
	var mode_picker:Control=garage.mode_picker
	var load:Control=garage.short_load_button
	var back:Control=garage.short_back_button
	var row:Dictionary={"viewport":str(root.get_visible_rect()),"garage":str(garage.get_global_rect()),"margin":str(garage.short_margin.get_global_rect()),"margin_min":str(garage.short_margin.get_combined_minimum_size()),"contents":str(garage.short_contents.get_global_rect()),"contents_min":str(garage.short_contents.get_combined_minimum_size()),"footer":str(garage.footer_controls.get_global_rect()),"footer_vertical":garage.footer_controls.vertical,"stage":str(stage_picker.get_global_rect()),"stage_clip":str(visible_rect(stage_picker)),"mode":str(mode_picker.get_global_rect()),"mode_clip":str(visible_rect(mode_picker)),"load":str(load.get_global_rect()),"load_clip":str(visible_rect(load)),"return_clip":str(visible_rect(back)),"catalog":str(visible_rect(garage.catalog_scroll)),"hero":str(visible_rect(garage.hero_scroll)),"note":str(visible_rect(garage.mode_note)),"active":garage.touch_short_layout_active}
	print("GARAGE SHORT ACTUAL GEOMETRY ",JSON.stringify(row))
	return row
func garage_fixed_targets(garage:Variant)->bool:
	return full(garage.stage_picker) and full(garage.mode_picker) and full(garage.short_load_button) and full(garage.short_back_button)

func garage_saved_off_stock_targets(garage:Variant)->bool:
	# Saved direct OFF has no binder minimum override. Exact original native
	# 86ddb CareerGarage blob fa477886510163ad73343d4034e56d363a448869,
	# button_skin line112 authored 42 logical height for all four controls.
	# 10d37 saved-OFF prior actual RED was preserved: all four were fully
	# exposed at 42, not 44. This validates original stock geometry only,
	# never a touch-target qualification or a relaxed direct-touch gate.
	if is_instance_valid(review) or ExperimentalFeatures.runtime_requested(&"touch_first_controls"):return false
	for c in [garage.stage_picker,garage.mode_picker,garage.short_load_button,garage.short_back_button]:
		if not is_instance_valid(c) or not c.is_visible_in_tree() or not is_equal_approx(c.custom_minimum_size.y,42.0):return false
		var actual:Rect2=c.get_global_rect()
		var clipped:=visible_rect(c)
		if actual.size.x<42.0 or not is_equal_approx(actual.size.y,42.0) or not clipped.is_equal_approx(actual):return false
	return true
func garage_compact_target(garage:Variant)->bool:
	if not garage.touch_short_layout_active or garage.footer_controls.vertical:return false
	if not garage_fixed_targets(garage) or not root.get_visible_rect().encloses(garage.short_margin.get_global_rect()) or not root.get_visible_rect().encloses(garage.short_contents.get_global_rect()) or not root.get_visible_rect().encloses(garage.mode_note.get_global_rect()):return false
	if not safe(garage.catalog_scroll) or not safe(garage.hero_scroll):return false
	for tab in garage.preview_tabs:
		if not full(tab):return false
	for view in [garage.true_scale_button,garage.detail_view_button]:
		if is_instance_valid(view) and view.is_visible_in_tree() and not full(view):return false
	return true
func stock_restored(garage:Variant)->bool:
	return not garage.touch_short_layout_active and garage.short_margin.get_theme_constant("margin_left")==30 and garage.short_margin.get_theme_constant("margin_top")==30 and garage.short_contents.get_theme_constant("separation")==10 and garage.short_breadcrumb.visible and garage.short_collection_hint.visible and garage.short_footer_caption.visible and garage.mode_picker.size_flags_horizontal==garage.short_mode_flags and garage.mode_picker.text_overrun_behavior==garage.short_mode_overrun and garage.stage_picker.text_overrun_behavior==garage.short_stage_overrun

func callbacks(garage:Variant)->Array:
	return [garage.stage_picker.get_signal_connection_list("item_selected").size(),garage.mode_picker.get_signal_connection_list("item_selected").size(),garage.short_load_button.get_signal_connection_list("pressed").size(),garage.short_back_button.get_signal_connection_list("pressed").size()]

func witness_geometry(garage:Variant)->void:
	var policy:Dictionary={"logical_visible":Rect2(0,0,1100,620)}
	var safe:=SafeOwner.prospective_extent(policy,Vector4(70,60,-70,-60))
	check(safe==Vector2(960,500) and Garage.short_layout_for(safe,true) and not Garage.short_layout_for(Vector2(1100,620),true),"pure prospective safe extent chooses compact independently of full root")
	check(not Garage.short_layout_for(safe,false) and not Garage.short_layout_for(Vector2(-1,500),true),"pure prospective negative/invalid gate")
	check(Garage.native_short_review_requested(PackedStringArray(["--native-garage-short-layout-review"]),true) and not Garage.native_short_review_requested(PackedStringArray(["--native-garage-short-layout-review","--no-native-garage-short-layout-review"]),true) and not Garage.native_short_review_requested(PackedStringArray(["--native-garage-short-layout-review","--no-garage-touch-short-layout"]),true) and not Garage.native_short_review_requested(PackedStringArray(["--native-garage-short-layout-review"]),false),"pure positive, both explicit negatives and direct OFF")
	check(garage.native_safe_margin==garage.short_margin and garage.short_margin.get_parent()==garage and not garage._native_safe_area_pilot and not nav.native_safe_review_requested() and not is_instance_valid(nav.native_hub_safe_area),"actual same original native margin/no second owner in headless")
	garage_geometry(garage)

func positive_route(garage:Variant,runtime:CareerRuntime)->void:
	var viewport:=root.get_visible_rect().size
	var expected:=Garage.short_layout_for(viewport,true)
	check(garage.touch_short_layout_requested and garage.touch_short_layout_active==expected,"actual explicit compact request/viewport gate")
	if expected:
		check(garage_compact_target(garage),"actual complete compact modal, original fixed targets and both scroll surfaces visible")
	else:check(stock_restored(garage) and garage_fixed_targets(garage),"actual wide stock layout/fixed targets")
	if failures!=0:return
	var ids:=[garage.stage_picker.get_instance_id(),garage.mode_picker.get_instance_id(),garage.short_load_button.get_instance_id(),garage.short_back_button.get_instance_id()]
	var picks:=[garage.mode_picker.selected,garage.stage_picker.selected]
	var original_callbacks:=callbacks(garage)
	check(original_callbacks==[1,1,1,1],"actual original callbacks exactly once")
	var settings:Variant=root.get_node("PlayerSettings")
	var quality:int=settings.values.quality
	var scale:=root.scaling_3d_scale
	var before:=saved_hash()
	if expected:
		root.content_scale_size=Vector2i(1280,720);root.size=Vector2i(1280,720);await frames(12)
		check(stock_restored(garage) and garage_fixed_targets(garage),"actual wide resize restores original layout and all fixed actions")
		root.content_scale_size=dims;root.size=dims;await frames(12)
		check(garage_compact_target(garage),"actual return to short restores both real scrolls and fixed targets")
	check(ids==[garage.stage_picker.get_instance_id(),garage.mode_picker.get_instance_id(),garage.short_load_button.get_instance_id(),garage.short_back_button.get_instance_id()] and picks==[garage.mode_picker.selected,garage.stage_picker.selected] and callbacks(garage)==original_callbacks,"actual resize keeps control identities, selections, and callbacks")
	check(settings.values.quality==quality and is_equal_approx(root.scaling_3d_scale,scale) and saved_hash()==before,"actual layout keeps quality and saved progression")
	var game:Variant=current_scene
	if not await tap(garage.short_back_button):return
	check(not garage.visible and current_scene==game and game.career==runtime,"actual original Return closes Garage without scene/runtime transition")
	if failures!=0:return
	var toggle:Control=review.get_node_or_null("TouchActionToggle")
	if not await tap(toggle):return
	var action_sheet:Control=review.get_node_or_null("TouchActionsSheet")
	if not is_instance_valid(action_sheet):check(false,"actual action sheet");return
	if not await tap(button(action_sheet,"GARAGE / ATLAS",true)):return
	check(garage.visible and current_scene==game and garage.stage_picker.get_instance_id()==ids[0] and callbacks(garage)==original_callbacks,"actual real Garage action reopens same original controls")
	if expected:
		check(garage_compact_target(garage),"actual compact still fits after Return and reentry")
	if failures!=0:return
	var picker:OptionButton=garage.stage_picker
	check(not picker.is_item_disabled(4) and picker.selected==4,"actual earned Swiss stage is recommended")
	if failures!=0:return
	if not await option(picker,4):return
	if not await tap(garage.short_load_button):return
	if not await wait_scene(SWISS):return
	var stage:Variant=current_scene
	check(stage.state=="READY" and stage.career==runtime and stage.tire.freeze and stage.launch_serial==0 and stage.stage_score==0 and saved_hash()==before,"actual original Load Mountain enters genuine Swiss READY with same read-only runtime, no launch or save")

func run()->void:
	if OS.get_environment("TOUCH_JOURNEY_ISOLATED")!="1" or not OS.get_environment("XDG_DATA_HOME").contains("native-garage-short-qa"):
		check(false,"explicit named disposable native profile required");finish();return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--native-garage-short-qa-arm="):arm=arg.trim_prefix("--native-garage-short-qa-arm=")
		if arg.begins_with("--touch-qa-size="):
			var parts:=arg.trim_prefix("--touch-qa-size=").split("x")
			if parts.size()==2:dims=Vector2i(int(parts[0]),int(parts[1]))
	if arm not in ["positive","negative","default","saved-off"]:
		check(false,"known actual arm");finish();return
	root.content_scale_size=dims;root.size=dims;await frames(6)
	nav=root.get_node("ModeNavigation");review=nav.touch_review
	check(root.get_visible_rect().size==Vector2(dims),"actual requested logical viewport")
	var direct_expected:=arm!="saved-off"
	check(is_instance_valid(review)==direct_expected and ExperimentalFeatures.runtime_requested(&"touch_first_controls")==direct_expected,"actual startup direct touch state")
	if failures!=0:finish();return
	var runtime:=fixture_profile()
	var before:=saved_hash()
	set_meta("everest_return_runtime",runtime);set_meta("everest_return_stage",3)
	var err:=change_scene_to_file(CAREER);check(err==OK,"actual native career scene entered")
	if err!=OK:finish();return
	await scene_changed;await frames(12)
	var game:Variant=current_scene
	var garage:Variant=game.career_panel
	check(is_instance_valid(garage) and garage.visible and game.career==runtime,"actual original Career Garage and read-only runtime")
	if not is_instance_valid(garage):finish();return
	witness_geometry(garage)
	if arm=="positive":
		if failures==0:await positive_route(garage,runtime)
	else:
		check(not garage.touch_short_layout_requested and stock_restored(garage),"actual default/negative/direct OFF retains original layout")
		if dims==Vector2i(720,400):
			check(not garage_fixed_targets(garage) and garage.footer_controls.vertical,"actual original short geometry remains blocked; negative not misreported accessible")
		elif dims==Vector2i(1280,720):
			if arm=="saved-off":check(garage_saved_off_stock_targets(garage),"actual original wide saved-OFF four fixed controls fully exposed at authored 42 logical; no binder")
			else:check(garage_fixed_targets(garage),"actual original wide fixed actions available")
		check(callbacks(garage)==[1,1,1,1] and game.career==runtime and saved_hash()==before,"no hidden click, no duplicate callback, no save mutation")
		if arm=="saved-off":
			var conf:=ConfigFile.new()
			check(conf.load("user://tirechaos-settings.cfg")==OK and conf.has_section_key("experimental","touch_first_controls") and conf.get_value("experimental","touch_first_controls")==false,"actual supplied saved explicit OFF remains false")
	finish()

func finish()->void:
	print("NATIVE GARAGE SHORT QA ",checks," checks, ",failures," failures raw_taps=",raw_actions," raw_swipes=",raw_swipes)
	quit(1 if failures>0 else 0)
