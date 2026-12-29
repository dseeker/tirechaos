extends SceneTree
## Held actual material A/B diagnostic on exact current runtime. Separate
## inspection camera, deliberately staged start once, actual solver thereafter.
## No production clock, physical, score, particle, source art or camera edits.
const Runtime=preload("res://scripts/career_runtime.gd")
const Route=preload("res://tests/dynamic_crate_route.gd")
const SemanticChip=preload("res://scripts/material_contact_review_semantic_qa.gd")
const FPS:=30
const FRAME_COUNT:=36
const SPEED:=100./3.6
const TIRE_INDEX:=11
var g:Node3D
var target:DescentTarget
var inspect:Camera3D
var output:=""
var revision:=""
var arm:=""
var physics_only:=false
var native_capture_only:=false
var target_id:=""
var initial:Dictionary={}
var camera_record:Dictionary={}
var rows:Array[Dictionary]=[]
var errors:Array[String]=[]
var first_hit:=-1
var expected_frame:=-1
var streamed_rows:FileAccess
var native_last_draw:=-1
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func need(ok:bool,msg:String)->bool:
	if not ok:errors.append(msg);printerr("FAIL "+msg)
	return ok
func vec(v:Vector3)->Array:return LabTrace.vec(v)
func read_events()->Array:
	var result:Array=[]
	for line in FileAccess.get_file_as_string(output.path_join("runtime.jsonl")).split("\n",false):
		var q:Variant=JSON.parse_string(line)
		if q is Dictionary and str(q.get("event","")) in ["career_hit","score","career_moving_prop_impact","career_moving_crate_release","impact_metrics"]:
			if q.event=="impact_metrics" or str(q.data.get("target",""))==target_id:
				result.append({"event":q.event,"physics_tick":q.physics_tick,"data":q.data})
	return result
func report(code:int)->void:
	if streamed_rows!=null:streamed_rows.close()
	if is_instance_valid(g):
		g.trace.close()
		var events:=read_events()
		var o:Dictionary={"revision":revision,"arm":arm,"physics_only":physics_only,"native_capture_prefix_only":native_capture_only,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"gpu":RenderingServer.get_video_adapter_name(),"api":RenderingServer.get_video_adapter_api_version(),"actual_surface_atlas":SurfaceParticleAtlas.enabled(),"actual_chip_atlas":ImpactContactAtlas.hard_impact_enabled(),"actual_material_shards":MaterialShardFX.hard_impact_enabled(),"actual_scoped_only":ImpactContactAtlas.scoped_impact_only_active(),"actual_shared_chip_atlas":ImpactContactAtlas.enabled(),"actual_shared_material_shards":MaterialShardFX.enabled(),"staged_once_not_natural":true,"initial":initial,"camera":camera_record,"fps":FPS,"physics_hz":Engine.physics_ticks_per_second,"first_hit_frame":first_hit,"last_actual_draw_frame":native_last_draw,"rows":rows,"actual_events":events,"errors":errors,"verdict":"PASS" if code==0 and errors.is_empty() else "REJECT"}
		var f:=FileAccess.open(output.path_join("take.json"),FileAccess.WRITE)
		if f!=null:f.store_string(JSON.stringify(o,"\t")+"\n");f.close()
		g.career.cancel()
	Engine.time_scale=1.;quit(code if code!=0 else int(not errors.is_empty()))
func check_arm()->bool:
	var wanted_surface:=arm=="solid"
	var wanted_scope:=arm=="scope"
	return SurfaceParticleAtlas.enabled()==wanted_surface and ImpactContactAtlas.enabled()==wanted_surface and MaterialShardFX.enabled()==wanted_surface and ImpactContactAtlas.scoped_impact_only_active()==wanted_scope and ImpactContactAtlas.hard_impact_enabled()==(wanted_surface or wanted_scope) and MaterialShardFX.hard_impact_enabled()==(wanted_surface or wanted_scope)
