extends SceneTree
# Diagnostic, not gameplay: actual authored stage/sky/light resources and
# fixed camera exposure. Three identical radial/dispersion shader arms
# differ solely in solar/contamination uniforms, not camera or geometry.
var out:=""
var source:=""
var g:Node3D
var im_base:Image
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func snap(name:String)->Image:
	for i in 3:
		await process_frame
		await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	if im==null or im.is_empty() or im.save_png(out.path_join(name+".png"))!=OK:
		printerr("FAIL actual diagnostic framebuffer "+name);quit(4)
	return im
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		if a.begins_with("--capture-source-sha="):source=a.trim_prefix("--capture-source-sha=")
	if out.is_empty() or source.length()!=40 or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus":quit(2);return
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings")
	settings.set_value("quality",2,false);settings.set_value("contact_shadows",false,false);settings.set_value("reduce_motion",false,false)
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(6)
	g.career.read_only=true
	var cam:DescentCamera=g.camera
	var sun:DirectionalLight3D
	for child in g.world.get_children():
		if child is DirectionalLight3D:sun=child;break
	if not is_instance_valid(sun):quit(3);return
	paused=true
	cam.global_position+=Vector3.UP*18.0
	var direction:=sun.global_basis.z.normalized()
	var right:=direction.cross(Vector3.UP).normalized()
	var view:Vector3=(direction-right*.29-Vector3.UP*.13).normalized()
	cam.look_at(cam.global_position+view)
	cam.apply_cinematic_lens(.12,g.world,28.0,9.0,cam.global_position+view*200.0,true,"SOURCE_SUN_DIAGNOSTIC",true)
	var camera_pose:=cam.global_transform
	var optical_lens:=cam.lens_snapshot()
	var fx:CinematicLensFX=g.lens_fx
	fx.allowed=true;fx.clear()
	# UI hidden only in this separately labelled optical diagnostic to
	# measure the actual pre-HUD source pixel. Gameplay pair retains HUD.
	for layer in g.find_children("*","CanvasLayer",true,false):
		if layer!=fx:layer.visible=false
	RenderingServer.render_loop_enabled=true
	im_base=await snap("01-stage-source-unfiltered")
	fx.refresh(.12,"SOURCE_SUN_DIAGNOSTIC",true,1.0,cam,g.world,2,false)
	fx.probe_sun()
	for i in 12:fx.refresh(.12,"SOURCE_SUN_DIAGNOSTIC",true,1.0,cam,g.world,2,false)
	var st:=fx.snapshot()
	if not st.visible or st.flare<.1 or st.sun_probes!=3 or st.sun_clear_fraction<.99:printerr("FAIL actual source projection/clear geometry ",st);quit(5);return
	var px:=Vector2i(roundi(float(st.sun_uv[0])*im_base.get_width()),roundi(float(st.sun_uv[1])*im_base.get_height()))
	var max_luma:=0.0
	for x in range(px.x-2,px.x+3):
		for y in range(px.y-2,px.y+3):
			if x<0 or y<0 or x>=im_base.get_width() or y>=im_base.get_height():continue
			var c:=im_base.get_pixel(x,y)
			max_luma=maxf(max_luma,.2126*c.r+.7152*c.g+.0722*c.b)
	fx.material.set_shader_parameter("sun_strength",0.0);fx.material.set_shader_parameter("dirt_strength",0.0)
	await snap("02-radial-only")
	fx.material.set_shader_parameter("sun_strength",st.flare);fx.material.set_shader_parameter("dirt_strength",0.0)
	await snap("03-radial-and-direct-source-ghosts")
	fx.material.set_shader_parameter("dirt_strength",st.dirt)
	await snap("04-ghosts-with-lit-contamination")
	# Repeated identical ghost arm brackets the dirt difference and permits
	# comparison with temporal render noise in a frozen actual scene.
	fx.material.set_shader_parameter("dirt_strength",0.0)
	await snap("05-repeat-ghosts-no-dirt")
	if cam.global_transform!=camera_pose or cam.lens_snapshot()!=optical_lens or g.stage_score!=0:printerr("FAIL optical pair pose/score");quit(6);return
	var row:={"diagnostic_not_gameplay":true,"source_sha":source,"renderer":RenderingServer.get_current_rendering_method(),"device":RenderingServer.get_rendering_device().get_device_name(),"physical_lens":optical_lens,"camera":LabTrace.vec(cam.global_position),"sun_direction":LabTrace.vec(direction),"projected_source_px":[px.x,px.y],"display_source_patch_max_luma":max_luma,"optics":st,"unchanged_pose_and_score":true,"files":{}}
	for key in ["01-stage-source-unfiltered","02-radial-only","03-radial-and-direct-source-ghosts","04-ghosts-with-lit-contamination","05-repeat-ghosts-no-dirt"]:
		row.files[key]=FileAccess.get_sha256(out.path_join(key+".png"))
	var f:=FileAccess.open(out.path_join("source-light-diagnostic.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(row,"\t")+"\n");f.close()
	print("ACTUAL SOURCE LIGHT DIAGNOSTIC ",JSON.stringify(row))
	g.trace.close()
	quit(0)
