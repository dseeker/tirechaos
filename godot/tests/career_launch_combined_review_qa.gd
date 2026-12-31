extends SceneTree
## Actual combined optional ownership gate. No forced stage/body/score/input
## setter; original controls keep their own signals. Current profile real UI.
const INSTRUMENT:=&"career_launch_instrument"
const STOCK:=&"career_stock_compact_ready"
var checks:=0
var bad:=0
var expected_instrument:=false
var expected_stock:=false
var width:=960
var height:=540
var geometry:Array[Dictionary]=[]
var samples:Array[Dictionary]=[]
var original_action_identity:Array=[]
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
func resize(w:int,h:int)->void:
	root.content_scale_size=Vector2i(w,h);root.size=Vector2i(w,h);await frames(12)
func v3(v:Vector3)->Array:return [v.x,v.y,v.z]
func body(g:Node3D)->Dictionary:
	var t:RigidBody3D=g.tire
	return {"tick":g.tick,"time":g.time,"state":g.state,"shot":g.shots,"run":g.run_id,"position":v3(t.global_position),"basis":[v3(t.global_basis.x),v3(t.global_basis.y),v3(t.global_basis.z)],"velocity":v3(t.linear_velocity),"spin":v3(t.angular_velocity),"score":g.stage_score,"hits":g.career_hits.hits.size(),"path":g.total_path}
func save_hash()->String:return FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
func rect(c:Control)->Array:
	var r:=c.get_global_rect();return [r.position.x,r.position.y,r.size.x,r.size.y]
func ownership(g:Node3D)->String:
	if g.career_launch_review_active():return "instrument"
	if is_instance_valid(g.career_stock_layout) and g.career_stock_layout.applied:return "stock_compact"
	return "original"
func expected_owner(view:Rect2)->String:
	if expected_instrument:return "instrument"
	return "stock_compact" if expected_stock and view.size.x<1160. else "original"
func ids(g:Node3D)->Array:return [g.aim_slider.get_instance_id(),g.power_slider.get_instance_id(),g.launch_button.get_instance_id()]
func signal_counts(g:Node3D)->Array:
	var a:HSlider=g.aim_slider;var p:HSlider=g.power_slider;var b:Button=g.launch_button
	return [a.value_changed.get_connections().size(),p.value_changed.get_connections().size(),b.pressed.get_connections().size()]
func action_identity(inst:CareerLaunchInstrument)->Array:
	var rows:Array=[]
	for c in inst.action_controls:
		var signals:Dictionary={}
		for key in [&"pressed",&"item_selected"]:
			if c.has_signal(key):signals[String(key)]=c.get_signal_connection_list(key).size()
		rows.append([c.get_instance_id(),signals])
	return rows
func action_parents(inst:CareerLaunchInstrument,compact:bool)->bool:
	var parent:Control=inst.compact_actions if compact else inst.original_actions
	return inst.action_controls.all(func(c:Control)->bool:return c.get_parent()==parent)
