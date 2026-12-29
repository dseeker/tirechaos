extends SceneTree
## Held actual natural grounded rolling comparison. No teleport, solver,
## score, ground, emitter or gameplay camera mutation after real launch.
const FPS:=30
const FRAMES:=48
const CAPTURE_OFFSETS:=[0,3,7,11]
var g:Node3D
var inspect:Camera3D
var output:=""
var revision:=""
var arm:=""
var physics_only:=false
var native_capture_only:=false
var trigger:=-1
var last_draw:=-1
var consecutive:=0
var rows:Array[Dictionary]=[]
var errors:Array[String]=[]
var stream:FileAccess
var initial:Dictionary={}
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func need(ok:bool,msg:String)->bool:
	if not ok:errors.append(msg);printerr("FAIL "+msg)
	return ok
func vec(v:Vector3)->Array:return LabTrace.vec(v)
func read_contact()->Dictionary:
	var best:Dictionary={}
	for m in g.tire.surface_manifolds:
		if not is_instance_valid(m.collider) or m.collider!=g.world.surface or float(m.impulse)<=0. or not m.point.is_finite():continue
		if best.is_empty() or float(m.impulse)>float(best.impulse):best=m
	if best.is_empty():return {}
	var p:Vector3=best.point;var n:Vector3=g.world.normal_at(p.x,p.z);var velocity:Vector3=best.velocity
	var tangent:=velocity.slide(n)
	return {"kind":g.world.surface_kind(p.x,p.z),"point":vec(p),"normal":vec(n),"velocity":vec(velocity),"tangent":vec(tangent),"speed":tangent.length(),"impulse_ns":float(best.impulse),"slip_mps":float(best.slip),"dt":float(best.dt)}
func physical(frame:int,contact:Dictionary)->Dictionary:
	var ids:Array=g.career_hits.hits.keys();ids.sort()
	return {"frame":frame,"game_tick":g.tick,"solver_tick":g.tire.fitting_contact_tick,"game_time":g.time,"state":g.state,"tire":vec(g.tire.global_position),"linear":vec(g.tire.linear_velocity),"angular":vec(g.tire.angular_velocity),"distance":g.distance,"score":g.stage_score,"hit_ids":ids,"hit_ledger":g.career_hits.hits.duplicate(true),"contact":contact}
func setup_camera(contact:Dictionary)->bool:
	var normal:=Vector3(float(contact.normal[0]),float(contact.normal[1]),float(contact.normal[2]))
	var p0:=g.tire.global_position as Vector3
	var forward:=Vector3(float(contact.tangent[0]),float(contact.tangent[1]),float(contact.tangent[2])).slide(normal).normalized()
	if forward.length_squared()<.2:forward=g.tire.linear_velocity.slide(normal).normalized()
	if forward.length_squared()<.2:return false
	var side:=Vector3.UP.cross(forward).normalized()
	var eye:=p0-forward*1.35+side*1.35+normal*.45
	eye.y=maxf(eye.y,g.world.surface_fx_height(eye.x,eye.z)+.38)
	var target:=p0+forward*.25-normal*.11
	var ray:=PhysicsRayQueryParameters3D.create(eye,target,1);ray.exclude=[g.tire.get_rid()]
	if not g.world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():return false
	if not is_instance_valid(inspect):
		inspect=Camera3D.new();g.world.add_child(inspect)
		inspect.fov=78.;inspect.near=.04;inspect.far=4000.
		if g.world.exposure is CameraAttributesPhysical:
			var optics:=g.world.exposure.duplicate() as CameraAttributesPhysical;optics.frustum_near=.04;optics.frustum_far=4000.;optics.frustum_focal_length=12./tan(deg_to_rad(78.*.5));optics.frustum_focus_distance=eye.distance_to(target);inspect.attributes=optics
	inspect.global_position=eye;inspect.look_at(target);inspect.make_current()
	return root.get_camera_3d()==inspect and inspect.is_position_in_frustum(p0)
