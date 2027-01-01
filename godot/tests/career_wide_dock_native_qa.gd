extends SceneTree
# Real ordinary Ireland controls, actual engine viewport/layout and one legal
# child launch. No duplicate controls, no score/physics/state injection.
var checks:=0
var failures:=0
var game:Node3D
func _initialize()->void:call_deferred("run")
func ck(label:String,ok:bool)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func arg(prefix:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):return a.trim_prefix(prefix)
	return ""
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func rr(r:Rect2)->Array:return [r.position.x,r.position.y,r.size.x,r.size.y]
func size(v:Vector2)->Array:return [v.x,v.y]
func actual_controls()->Dictionary:
	var inst:CareerLaunchInstrument=game.career_launch_instrument
	var controls:Dictionary={"aim":inst.angle,"power":inst.power,"launch":game.launch_button,"tire":game.tire_menu,"garage":game.garage_button,"modes":game.find_child("CareerModesButton",true,false),"equip":game.career_equip_menu,"timing":game.timing_button}
	var result:Dictionary={}
	for k in controls:
		var c:Control=controls[k]
		if not is_instance_valid(c):continue
		var r:=c.get_global_rect()
		result[k]={"rect":rr(r),"visible":c.is_visible_in_tree(),"min":size(c.custom_minimum_size),"parent":str(c.get_parent().name)}
	return result
func capture()->Dictionary:
	var inst:CareerLaunchInstrument=game.career_launch_instrument
	var view:=root.get_visible_rect();var window:=Vector2(root.size)
	var panel:PanelContainer=game.launch_controls
	var region:=panel.get_global_rect()
	var physical_scale:=CareerDesktopWideDock.physical_scale(view.size,window)
	var rows:=actual_controls()
	var all_clear:=rows.size()==8
	var target_clear:=true
	var minimum_physical:=INF
	var keys:Array=rows.keys()
	for k in keys:
		var row:Dictionary=rows[k]
		var b:Array=row.rect
		var r:=Rect2(b[0],b[1],b[2],b[3])
		var target:=minf(r.size.x,r.size.y)*physical_scale
		minimum_physical=minf(minimum_physical,target)
		all_clear=all_clear and row.visible and region.grow(.5).encloses(r) and view.grow(.5).encloses(r)
		target_clear=target_clear and target>=43.999
		for other in keys:
			if str(other)<=str(k):continue
			var x:Array=rows[other].rect
			var o:=Rect2(x[0],x[1],x[2],x[3])
			all_clear=all_clear and r.intersection(o).get_area()<=.05
	var style:=panel.get_theme_stylebox("panel") as StyleBoxFlat
	return {"window":size(window),"viewport":rr(view),"physical_scale":physical_scale,"panel":rr(region),"height_fraction":region.size.y/view.size.y,"minimum_actual_physical_target_px":minimum_physical,"actual_targets_44px":target_clear,"all_original_controls_clear":all_clear,"actual_controls":rows,"actual_wide_owner":inst.desktop_wide_dock.active,"actual_narrow_owner":inst.compact_layout_active,"panel_alpha":style.bg_color.a,"range_visible":inst.power.get_parent().get_node("ExactPowerRange").visible,"actual_aim_source_identity":inst.angle.source==game.aim_slider,"actual_power_source_identity":inst.power.source==game.power_slider,"actual_launch_identity":game.launch_button.get_parent()==inst,"actual_help":inst.layout_help.text}
func snap(out:String,name:String)->void:
	if DisplayServer.get_name()=="headless" or out.is_empty():return
	await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	if img!=null and img.get_width()>0 and img.get_height()>0:img.save_png(out.path_join(name+".png"))
func sample(tick:int)->Dictionary:
	var t:RigidBody3D=game.tire
	return {"tick":tick,"position":vec(t.global_position),"velocity":vec(t.linear_velocity),"angular":vec(t.angular_velocity),"sleeping":t.sleeping,"state":game.state,"score":game.stage_score,"time":game.time,"hits":game.career_hits.hits.duplicate(true)}
