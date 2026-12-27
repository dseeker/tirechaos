extends SceneTree
# Actual ordinary Free Explore SUV shoreline route verified on measured
# Lochan source. No staged body motion: normal user placement/aim/power,
# genuine watermask entry, actual solver skip and ongoing trajectory.
const Q:=Vector2(-690.9962,-545.9969)
const TARGET:=Vector2(-685.9962,-550.9969)
const FRAMES:=120
var g:Node3D
var output:=""
var source_sha:=""
var rows:Array[Dictionary]=[]
var first_wet_tick:=-1
var source_water:HighlandSurveyWater
var initial:Dictionary={}
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func snap(i:int)->bool:
	var p:Vector3=g.tire.global_position
	var cam:DescentCamera=g.camera
	var screen:=cam.unproject_position(p)
	var spec:Dictionary=g.effective_spec()
	var radius:float=spec.radius
	var image:=root.get_texture().get_image()
	if image==null or image.is_empty() or image.get_size()!=Vector2i(1280,720):return false
	var file:=output.path_join("frame_%04d.png"%i)
	if image.save_png(file)!=OK:return false
	if first_wet_tick<0 and g.water_entries>0:first_wet_tick=g.tick
	var row:Dictionary={"frame":i,"tire":LabTrace.vec(p),"velocity":LabTrace.vec(g.tire.linear_velocity),"spin":LabTrace.vec(g.tire.angular_velocity),"score":g.stage_score,"state":g.state,"camera":LabTrace.vec(cam.global_position),"framed":cam.is_position_in_frustum(p),"diameter_px":screen.distance_to(cam.unproject_position(p+cam.global_basis.x*radius))*2.0,"simulation_s":g.time,"tick":g.tick,"water_entries":g.water_entries,"water_skips":g.water_skips,"source_mask":source_water.contains(p.x,p.z),"source_water_y":source_water.level,"tire_clearance_above_water_m":p.y-source_water.level-radius,"actual_spray_nodes":g.world.lake_fx.size(),"camera_shot":cam.shot,"water_camera_active":cam.water_shot,"focal_mm":cam.lens.focal_mm,"path_m":g.total_path,"sha256":FileAccess.get_sha256(file)}
	rows.append(row)
	if i%10==0:print("ACTUAL WATER TAKE ",JSON.stringify(row))
	return true
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
		if a.begins_with("--capture-source-sha="):source_sha=a.trim_prefix("--capture-source-sha=")
	if output.is_empty() or source_sha.length()!=40 or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus":quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	set_meta(FreeExplorePlacement.STAGE_META,1)
	g=load("res://scenes/descent_explore.tscn").instantiate();root.add_child(g)
	await ticks(12)
	var w:MountainWorld=g.world
	source_water=w.highland_survey_water
	if not is_instance_valid(source_water) or source_water.contains(Q.x,Q.y):printerr("Actual source water missing or shoreline route invalid");quit(3);return
	var heading:Vector2=(TARGET-Q).normalized()
	var aim_deg:=fposmod(rad_to_deg(atan2(heading.y,heading.x))+90.,360.)
	g.exploration_panel.close();g.aim_slider.value=aim_deg;g.power_slider.value=g.power_slider.max_value;g.slow_enabled=false
	var placed:Dictionary=await g.explore_place(Q,"suv")
	if not placed.get("ok",false):printerr("Actual legal placement rejected ",placed);quit(4);return
	g.exploration_panel.close();g.aim_slider.value=aim_deg;g.power_slider.value=g.power_slider.max_value
	await ticks(4)
	initial={"position":LabTrace.vec(g.tire.global_position),"tire_id":"suv","mass_kg":g.tire.mass,"actual_legal_power_mps":g.power_slider.value,"heading_deg":aim_deg,"source_level_y":source_water.level,"normal_free_explore":true,"recordless":true}
	for layer in root.find_children("*","CanvasLayer",true,false):
		if layer is CanvasLayer and not layer is CinematicLensFX:layer.visible=false
	g.launch()
	if g.state!="RUNNING":quit(5);return
	RenderingServer.render_loop_enabled=true
	for i in FRAMES:
		await process_frame
		await RenderingServer.frame_post_draw
		if not snap(i):quit(6);return
		if g.state!="RUNNING":printerr("Actual take ended early at ",i);quit(7);return
	var f:=FileAccess.open(output.path_join("take.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"source_sha":source_sha,"take":"water","initial":initial,"staged":false,"actual_legal_free_explore_route":true,"game_camera":true,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"fps":30,"physics_hz":Engine.physics_ticks_per_second,"first_wet_tick_observed_per_frame":first_wet_tick,"rows":rows},"\t")+"\n")
	f.close();g.trace.close()
	quit(0 if g.water_entries>0 and g.water_skips>0 else 8)
