extends SceneTree
## Actual stock-safe READY UI diagnostics; original controls, same actual launch.
const KEY:=&"career_stock_compact_ready"
var checks:=0
var bad:=0
var expected:=false
var width:=960
var height:=540
var geometry_rows:Array[Dictionary]=[]
var body_rows:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func check(v:bool,label:String)->void:
	checks+=1;bad+=int(not v);print("PASS " if v else "FAIL ",label)
func frames(n:=5)->void:
	for i in n:await process_frame
func fits(c:Control,view:Rect2)->bool:
	return is_instance_valid(c) and c.is_visible_in_tree() and view.grow(1.).encloses(c.get_global_rect())
func click_at(point:Vector2)->void:
	var m:=InputEventMouseMotion.new();m.position=point;m.global_position=point;root.push_input(m,true);await process_frame
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new();e.position=point;e.global_position=point;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=pressed
		root.push_input(e,true);await process_frame
func click(c:Control)->void:await click_at(c.get_global_rect().get_center())
func key(code:int)->void:
	for pressed in [true,false]:
		var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=pressed;root.push_input(e,true);await process_frame
func v3(v:Vector3)->Array:return [v.x,v.y,v.z]
func body(g:Node3D)->Dictionary:
	var t:RigidBody3D=g.tire
	return {"tick":g.tick,"time":g.time,"state":g.state,"shot":g.shots,"run":g.run_id,"position":v3(t.global_position),"basis":[v3(t.global_basis.x),v3(t.global_basis.y),v3(t.global_basis.z)],"velocity":v3(t.linear_velocity),"spin":v3(t.angular_velocity),"score":g.stage_score,"hits":g.career_hits.hits.size(),"path":g.total_path}
func save_hash()->String:return FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
func row(c:Control,view:Rect2)->Dictionary:
	var r:=c.get_global_rect();var m:=c.get_combined_minimum_size()
	return {"name":String(c.name),"class":c.get_class(),"text":c.text if c is Label or c is Button else "","parent":String(c.get_parent().name),"visible":c.is_visible_in_tree(),"rect":[r.position.x,r.position.y,r.size.x,r.size.y],"minimum":[m.x,m.y],"in_view":view.grow(1.).encloses(r)}
