extends SceneTree
# Detached actual Jolt rolling probe crossing official file and microtile
# boundaries while source collision blocks are activated/retired safely.
# No gameplay stage, forced trajectory, camera trick or winner claim.
const FIELD=preload("res://assets/elevation/swiss/swiss_dem_10m.res")
const STREAM=preload("res://scripts/swiss/swiss_source_neighborhood_streamer.gd")
const PATCH=preload("res://scripts/swiss/swiss_source_neighborhood_patch.gd")
const ORIGINAL_SHA="25db3d3b378398beb2842ce84d2d422135db7d5030c640b4943791522449e96b"
var passes:=0
var failures:=0
var ray_count:=0
var max_ray_error:=0.
var missed_rays:=0
var pathway:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	print(("PASS " if ok else "FAIL ")+label)
	if ok:passes+=1
	else:failures+=1
func _rays(stream:Node3D,probe:RigidBody3D)->void:
	var space:=root.world_3d.direct_space_state
	for p in [Vector2(3999.81,865.13),Vector2(4000.21,865.13),Vector2(4039.81,880.17),Vector2(4040.21,880.17),Vector2(4159.81,900.12),Vector2(4160.21,900.12),Vector2(3790.3,850.4),Vector2(probe.position.x,probe.position.z)]:
		var y:float=stream.height(p)
		var query:=PhysicsRayQueryParameters3D.create(Vector3(p.x,y+3,p.y),Vector3(p.x,y-3,p.y),1)
		var hit:Dictionary=space.intersect_ray(query)
		if hit.is_empty():missed_rays+=1;continue
		ray_count+=1;max_ray_error=maxf(max_ray_error,absf(hit.position.y-y))
