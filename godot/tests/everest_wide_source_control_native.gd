extends SceneTree
## Separate explicitly staged real source-control pose, not original target
## shot or natural player footage. Existing automatic VISTA camera owns eye
## and gaze; no camera/terrain/score/body manipulation after staged release.
const Progress=preload("res://scripts/career_progress.gd")
const MaterialReview=preload("res://scripts/everest/everest_dated_snow_material.gd")
const MatchedArt=preload("res://tests/everest_art_matched_native_witness.gd")
const COMPOSITION_SOURCE_SHA="a94711f49319aff66147b4a3947428ad63912934"
var g:Node3D
var output:=""
var source_sha:=""
var trace_path:=""
var original_render:=true
var original_scale:=1.
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func finish(code:int)->void:
	if is_instance_valid(g):g.trace.close()
	Engine.time_scale=original_scale;RenderingServer.render_loop_enabled=original_render
	if is_instance_valid(g):g.career.cancel()
	quit(code)
func _body_pose(body:RigidBody3D)->Dictionary:return {"transform":str(body.global_transform),"velocity":LabTrace.vec(body.linear_velocity),"angular_velocity":LabTrace.vec(body.angular_velocity),"sleeping":body.sleeping,"frozen":body.freeze}
func _state()->Dictionary:
	var all:Dictionary={}
	for id in g.targets.live:
		var body:RigidBody3D=g.targets.live[id]
		if is_instance_valid(body):all["target:"+str(id)]=_body_pose(body)
	for body:RigidBody3D in g.snow.chunks:
		if is_instance_valid(body):all["snow:"+str(body.get_instance_id())]=_body_pose(body)
	return {"tire":_body_pose(g.tire),"target_and_chunks":all,"camera_transform":str(g.director.global_transform),"camera_fov":g.director.fov,"view":g.director.view,"manual":g.director.manual_view,"optic":g.director.optic.snapshot(),"score":g.stage_score,"hits":g.hit_ids.keys(),"state":g.state,"sim_seconds":g.elapsed,"time_factor":Engine.time_scale,"snow_releases":g.snow_releases,"snow_contact_fx":g.snow.contact_fx.snapshot()}