func measure(g:Node3D,label:String)->bool:
	var v:=root.get_visible_rect()
	var dock:Control=g.launch_controls
	var nav:Control=root.get_node("ModeNavigation").main_menu_button
	var aim:HSlider=g.aim_slider
	var power:HSlider=g.power_slider
	var launch:Button=g.launch_button
	var actual_compact:bool=is_instance_valid(g.career_stock_layout) and g.career_stock_layout.applied
	var want:=expected and v.size.x<1160.
	check(actual_compact==want,"actual startup/width READY reflow policy "+label)
	var interactive:Array[Control]=[]
	var all_rows:Array[Dictionary]=[]
	var all_ok:=fits(dock,v)
	for node in dock.find_children("*","Control",true,false):
		if not node.is_visible_in_tree():continue
		all_rows.append(row(node,v))
		if node is BaseButton or node is HSlider:
			interactive.append(node)
			all_ok=all_ok and fits(node,v) and dock.get_global_rect().grow(1.).encloses(node.get_global_rect())
	var no_overlap:=true
	for i in interactive.size():
		for j in i:
			no_overlap=no_overlap and not interactive[i].get_global_rect().grow(-.5).intersects(interactive[j].get_global_rect().grow(-.5))
	var nav_ok:=fits(nav,v) and not nav.get_global_rect().intersects(dock.get_global_rect())
	var nav_gap:float=dock.get_global_rect().position.y-nav.get_global_rect().end.y
	var short_want:=want and v.size.x<780. and v.size.y<440.
	if expected:
		check(g.career_stock_layout.short_applied==short_want,"actual short-height decoration policy "+label)
		if short_want:
			check(nav_gap>=2. and g.career_stock_layout.hint.text=="Q ACTION · B BOOST" and g.career_stock_layout.column.get_theme_constant("separation")==2,"actual compact hint/spacing and at least2px nav clearance "+label)
		else:
			check(g.career_stock_layout.hint.text==g.career_stock_layout.original_hint_text and g.career_stock_layout.column.get_theme_constant("separation")==g.career_stock_layout.original_column_separation,"actual original hint and vertical spacing restored "+label)
	check(all_ok and fits(launch,v) and not launch.disabled,"actual original launch and all visible stock pointer targets inside viewport/dock "+label)
	check(no_overlap and nav_ok,"actual original pointer targets separate and main navigation safe "+label)
	if want:
		check(g.career_stock_layout.aim==aim and g.career_stock_layout.power==power and g.career_stock_layout.launch==launch and aim.get_parent().get_parent()==g.career_stock_layout.compact and power.get_parent().get_parent()==g.career_stock_layout.compact and launch.get_parent()==g.career_stock_layout.compact,"actual original Range/Launch nodes reparented, not substituted "+label)
		check(aim.size.y>=44. and power.size.y>=44. and launch.size.y>=44. and dock.size.y<=v.size.y*.68,"actual compact pointer minimum44 and panel height bound "+label)
		check(g.controls.autowrap_mode==TextServer.AUTOWRAP_WORD_SMART,"actual same full help text wraps "+label)
	elif expected:
		check(aim.get_parent().get_parent()==g.career_stock_layout.primary and power.get_parent().get_parent()==g.career_stock_layout.primary and launch.get_parent()==g.career_stock_layout.primary and aim.custom_minimum_size==g.career_stock_layout.original_aim_min and power.custom_minimum_size==g.career_stock_layout.original_power_min,"actual original wide nodes and minima restored "+label)
	geometry_rows.append({"label":label,"viewport":[v.size.x,v.size.y],"dock":row(dock,v),"launch":row(launch,v),"aim":row(aim,v),"power":row(power,v),"help":row(g.controls,v),"all_visible":all_rows,"all_inside":all_ok,"no_overlap":no_overlap,"nav_clear":nav_ok,"nav_gap_px":nav_gap,"short_decoration":short_want,"compact":actual_compact,"aim_value":aim.value,"power_value":power.value,"shot":g.shots,"run":g.run_id})
	return all_ok and no_overlap and nav_ok
func select_real_slider(slider:HSlider,value:float)->bool:
	var r:=slider.get_global_rect()
	var f:=clampf((value-slider.min_value)/(slider.max_value-slider.min_value),0.,1.)
	# Real pointer selection followed by actual accessible stock arrow nudges.
	# Theme grabber margins vary: use observed step, never assign Range.value.
	await click_at(r.position+Vector2(r.size.x*f,r.size.y*.5))
	for i in 45:
		if absf(slider.value-value)<.011:break
		await key(KEY_RIGHT if slider.value<value else KEY_LEFT)
	return absf(slider.value-value)<.011 and root.gui_get_focus_owner()==slider
func resize(w:int,h:int)->void:
	root.content_scale_size=Vector2i(w,h);root.size=Vector2i(w,h);await frames(12)