func source_ready_lane()->Dictionary:
	# Actual prelaunch UI aim, no pose or solver injection. The previous
	# straight lane physically hit B0-LIGHT-01 during the rolling window.
	# Check the actual target-layer swept tire along the legal side heading.
	var collider:CollisionShape3D
	for child in g.tire.get_children():
		if child is CollisionShape3D:collider=child;break
	if not is_instance_valid(collider):return {}
	var p:Vector3=g.tire.global_position
	var direction:=Vector3(cos(g.aim),0.,sin(g.aim)).slide(g.world.normal_at(p.x,p.z)).normalized()
	var q:=PhysicsShapeQueryParameters3D.new();q.shape=collider.shape;q.transform=collider.global_transform;q.collision_mask=2;q.exclude=[g.tire.get_rid()]
	var space:PhysicsDirectSpaceState3D=g.world.get_world_3d().direct_space_state
	if not space.intersect_shape(q,4).is_empty():return {}
	q.motion=direction*15.
	var cast:PackedFloat32Array=space.cast_motion(q)
	if cast.size()!=2 or cast[0]<.999 or cast[1]<.999:return {}
	return {"legal_aim_degrees":rad_to_deg(g.aim),"direction":vec(direction),"target_layer":2,"actual_target_shape_sweep_m":15.,"cast_safe":cast[0],"cast_unsafe":cast[1]}
func actual_rolling()->Dictionary:
	var out:Dictionary={"stock_dust":g.terrain_fx.rolling_dust_snapshot(),"textured":g.terrain_fx.textured_snapshot(),"pools":[]}
	var sprites:Node3D=g.terrain_fx.surface_sprites
	if is_instance_valid(sprites):
		for node in sprites.pools:
			var mm:MultiMesh=node.multimesh;var mat:=mm.mesh.surface_get_material(0) as ShaderMaterial;var path:=""
			if is_instance_valid(mat):
				var tex:Variant=mat.get_shader_parameter("particle_atlas")
				if tex is Texture2D:path=tex.resource_path
			var examples:Array=[]
			for i in mini(mm.visible_instance_count,3):
				var tr:Transform3D=node.global_transform*mm.get_instance_transform(i)
				if inspect.is_position_behind(tr.origin):continue
				var uv:=inspect.unproject_position(tr.origin)/root.get_visible_rect().size
				examples.append({"position":vec(tr.origin),"projected_uv":[uv.x,uv.y],"framed":inspect.is_position_in_frustum(tr.origin),"scale":[tr.basis.x.length(),tr.basis.y.length(),tr.basis.z.length()]})
			out.pools.append({"role_name":node.name,"actual_mesh":mm.mesh.get_class(),"actual_source_atlas":path,"actual_shader":mat.shader.resource_path if is_instance_valid(mat) else "","visible":mm.visible_instance_count,"allocated":mm.instance_count,"examples":examples})
	return out
func save_frame(frame:int,row:Dictionary)->bool:
	var image:=root.get_texture().get_image();var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME);var primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	if image==null or image.is_empty() or image.get_size()!=Vector2i(1280,720) or draws<=0 or primitives<=0:return false
	var p:=output.path_join("frame_%04d.png"%frame)
	if image.save_png(p)!=OK:return false
	row["saved_png"]={"name":p.get_file(),"size":[1280,720],"sha256":FileAccess.get_sha256(p),"actual_draw_calls":draws,"actual_primitives":primitives};return true
func report(code:int)->void:
	if stream!=null:stream.close()
	var result:Dictionary={"actual_hybrid":SurfaceParticleAtlas.rolling_fine_dust_hybrid_requested(),"revision":revision,"arm":arm,"physics_only":physics_only,"native_capture_prefix_only":native_capture_only,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"gpu":RenderingServer.get_video_adapter_name(),"actual_flags":[SurfaceParticleAtlas.enabled(),ImpactContactAtlas.enabled(),MaterialShardFX.enabled()],"initial":initial,"actual_contact_trigger":trigger,"last_actual_draw":last_draw,"physical_rows":rows,"errors":errors,"verdict":"PASS" if code==0 and errors.is_empty() else "RED"}
	var f:=FileAccess.open(output.path_join("take.json"),FileAccess.WRITE)
	if f!=null:f.store_string(JSON.stringify(result,"\t")+"\n");f.close()
	if is_instance_valid(g):g.trace.close();g.career.cancel()
	RenderingServer.render_loop_enabled=false;Engine.time_scale=1.;quit(code if code!=0 else int(not errors.is_empty()))