func run()->void:
	var arm:=arg("--dock-arm=");var dir:=arg("--receipt-dir=")
	ck("actual declared arm and fresh profile",arm in ["stock","positive","negative"] and dir!="" and OS.get_environment("IRISH_WIDE_DOCK_NATIVE")=="1" and not FileAccess.file_exists("user://descent_career_v2.cfg"))
	ck("actual native Forward+ renderer and declared physical window",DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus" and root.size==Vector2i(1280,720))
	var requested:bool=arm=="positive"
	ck("actual independent default/OFF requested flag",ExperimentalFeatures.runtime_requested(CareerDesktopWideDock.ID)==requested and ExperimentalFeatures.cli_decision(CareerDesktopWideDock.ID)==(null if arm=="stock" else requested))
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game)
	for i in 120:await physics_frame
	await process_frame
	var inst:CareerLaunchInstrument=game.career_launch_instrument
	ck("actual ordinary Ireland child READY and untouched legal controls",game.state=="READY" and game.next_gen_career and game.biome==0 and game.career.selected_id=="child_bike" and game.speed==12. and game.aim==0. and game.stage_score==0 and game.career_hits.hits.is_empty() and game.career_launch_review_active())
	var ready:=capture()
	var eligible:=CareerDesktopWideDock.eligible(root.get_visible_rect().size,Vector2(root.size))
	ck("actual real native window eligible, not a declared-window simulation",eligible)
	ck("actual single appropriate owner, no stock/compact overlap",ready.actual_wide_owner==(requested and eligible) and not (ready.actual_wide_owner and ready.actual_narrow_owner) and ready.actual_aim_source_identity and ready.actual_power_source_identity and ready.actual_launch_identity)
	ck("all actual original controls visible inside panel with no overlap",ready.all_original_controls_clear)
	if requested and eligible:
		ck("actual wide compact dock occupies at most 18% logical and physical viewport",ready.height_fraction<=.18+.001 and ready.panel_alpha<=.70+.00001 and not ready.range_visible)
		ck("actual every original interactive target >=44 physical px",ready.actual_targets_44px)
		ck("actual Garage/Modes/equip/timing untouched controls share action row",ready.actual_controls.garage.parent==ready.actual_controls.equip.parent and ready.actual_controls.modes.parent==ready.actual_controls.timing.parent and ready.actual_controls.tire.parent==ready.actual_controls.equip.parent)
	if requested and not eligible:ck("actual narrow/window-size fallback retains stock behavior",not ready.actual_wide_owner)
	DirAccess.make_dir_recursive_absolute(dir)
	await snap(dir,"ready")
	var home:=InputEventKey.new();home.pressed=true;home.keycode=KEY_HOME
	inst.power._gui_input(home)
	var end:=InputEventKey.new();end.pressed=true;end.keycode=KEY_END
	inst.angle._gui_input(end)
	ck("actual visible instrument keyboard Home/End writes authoritative legal ranges",game.speed==game.power_slider.min_value and is_equal_approx(rad_to_deg(game.aim),game.aim_slider.max_value))
	# Existing actual Range signals choose the original legal 12m/s and
	# zero-degree default; no direct physics write. Same for every arm.
	game.power_slider.value=12.;game.aim_slider.value=0.
	ck("actual original launch control range and legal default restored",game.speed==12. and game.aim==0.)
	var space:=InputEventKey.new();space.pressed=true;space.keycode=KEY_SPACE
	game.call("_unhandled_input",space)
	ck("actual legal Space launch",game.state=="RUNNING" and not game.tire.freeze and absf(game.tire.linear_velocity.length()-12.)<.12)
	ck("actual same node restored on RUNNING, both layout owners released",not inst.desktop_wide_dock.active and not inst.compact_layout_active and game.launch_button.get_parent()==game.career_launch_original_line and game.garage_button.get_parent()==game.career_launch_original_line)
	var samples:Array[Dictionary]=[sample(0)]
	for tick in range(1,241):
		await physics_frame
		if tick%12==0 or game.state!="RUNNING":samples.append(sample(tick))
		if game.state!="RUNNING":break
	ck("actual one legal career launch and genuine physical samples",game.career_hits.launches==1 and samples.size()==21 and game.state=="RUNNING")
	var out={"arm":arm,"checks":checks,"failures":failures,"actual_display":DisplayServer.get_name(),"actual_renderer":RenderingServer.get_current_rendering_method(),"actual_window_eligible":eligible,"ready":ready,"actual_rows":samples,"score":game.stage_score,"ledger":game.career_hits.hits.duplicate(true),"state":game.state}
	game.set_process(false);game.set_physics_process(false);game.process_mode=Node.PROCESS_MODE_DISABLED
	if game.fixed_camera_presentation!=null:game.fixed_camera_presentation.close(game.camera)
	game.trace.close()
	var f:=FileAccess.open(dir.path_join("receipt.json"),FileAccess.WRITE);f.store_string(JSON.stringify(out));f.close()
	print("CAREER_WIDE_DOCK_ACTUAL_QA %d/%d"%[checks-failures,checks]);quit(0 if failures==0 else 1)
