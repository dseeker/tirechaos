extends SceneTree
# Compact actual Swiss source tile + one production streaming target. Live
# adapter test only, explicit --feasibility-live-install required; control
# exercises same worker/validation/contact readback without shape mutation.
const Art=preload("res://scripts/swiss/swiss_authentic_barrel.gd")
const Swiss=preload("res://scripts/swiss/swiss_nextgen_stage.gd")
const Live=preload("res://tests/swiss_barrel_live_feasibility_adapter.gd")
var checks:=0
var bad:=0
var adapter:RefCounted
var allow_headroom:=false
var _shot_end_frame:=0
func _initialize()->void:call_deferred("run")
func check(v:bool,s:String)->void:
	checks+=1;bad+=int(not v);print("PASS " if v else "FAIL ",s)
func run()->void:
	var unobserved:bool="--feasibility-unobserved-control" in OS.get_cmdline_user_args()
	var active:bool="--feasibility-live-install" in OS.get_cmdline_user_args() and "--no-feasibility-live-install" not in OS.get_cmdline_user_args() and not unobserved
	var forced_failure:bool=active and "--feasibility-live-force-postcheck-fail" in OS.get_cmdline_user_args()
	var w:=SwissTerrain.new();root.add_child(w)
	for i in SwissTerrain.POND_LOCS.size():
		var p:Vector2=SwissTerrain.POND_LOCS[i]
		w.ponds.append({"center":p,"radius":22.0 if i==3 else 24.0,"depth":.38,"level":SwissTerrain.DEM.height(p.x,p.y)-.30})
	var field:=SwissTargetField.new();field.world=w;field.visual=true;root.add_child(field)
	var spec:Dictionary={}
	for p in [Vector2(70,50),Vector2(-30,-90),Vector2(250,250)]:
		var candidate:={"id":"QA-LIVE-RESIDENT-BARREL","category":"resort_barrel","radius":.65,"mass":14.0,"position":p}
		if not Art.plan(candidate,w).is_empty():spec=candidate;break
	check(not spec.is_empty(),"actual source DEM fixture seat")
	if spec.is_empty():quit(1);return
	var p:Vector2=spec.position;var pos:=Vector3(p.x,w.height(p.x,p.y),p.y);var tile:=w._chunk_key(pos)
	# Activate exactly one genuine production 10m Swiss collision tile,
	# no world.build/coarse landscape/full stage or renderer.
	var coarse:=MeshInstance3D.new();w.add_child(coarse);w.coarse[tile]=coarse
	w._activate(tile)
	field.placements[tile]=[spec];field.source_count=1
	field.sync(pos)
	var body:RigidBody3D=field.live.get(spec.id)
	check(is_instance_valid(body) and w.fine.has(tile) and body.freeze,"production sync creates actual frozen live source body in real resident tile")
	if not is_instance_valid(body):quit(1);return
	var source:=Art.source();var shell:MeshInstance3D=body.get_node("BarrelSourceMesh")
	var original_shape:Shape3D=body.get_node("BarrelSourceHull").shape
	adapter=Live.new();adapter.force_postcheck_failure=forced_failure
	check(adapter.prewarm(source),"actual numeric worker prewarm starts before any launch")
	while not adapter.jobs.prewarm_done:
		adapter.jobs.pump(Engine.get_physics_frames());await create_timer(.004).timeout
	check(not adapter.jobs.cache.is_empty(),"worker numeric cache available before actual source body unpark")
	check(adapter.bind_live(field,body) and adapter.cache_verified,"actual live body source identity, original exact convex collider, and worker prewarm numeric cache readback")
	# Fixture initial placement above its real terrain tile for controlled
	# contact-free initial launches. No later barrel pose/velocity edits.
	body.position+=Vector3.UP*18.0;body.gravity_scale=0.0
	if not unobserved:body.contact_monitor=true;body.max_contacts_reported=32
	for i in 4:field.sync(body.position)
	check(not body.freeze,"production finite unpark checks actual physically resident tile")
	var stage=Swiss.new();stage.targets=field;stage.ledger=CareerHitLedger.new();stage.ledger.reset(4);stage.ledger.begin_launch();stage.state="RUNNING";stage.elapsed=.5
	stage.geographic_foley=preload("res://scripts/geographic_foley.gd").new();root.add_child(stage.geographic_foley)
	# Actual physics observation and numeric queue on main every physics frame.
	physics_frame.connect(_tick)
	for i in 12:await physics_frame
	var first:=await shot(body,stage,Vector3.RIGHT,2.7)
	check(body.dents.size()==1 and stage.physical_hits==1 and stage.stage_score==440 and body.get_node("BarrelSourceHull").shape==original_shape,"first actual solved collision remains exact source hull and one score")
	check(adapter.actual_contact_observations>0 and adapter.resident_observations>0 if not unobserved else adapter.contact_free_ticks==0 and adapter.actual_contact_observations==0,"actual body manifold observation sees first collision; absent monitoring never claims free contact")
	print("LIVE_BARREL_FIRST ",JSON.stringify(first))
	if unobserved:
		check(not body.contact_monitor and body.max_contacts_reported==0 and adapter.physical_revision==0,"original uninstrumented source body first-impact control; no reporting or install")
		physics_frame.disconnect(_tick);adapter.shutdown(Engine.get_physics_frames());stage.free()
		print("SWISS LIVE BARREL FEASIBILITY QA ",checks," assertions, ",bad," failures");quit(1 if bad>0 else 0);return
	# Fixed frame for control and active subsequent second shot. Permit never
	# before first solved record. No full frame/GPU headroom claim; local
	# compact measured phase allowance only.
	allow_headroom=active;adapter.allow_install=active
	var second_frame:=_shot_end_frame+90
	while Engine.get_physics_frames()<second_frame:await physics_frame
	var expected_install:bool=adapter.physical_revision>0
	if forced_failure:check(not expected_install and adapter.transactions.size()==1 and bool(adapter.transactions[0].rolled_back) and adapter.jobs.policy.held and body.get_node("BarrelSourceHull").shape==original_shape,"deliberate test postcheck failure exercised actual same-frame original shape rollback and visual-only hold")
	elif active:check(expected_install and adapter.following.size()==1 and bool(adapter.following[0].valid),"actual queued safe deferred transaction and following solver verification completed")
	else:check(not expected_install and body.get_node("BarrelSourceHull").shape==original_shape,"visual-only control never installs geometry")
	check(not adapter.validations.is_empty() and adapter.validations[0].passed,"actual worker result incrementally checked against source hull and visible support")
	print("LIVE_BARREL_ADAPTER ",JSON.stringify({"active":active,"forced_failure":forced_failure,"cache_sha":adapter.expected_cache_sha,"physical_revision":adapter.physical_revision,"visual_revision":adapter.visual_revision,"validation":adapter.validations,"transactions":adapter.transactions,"following":adapter.following,"held":adapter.held_reason,"max_validation_slice_usec":adapter.validation_max_slice_usec,"contacts":adapter.actual_contact_observations,"free":adapter.no_contact_observations,"resident":adapter.resident_observations,"policy":adapter.jobs.policy.snapshot(),"before_second_position":str(body.position),"before_second_velocity":str(body.linear_velocity),"before_second_spin":str(body.angular_velocity),"before_second_basis":str(body.basis),"before_second_frame":Engine.get_physics_frames()}))
	# Disable any later shape install during the deliberate second impact
	# and floor stress; this one-barrel feasibility never performs bulk or
	# concurrent mutation. Actual second visual event still queues numeric work.
	allow_headroom=false;adapter.allow_install=false
	var d:Dictionary=body.dents[0];var dir:=Vector3(-cos(float(d.angle)),0,-sin(float(d.angle)))
	var scale_ray:float=body.get_meta("barrel_source_scale")
	var support_ray:=live_ray(body,float(d.angle),float(d.y)*scale_ray)
	var opposite_ray:=live_ray(body,float(d.angle)+PI,float(d.y)*scale_ray)
	var rim_ray:=live_ray(body,float(d.angle),.43*scale_ray)
	check(support_ray>0. and opposite_ray>0. and rim_ray>0.,"actual live Jolt rays hit local dent/opposite/rim of current body")
	print("LIVE_BARREL_RAYS ",JSON.stringify({"active":active,"dent_radius_m":support_ray,"opposite_radius_m":opposite_ray,"rim_radius_m":rim_ray,"shape_count":body.get_shape_owners().size()}))
	var second:=await shot(body,stage,dir,1.05)
	check(not second.strongest.is_empty() and stage.physical_hits==1 and stage.stage_score==440 and body.contacts.size()>=2,"actual second hit on same source body, no duplicate score")
	var latest:Dictionary=body.contacts.back();var hit:Vector3=latest.local;var scale:float=body.get_meta("barrel_source_scale")
	var angle_delta:=absf(wrapf(atan2(hit.z,hit.x)-float(d.angle),-PI,PI))
	print("LIVE_BARREL_SECOND ",JSON.stringify({"active":active,"record":second,"radial_m":Vector2(hit.x,hit.z).length()*scale,"angle_delta":angle_delta,"score":stage.stage_score,"shape_count":body.get_shape_owners().size()}))
	check(angle_delta<.6 and absf(hit.y-float(d.y))<.25,"actual second solver contact near original dent region")
	# Compact actual support floor (resident DEM tile still below); change
	# only fixture gravity, no barrel velocity/pose writes after launch.
	var floor:=StaticBody3D.new();floor.collision_layer=4;floor.collision_mask=2
	var floor_y:=body.position.y-2.0;floor.position=Vector3(body.position.x,floor_y-.5,body.position.z)
	var c:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(80,1,80);c.shape=box;floor.add_child(c);root.add_child(floor)
	body.gravity_scale=1.0
	var ground:=0;var min_support:=INF;var support:=PackedVector3Array()
	for child in body.get_children():
		if child is CollisionShape3D and child.shape is ConvexPolygonShape3D:support.append_array(child.shape.points)
	for i in 300:
		await physics_frame
		if body.get_colliding_bodies().has(floor):ground+=1
		for q in support:min_support=minf(min_support,(body.global_transform*q).y-floor_y)
	check(body.position.is_finite() and body.linear_velocity.is_finite() and ground>=15 and min_support>=-.035,"actual finite body lands with sustained physical support")
	print("LIVE_BARREL_FLOOR ",JSON.stringify({"actual_contact_observations":adapter.actual_contact_observations,"active":active,"ground_ticks":ground,"min_support_m":min_support,"speed":body.linear_velocity.length(),"spin":body.angular_velocity.length(),"physical_revision":adapter.physical_revision}))
	check(adapter.actual_contact_observations>8 and ground>=15,"actual all-manifold tracker observes terrain/floor contacts, not just tire-ledger hit")
	var frame:=Engine.get_physics_frames()
	if forced_failure:
		check(not adapter.jobs.request(adapter.jobs.policy.stage_epoch,spec.id,body.get_instance_id(),adapter.visual_revision,adapter.physical_revision,adapter.snapshot_visible,body.dents,scale,frame) and adapter.jobs.policy.held and adapter.rollback_handles.is_empty(),"confirmed actual rollback keeps stage held; later visual dents cannot queue physical work")
		physics_frame.disconnect(_tick);adapter.shutdown(frame);stage.free()
		print("SWISS LIVE BARREL FEASIBILITY QA ",checks," assertions, ",bad," failures");quit(1 if bad>0 else 0);return
	# Existing actual latest visual revision requeued solely to verify an
	# actual residency loss while numeric worker is in flight. No new dent,
	# no fixture velocity/position change, no install permission.
	var requested:bool=adapter.jobs.request(adapter.jobs.policy.stage_epoch,spec.id,body.get_instance_id(),adapter.visual_revision,adapter.physical_revision,adapter.snapshot_visible,body.dents,scale,frame)
	adapter.jobs.pump(frame)
	check(requested and adapter.jobs.worker.busy() and not adapter.jobs.policy.worker.is_empty(),"actual existing visual revision submitted to real worker before residency loss")
	var old_snapshot:int=adapter.jobs.policy.worker.get("snapshot",0)
	var physical_before:int=adapter.physical_revision
	field.live.erase(spec.id)
	var actual_tile:Node=w.fine[tile];w._disable_tree(actual_tile);w.fine.erase(tile);actual_tile.queue_free()
	adapter.tick(frame,0)
	check(adapter.residency_lost and adapter.residency_cancelled_worker and not adapter.allow_install and (adapter.jobs.policy.worker.get("cancelled",false) and adapter.jobs.snapshots.has(old_snapshot) or adapter.jobs.policy.worker.is_empty() and not adapter.jobs.snapshots.has(old_snapshot)),"actual production membership and physical tile removed; in-flight job canceled and input retained until join")
	var deadline:=Time.get_ticks_msec()+2000
	while not adapter.jobs.policy.worker.is_empty() and Time.get_ticks_msec()<deadline:await physics_frame
	check(adapter.jobs.policy.worker.is_empty() and adapter.jobs.snapshots.is_empty() and adapter.jobs.results.is_empty() and adapter.physical_revision==physical_before,"actual stale nonresident output discarded; no unapproved shape revision")
	physics_frame.disconnect(_tick);adapter.shutdown(Engine.get_physics_frames())
	check(not adapter.jobs.worker.busy() and adapter.jobs.snapshots.is_empty() and adapter.jobs.results.is_empty() and adapter.rollback_handles.is_empty(),"actual worker joined and verified prior handle released")
	stage.free()
	print("SWISS LIVE BARREL FEASIBILITY QA ",checks," assertions, ",bad," failures")
	quit(1 if bad>0 else 0)

