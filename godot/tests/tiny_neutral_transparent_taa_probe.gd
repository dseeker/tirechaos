extends SceneTree
# Actual tiny Forward+ capability probe only, not a game/grass render.
# Holds the same real world/mesh/camera while varying inspection TAA.
var folder:=""
var results:Array[Dictionary]=[]
func _initialize()->void:call_deferred("_run")
func alpha_summary(im:Image)->Dictionary:
	im.convert(Image.FORMAT_RGBA8)
	var minimum:=255;var maximum:=0;var opaque:=0;var clear:=0
	var raw:=im.get_data()
	for i in range(3,raw.size(),4):
		var n:int=raw[i];minimum=mini(minimum,n);maximum=maxi(maximum,n);opaque+=int(n>127);clear+=int(n==0)
	return {"alpha_min":minimum,"alpha_max":maximum,"alpha_gt127":opaque,"alpha_zero":clear,"alpha_corner":im.get_pixel(0,0).a,"alpha_center":im.get_pixel(im.get_width()/2,im.get_height()/2).a}
func capture(vp:SubViewport,cam:Camera3D,label:String,taa:bool)->bool:
	vp.use_taa=taa
	for i in 5:await process_frame;await RenderingServer.frame_post_draw
	var im:=vp.get_texture().get_image()
	if im==null or im.is_empty() or im.get_size()!=Vector2i(256,256):return false
	var record:=alpha_summary(im);var image_path:=folder.path_join(label+".png")
	if im.save_png(image_path)!=OK:return false
	record["label"]=label;record["requested_taa"]=taa;record["actual_taa"]=vp.use_taa;record["actual_msaa"]=vp.msaa_3d;record["actual_size"]=[im.get_width(),im.get_height()];record["actual_camera"]=str(cam.global_transform)
	record["actual_draw_calls"]=vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME);record["actual_primitives"]=vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME);record["png_sha256"]=FileAccess.get_sha256(image_path)
	results.append(record);return record.actual_draw_calls>0 and record.actual_primitives>0 and record.actual_taa==taa
func _run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):folder=a.trim_prefix("--capture-dir=")
	if folder.is_empty() or DirAccess.dir_exists_absolute(folder) or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan":quit(2);return
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:quit(2);return
	var root_taa:=root.use_taa
	var vp:=SubViewport.new();vp.size=Vector2i(256,256);vp.own_world_3d=true;vp.transparent_bg=true;vp.msaa_3d=Viewport.MSAA_2X;vp.scaling_3d_scale=1.;vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var cam:=Camera3D.new();vp.add_child(cam);cam.position=Vector3(0,0,3);cam.look_at(Vector3.ZERO);cam.make_current()
	var env:=Environment.new();env.background_mode=Environment.BG_CLEAR_COLOR;env.background_color=Color(0,0,0,0);env.fog_enabled=false;env.volumetric_fog_enabled=false;cam.environment=env
	var mesh:=QuadMesh.new();mesh.size=Vector2(1.5,1.5)
	var shader:=Shader.new();shader.code="shader_type spatial;render_mode unshaded,cull_disabled,alpha_to_coverage;void fragment(){ALBEDO=vec3(.25,.68,.12);ALPHA=1.-smoothstep(.34,.44,length(UV-vec2(.5)));ALPHA_SCISSOR_THRESHOLD=.45;ALPHA_ANTIALIASING_EDGE=.25;}"
	var material:=ShaderMaterial.new();material.shader=shader;mesh.material=material
	var node:=MeshInstance3D.new();node.mesh=mesh;vp.add_child(node)
	var ok:=await capture(vp,cam,"taa-on",true)
	ok=(await capture(vp,cam,"taa-off",false)) and ok
	ok=(await capture(vp,cam,"taa-off-restored",false)) and ok
	var on:Dictionary=results[0] if results.size()>0 else {}
	var off:Dictionary=results[1] if results.size()>1 else {}
	var repeat:Dictionary=results[2] if results.size()>2 else {}
	var off_good:bool=not off.is_empty() and not repeat.is_empty() and off.alpha_min==0 and repeat.alpha_min==0 and off.alpha_max>127 and repeat.alpha_max>127 and off.alpha_corner==0 and repeat.alpha_corner==0 and off.alpha_center>.5 and repeat.alpha_center>.5
	var on_opaque:bool=not on.is_empty() and on.alpha_min==255 and on.alpha_max==255
	var report:Dictionary={"actual_renderer":RenderingServer.get_current_rendering_method(),"actual_driver":RenderingServer.get_current_rendering_driver_name(),"actual_gpu":RenderingServer.get_video_adapter_name(),"actual_root_taa_before":root_taa,"actual_root_taa_after":root.use_taa,"actual_root_taa_unchanged":root.use_taa==root_taa,"actual_tiny_neutral_source_alpha_off_valid":off_good,"actual_tiny_taa_opaque_reproduced":on_opaque,"results":results,"scope":"tiny real renderer-only probe; not actual pasture coverage or art acceptance"}
	var f:=FileAccess.open(folder.path_join("alpha-probe.json"),FileAccess.WRITE)
	if f==null:quit(2);return
	f.store_string(JSON.stringify(report,"\t")+"\n");f.close()
	print("ACTUAL TINY ALPHA PROBE ",JSON.stringify(report))
	vp.queue_free();quit(0 if ok and off_good and root.use_taa==root_taa else 1)
