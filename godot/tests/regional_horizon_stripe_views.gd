extends SceneTree
## Same actual camera and terrain. Diagnostic flat color and selective
## terrain shadow toggles distinguish repeat texture from geometric lighting.
var output:="/tmp/regional-horizon-stripe"
var g:Node3D
func _initialize()->void:call_deferred("run")
func snap(name:String)->void:
	RenderingServer.render_loop_enabled=true
	for i in 2:await process_frame;await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	print("HORIZON STRIPE CAPTURE ",output.path_join(name+".png")," result=",im.save_png(output.path_join(name+".png"))," far=",g.camera.far," eye=",LabTrace.vec(g.camera.global_position)," fwd=",LabTrace.vec(-g.camera.global_basis.z)," primitives=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	RenderingServer.render_loop_enabled=false
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
	var headless:=DisplayServer.get_name()=="headless"
	DirAccess.make_dir_recursive_absolute(output)
	if not headless:RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	g.career.progress.clean_stars[0]=2 # prior eligibility for visual Highland inspection
	var p:RegionalTerrainScale=g.world.regional_profile
	var far:float=g.camera.far
	var active:=IrishRegionalHorizon.active(p)
	var expected:=IrishRegionalHorizon.far_plane(p) if active else 650.0
	var sky:Material=g.world.env.sky.sky_material
	var material_ok:=sky is ShaderMaterial and (sky as ShaderMaterial).shader.resource_path.contains("irish_regional_sky")
	var actual_ok:=is_equal_approx(far,expected) and material_ok==active
	var maxcorner:=0.0
	for sx in [-1,1]:
		for sz in [-1,1]:
			var outer:=Vector2(p.minimum.x-ScenicTerrainApron.EXTRA_M if sx<0 else p.maximum.x+ScenicTerrainApron.EXTRA_M,p.minimum.y-ScenicTerrainApron.EXTRA_M if sz<0 else p.maximum.y+ScenicTerrainApron.EXTRA_M)
			for ix in [-1,1]:
				for iz in [-1,1]:
					var inside:=Vector2(p.minimum.x if ix<0 else p.maximum.x,p.minimum.y if iz<0 else p.maximum.y)
					maxcorner=maxf(maxcorner,outer.distance_to(inside))
	actual_ok=actual_ok and ((far>maxcorner)==active)
	print("HORIZON ACTUAL ",JSON.stringify({"active":active,"actual_camera_far":far,"max_playable_to_visual_corner":maxcorner,"material_binding":material_ok,"valid":actual_ok}))
	if not actual_ok:quit(1);return
	if headless:quit(0);return
	g.set_process(false);g.set_physics_process(false)
	for layer in g.find_children("*","CanvasLayer",true,false):layer.visible=false
	# Every cardinal heading at a fixed real mid-slope with camera tilted
	# slightly below level. Existing actual game camera far is untouched.
	var q:=Vector2(385,170.6)
	var eye:=Vector3(q.x,p.height(q.x,q.y)+18,q.y)
	g.world.sync_region(eye,Vector3.ZERO)
	g.camera.global_position=eye;g.camera.fov=65.0
	for heading in [0,90,180,270]:
		var a:=deg_to_rad(float(heading));var forward:=Vector3(sin(a),-.08,-cos(a));g.camera.look_at(eye+forward*100.0)
		await snap("irish-heading-%03d"%heading)
	if "--stripe-diagnose" not in OS.get_cmdline_user_args():quit();return
	if not g._career_set_stage(1,CareerProgress.Mode.PRACTICE):quit(2);return
	for i in 2:await physics_frame
	g.set_process(false);g.set_physics_process(false)
	for layer in g.find_children("*","CanvasLayer",true,false):layer.visible=false
	p=g.world.regional_profile
	var sites:Array[Vector2]=[Vector2(384,-834),Vector2(1016,-650)]
	for k in sites.size():
		var point:=sites[k];eye=Vector3(point.x,p.height(point.x,point.y)+14,point.y)
		g.world.sync_region(eye,Vector3.ZERO);g.camera.global_position=eye;g.camera.look_at(eye+Vector3(38,-10,-23));g.camera.fov=65.0
		await snap("highland-site%d-normal"%k)
		if "--stripe-normal-only" in OS.get_cmdline_user_args():continue
		var mats:Dictionary={};var shadows:Dictionary={}
		var flat:=ShaderMaterial.new();var sh:=Shader.new();sh.code="shader_type spatial;render_mode diffuse_lambert,specular_disabled;void fragment(){ALBEDO=vec3(.34,.32,.28);ROUGHNESS=.88;}";flat.shader=sh
		for node in g.world.regional_stream.find_children("*","MeshInstance3D",true,false):
			var mat:Material=node.material_override
			if mat is ShaderMaterial and (mat as ShaderMaterial).shader.resource_path.contains("regional_landcover"):
				mats[node]=mat;shadows[node]=node.cast_shadow;node.material_override=flat
		await snap("highland-site%d-flat-lit"%k)
		for node in mats:node.material_override=mats[node];node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		await snap("highland-site%d-no-terrain-cast"%k)
		for node in mats:node.cast_shadow=shadows[node]
	print("HORIZON STRIPE QA done")
	quit()