func _tick()->void:
	# Measured compact local phase allowance only, not complete native frame
	# timing. Adapter subtracts its real local work before requesting permit.
	adapter.tick(Engine.get_physics_frames(),8333 if allow_headroom else 0)

func live_ray(body:RigidBody3D,angle:float,y:float)->float:
	var rad:=Vector3(cos(angle),0,sin(angle));var center:=Vector3.UP*y
	var pose:=body.global_transform
	var query:=PhysicsRayQueryParameters3D.create(pose*(center+rad*2.0),pose*center,2)
	var hit:=body.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit.collider!=body:return -1.
	var local:=pose.affine_inverse()*Vector3(hit.position)
	return (local-center).dot(rad)
func shot(body:RigidBody3D,stage:Node,local_dir:Vector3,start_distance:float)->Dictionary:
	var direction:Vector3=(body.basis*local_dir).normalized()
	var up:Vector3=body.basis.y
	var tire:=TireDeformableBody.new();var spec:=CareerTireArt.lookup("mini_car")
	tire.mass=float(spec.mass);tire.deformation.configure(spec,0);tire.contact_monitor=true;tire.max_contacts_reported=16;tire.gravity_scale=0.;tire.collision_layer=1;tire.collision_mask=2;tire.continuous_cd=true
	var shape:=CollisionShape3D.new();var cylinder:=CylinderShape3D.new();cylinder.radius=float(spec.radius);cylinder.height=float(spec.width);shape.shape=cylinder;shape.rotation.x=PI/2;tire.add_child(shape)
	var actual:Array[Dictionary]=[]
	tire.everest_target_contact_sink=func(hit_body,point,incoming,impulse):
		stage._solver_target_contact(hit_body,point,incoming,impulse)
		actual.append({"point":str(point),"incoming":str(incoming),"impulse":impulse})
	root.add_child(tire);stage.tire=tire
	tire.global_transform=Transform3D(Basis(direction,up,direction.cross(up)),body.position-direction*start_distance)
	tire.linear_velocity=direction*10.0+body.linear_velocity
	var launch_position:=tire.position;var launch_velocity:=tire.linear_velocity
	var peak:=0.
	for i in 65:
		await physics_frame;stage._apply_target_hits();peak=maxf(peak,body.linear_velocity.length())
	var strongest:Dictionary={}
	for hit in actual:
		if strongest.is_empty() or float(hit.impulse)>float(strongest.impulse):strongest=hit
	var result:={"initial_tire_position":str(launch_position),"initial_tire_velocity":str(launch_velocity),"strongest":strongest,"manifolds":actual.size(),"peak":peak,"tire_position":str(tire.position),"tire_velocity":str(tire.linear_velocity),"barrel_position":str(body.position),"barrel_velocity":str(body.linear_velocity),"barrel_spin":str(body.angular_velocity)}
	_shot_end_frame=Engine.get_physics_frames()
	tire.everest_target_contact_sink=Callable();tire.queue_free();await process_frame
	return result
