extends SceneTree
## Actual game map, fixed source observation poses; no screenshot processing and no fabricated contact.
var g:Node3D
var output:=""
var expected:=false
func _initialize()->void:call_deferred("run")
func snap(name:String,eye:Vector3,look:Vector3,fov:float)->void:
	g.camera.global_position=eye;g.camera.look_at(look);g.camera.fov=fov
	var w:MountainWorld=g.world
	w.sync_region(eye,Vector3.ZERO);await physics_frame
	if w.highland_survey_ecology!=null:w.highland_survey_ecology.sync(eye,true)
	await process_frame
	RenderingServer.render_loop_enabled=true
	var draw_start:=Time.get_ticks_usec()
	for i in 4:await process_frame;await RenderingServer.frame_post_draw
	var wall_frame_ms:=float(Time.get_ticks_usec()-draw_start)/4000.0
	var capture_start:=Time.get_ticks_usec()
	var result:=root.get_texture().get_image().save_png(output.path_join(name+".png"))
	var snap:Dictionary=w.highland_clipmap.snapshot() if is_instance_valid(w.highland_clipmap) else {"enabled":false,"status":"original"}
	print("HIGHLAND TERRAIN3D NATIVE VIEW ",JSON.stringify({"name":name,"clipmap":snap,"result":result,"capture_readback_ms":float(Time.get_ticks_usec()-capture_start)/1000.0,"frame_setup_ms":Performance.get_monitor(Performance.TIME_PROCESS)*1000.0,"actual_software_wall_frame_ms":wall_frame_ms,"draw_calls":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),"primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)}))
	print("HIGHLAND SOURCE SCAN NATIVE ",JSON.stringify({"name":name,"result":result,"eye":str(eye),"look":str(look),"fov":fov,"renderer":RenderingServer.get_current_rendering_method(),"material":w.ground_material.shader.resource_path,"exterior_material":w.highland_survey_exterior.material.shader.resource_path,"draw_calls":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),"primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),"source_ecotones":w.highland_survey_art.source_ecotones!=null,"physical_source":w.regional_profile.call("highland_survey_snapshot")}))
	RenderingServer.render_loop_enabled=false
	if result!=OK:quit(8)
func run()->void:
	expected="--expect-terrain3d" in OS.get_cmdline_user_args()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
	if output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	g.career.progress.clean_stars[0]=2;g.career.progress.clean_scores[0]=1265
	if not g._career_set_stage(1,CareerProgress.Mode.CAREER):quit(3);return
	for i in 4:await physics_frame
	var w:MountainWorld=g.world;var p:RegionalTerrainScale=w.regional_profile
	if p==null or not p.has_method("highland_survey_snapshot") or w.highland_survey_art==null or w.highland_survey_exterior==null:quit(4);return
	var candidate:bool="--highland-regional-scan-art" in OS.get_cmdline_user_args()
	if (is_instance_valid(w.highland_clipmap) and w.highland_clipmap.enabled)!=expected:quit(10);return
	if (w.highland_survey_art.source_ecotones!=null)!=("--highland-source-ecotones" in OS.get_cmdline_user_args()):quit(9);return
	if candidate and (w.highland_survey_art.regional_scan==null or w.highland_survey_exterior.material.shader.resource_path!="res://shaders/highland_regional_scan_exterior.gdshader"):quit(5);return
	g.set_process(false);g.set_physics_process(false);g.camera.set_process(false);g.camera.set_physics_process(false)
	var tire:Vector3=g.tire.global_position
	for layer in g.find_children("*","CanvasLayer",true,false):layer.visible=false
	await snap("01-summit-and-horizon",tire+Vector3(-8,24,12),Vector3(-225,p.height(-225,-720)+5.,-720),62.)
	for row in [[0,850.,"02-north-valley-ground",2.5],[2,650.,"03-east-cliff",24.],[7,1050.,"04-northwest-glen",24.]]:
		var a:float=TAU*int(row[0])/8.;var q:Vector2=p.call("radial_site",a,float(row[1]));var l:Vector2=p.call("radial_site",a,float(row[1])+(12. if float(row[3])<3. else 95.))
		var eye:=Vector3(q.x,w.surface_fx_height(q.x,q.y)+float(row[3]),q.y);var look:=Vector3(l.x,p.height(l.x,l.y)+(1. if float(row[3])<3. else 5.),l.y)
		await snap(row[2],eye,look,64.)
	# Fixed measured source ownership boundary selected from exact adaptive
	# plan: eligible original 8m tile (3,7), preserved cliff 2m tile (3,8).
	# Actual source-derived eye and look height, observation (not gameplay).
	var qe:=Vector2(-720.0,-350.0);var qr:=Vector2(-720.0,-290.0)
	var eye2:=Vector3(-80.0,p.height(-80.0,-321.0)+130.0,-321.0)
	var look2:=Vector3(-720.0,p.height(-720.0,-321.0)+5.0,-321.0)
	await snap("05-qualified-coarse-to-retained-cliff-edge",eye2,look2,24.0)
	if expected:
		var b:HighlandTerrain3DBridge=w.highland_clipmap
		if not b.uses_plugin_visual(qe) or b.uses_plugin_visual(qr):quit(11);return
		print("HIGHLAND TERRAIN3D ACTUAL EDGE OWNER ",JSON.stringify({"eligible_xz":[qe.x,qe.y],"eligible_plugin":b.uses_plugin_visual(qe),"retained_cliff_xz":[qr.x,qr.y],"retained_plugin":b.uses_plugin_visual(qr)}))
	quit()