func finish(g:Node3D,initial:Dictionary)->void:
	print("CAREER STOCK COMPACT ACTUAL ",JSON.stringify({"width":width,"height":height,"expected":expected,"initial":initial,"geometry":geometry_rows,"physical_rows":body_rows,"checks":checks,"failures":bad,"native_raster_proven":false}))
	quit(int(bad>0))
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if "--execute-career-stock-compact-qa" not in args:quit(2);return
	var pref:Variant=null
	for a in args:
		if a=="--career-stock-compact-expect=on":expected=true
		elif a.begins_with("--career-stock-compact-width="):width=int(a.trim_prefix("--career-stock-compact-width="))
		elif a.begins_with("--career-stock-compact-height="):height=int(a.trim_prefix("--career-stock-compact-height="))
		elif a=="--career-stock-compact-save=on":pref=true
		elif a=="--career-stock-compact-save=off":pref=false
	var settings:=root.get_node("PlayerSettings")
	var policy:=ExperimentalFeatures.status(KEY,settings.experimental_values)
	check(not policy.default_on and policy.runtime_effective==expected and settings.experimental_controls.has(String(KEY)),"actual startup request and settings item")
	check(not ExperimentalFeatures.requested(KEY,PackedStringArray(["--career-stock-compact-ready","--no-career-stock-compact-ready"]),false),"explicit negative wins")
	if pref is bool:
		check(settings.set_experimental_value(String(KEY),pref),"actual public preference setter")
		check(settings.experimental_values[String(KEY)]==pref and settings.experimental_persistence_snapshot().config_matches_preferences,"actual ConfigFile persisted preference")
		check(ExperimentalFeatures.runtime_requested(KEY)==expected,"saved toggle never mutates current startup policy")
		print("CAREER STOCK COMPACT PREF ",JSON.stringify({"policy":ExperimentalFeatures.status(KEY,settings.experimental_values),"checks":checks,"failures":bad}))
		quit(int(bad>0));return
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	await resize(width,height)
	if change_scene_to_file("res://scenes/descent_next_gen.tscn")!=OK:quit(3);return
	await scene_changed
	var g:Node3D=current_scene
	for i in 1800:
		await process_frame
		if is_instance_valid(g.tire) and g.state=="READY":break
	await frames(12)
	if not is_instance_valid(g.tire) or g.state!="READY":check(false,"actual public entry ready");finish(g,{});return
	var initial_aim:float=g.aim_slider.value
	var initial_power:float=g.power_slider.value
	var initial_shots:int=g.shots
	var initial_run:int=g.run_id
	var initial:Dictionary={"aim":initial_aim,"power":initial_power,"range":[g.power_slider.min_value,g.power_slider.max_value],"direction_range":[g.aim_slider.min_value,g.aim_slider.max_value],"world_profile":g.world.regional_profile.get_script().resource_path if g.world.regional_profile!=null else "legacy","body":body(g),"tire":g.career.selected_id}
	var saved:=save_hash()
	check(g.state=="READY" and g.tire.freeze,"actual frozen READY, no assisted launch")
	var all_ok:=measure(g,"initial")
	if not all_ok:
		check(false,"actual original pointer targets unsafe/clipped; no hidden click, preserve RED")
		finish(g,initial);return
	var aim_ok:bool=await select_real_slider(g.aim_slider,initial_aim)
	check(aim_ok and g.state=="READY" and g.shots==initial_shots and g.run_id==initial_run,"real original aim slider pointer/arrow restores exact value, no launch")
	var power_ok:bool=await select_real_slider(g.power_slider,initial_power)
	check(power_ok and g.state=="READY" and g.shots==initial_shots and g.run_id==initial_run,"real original power slider pointer/arrow restores exact value, no launch")
	if expected and width<1160:
		await resize(1280,720)
		check(measure(g,"resized-wide") and root.gui_get_focus_owner()==g.power_slider and absf(float(g.aim_slider.value)-initial_aim)<.011 and absf(float(g.power_slider.value)-initial_power)<.011,"actual wide original controls/focus/values restore")
		await resize(width,height)
		check(measure(g,"resized-narrow") and root.gui_get_focus_owner()==g.power_slider and absf(float(g.aim_slider.value)-initial_aim)<.011 and absf(float(g.power_slider.value)-initial_power)<.011,"actual narrow original controls/focus/values restore")
	if bad>0:finish(g,initial);return
	await click(g.launch_button)
	check(g.state=="RUNNING" and g.run_id==initial_run+1 and g.shots==initial_shots-1 and not g.tire.freeze,"actual original pointer launch accepted once")
	if expected:check(not g.career_stock_layout.applied and g.launch_button.get_parent()==g.career_stock_layout.primary,"actual original non-ready nodes restored")
	for i in 360:
		await physics_frame
		if g.state!="RUNNING":break
		if int(g.tick)%6==0:body_rows.append(body(g))
	check(body_rows.size()>=30 and g.run_id==initial_run+1 and save_hash()==saved,"actual natural solver trajectory and unchanged ordinary Career save")
	finish(g,initial)
