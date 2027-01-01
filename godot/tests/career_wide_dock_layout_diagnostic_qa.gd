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
func capture(declared:Vector2)->Dictionary:
	var inst:CareerLaunchInstrument=game.career_launch_instrument
	var view:=root.get_visible_rect();var window:=declared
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
func run()->void:
	var dir:=arg("--receipt-dir=")
	ck("actual source flag and headless-only declared-window layout diagnostic",DisplayServer.get_name()=="headless" and ExperimentalFeatures.runtime_requested(CareerDesktopWideDock.ID) and dir!="")
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game)
	for i in 120:await physics_frame
	await process_frame
	var inst:CareerLaunchInstrument=game.career_launch_instrument
	ck("actual ordinary Ireland child READY, no physical motion or score",game.state=="READY" and game.next_gen_career and game.biome==0 and game.tire.freeze and game.stage_score==0 and game.career_hits.hits.is_empty() and game.career_launch_review_active())
	ck("actual headless native size rejected, ordinary owner intact",not inst.desktop_wide_dock.active and not CareerDesktopWideDock.eligible(root.get_visible_rect().size,Vector2(root.size)))
	var base:=capture(Vector2(root.size))
	# Deliberately pause only the real game's READY owner while diagnosing
	# actual Control geometry under declared desktop pixel sizes. No native
	# window/raster proof, launch, score or collision state mutation.
	game.set_process(false);game.set_physics_process(false)
	var rows:Array=[]
	for window in [Vector2(1280,720),Vector2(1600,900),Vector2(1920,1080),Vector2(2560,1080)]:
		inst.desktop_wide_dock.update(inst,game.launch_controls,true,root.get_visible_rect().size,window)
		for i in 3:await process_frame
		var r:=capture(window)
		ck("actual Control layout under DECLARED physical desktop "+str(window),r.actual_wide_owner and not r.actual_narrow_owner and r.all_original_controls_clear and r.actual_aim_source_identity and r.actual_power_source_identity and r.actual_launch_identity)
		ck("actual Control dock at most 18% logical and declared viewport "+str(window),r.height_fraction<=.181 and r.panel_alpha<=.70001 and not r.range_visible)
		ck("actual Control targets >=44 simulated physical pixels "+str(window),r.actual_targets_44px)
		rows.append(r)
	inst.desktop_wide_dock.update(inst,game.launch_controls,false,root.get_visible_rect().size,Vector2(root.size))
	for i in 3:await process_frame
	var restored:=capture(Vector2(root.size))
	ck("actual all original control rects, minima, hierarchy, help/range and alpha restored exactly",restored==base)
	ck("actual no physical motion, no score or progress writes",game.tire.freeze and game.stage_score==0 and game.career_hits.hits.is_empty() and not FileAccess.file_exists("user://descent_career_v2.cfg"))
	var receipt={"checks":checks,"failures":failures,"actual_headless_window":size(Vector2(root.size)),"declared_layout_only":true,"native_pixel_or_raster_claim":false,"actual_source_layout":rows,"actual_stock_baseline":base,"actual_restore":restored}
	DirAccess.make_dir_recursive_absolute(dir)
	var f:=FileAccess.open(dir.path_join("layout-diagnostic.json"),FileAccess.WRITE);f.store_string(JSON.stringify(receipt));f.close()
	if game.fixed_camera_presentation!=null:game.fixed_camera_presentation.close(game.camera)
	game.trace.close()
	print("CAREER_WIDE_DOCK_LAYOUT_DIAGNOSTIC_QA %d/%d"%[checks-failures,checks]);quit(0 if failures==0 else 1)