func actual_physical(frame:int)->Dictionary:
	var frag:Array=[]
	for b in g.world.debris.get_children():
		if b is RigidBody3D:frag.append({"position":vec(b.global_position),"velocity":vec(b.linear_velocity),"spin":vec(b.angular_velocity),"mass":b.mass})
	var contact:Array=[]
	for m in g.tire.surface_manifolds:
		if not is_instance_valid(m.collider) or m.collider!=g.world.surface or float(m.impulse)<=0.:continue
		contact.append({"point":vec(m.point),"impulse":float(m.impulse),"slip":float(m.slip),"dt":float(m.dt),"velocity":vec(m.velocity)})
	var hit_ids:Array=g.career_hits.hits.keys();hit_ids.sort()
	return {"frame":frame,"game_tick":g.tick,"solver_tick":g.tire.fitting_contact_tick,"game_time":g.time,"tire":vec(g.tire.global_position),"velocity":vec(g.tire.linear_velocity),"spin":vec(g.tire.angular_velocity),"distance":g.distance,"score":g.stage_score,"state":g.state,"hit_ids":hit_ids,"target_broken":target.broken if is_instance_valid(target) else true,"fragments":frag,"positive_terrain_manifolds":contact,"trail_run_count":g.world.trail.run_count,"time_scale":Engine.time_scale}
func projected_box(tr:Transform3D,box:AABB)->Dictionary:
	var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF);var found:=0
	var logical:=inspect.get_viewport().get_visible_rect().size
	if logical.x<=0 or logical.y<=0:return {}
	for x:float in [0.,1.]:
		for y:float in [0.,1.]:
			for z:float in [0.,1.]:
				var q:=tr*(box.position+Vector3(x,y,z)*box.size)
				if inspect.is_position_behind(q):continue
				var uv:=inspect.unproject_position(q)/logical
				lo=lo.min(uv);hi=hi.max(uv);found+=1
	if found!=8:return {}
	var clipped:bool=hi.x<0 or hi.y<0 or lo.x>1 or lo.y>1
	return {"uv":[lo.x,lo.y,hi.x,hi.y],"height_raw_px":(hi.y-lo.y)*720.,"width_raw_px":(hi.x-lo.x)*1280.,"outside":clipped}
func sha_bytes(data:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(data);return h.finish().hex_encode()
func actual_shards()->Array:
	var all:Array=[]
	for p in get_nodes_in_group(MaterialShardFX.GROUP):
		if not p is MaterialShardFX:continue
		var d:Dictionary=p.snapshot()
		var meshes:Array=[]
		for node in p.batches:
			var mm:MultiMesh=node.multimesh
			var mesh:Mesh=mm.mesh
			var mat:=mesh.surface_get_material(0) as StandardMaterial3D
			var arr:=mesh.surface_get_arrays(0);var examples:Array=[]
			for i in mini(mm.visible_instance_count,5):
				var tr:Transform3D=node.global_transform*mm.get_instance_transform(i)
				examples.append({"position":vec(tr.origin),"rotation_basis_x":vec(tr.basis.x),"projected":projected_box(tr,mesh.get_aabb())})
			meshes.append({"mesh_type":mesh.get_class(),"actual_geometry_sha256":sha_bytes(var_to_bytes(arr)),"actual_mesh_aabb_m":vec(mesh.get_aabb().size),"vertices":arr[Mesh.ARRAY_VERTEX].size(),"normals":arr[Mesh.ARRAY_NORMAL].size(),"uv":arr[Mesh.ARRAY_TEX_UV].size(),"actual_texture":mat.albedo_texture.resource_path if is_instance_valid(mat) and is_instance_valid(mat.albedo_texture) else "","emission":mat.emission_enabled if is_instance_valid(mat) else true,"shadow":node.cast_shadow,"actual_visible":mm.visible_instance_count,"actual_allocated":mm.instance_count,"examples":examples})
		d["actual_mesh_bindings"]=meshes;all.append(d)
	return all
func actual_effects()->Dictionary:
	var bursts:Array=[]
	for b in get_nodes_in_group(ImpactSpectacle.GROUP):
		if not b is ImpactSpectacle:continue
		var witness:Dictionary=SemanticChip.resolve(b)
		if not need(bool(witness.get("valid",false)),"exactly one semantically matched actual chip emitter"):continue
		bursts.append(witness)
	var rolling:Dictionary={};var pools:Array=[];var dust:Dictionary={}
	if is_instance_valid(g.terrain_fx):
		rolling=g.terrain_fx.textured_snapshot();dust=g.terrain_fx.rolling_dust_snapshot()
		var sprites:Node3D=g.terrain_fx.surface_sprites
		if is_instance_valid(sprites):
			for pool in sprites.pools:
				var mm:MultiMesh=pool.multimesh;var mat:=mm.mesh.surface_get_material(0) as ShaderMaterial;var path:=""
				if is_instance_valid(mat):
					var tex:Variant=mat.get_shader_parameter("particle_atlas")
					if tex is Texture2D:path=tex.resource_path
				pools.append({"mesh":mm.mesh.get_class(),"atlas":path,"visible":mm.visible_instance_count,"allocated":mm.instance_count})
	return {"impact":bursts,"medium":actual_shards(),"rolling_snapshot":rolling,"rolling_pools":pools,"dust_snapshot":dust}
func save_frame(frame:int,row:Dictionary)->bool:
	var img:=root.get_texture().get_image();var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME);var primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	if img==null or img.is_empty() or img.get_size()!=Vector2i(1280,720) or draws<=0 or primitives<=0:return false
	var path:=output.path_join("frame_%04d.png"%frame)
	if img.save_png(path)!=OK:return false
	row["saved_png"]={"name":path.get_file(),"sha256":FileAccess.get_sha256(path),"size":[img.get_width(),img.get_height()],"actual_draw_calls":draws,"actual_primitives":primitives}
	return true
