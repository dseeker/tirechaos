extends SceneTree
# Actual same ordinary legal game input, independent camera arm only.
# No staged body position, launch impulse, contacts, scores or tire scaling.
const R=preload("res://scripts/career_runtime.gd")
var g:Node3D
var output:=""
var arm:="skate"
var source:=""
var rows:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
		if a.begins_with("--arm="):arm=a.trim_prefix("--arm=")
		if a.begins_with("--capture-source-sha="):source=a.trim_prefix("--capture-source-sha=")
	if output.is_empty() or DisplayServer.get_name()=="headless" or not arm in ["skate","chase"]:quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings")
	settings.set_value("quality",2,false);settings.set_value("reduce_motion",false,false);settings.set_value("contact_shadows",false,false)
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(8)
	g.career.read_only=true
	var progress:R.Progress=g.career.progress
	progress.clean_stars=[3,3,3,3,3,3];progress.mastery_stars=[3,3,3,3,3,3]
	progress.records["mastery:irish_meadows:quarry_loader"]={"clears":1,"best_stars":2}
	progress.records["mastery:irish_meadows:mining_truck"]={"clears":1,"best_stars":3}
	if not g._career_set_stage(0,R.Progress.Mode.MASTERY):quit(3);return
	g._select_tire(6);g.aim_slider.value=0.0;g.power_slider.value=8.0;g.slow_enabled=false
	await ticks(8)
	var initial:Dictionary={"position":LabTrace.vec(g.tire.global_position),"mass":g.tire.mass,"id":g.career.selected_id,"power":g.power_slider.value,"heading":g.aim_slider.value}
	g.launch()
	if arm=="chase":
		var e:=InputEventKey.new();e.keycode=KEY_C;e.pressed=true;g._unhandled_input(e)
	RenderingServer.render_loop_enabled=true
	for i in 60:
		await process_frame
		await RenderingServer.frame_post_draw
		var cam:DescentCamera=g.camera
		var im:=root.get_texture().get_image()
		var path:=output.path_join("frame_%04d.png"%i)
		if im==null or im.get_size()!=Vector2i(1280,720) or im.save_png(path)!=OK:quit(4);return
		var p:Vector3=g.tire.global_position
		var row:Dictionary={"frame":i,"tire":LabTrace.vec(p),"velocity":LabTrace.vec(g.tire.linear_velocity),"spin":LabTrace.vec(g.tire.angular_velocity),"score":g.stage_score,"time":g.time,"state":g.state,"camera":LabTrace.vec(cam.global_position),"fov":cam.fov,"shot":cam.shot,"ground":cam.ground_eye_last if arm=="chase" else cam.skate.snapshot(),"framed":cam.is_position_in_frustum(p),"sha256":FileAccess.get_sha256(path)}
		rows.append(row)
		if i%10==0:print("ACTUAL SAME PHYSICS SKATE ",JSON.stringify(row))
		if g.state!="RUNNING":quit(5);return
	var f:=FileAccess.open(output.path_join("take.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"arm":arm,"source_sha":source,"normal_legal_run":true,"initial":initial,"rows":rows},"  "))
	g.trace.close()
	quit(0)