func run()->void:
	original_render=RenderingServer.render_loop_enabled;original_scale=Engine.time_scale
	if DisplayServer.get_name()=="headless" or not OS.has_feature("editor") or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan" or RenderingServer.get_rendering_device()==null:finish(2);return
	var args:=OS.get_cmdline_user_args()
	var pack:=""
	for arg in args:
		if arg.begins_with(MaterialReview.DIR):
			if not pack.is_empty():finish(2);return
			pack=arg.trim_prefix(MaterialReview.DIR)
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--capture-source-sha="):source_sha=arg.trim_prefix("--capture-source-sha=")
		if arg.begins_with("--trace="):trace_path=arg.trim_prefix("--trace=")
	for flag in ["--capture-mode","--capture-stage=5","--true-scale-everest","--everest-survey-relief","--everest-impact-framing-review","--everest-impact-pair-envelope-review","--everest-target-radial-art-review",MaterialReview.FEATURE,"--trace-stride=1"]:
		if not flag in args:finish(2);return
	for flag in ["--baseline-world-preview","--no-everest-survey-relief","--no-everest-impact-framing-review","--no-everest-impact-pair-envelope-review","--no-everest-target-radial-art-review",MaterialReview.NEGATIVE,"--photogrammetry-detail"]:
		if flag in args:finish(2);return
	var re:=RegEx.new();re.compile("^[0-9a-f]{40}$")
	if output.is_empty() or re.search(source_sha)==null or trace_path!=output.path_join("runtime.jsonl") or DirAccess.dir_exists_absolute(output) or DirAccess.make_dir_recursive_absolute(output)!=OK:finish(2);return
	var path:=pack.path_join("everest-april2024-qualified-snow-class-prior.png")
	if FileAccess.get_sha256(path)!=MaterialReview.MASK_SHA:finish(2);return
	RenderingServer.render_loop_enabled=false;Engine.time_scale=1.
	root.size=Vector2i(1280,720)
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("reduce_motion",false,false)
	g=load("res://scenes/everest_nextgen_stage.tscn").instantiate();root.add_child(g);await ticks(3)
	var profile:=Progress.new();profile.clean_stars=[3,3,3,3,3,3];profile.clean_scores=[2000,3000,3500,4000,4500,5000];profile.mastery_stars=[3,3,3,3,3,3];profile.selected_tire="monster_truck"
	profile.records["mastery:irish_meadows:quarry_loader"]={"clears":1,"best_stars":2};profile.records["mastery:irish_meadows:mining_truck"]={"clears":1,"best_stars":3}
	g.use_profile(profile,Progress.Mode.MASTERY,true);await ticks(5)
	var mask:Texture2D=g.world.visual_material.get_shader_parameter("dated_snow_class_prior")
	if not (g.state=="READY" and g.visual and g.career.read_only and g.world.is_true_scale_everest() and g.world.survey_relief_visual and g.world.get_meta("dated_snow_material_active",false) and g.world.visual_material.shader.resource_path==MaterialReview.CANDIDATE and mask!=null and mask.get_size()==Vector2(769,769) and root.size==Vector2i(1280,720) and g.trace.file!=null and Engine.physics_ticks_per_second==120 and g.launch(8.,180.) and g.stage_score==0 and g.hit_ids.is_empty()):finish(3);return
	var h:float=g.world.height(-500.,-300.);var start:=Vector3(-500.,h+35.,-300.);var v:=Vector3(0.,-18.,18.)
	g.tire.freeze=true;g.tire.global_position=start;g.last_position=start
	g.world.request_chunks(start,v);g.targets.sync(start)
	var ray:=PhysicsRayQueryParameters3D.create(Vector3(start.x,h+80.,start.z),Vector3(start.x,h-80.,start.z),1)
	var hit:Dictionary=g.world.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or not hit.collider.is_in_group("everest_snow_surface") or absf(hit.position.y-h)>.05:finish(3);return
	g.director.start_measurement(g.tire);g.director.manual_view=0;g.director.formation_enabled=false;g.director.initialized=false
	for layer in g.find_children("*","CanvasLayer",true,false):
		if layer!=g.lens_fx:layer.visible=false
	if is_instance_valid(g.hud):g.hud.visible=false
	g.tire.freeze=false;g.tire.linear_velocity=v;g.tire.angular_velocity=Vector3(6.,0.,0.)
	g.cinematic_clock_usec=Time.get_ticks_usec()
	for i in 169:
		await physics_frame
		if g.state!="RUNNING":finish(4);return
	# Exact source control tick, actual VISTA. No camera pose injection.
	var p:Vector3=g.tire.global_position;var vel:Vector3=g.tire.linear_velocity
	var eye:Vector3=g.director.global_position
	var witness:Dictionary={"source_sha":source_sha,"composition_source_sha":COMPOSITION_SOURCE_SHA,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"display":DisplayServer.get_name(),"device":RenderingServer.get_rendering_device().get_device_name(),"separate_replay":true,"staged_control":true,"not_named_target_shot":true,"source_tick":168,"start":LabTrace.vec(start),"velocity":LabTrace.vec(v),"actual_dem_ray":true,"tire":LabTrace.vec(p),"tire_velocity":LabTrace.vec(vel),"camera":LabTrace.vec(eye),"fov":g.director.fov,"actual_view":g.director.view,"manual":g.director.manual_view,"score":g.stage_score,"mask_sha256":MaterialReview.MASK_SHA,"material_shader":g.world.visual_material.shader.resource_path}
	var matching:bool=g.director.view==EverestScaleDirector.View.VISTA and g.director.manual_view==0 and p.distance_to(Vector3(-506.338470458984,3326.39282226562,-284.756103515625))<.25 and vel.distance_to(Vector3(-12.9262409210205,-5.82473564147949,-1.08164656162262))<.25 and eye.distance_to(Vector3(-500.821472167969,3358.24462890625,-329.835144042969))<3. and absf(g.director.fov-53.1301002502441)<1.
	witness["actual_matching_pose"]=matching
	if not matching:
		g.trace.close();witness["runtime_sha256"]=FileAccess.get_sha256(trace_path)
		var fail_file:=FileAccess.open(output.path_join("wide-source.json"),FileAccess.WRITE)
		if fail_file:fail_file.store_string(JSON.stringify(witness,"\t")+"\n")
		finish(5);return
	RenderingServer.render_loop_enabled=true
	var result:Dictionary=await MatchedArt.new().capture_terrain_control(self,g,output.path_join("wide-terrain-control"),_state,path,168)
	g.trace.close();witness["runtime_sha256"]=FileAccess.get_sha256(trace_path)
	var proof:=FileAccess.open(output.path_join("wide-terrain-control/source.json"),FileAccess.WRITE)
	if proof:proof.store_string(JSON.stringify(witness,"\t")+"\n");proof.close()
	else:result.accepted_source=false
	print("WIDE ACTUAL NATIVE SOURCE CONTROL ",JSON.stringify(result))
	finish(0 if result.accepted_source else 5)