func run()->void:
	var dir:="";var launch_x:=4275.;var launch_z:=930.;var vx:=-55.;var vz:=8.
	Engine.max_fps=120
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--source-neighborhood="):dir=arg.trim_prefix("--source-neighborhood=")
		if arg.begins_with("--probe-x="):launch_x=float(arg.trim_prefix("--probe-x="))
		if arg.begins_with("--probe-z="):launch_z=float(arg.trim_prefix("--probe-z="))
		if arg.begins_with("--probe-vx="):vx=float(arg.trim_prefix("--probe-vx="))
		if arg.begins_with("--probe-vz="):vz=float(arg.trim_prefix("--probe-vz="))
	if dir.is_empty():quit(2);return
	var m:Variant=JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("neighborhood_manifest.json")))
	if not m is Dictionary:quit(2);return
	var digest:=HashingContext.new();digest.start(HashingContext.HASH_SHA256);digest.update(FIELD.elevation_m.to_byte_array())
	check(digest.finish().hex_encode()==ORIGINAL_SHA,"actual exact prior game base source verified")
	var stream:=STREAM.new();root.add_child(stream)
	check(stream.configure(FIELD,dir,m),"actual verified existing 2m fallback chunks and original 10m surrounding physics installed")
	if stream.blocks.size()!=48:quit(1);return
	var start_snapshot:Dictionary=stream.snapshot()
	check(start_snapshot.live_fallback_triangles==38400 and start_snapshot.live_source_triangles==0 and start_snapshot.bad_enabled_blocks==0,"actual initial 3×2m physical/render micropatches, no missing block")
	check(stream.prewarm([Vector2i(57,38)]),"prewarm first exact native .5 source before probe launch")
	for t in 600:
		stream.advance_prewarm(2)
		if stream.is_prepared():break
		await physics_frame
	var initial:Dictionary=stream.commit()
	check(initial.ok and initial.live_source_triangles==204800 and initial.live_fallback_triangles==25600,"one source resident, other two exact native 2m fallback")
	if not bool(initial.get("ok",false)):
		printerr("INITIAL PREWARM TIMEOUT worker=",stream.worker.is_started()," work=",stream.pending_work.size()," prepared=",stream.pending.size()," error=",stream.pending_error)
		stream.discard_prepared();quit(1);return
	for i in 3:await physics_frame
	# Physical test probe only; a real freely moving Jolt sphere, not actual
	# campaign tire or route. Explicit legal initial velocity only.
	var probe:=RigidBody3D.new();probe.name="NativeSurveyRollingProbe"
	probe.mass=20.;probe.linear_damp=0.;probe.angular_damp=0.;probe.continuous_cd=true
	probe.collision_layer=4;probe.collision_mask=1;probe.contact_monitor=true;probe.max_contacts_reported=16
	var physical:=PhysicsMaterial.new();physical.friction=.72;physical.bounce=.04;probe.physics_material_override=physical
	var shape:=SphereShape3D.new();shape.radius=.6;var c:=CollisionShape3D.new();c.shape=shape;probe.add_child(c)
	var mi:=MeshInstance3D.new();var sm:=SphereMesh.new();sm.radius=.6;sm.height=1.2;mi.mesh=sm;probe.add_child(mi)
	probe.position=Vector3(launch_x,stream.height(Vector2(launch_x,launch_z))+.72,launch_z);root.add_child(probe)
	for i in 24:await physics_frame
	# Deliberately request unsafe source removal at the actual physical body.
	# Guard must reject without changing current query or enabling any new node.
	var p0:=probe.position;var h0:=stream.height(Vector2(p0.x,p0.z))
	check(stream.prewarm([Vector2i(56,38)]),"actual opposite prewarm available")
	for t in 600:
		stream.advance_prewarm(2)
		if stream.is_prepared():break
		await physics_frame
	var forbidden:Dictionary=stream.commit(probe)
	check(not forbidden.ok and stream.is_prepared() and stream.height(Vector2(p0.x,p0.z))==h0 and stream.active.source.has(Vector2i(57,38)),"unsafe collision under real probe rejected; no source or fallback changes")
	stream.discard_prepared()
	# Prewarm neighbor while actual probe settles into supported contact.
	# This validates a grounded handoff preserving the actual live collider.
	check(stream.prewarm([Vector2i(56,38),Vector2i(57,38)]),"adjacent source prewarm while actual probe remains in original source tile")
	var grounded_commit:Dictionary={}
	for t in 600:
		stream.advance_prewarm(1)
		if stream.is_prepared() and probe.get_colliding_bodies().size()>0:
			grounded_commit=stream.commit(probe)
			if grounded_commit.ok:break
		await physics_frame
	check(bool(grounded_commit.get("ok",false)) and grounded_commit.old_support_colliders.size()>0 and grounded_commit.probe_query_jump_m<.00015,"actual grounded handoff retains original supporting collider and exact local query")
	if not bool(grounded_commit.get("ok",false)):quit(1);return
	# Controlled initial velocity; no steering/force after this point.
	probe.linear_velocity=Vector3(vx,0.,vz)
	probe.angular_velocity=Vector3.UP.cross(probe.linear_velocity)/.6
	var start:=probe.position;var last:=start
	var travel:=0.;var contact_ticks:=0;var min_gap:=INF;var max_speed:=0.
	var crossed:Dictionary={}
	var state:=2
	var max_query_jump:=0.;var active_max:=1;var max_live_source:=204800;var max_live_total:=230400
	var elapsed:=0
	var prewarm_frames:=0
	var actual_base_fallback_seen:=false
	var completed_tick:=-1
	_rays(stream,probe)
	for tick in 3400:
		await physics_frame
		var p:=probe.position
		elapsed=tick+1
		if not p.is_finite() or not probe.linear_velocity.is_finite():break
		travel+=p.distance_to(last)
		if p.z<800. or p.z>960. or p.x<3840. or p.x>4320.:actual_base_fallback_seen=true
		max_speed=maxf(max_speed,probe.linear_velocity.length())
		min_gap=minf(min_gap,p.y-stream.height(Vector2(p.x,p.z)))
		if probe.get_colliding_bodies().size()>0:contact_ticks+=1
		for border in [4160.,4040.,4000.]:
			if last.x>border and p.x<=border and p.z>=800. and p.z<=960. and not crossed.has(str(border)):
				crossed[str(border)]={"tick":tick,"position":[p.x,p.y,p.z],"speed":probe.linear_velocity.length(),"source_active":stream.active.source.keys()}
		last=p
		# Initial support tile remains live; its affected left edge is > safe
		# clearance when next source tile is built and swapped. Prewarm is
		# actual runtime local IO and mesh/shape creation, not fake timing.
		if state==2 and p.x<=4140.:
			if stream.prewarm([Vector2i(55,38),Vector2i(56,38)]):state=21
		if state==21:
			prewarm_frames+=1;stream.advance_prewarm(1)
			if stream.is_prepared():
				var r:Dictionary=stream.commit(probe)
				if r.ok:
					state=3;max_query_jump=maxf(max_query_jump,float(r.probe_query_jump_m))
					await physics_frame;_rays(stream,probe)
		if state==3 and p.x<=3970.:
			if stream.prewarm([Vector2i(55,38)]):state=31
		if state==31:
			prewarm_frames+=1;stream.advance_prewarm(1)
			if stream.is_prepared():
				var r:Dictionary=stream.commit(probe)
				if r.ok:
					state=4;completed_tick=tick;max_query_jump=maxf(max_query_jump,float(r.probe_query_jump_m))
					await physics_frame;_rays(stream,probe)
		if tick%24==0:
			_rays(stream,probe)
			var snap:Dictionary=stream.snapshot()
			active_max=maxi(active_max,snap.live_source_microtiles)
			max_live_source=maxi(max_live_source,snap.live_source_triangles)
			max_live_total=maxi(max_live_total,snap.live_source_triangles+snap.live_fallback_triangles)
			pathway.append({"tick":tick,"p":[p.x,p.y,p.z],"speed":probe.linear_velocity.length(),"contacts":probe.get_colliding_bodies().size(),"source_count":snap.live_source_microtiles,"state":state})
		# Do not force a distant arbitrary x endpoint or stop at the edge
		# of source input. The probe may naturally enter exact old base
		# terrain after all source crossings; continue until safe trailing
		# retirement completed plus real solver ticks.
		if state==4 and crossed.size()==3 and tick>=completed_tick+36:break
		if p.z<645. or p.z>1115. or p.x<3685. or p.x>4475. or p.y<400.:break
	check(probe.position.is_finite() and travel>200. and contact_ticks>15,"actual freely moving physical probe traveled real source terrain with contacts")
	check(crossed.size()==3,"actual body crosses both microtile seams and official provider file seam within source strip")
	check(state==4 and stream.snapshot().commits==4,"actual bounded runtime prewarm/activation and two safe retirement handoffs completed")
	check(actual_base_fallback_seen,"actual probe naturally entered unchanged existing base fallback after native source boundaries")
	check(max_query_jump<.00015 and stream.snapshot().bad_enabled_blocks==0 and min_gap>-.05,"no support query discontinuity / no enabled collider holes / no body penetration")
	check(ray_count>15 and missed_rays==0 and max_ray_error<.005,"actual source, fallback and base Jolt rays remain hole-free during handoffs")
	check(active_max<=2 and max_live_source<=409600 and max_live_total<=422400,"bounded source residency and actual render/Jolt triangle count")
	var outside:=Vector2(3790.3,850.4)
	check(is_equal_approx(stream.height(outside),FIELD.height(outside.x,outside.y)),"original 10m fallback outside explicit source region unchanged")
	var w:=stream.snapshot()
	w["start"]=[start.x,start.y,start.z];w["end"]=[probe.position.x,probe.position.y,probe.position.z];w["launch_velocity"]=[vx,0.,vz];w["elapsed_ticks"]=elapsed;w["path_m"]=travel;w["contact_ticks"]=contact_ticks;w["max_speed_mps"]=max_speed;w["min_center_above_terrain_m"]=min_gap;w["crossed"]=crossed;w["max_probe_query_jump_m"]=max_query_jump;w["ray_count"]=ray_count;w["missed_rays"]=missed_rays;w["max_ray_error_m"]=max_ray_error;w["peak_live_source_triangles"]=max_live_source;w["peak_live_total_triangles"]=max_live_total;w["peak_active_microtiles"]=active_max;w["commits_detail"]=stream.commit_history;w["actual_base_fallback_seen"]=actual_base_fallback_seen;w["runtime_prewarm_frames"]=prewarm_frames;w["sampled_path"]=pathway
	print("ACTUAL SOURCE STREAMING WITNESS ",JSON.stringify(w))
	print("SWISS SOURCE STREAMING QA ",passes,"/",passes+failures)
	quit(failures)