func setup_camera(start:Vector3,dir:Vector3)->bool:
	var p:Vector3=target.moving_body.global_position;var side:=Vector3.UP.cross(dir).normalized()
	var eye:=p-dir*1.6+side*4.4+Vector3.UP*1.65
	eye.y=maxf(eye.y,g.world.height(eye.x,eye.z)+1.2)
	var look:=p.lerp(start,.32)+dir*.20+Vector3.UP*.30
	var ray:=PhysicsRayQueryParameters3D.create(look,eye,1);ray.exclude=[g.tire.get_rid(),target.moving_body.get_rid()]
	if not g.world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():return false
	inspect=Camera3D.new();root.add_child(inspect);inspect.global_position=eye;inspect.look_at(look)
	inspect.fov=62.;inspect.near=.04;inspect.far=4000.
	if g.world.exposure is CameraAttributesPhysical:
		var optics:=g.world.exposure.duplicate() as CameraAttributesPhysical;optics.frustum_near=.04;optics.frustum_far=4000.;optics.frustum_focal_length=12./tan(deg_to_rad(62.*.5));optics.frustum_focus_distance=eye.distance_to(look);inspect.attributes=optics
	inspect.make_current()
	camera_record={"inspection_fixed_not_game_camera":true,"eye":vec(eye),"target":vec(look),"transform":str(inspect.global_transform),"logical_viewport":vec2_array(inspect.get_viewport().get_visible_rect().size),"fov":inspect.fov,"near":inspect.near,"far":inspect.far,"source_no_terrain_occlusion":true,"source_staged_start":vec(start),"projected_source_target_uv":vec2_array(inspect.unproject_position(p)/inspect.get_viewport().get_visible_rect().size),"projected_source_staged_start_uv":vec2_array(inspect.unproject_position(start)/inspect.get_viewport().get_visible_rect().size),"actual_exposure_iso":g.world.exposure.exposure_sensitivity if is_instance_valid(g.world.exposure) else 0.}
	return root.get_camera_3d()==inspect and inspect.is_position_in_frustum(start) and inspect.is_position_in_frustum(p)