func run()->void:
	var trace_path:=""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
		if a.begins_with("--review-revision="):revision=a.trim_prefix("--review-revision=")
		if a.begins_with("--rolling-review-arm="):arm=a.trim_prefix("--rolling-review-arm=")
		if a.begins_with("--trace="):trace_path=a.trim_prefix("--trace=")
		if a=="--rolling-physics-only":physics_only=true
		if a=="--rolling-native-capture-only":native_capture_only=true
	if output.is_empty() or revision.length()!=40 or trace_path!=output.path_join("runtime.jsonl") or arm not in ["stock","solid","hybrid","negative"] or physics_only!=(DisplayServer.get_name()=="headless") or (physics_only and native_capture_only):quit(2);return
	if not physics_only and (RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan"):quit(2);return
	if DirAccess.dir_exists_absolute(output) or DirAccess.make_dir_recursive_absolute(output)!=OK:quit(2);return
	stream=FileAccess.open(output.path_join("rows.jsonl"),FileAccess.WRITE)
	if stream==null:quit(2);return
	var expected:bool=arm!="stock"
	var expected_hybrid:bool=arm=="hybrid"
	RenderingServer.render_loop_enabled=false;Engine.time_scale=1.
	root.get_node("PlayerSettings").set_value("quality",2,false)
	if not need(SurfaceParticleAtlas.enabled()==expected and ImpactContactAtlas.enabled()==expected and MaterialShardFX.enabled()==expected and SurfaceParticleAtlas.rolling_fine_dust_hybrid_requested()==expected_hybrid,"actual independent flag arm"):report(2);return
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(7)
	if not need(g.terrain_fx.rolling_fine_dust_hybrid==expected_hybrid,"actual initialized source hybrid dependency and explicit negative"):report(2);return
	g.career.read_only=true;g.slow_enabled=false;g.camera.manual=DescentCamera.Shot.SKATE;g.power_slider.value=g.power_slider.max_value
	g.aim_slider.value=25.;await ticks(2)
	if not need(g.state=="READY" and g.career.selected_id=="child_bike" and g.stage_score==0 and g.career_hits.hits.is_empty() and g.trace.file!=null,"actual fresh legal child READY no hit/score/teleport"):report(3);return
	var lane:=source_ready_lane()
	if not need(not lane.is_empty() and is_equal_approx(rad_to_deg(g.aim),25.),"actual legal side heading with clear ready target-layer sweep"):report(3);return
	initial={"source_ready_lane":lane,"position":vec(g.tire.global_position),"mass":g.tire.mass,"tire_id":g.career.selected_id,"power":g.power_slider.value,"aim":g.aim,"stage":g.biome,"natural_launch":true}
	g.launch();await ticks(2)
	if not need(g.state=="RUNNING","actual ordinary legal launch"):report(3);return
	var last_contact:Dictionary={}
	for frame in FRAMES:
		await process_frame
		var m:=read_contact()
		if not m.is_empty() and m.kind in ["GRASS","DIRT","MUD"] and float(m.speed)>=5. and float(m.impulse_ns)>0.:
			consecutive+=1;last_contact=m
		else:consecutive=0
		# Predeclared physical condition independent of source FX flags;
		# no selection based on appearance or visibility.
		if trigger<0 and consecutive>=2 and g.career_hits.hits.is_empty():
			trigger=frame
			if not need(trigger+11<FRAMES,"actual grounded contact window within bound"):break
			if not physics_only:RenderingServer.render_loop_enabled=true
		var rendered:bool=not physics_only and trigger>=0 and frame>=trigger and frame<=trigger+11
		var before:Dictionary=physical(frame,m)
		if trigger>=0 and frame<=trigger+11 and not need(g.career_hits.hits.is_empty(),"grounded rolling window no target hit, including headless"):break
		if rendered:
			if not need(setup_camera(last_contact),"actual grounded inspection camera unobstructed / tire framed"):break
			await RenderingServer.frame_post_draw;last_draw=frame
			if not need(physical(frame,read_contact())==before,"same actual solver/pose/contact across required draw"):break
		var row:Dictionary={"physical":before,"rendered":rendered,"rolling":actual_rolling() if rendered else {}, "source_rolling":{"stock":g.terrain_fx.rolling_dust_snapshot(),"textured":g.terrain_fx.textured_snapshot()}}
		if rendered:
			row["camera_transform"]=str(inspect.global_transform)
			row["camera_fov"]=inspect.fov
			if not need(g.career_hits.hits.is_empty(),"grounded rolling inspection not confounded by target hit"):break
			if frame-trigger in CAPTURE_OFFSETS:
				if not need(save_frame(frame,row),"actual native rolling full PNG"):break
		rows.append(row);stream.store_line(JSON.stringify(row));stream.flush()
		if rendered and frame==trigger+11:
			RenderingServer.render_loop_enabled=false
			if native_capture_only:
				need(g.state=="RUNNING" and g.career_hits.hits.is_empty(),"actual legal source route running and target-free at last native capture")
				break
		if not need(g.state=="RUNNING" and g.career_hits.hits.is_empty(),"actual legal source route remains running with no target hits throughout"):break
	need(trigger>=0 and rows.size()==(trigger+12 if native_capture_only else FRAMES) and last_draw==(-1 if physics_only else trigger+11),"actual physical window and complete48 rows")
	report(0)