func measure(g:Node3D,label:String,original_ids:Array,original_signals:Array)->bool:
	var view:=root.get_visible_rect();var dock:Control=g.launch_controls
	var nav:Control=root.get_node("ModeNavigation").main_menu_button
	var owner:=ownership(g)
	check(owner==expected_owner(view),"actual exclusive READY owner "+label)
	check(ids(g)==original_ids and signal_counts(g)==original_signals and original_signals==[1,1,1],"same actual two original Range and single Launch IDs/signals "+label)
	var stock_active:bool=is_instance_valid(g.career_stock_layout) and g.career_stock_layout.applied
	var instrument_active:bool=g.career_launch_review_active()
	check(not (stock_active and instrument_active),"never two simultaneous actual launch owners "+label)
	if instrument_active:
		check(g.career_launch_instrument.angle.source==g.aim_slider and g.career_launch_instrument.power.source==g.power_slider and g.launch_button.get_parent()==g.career_launch_instrument and not g.aim_slider.get_parent().visible and not g.power_slider.get_parent().visible,"actual instrument directly binds the original hidden Range nodes "+label)
		if expected_stock:check(not g.career_stock_layout.applied and not g.career_stock_layout.compact.visible and not g.career_stock_layout.compact_special.visible,"actual stock helper stays released while instrument owns "+label)
		var inst:CareerLaunchInstrument=g.career_launch_instrument
		var compact_wanted:=view.size.x<900.
		var action_flow:=compact_wanted and inst.actions_were_visible
		if original_action_identity.is_empty():original_action_identity=action_identity(inst)
		check(inst.compact_layout_active==compact_wanted and inst.compact_short_active==(compact_wanted and view.size.y<440.),"actual narrow instrument layout follows viewport "+label)
		check(action_identity(inst)==original_action_identity and action_parents(inst,action_flow),"actual same original special action IDs/signals and one owner "+label)
		check(inst.compact_actions.visible==action_flow and (not action_flow or not inst.original_actions.visible),"actual special action flow only under narrow instrument "+label)
		var range_label:Label=inst.power.get_parent().get_node("ExactPowerRange")
		if inst.compact_short_active:
			check(not range_label.visible and inst.energy.text.contains("RANGE %.1f–%.1f m/s"%[g.power_slider.min_value,g.power_slider.max_value]) and inst.layout_help.get_line_count()==1,"actual compact range remains visible in same energy readout and key legend is one line "+label)
		else:
			check(range_label.visible and not inst.energy.text.contains("RANGE ") and not inst.layout_help.text.is_empty(),"actual original separate range and key legend restored "+label)
	elif stock_active:
		check(g.aim_slider.get_parent().get_parent()==g.career_stock_layout.compact and g.power_slider.get_parent().get_parent()==g.career_stock_layout.compact and g.launch_button.get_parent()==g.career_stock_layout.compact,"actual stock original Range/Launch reflow ownership "+label)
	else:
		check(g.aim_slider.is_visible_in_tree() and g.power_slider.is_visible_in_tree() and g.aim_slider.get_parent().get_parent()==g.launch_button.get_parent() and g.power_slider.get_parent().get_parent()==g.launch_button.get_parent(),"actual original READY controls together "+label)
	var targets:Array[Control]=[]
	var launches:=0
	for node in dock.find_children("*","Control",true,false):
		if not node.is_visible_in_tree():continue
		if node is BaseButton or node is HSlider:targets.append(node)
		if node is Button and node.text.begins_with("LAUNCH"):launches+=1
	if instrument_active:targets.append(g.career_launch_instrument.angle);targets.append(g.career_launch_instrument.power)
	var inside:=fits(dock,view)
	var no_overlap:=true
	var target_rows:Array[Dictionary]=[]
	for i in targets.size():
		var c:=targets[i];var r:=c.get_global_rect()
		inside=inside and fits(c,view) and dock.get_global_rect().grow(1.).encloses(r)
		for j in i:no_overlap=no_overlap and not r.grow(-.5).intersects(targets[j].get_global_rect().grow(-.5))
		target_rows.append({"name":String(c.name),"class":c.get_class(),"rect":rect(c),"pointer_inside":fits(c,view)})
	var menu_clear:=fits(nav,view) and not nav.get_global_rect().intersects(dock.get_global_rect())
	check(launches==1 and fits(g.launch_button,view) and not g.launch_button.disabled,"one real accessible original Launch only "+label)
	check(inside and no_overlap and menu_clear,"actual current owner controls contained, nonoverlap and nav clear "+label)
	if instrument_active:
		check(minf(g.career_launch_instrument.angle.size.x,g.career_launch_instrument.angle.size.y)>=44. and minf(g.career_launch_instrument.power.size.x,g.career_launch_instrument.power.size.y)>=44.,"actual interactive tool target minima "+label)
		if view.size.x<900.:
			check(targets.all(func(c:Control)->bool:return minf(c.size.x,c.size.y)>=44.),"actual all narrow visible launch and action pointer targets at least 44px "+label)
	elif stock_active:
		check(g.aim_slider.size.y>=44. and g.power_slider.size.y>=44. and g.launch_button.size.y>=44.,"actual original compact pointer minima "+label)
	geometry.append({"label":label,"owner":owner,"requested":[expected_instrument,expected_stock],"viewport":[view.size.x,view.size.y],"dock":rect(dock),"nav":rect(nav),"launch":rect(g.launch_button),"targets":target_rows,"same_ids":ids(g)==original_ids,"inside":inside,"no_overlap":no_overlap,"nav_clear":menu_clear,"aim":g.aim_slider.value,"power":g.power_slider.value})
	return inside and no_overlap and menu_clear and fits(g.launch_button,view)
func real_stock_value(slider:HSlider,value:float)->bool:
	var r:=slider.get_global_rect()
	var f:=clampf((value-slider.min_value)/(slider.max_value-slider.min_value),0.,1.)
	await click_at(r.position+Vector2(r.size.x*f,r.size.y*.5))
	for i in 45:
		if absf(slider.value-value)<.011:break
		await key(KEY_RIGHT if slider.value<value else KEY_LEFT)
	return absf(slider.value-value)<.011 and root.gui_get_focus_owner()==slider
