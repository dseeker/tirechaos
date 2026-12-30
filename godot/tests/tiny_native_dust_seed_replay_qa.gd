extends SceneTree
# Tiny actual source-based CPU dust replay test, not a gameplay/art fixture.
# dust_owner.gd generated from exact pinned production function, not imitation.
var drawn:int=0
var checks:int=0
var failures:int=0
var out:String=""
var arm:String=""
var camera:Camera3D
var dust:CPUParticles3D
var frames:Array[Dictionary]=[]
var process_rows:Array[Dictionary]=[]
const FIXED_SEED:int=712094
const OTHER_SEED:int=194703
func _initialize()->void:call_deferred("run")
func on_draw()->void:drawn+=1
func check(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func arg(key:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key+"="):return a.trim_prefix(key+"=")
	return ""
func quality()->bool:
	return root.use_taa and root.msaa_3d==Viewport.MSAA_2X and is_equal_approx(root.scaling_3d_scale,1.) and DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus" and RenderingServer.get_current_rendering_driver_name()=="vulkan"
func dust_state()->Dictionary:
	var quad:=dust.mesh as QuadMesh
	var mat:=quad.material as ShaderMaterial
	return {"amount":dust.amount,"lifetime":dust.lifetime,"local_coords":dust.local_coords,"cast_shadow":int(dust.cast_shadow),"emitting":dust.emitting,"spread":dust.spread,"gravity":str(dust.gravity),"velocity_min":dust.initial_velocity_min,"velocity_max":dust.initial_velocity_max,"scale_min":dust.scale_amount_min,"scale_max":dust.scale_amount_max,"color_start":str(dust.color_ramp.get_color(0)),"color_end":str(dust.color_ramp.get_color(1)),"quad":[quad.size.x,quad.size.y],"shader":mat.shader.resource_path,"tint":str(mat.get_shader_parameter("tint")),"position":str(dust.global_position),"direction":str(dust.direction),"visible":dust.visible,"speed_scale":dust.speed_scale,"fixed_fps":dust.fixed_fps}
func draw()->void:
	var before:int=drawn
	check(quality() and not RenderingServer.render_loop_enabled,"actual native quality before force_draw")
	RenderingServer.force_draw(true,1.0/60.);RenderingServer.force_sync()
	if drawn==before:await process_frame
	check(drawn==before+1 and quality(),"one actual frame_post_draw with unchanged quality")
func capture(label:String,original:Dictionary)->void:
	while drawn%16!=0 and failures==0:await draw()
	var aligned:int=drawn
	root.use_taa=false;root.use_taa=true;RenderingServer.force_sync()
	check(drawn==aligned and quality(),"actual undrawn TAA history reset with quality unchanged")
	for i in 3:await draw()
	var img:=root.get_texture().get_image()
	var draws:int=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var tris:int=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
	check(img!=null and not img.is_empty() and img.get_size()==Vector2i(1280,720) and root.get_camera_3d()==camera and drawn==aligned+3 and quality() and dust_state()==original and draws>0 and tris>0,"actual paused same source dust, camera and full native raster")
	if failures>0:return
	var file:String=out.path_join(label+".png")
	check(img.save_png(file)==OK,"actual native raw dust PNG")
	frames.append({"label":label,"file":label+".png","sha256":FileAccess.get_sha256(file),"start_drawn":aligned,"end_drawn":drawn,"draws":draws,"primitives":tris,"camera":str(camera.global_transform),"fov":camera.fov,"quality":{"taa":root.use_taa,"msaa":int(root.msaa_3d),"scale":root.scaling_3d_scale,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name()},"dust":dust_state(),"seed":dust.seed,"use_fixed_seed":dust.use_fixed_seed})
func run()->void:
	out=arg("--capture-dir");arm=arg("--arm")
	if out.is_empty() or arm not in ["unseeded-a","unseeded-b","fixed-a","fixed-b","fixed-other"]:quit(2);return
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled=false
	RenderingServer.frame_post_draw.connect(on_draw)
	root.use_taa=true;root.msaa_3d=Viewport.MSAA_2X;root.scaling_3d_scale=1.;root.size=Vector2i(1280,720)
	check(quality(),"actual native Forward+ TAA/MSAA2x scale1")
	var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color(.08,.09,.1);root.add_child(env)
	var fx:Node3D=load("res://dust_owner.gd").new();root.add_child(fx);fx.build_rolling_dust()
	dust=fx.dust
	check(is_instance_valid(dust) and dust.get_parent()==fx and dust.amount==42 and is_equal_approx(dust.lifetime,.82) and not dust.use_fixed_seed and not dust.emitting and dust.visible,"actual exact production-built native ordinary dust emitter before seed comparison")
	var initial:Dictionary=dust_state()
	camera=Camera3D.new();root.add_child(camera);camera.make_current()
	camera.global_position=Vector3(0.,.55,2.1);camera.look_at(Vector3(0.,.20,0.));camera.fov=55.;camera.force_update_transform()
	# Startup actual pending RD resources allowed and recorded. Actual later
	# emitted particles advance only through real fixed-fps SceneTree frames.
	await process_frame
	RenderingServer.force_sync()
	var startup_draws:int=drawn
	var original_seed:int=dust.seed
	var seeded:bool=arm.begins_with("fixed-")
	var wanted_seed:int=OTHER_SEED if arm=="fixed-other" else FIXED_SEED
	if seeded:
		dust.use_fixed_seed=true;dust.seed=wanted_seed
	dust.restart()
	dust.emitting=false
	var restart_seed:int=dust.seed
	check(dust.use_fixed_seed==seeded and (not seeded or restart_seed==wanted_seed),"actual engine restart seed policy")
	dust.global_position=Vector3(-.5,0.,0.)
	dust.direction=Vector3(-.88,.4,0.).normalized()
	RenderingServer.render_loop_enabled=true
	var start_process:int=Engine.get_process_frames()
	dust.emitting=true
	for i in 64:
		# Synthetic replay path, same exact authored emitter and shader,
		# deliberately no tire, ground, contacts or inferred gameplay.
		dust.global_position=Vector3(-.5+float(i)*.022,0.,0.)
		await process_frame
		await RenderingServer.frame_post_draw
		process_rows.append({"index":i,"frame":Engine.get_process_frames()-start_process,"dt":dust.get_process_delta_time(),"emitting":dust.emitting,"position":str(dust.global_position),"seed":dust.seed})
	check(process_rows.size()==64 and dust.emitting and dust.visible and quality() and (not seeded or dust.seed==wanted_seed),"actual 64 native scene/process/draw replay steps")
	paused=true
	RenderingServer.render_loop_enabled=false
	RenderingServer.force_sync()
	var final:Dictionary=dust_state()
	await capture("actual-dust",final)
	if failures==0:await capture("same-state-control",final)
	check(dust_state()==final and frames.size()==2 and quality(),"same actual visible dust and full native quality through capture")
	var f:=FileAccess.open(out.path_join("evidence.json"),FileAccess.WRITE)
	if f==null:quit(3);return
	f.store_string(JSON.stringify({"scope":"tiny exact production dust constructor replay; synthetic emitter path only; no gameplay or grass art", "arm":arm,"checks":checks,"failures":failures,"original_seed":original_seed,"restart_seed":restart_seed,"actual_seed":dust.seed,"use_fixed_seed":dust.use_fixed_seed,"startup_draws":startup_draws,"initial":initial,"process_rows":process_rows,"final":final,"frames":frames}, "\t"));f.close()
	quit(1 if failures>0 else 0)
