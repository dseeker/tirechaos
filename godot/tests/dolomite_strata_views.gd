extends SceneTree
## Actual game capture, identical absolute camera poses from original profile. Additional
## camera-only regional inspection poses on real resident detail tiles; these
## are not player positions, scores or runs. No forced movement of tire.
var g:Node3D
var cam:Camera3D
var output: String
var original:DolomiteRadialTerrain
var candidate:DolomiteStrataTerrain
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame;await process_frame
func hide_canvas(node:Node)->void:
	if node is CanvasLayer:node.visible=false
	for c in node.get_children():hide_canvas(c)
func snap(name:String,eye:Vector3,look:Vector3,fov:float)->void:
	cam.global_position=eye;cam.look_at(look);cam.fov=fov;cam.far=DolomiteVisuals.far_plane(g.world.regional_profile) if g.world.regional_profile is DolomiteStrataTerrain else 8000.0
	RenderingServer.render_loop_enabled=true
	for i in 2:await process_frame;await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image();var path:=output.path_join(name+".png")
	print("DOLOMITE NATIVE ",path," save=",image.save_png(path)," renderer=",RenderingServer.get_current_rendering_method()," eye=",LabTrace.vec(eye)," look=",LabTrace.vec(look)," fov=",fov)
	RenderingServer.render_loop_enabled=false
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
	if output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
	root.msaa_3d=Viewport.MSAA_2X
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(4)
	for i in 2:
		g.career.progress.clean_stars[i]=2;g.career.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	if not g._career_set_stage(2,CareerProgress.Mode.CAREER):quit(3);return
	await ticks(5)
	cam=g.camera;g.set_process(false);g.set_physics_process(false);cam.set_process(false);cam.set_physics_process(false);cam.make_current();hide_canvas(root)
	original=DolomiteRadialTerrain.new();original.configure();candidate=DolomiteStrataTerrain.new();candidate.configure()
	if "--regional-dense-terrain" in OS.get_cmdline_user_args():original.enable_dense_geometry();candidate.enable_dense_geometry()
	var p:Vector3=g.tire.global_position;var radius:float=g.effective_spec().radius
	print("DOLOMITE ACTUAL READY ",p," radius=",radius," scene=",g.scene_file_path," material=",g.world.ground_material.shader.resource_path," physical=",DolomiteVisuals.physical())
	# Match exact original root capture coordinates/formula.
	const DIST:=48.0
	var eye:=p+Vector3(-DIST*.55,DIST*.50,DIST*.25)
	eye.y=maxf(eye.y,original.height(eye.x,eye.z)+DIST*.32)
	var look:=p+Vector3(DIST*4.8,0,0);look.y=original.height(look.x,look.z)+DIST*.13
	await snap("01-summit-wide",eye,look,65.0)
	var near_distance:=maxf(2.4,radius*3.1)
	eye=p+Vector3(-near_distance*.72,near_distance*.42,near_distance*.75);eye.y=maxf(eye.y,original.height(eye.x,eye.z)+.68)
	look=p+Vector3(near_distance*.36,0,0);await snap("02-summit-close",eye,look,63.0)
	if "--baseline-dolomite-visuals" in OS.get_cmdline_user_args() or "--summit-only" in OS.get_cmdline_user_args():quit();return
	var profile:DolomiteRadialTerrain=original
	var stream:RegionalTerrainStream=g.world.regional_stream
	# Eight independent bearings, two per distance band. Actual physical map
	# geometry, normal streaming tiles. Set camera not tire; no fake score.
	var chosen:Array[int]=[0,1,2,3,4,5,6,7]
	if "--four-bearings" in OS.get_cmdline_user_args():chosen=[0,2,4,6]
	for heading in chosen:
		var band:=floori(float(heading)/2.0)
		var fraction:float=[.04,.38,.72,.98][band]
		var angle:=TAU*float(heading)/8.0
		var center:=profile.radial_site(angle,profile.radius_at(angle)*fraction)
		var dir:=Vector2(sin(angle),-cos(angle));var sideways:=Vector2(-dir.y,dir.x)
		var e:=center-dir*12.0+sideways*9.0;var l:=center+dir*56.0
		eye=Vector3(e.x,profile.height(e.x,e.y)+5.0,e.y);look=Vector3(l.x,profile.height(l.x,l.y)+4.0,l.y)
		g.world.sync_region(eye,Vector3.ZERO)
		if is_instance_valid(g.world.regional_upland_landscape):g.world.regional_upland_landscape.sync(eye,Vector3.ZERO,true)
		print("DOLOMITE COVERAGE CAMERA heading=",heading*45," band=",band," actual terrain height=",profile.height(center.x,center.y)," local tiles=",stream.fine.size())
		await snap("%02d-band%d-heading%03d"%[heading+3,band,heading*45],eye,look,64.0)
		print("DOLOMITE VISUAL STREAM ",JSON.stringify(stream.snapshot()))
		if is_instance_valid(g.world.regional_upland_landscape):print("DOLOMITE ALPINE ART STREAM ",JSON.stringify(g.world.regional_upland_landscape.snapshot()))
	# Independent matched physical ridge-side and lower basin surveys.
	# Absolute camera heights are safe in both fields and identical;
	# nothing is authored or moved for either inspection pose.
	for pair in [[1,.33],[6,.91]]:
		var heading:int=pair[0];var fraction:float=pair[1]
		var angle:=TAU*heading/8.0+(PI/8.0 if fraction<.5 else .10)
		var c:=profile.radial_site(angle,profile.radius_at(angle)*fraction)
		var axis:=Vector2(sin(angle),-cos(angle));var side:=Vector2(-axis.y,axis.x)
		var e:=c-axis*36.0+side*25.0;var l:=c+axis*110.0
		eye=Vector3(e.x,maxf(original.height(e.x,e.y),candidate.height(e.x,e.y))+(34.0 if fraction<.5 else 14.0),e.y)
		look=Vector3(l.x,original.height(l.x,l.y)+4.0,l.y)
		g.world.sync_region(Vector3(e.x,g.world.surface_fx_height(e.x,e.y),e.y),Vector3.ZERO)
		if is_instance_valid(g.world.regional_upland_landscape):g.world.regional_upland_landscape.sync(eye,Vector3.ZERO,true)
		await snap("ridge-shoulder" if fraction<.5 else "lower-grove-shelf",eye,look,65.0)
	g.queue_free();await process_frame
	RenderingServer.render_loop_enabled=true
	await RenderingServer.frame_post_draw
	quit()
