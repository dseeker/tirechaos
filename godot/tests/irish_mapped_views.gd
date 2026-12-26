extends SceneTree
# Real native render, not a gameplay test. Same camera relative to actual
# stage launch altitude and heading, distinct actual terrain coordinates.
var g:Node3D
var out:=""
func _initialize()->void:call_deferred("run")
func shot(label:String,at:Vector3,target:Vector3)->void:
	g.camera.global_position=at;g.camera.look_at(target);g.camera.fov=65.0
	if g.world.regional_upland_landscape is IrishMappedHabitat and g.world.regional_upland_landscape.hedge_art is IrishMappedLeafHedgeArt:
		g.world.regional_upland_landscape.hedge_art.force_focus(at)
	RenderingServer.render_loop_enabled=true
	for i in 3:await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	if g.world.regional_upland_landscape is IrishMappedHabitat and g.world.regional_upland_landscape.hedge_art is IrishMappedLeafHedgeArt:print("MAPPED LEAF LOD RUNTIME ",JSON.stringify(g.world.regional_upland_landscape.hedge_art.snapshot()))
	print("MAPPED CAPTURE ",label," result=",im.save_png(out.path_join(label+".png"))," renderer=",RenderingServer.get_current_rendering_method()," camera=",LabTrace.vec(at)," focus=",LabTrace.vec(target)," draws=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," prims=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	RenderingServer.render_loop_enabled=false
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if out.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 8:await physics_frame
	var w:MountainWorld=g.world
	var mapped:=w.regional_profile is IrishMappedTerrain
	var angles:=IrishMappedTerrain.LAUNCH_AIM if mapped else 0.0
	var forward:=Vector2.from_angle(angles);var side:=forward.orthogonal()
	var prefix:="mapped-new" if mapped and not "--mapped-art-legacy" in OS.get_cmdline_user_args() else ("mapped-old" if mapped else "authored")
	if mapped and "--mapped-hedge-leaf-hlod" in OS.get_cmdline_user_args():prefix="mapped-leaf-hlod"
	if "--mapped-apron-legacy" in OS.get_cmdline_user_args():prefix+="-legacy-apron"
	if "--mapped-apron-baked-fallback" in OS.get_cmdline_user_args():prefix+="-baked-apron"
	if "--mapped-hedge-natural-color" in OS.get_cmdline_user_args():prefix+="-natural-color"
	g.set_process(false);g.set_physics_process(false)
	var start:=Vector2(-12,0)
	if mapped and "--mapped-hedge-pair" in OS.get_cmdline_user_args():
		var profile:=w.regional_profile as IrishMappedTerrain
		var bytes:=profile._read("hedges.bin",int(profile.manifest.hedges.count)*5)
		var search:=start+forward*410.0
		var chosen:=Vector2.INF
		var chosen_angle:=0.0
		var best:=INF
		for i in int(profile.manifest.hedges.count):
			var j:=i*5;var q:=Vector2(bytes.decode_s16(j),bytes.decode_s16(j+2))
			if not Rect2(profile.minimum+Vector2.ONE*10,profile.dimensions()-Vector2.ONE*20).has_point(q):continue
			if q.distance_to(search)<best:
				best=q.distance_to(search);chosen=q;chosen_angle=float(bytes[j+4])/255.0*PI
		if not chosen.is_finite():quit(3);return
		print("MAPPED CLOSE SOURCE ",chosen," class=",profile.class_at(chosen)," heading=",rad_to_deg(chosen_angle))
		for layer in g.find_children("*","CanvasLayer",true,false):layer.visible=false
		var axis:=Vector2.from_angle(chosen_angle)
		var eye:=chosen-axis*5.0+axis.orthogonal()*11.0
		var focus:=chosen+axis*2.0
		var anchor:=Vector3(chosen.x,w.height(chosen.x,chosen.y),chosen.y)
		w.sync_region(anchor)
		if is_instance_valid(w.regional_upland_landscape):
			w.regional_upland_landscape.sync(anchor,Vector3.ZERO,true)
			if is_instance_valid(w.regional_upland_landscape.ground_ecology):w.regional_upland_landscape.ground_ecology.sync(anchor,true)
			print("MAPPED ART RUNTIME ",JSON.stringify(w.regional_upland_landscape.snapshot()))
		await physics_frame
		await shot(prefix+"-hedge-close",Vector3(eye.x,w.height(eye.x,eye.y)+3.0,eye.y),Vector3(focus.x,w.height(focus.x,focus.y)+1.2,focus.y))
		var loc:=start+forward*650.0
		eye=loc-forward*160.0+side*56.0;focus=loc+forward*215.0
		anchor=Vector3(loc.x,w.height(loc.x,loc.y),loc.y)
		w.sync_region(anchor)
		if is_instance_valid(w.regional_upland_landscape):
			w.regional_upland_landscape.sync(anchor,Vector3.ZERO,true)
			if is_instance_valid(w.regional_upland_landscape.ground_ecology):w.regional_upland_landscape.ground_ecology.sync(anchor,true)
		await physics_frame
		await shot(prefix+"-hedge-wide",Vector3(eye.x,w.height(eye.x,eye.y)+75.0,eye.y),Vector3(focus.x,w.height(focus.x,focus.y),focus.y))
		quit();return
	if is_instance_valid(w.regional_upland_landscape) and is_instance_valid(w.regional_upland_landscape.ground_ecology):
		w.regional_upland_landscape.ground_ecology.sync(Vector3(start.x,w.height(start.x,start.y),start.y),true)
	# Actual launch composition including shipped HUD.
	var eye:=start-forward*8.0+side*2.7
	var focus:=start+forward*48.0
	await shot(prefix+"-launch",Vector3(eye.x,w.height(eye.x,eye.y)+3.6,eye.y),Vector3(focus.x,w.height(focus.x,focus.y)+.8,focus.y))
	for layer in g.find_children("*","CanvasLayer",true,false):layer.visible=false
	for spec in [[115.0,12.0,4.0,40.0],[380.0,40.0,16.0,155.0],[650.0,160.0,75.0,215.0]]:
		var loc:=start+forward*float(spec[0])
		eye=loc-forward*float(spec[1])+side*float(spec[1])*.35
		focus=loc+forward*float(spec[3])
		var anchor:=Vector3(loc.x,w.height(loc.x,loc.y),loc.y)
		w.sync_region(anchor)
		if is_instance_valid(w.regional_upland_landscape):
			w.regional_upland_landscape.sync(anchor,Vector3.ZERO,true)
			if is_instance_valid(w.regional_upland_landscape.ground_ecology):w.regional_upland_landscape.ground_ecology.sync(anchor,true)
		await physics_frame
		await shot(prefix+"-"+str(int(spec[0]))+"m",Vector3(eye.x,w.height(eye.x,eye.y)+float(spec[2]),eye.y),Vector3(focus.x,w.height(focus.x,focus.y),focus.y))
	quit()