func finish(initial:Dictionary)->void:
	print("CAREER COMBINED ACTUAL ",JSON.stringify({"width":width,"height":height,"expected_instrument":expected_instrument,"expected_stock":expected_stock,"initial":initial,"geometry":geometry,"samples":samples,"checks":checks,"failures":bad,"native_raster_proven":false}))
	quit(int(bad>0))
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if "--execute-career-combined-qa" not in args:quit(2);return
	var pref:Variant=null
	for a in args:
		if a=="--combined-expect-instrument=on":expected_instrument=true
		elif a=="--combined-expect-stock=on":expected_stock=true
		elif a.begins_with("--combined-width="):width=int(a.trim_prefix("--combined-width="))
		elif a.begins_with("--combined-height="):height=int(a.trim_prefix("--combined-height="))
		elif a=="--combined-save=on":pref=true
		elif a=="--combined-save=off":pref=false
	var settings:=root.get_node("PlayerSettings")
	var i:=ExperimentalFeatures.status(INSTRUMENT,settings.experimental_values)
	var s:=ExperimentalFeatures.status(STOCK,settings.experimental_values)
	check(not i.default_on and not s.default_on and i.runtime_effective==expected_instrument and s.runtime_effective==expected_stock,"both actual startup policies default OFF and independently requested")
	check(not ExperimentalFeatures.requested(INSTRUMENT,PackedStringArray(["--career-launch-instrument","--no-career-launch-instrument","--career-stock-compact-ready"]),false) and ExperimentalFeatures.requested(STOCK,PackedStringArray(["--career-launch-instrument","--no-career-launch-instrument","--career-stock-compact-ready"]),false),"instrument explicit negative does not erase stock request")
	check(not ExperimentalFeatures.requested(STOCK,PackedStringArray(["--career-stock-compact-ready","--no-career-stock-compact-ready","--career-launch-instrument"]),false) and ExperimentalFeatures.requested(INSTRUMENT,PackedStringArray(["--career-stock-compact-ready","--no-career-stock-compact-ready","--career-launch-instrument"]),false),"stock explicit negative does not erase instrument request")
	if pref is bool:
		var expect_locked:bool="--p0-expect-cli-lock" in args
		check(bool(i.cli_locked)==expect_locked and bool(s.cli_locked)==expect_locked,"actual explicit CLI lock matches independent expectation")
		if expect_locked:
			var cfg_path:="user://tirechaos-settings.cfg"
			var cfg_before:=FileAccess.get_sha256(cfg_path)
			check(pref==false and not expected_instrument and not expected_stock and FileAccess.file_exists(cfg_path) and not cfg_before.is_empty() and not i.saved and not s.saved,"actual stored OFF before locked setter attempts")
			for k in [INSTRUMENT,STOCK]:
				check(not settings.set_experimental_value(String(k),false),"actual locked OFF setter rejected "+String(k))
				check(not settings.set_experimental_value(String(k),true),"actual locked ON setter rejected "+String(k))
				var after:=ExperimentalFeatures.status(StringName(k),settings.experimental_values)
				check(after.cli_locked and not after.saved and not after.runtime_effective and not after.next_effective,"actual locked saved/runtime/next OFF "+String(k))
			check(FileAccess.file_exists(cfg_path) and FileAccess.get_sha256(cfg_path)==cfg_before,"actual locked preference config bytes unchanged")
		else:
			check(settings.set_experimental_value(String(INSTRUMENT),pref) and settings.set_experimental_value(String(STOCK),pref),"actual public setters store both independent preferences")
		check(settings.experimental_values[String(INSTRUMENT)]==pref and settings.experimental_values[String(STOCK)]==pref and settings.experimental_persistence_snapshot().config_matches_preferences,"both exact persisted settings ConfigFile")
		check(ExperimentalFeatures.runtime_requested(INSTRUMENT)==expected_instrument and ExperimentalFeatures.runtime_requested(STOCK)==expected_stock,"saved settings do not mutate current startup")
		print("CAREER COMBINED PREF ",JSON.stringify({"instrument":ExperimentalFeatures.status(INSTRUMENT,settings.experimental_values),"stock":ExperimentalFeatures.status(STOCK,settings.experimental_values),"checks":checks,"failures":bad}))
		quit(int(bad>0));return
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	await resize(width,height)
	if change_scene_to_file("res://scenes/descent_next_gen.tscn")!=OK:quit(3);return
	await scene_changed
	var g:Node3D=current_scene
	for f in 1800:
		await process_frame
		if is_instance_valid(g.tire) and g.state=="READY":break
	await frames(12)
	if not is_instance_valid(g.tire) or g.state!="READY":check(false,"actual ordinary entry READY");finish({});return
	var initial_aim:float=g.aim_slider.value
	var initial_power:float=g.power_slider.value
	var initial_run:int=g.run_id
	var initial_shots:int=g.shots
	var original_ids:=ids(g)
	var original_signals:=signal_counts(g)
	var saved:=save_hash()
	var old_parent:Control=g.career_launch_original_line if expected_instrument else (g.career_stock_layout.primary if is_instance_valid(g.career_stock_layout) else g.launch_button.get_parent())
	var initial:Dictionary={"aim":initial_aim,"power":initial_power,"body":body(g),"world_source":g.world.regional_profile.get_script().resource_path if g.world.regional_profile!=null else "legacy","radial":g._radial_launch(),"tire_id":g.career.selected_id}
	if not measure(g,"initial",original_ids,original_signals):
		check(false,"actual original or candidate geometry unsafe; no hidden click");finish(initial);return
	if expected_instrument:
		var inst:CareerLaunchInstrument=g.career_launch_instrument
		var r:=inst.angle.get_global_rect()
		var a:=deg_to_rad(initial_aim)
		var point:=r.get_center()+Vector2(sin(a),-cos(a))*minf(r.size.x,r.size.y)*.33
		await click_at(point)
		check(absf(wrapf(float(g.aim_slider.value)-initial_aim,-180.,180.))<.011,"actual instrument pointer restores exact original aim")
		var pslider:HSlider=g.power_slider
		var box:=inst.power.get_global_rect()
		await click_at(box.position+Vector2(7.+(initial_power-pslider.min_value)/(pslider.max_value-pslider.min_value)*(box.size.x-14.),box.size.y*.5))
		check(absf(pslider.value-initial_power)<.011 and root.gui_get_focus_owner()==inst.power,"actual instrument pointer exact original power and real focus")
	else:
		var aim_ok:bool=await real_stock_value(g.aim_slider,initial_aim)
		var power_ok:bool=await real_stock_value(g.power_slider,initial_power)
		check(aim_ok and power_ok,"actual original stock slider pointer and keyboard real selected values")
	check(g.state=="READY" and g.run_id==initial_run and g.shots==initial_shots and g.tire.freeze,"actual input sets values, never auto-launches")
	await resize(1280,720)
	check(measure(g,"resized-wide",original_ids,original_signals),"actual wide owner safe")
	await resize(width,height)
	check(measure(g,"resized-original",original_ids,original_signals),"actual original-size owner safe")
	check(root.gui_get_focus_owner()==(g.career_launch_instrument.power if expected_instrument else g.power_slider) and absf(float(g.aim_slider.value)-initial_aim)<.011 and absf(float(g.power_slider.value)-initial_power)<.011 and g.state=="READY" and g.shots==initial_shots,"same actual input focus/selection through resize")
	if bad>0:finish(initial);return
	await click(g.launch_button)
	check(g.state=="RUNNING" and g.run_id==initial_run+1 and g.shots==initial_shots-1 and not g.tire.freeze,"actual original pointer launch once")
	check(not g.career_launch_review_active() and (not is_instance_valid(g.career_stock_layout) or not g.career_stock_layout.applied) and g.launch_button.get_parent()==old_parent and g.aim_slider.get_parent().get_parent()==old_parent and g.power_slider.get_parent().get_parent()==old_parent and ids(g)==original_ids and signal_counts(g)==original_signals,"actual both helpers release and original non-READY controls restored")
	if expected_instrument:
		var inst:CareerLaunchInstrument=g.career_launch_instrument
		check(not inst.compact_layout_active and not inst.compact_actions.visible and action_identity(inst)==original_action_identity and action_parents(inst,false),"actual instrument restores original special controls after actual launch")
	for f in 360:
		await physics_frame
		if g.state!="RUNNING":break
		if int(g.tick)%6==0:samples.append(body(g))
	check(samples.size()>=30 and g.run_id==initial_run+1 and save_hash()==saved,"actual natural solver trajectory and no ordinary Career save writes")
	finish(initial)