func vec2_array(v:Vector2)->Array:return [v.x,v.y]
func run()->void:
	var trace_path:=""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
		if a.begins_with("--review-revision="):revision=a.trim_prefix("--review-revision=")
		if a.begins_with("--contact-review-arm="):arm=a.trim_prefix("--contact-review-arm=")
		if a.begins_with("--trace="):trace_path=a.trim_prefix("--trace=")
		if a=="--contact-physics-only":physics_only=true
		if a=="--contact-native-capture-only":native_capture_only=true
	if output.is_empty() or revision.length()!=40 or trace_path!=output.path_join("runtime.jsonl") or arm not in ["stock","solid","scope","negative"] or not CareerMovableProp.enabled() or (physics_only!=(DisplayServer.get_name()=="headless")) or (physics_only and native_capture_only):quit(2);return
	if not physics_only and (RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan"):quit(2);return
	if DirAccess.dir_exists_absolute(output) or DirAccess.make_dir_recursive_absolute(output)!=OK:quit(2);return
	streamed_rows=FileAccess.open(output.path_join("rows.jsonl"),FileAccess.WRITE)
	if streamed_rows==null:quit(2);return
	Engine.time_scale=1.;RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("reduce_motion",false,false)
	if not need(check_arm(),"actual requested registry/surface/contact/material adapters"):report(2);return
	print("CURRENT440C ACQUISITION before_instantiate ",JSON.stringify({"engine_ticks_ms":Time.get_ticks_msec(),"physics_frame":Engine.get_physics_frames()}))
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(6)
	print("CURRENT440C ACQUISITION after_initial_ready ",JSON.stringify({"engine_ticks_ms":Time.get_ticks_msec(),"physics_frame":Engine.get_physics_frames(),"game_tick":g.tick,"state":g.state}))
	g.career.read_only=true;var p:Runtime.Progress=g.career.progress
	p.clean_stars=[3,3,3,3,3,3];p.clean_scores=[2000,3000,3500,4000,4500,5000];p.mastery_stars=[3,3,3,3,3,3]
	p.records["mastery:irish_meadows:quarry_loader"]={"clears":1,"best_stars":2};p.records["mastery:irish_meadows:mining_truck"]={"clears":1,"best_stars":3}
	print("CURRENT440C ACQUISITION before_mastery_reload ",JSON.stringify({"engine_ticks_ms":Time.get_ticks_msec(),"physics_frame":Engine.get_physics_frames(),"game_tick":g.tick,"state":g.state}))
	if not g._career_set_stage(0,Runtime.Progress.Mode.MASTERY):report(3);return
	print("CURRENT440C ACQUISITION after_mastery_reload ",JSON.stringify({"engine_ticks_ms":Time.get_ticks_msec(),"physics_frame":Engine.get_physics_frames(),"game_tick":g.tick,"state":g.state}))
	g._select_tire(TIRE_INDEX);await ticks(6)
	print("CURRENT440C ACQUISITION after_heavy_tire_ready ",JSON.stringify({"engine_ticks_ms":Time.get_ticks_msec(),"physics_frame":Engine.get_physics_frames(),"game_tick":g.tick,"state":g.state}))
	if not need(g.career.read_only and g.state=="READY" and g.trace.file!=null and g.tire.mass>=200. and g.career.selected_id==Runtime.Progress.TIRE_IDS[TIRE_INDEX],"actual QA-only mastery setup with genuine heavy tire and ordinary read-only career"):report(3);return
	var chosen:=Route.choose(g)
	if not need(not chosen.is_empty(),"actual named dynamic crate swept collision route"):report(4);return
	target=chosen.target;target_id=target.target_id;var direction:Vector3=chosen.direction;var heading:=deg_to_rad(float(chosen.heading_deg));var start:Vector3=chosen.start
	var site:Vector3=target.moving_body.global_position;var velocity:Vector3=chosen.tangent*SPEED;var spec:Dictionary=g.effective_spec()
	# Slow-motion/director does not enter this source-matched effect diagnostic;
	# actual gameplay physics/score are identical settings in every arm.
	g.aim_slider.value=chosen.heading_deg;g.power_slider.value=11;g.slow_enabled=false;g.camera.manual=DescentCamera.Shot.SKATE;g.launch();await ticks(2)
	if not need(g.state=="RUNNING" and g.stage_score==0 and g.career_hits.hits.is_empty(),"actual initial launch no score or hit"):report(4);return
	g.tire.freeze=true;g.tire.global_position=start;g.tire.rotation=Vector3(0,-heading,0);g.last_position=start;g.last_x=start.x
	var collider:CollisionShape3D
	for child in g.tire.get_children():
		if child is CollisionShape3D:collider=child;break
	if collider==null:report(4);return
	var query:=PhysicsShapeQueryParameters3D.new();query.shape=collider.shape;query.transform=collider.global_transform;query.collision_mask=2;query.exclude=[g.tire.get_rid()]
	if not need(g.world.get_world_3d().direct_space_state.intersect_shape(query,4).is_empty(),"actual one-time staged tire non-overlap"):report(4);return
	if not need(setup_camera(start,direction),"actual fixed inspection camera unobstructed with target and staged tire framed"):report(4);return
	var spin:Vector3=g.tire.global_basis.z*(-CareerLaunchProfile.launch_spin(SPEED,float(spec.radius)))
	initial={"id":target_id,"tire_id":g.career.selected_id,"mass_kg":g.tire.mass,"radius_m":spec.radius,"width_m":spec.width,"target_site":vec(site),"position":vec(start),"velocity":vec(velocity),"spin":vec(spin),"heading_deg":chosen.heading_deg,"cast_safe":chosen.safe,"cast_unsafe":chosen.unsafe,"named_first_swept_contact":true,"camera":camera_record}
	# Actual renderer warms while body remains staged and game time frozen.
	var before_tick:int=g.tick;var before_time:float=g.time;paused=true
	if not physics_only:RenderingServer.render_loop_enabled=true
	for i in 2:
		await process_frame
		if not physics_only:await RenderingServer.frame_post_draw
	if not need(g.tick==before_tick and g.time==before_time and g.tire.global_position==start,"actual staged body/clock unchanged by preflight warmup"):report(4);return
	paused=false;g.tire.freeze=false;g.tire.linear_velocity=velocity;g.tire.angular_velocity=spin;g.pre_contact_speed=SPEED;g.pre_contact_dir=velocity.normalized();g.cinematic_clock_usec=Time.get_ticks_usec()
	for frame in FRAME_COUNT:
		await process_frame
		var rendered:bool=not physics_only and RenderingServer.render_loop_enabled
		if rendered:await RenderingServer.frame_post_draw
		if rendered:native_last_draw=frame
		if expected_frame<0:expected_frame=Engine.get_process_frames()
		if not need(Engine.get_process_frames()==expected_frame+frame and root.get_camera_3d()==inspect and is_equal_approx(Engine.time_scale,1.),"actual frame cadence/fixed inspection camera/no slow motion frame "+str(frame)):break
		if first_hit<0 and g.career_hits.hits.has(target_id):first_hit=frame
		var row:Dictionary={"physical":actual_physical(frame),"camera_transform":str(inspect.global_transform),"actual_tire_center_framed":inspect.is_position_in_frustum(g.tire.global_position),"actual_target_center_framed":inspect.is_position_in_frustum(site),"native_rendered_frame":rendered,"effects":actual_effects() if rendered else {}}
		if rendered:
			var radius:float=spec.radius;var width:float=spec.width
			row["actual_tire_projected_box"]=projected_box(g.tire.global_transform,AABB(Vector3(-radius,-radius,-width*.5),Vector3(radius*2.,radius*2.,width)))
		if rendered and (frame==0 or (first_hit>=0 and frame-first_hit in [0,2,5,9])):
			if not need(save_frame(frame,row),"actual native PNG "+str(frame)):break
		rows.append(row);streamed_rows.store_line(JSON.stringify(row));streamed_rows.flush()
		# Every actual frame from staged start through the final required
		# contact capture is drawn and effect state is sampled continuously.
		# Only the already-reviewed remaining physical solver rows are then
		# observed without drawing. Never claim these as visual samples.
		if rendered and first_hit>=0 and frame==first_hit+9:
			RenderingServer.render_loop_enabled=false
			print("NATIVE DRAW DISABLED only after actual frame ",frame," remaining physical rows ",FRAME_COUNT-frame-1)
			if native_capture_only:
				need(g.state=="RUNNING","actual ordinary physical solver still running at last captured frame")
				break
		if not need(g.state=="RUNNING","actual ordinary physical solver still running"):break
	need(native_last_draw==(-1 if physics_only else first_hit+9),"actual contiguous drawn contact window ends only after final captured frame")
	need(first_hit>=1 and first_hit+9<FRAME_COUNT and rows.size()==(first_hit+10 if native_capture_only else FRAME_COUNT) and g.career_hits.hits.has(target_id),"actual direct target hit and bounded observation complete")
	need(not rows.is_empty() and bool(rows.back().physical.target_broken) and rows.back().physical.fragments.size()>=3,"actual separate released physical panels")
	report(0)
