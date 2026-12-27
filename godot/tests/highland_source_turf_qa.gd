extends SceneTree
## Same actual ordinary legal dry FreeExplore launch. Visual near-turf only;
## actual Jolt support/radius/axle drives candidate root shader compression.
const ROUTES=[ [Vector2(-12,-850),233.13], [Vector2(-600,-600),180.], [Vector2(-900,-430),12.91], [Vector2(-970,-450),.76], [Vector2(500,300),116.32] ]
var bad:=0
var checks:=0
func _initialize()->void:call_deferred("run")
func check(v:bool,msg:String)->void:
	checks+=1;bad+=int(not v);print(("PASS " if v else "FAIL ")+msg)
func save(g:Node3D,cam:Camera3D,name:String,out:String)->void:
	paused=true;RenderingServer.render_loop_enabled=true
	for i in 4:await process_frame;await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	check(img!=null and not img.is_empty() and img.save_png(out.path_join(name+".png"))==OK,"actual native turf scene "+name)
	print("HIGHLAND SOURCE TURF NATIVE ",JSON.stringify({"name":name,"camera":str(cam.global_transform),"tire":str(g.tire.global_transform),"velocity":str(g.tire.linear_velocity),"tick":g.tick,"time":g.time,"score":g.stage_score,"draw_calls":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),"primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)}))
	RenderingServer.render_loop_enabled=false;paused=false
func attempt(i:int,candidate:bool,native:bool,out:String,wanted_tick:int)->Dictionary:
	set_meta(FreeExplorePlacement.STAGE_META,1);var g=load("res://scenes/descent_explore.tscn").instantiate();root.add_child(g)
	for k in 12:await physics_frame
	var w:MountainWorld=g.world;var eco:=w.highland_survey_ecology as HighlandSurveyEcology
	if eco==null or eco.source_near_turf!=candidate:g.queue_free();await process_frame;return {"ok":false,"reason":"opt-in source status mismatch"}
	var q:Vector2=ROUTES[i][0];var heading_deg:float=ROUTES[i][1];var aim:=deg_to_rad(heading_deg-90.);var dir:=Vector2(cos(aim),sin(aim));var side:=Vector2(-dir.y,dir.x)
	g.exploration_panel.close();g.aim_slider.value=heading_deg;g.power_slider.value=g.power_slider.max_value;g.slow_enabled=false
	var placed:Dictionary=await g.explore_place(q,"suv")
	if not placed.get("ok",false):g.queue_free();await process_frame;return {"ok":false,"reason":placed.get("reason","legal placement rejected")}
	g.exploration_panel.close();g.aim_slider.value=heading_deg;g.power_slider.value=g.power_slider.max_value
	for k in 4:await physics_frame
	var initial:Vector3=g.tire.global_position;var cam:Camera3D
	# Real near camera in both arms. Force only normal visual LOD sync at this
	# actual camera, never alter tire pose or inject contacts after release.
	if native:
		cam=Camera3D.new();cam.process_mode=Node.PROCESS_MODE_ALWAYS;root.add_child(cam)
		var eye:=q-dir*2.7+side*2.2
		cam.global_position=Vector3(eye.x,w.surface_fx_height(eye.x,eye.y)+1.4,eye.y)
		var look_q:=q+dir*1.7;var look:=Vector3(look_q.x,w.surface_fx_height(look_q.x,look_q.y)+.4,look_q.y)
		var lens:=w.exposure.duplicate() as CameraAttributesPhysical;lens.frustum_focal_length=36.;lens.frustum_focus_distance=cam.global_position.distance_to(look);lens.frustum_near=.08;lens.frustum_far=18000.;cam.attributes=lens;cam.look_at(look);cam.current=true
		for layer in g.find_children("*","CanvasLayer",true,false):layer.visible=false
		eco.sync(cam.global_position,true)
		await save(g,cam,"01-legal-grassy-launch",out)
	else:eco.sync(initial,true)
	var trace:Array=[];var hit:Dictionary={};var captured:=false;g.launch()
	while g.state=="RUNNING" and g.tick<300:
		await physics_frame
		var pos:Vector3=g.tire.global_position;var vel:Vector3=g.tire.linear_velocity
		trace.append({"tick":g.tick,"position":str(pos),"velocity":str(vel),"spin":str(g.tire.angular_velocity),"score":g.stage_score})
		if candidate and hit.is_empty() and g.tick>8 and g.tick<70:
			var witness:=eco.source_turf_witness(pos)
			if witness.actual_terrain_contact and witness.max_visual_contact_weight>.35 and witness.within_actual_tire_footprint>0 and (not native or witness.actual_native_roots_in_footprint>0):
				hit=witness;hit["tick"]=g.tick;hit["tire_position"]=str(pos);hit["actual_velocity"]=str(vel);hit["solver_contact"]=g.tire.get_colliding_bodies().has(w.surface);hit["source_material_contact"]=eco.source_turf_mats[0].get_shader_parameter("source_turf_ground_contact");hit["source_material_radius"]=eco.source_turf_mats[0].get_shader_parameter("source_turf_radius_m");hit["source_material_width"]=eco.source_turf_mats[0].get_shader_parameter("source_turf_width_m")
				if native:await save(g,cam,"02-actual-tire-turf-contact",out);captured=true
		if native and not candidate and not captured and g.tick>=wanted_tick:
			await save(g,cam,"02-actual-tire-turf-contact",out);captured=true
	var passed:bool=g.total_path>1. and g.tick>=180 and ((not hit.is_empty() and hit.solver_contact and hit.source_material_contact and hit.actual_mesh_count>0 and hit.all_accepted_source_records_match and hit.actual_mesh_triangles<=200000) if candidate else eco.close_instances==0)
	if native:passed=passed and captured
	var result:Dictionary={"ok":passed,"route":i,"candidate":candidate,"initial":str(initial),"path_m":g.total_path,"score":g.stage_score,"ticks":g.tick,"hit":hit,"trajectory":trace,"final_ecology":eco.snapshot()}
	print("HIGHLAND SOURCE TURF ATTEMPT ",JSON.stringify(result))
	if is_instance_valid(cam):cam.queue_free()
	g.queue_free();await process_frame;await physics_frame
	return result
func run()->void:
	var out:=OS.get_environment("HIGHLAND_TURF_NATIVE_OUT");var native:=not out.is_empty();var candidate:bool="--highland-source-near-turf" in OS.get_cmdline_user_args()
	if native:DirAccess.make_dir_recursive_absolute(out);RenderingServer.render_loop_enabled=false
	var route:=OS.get_environment("HIGHLAND_TURF_ROUTE");var result:Dictionary={}
	if not route.is_empty():result=await attempt(route.to_int(),candidate,native,out,OS.get_environment("HIGHLAND_TURF_TICK").to_int())
	else:
		for i in ROUTES.size():
			result=await attempt(i,candidate,native,out,-1)
			if result.get("ok",false):break
	check(result.get("ok",false),"actual legal source dry run with source-only tire-responsive near foliage or unchanged no-turf baseline")
	print("HIGHLAND SOURCE TURF RESULT ",JSON.stringify(result));quit(bad)
