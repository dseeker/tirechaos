extends RefCounted
## Compact test-only main-thread transaction adapter. No production import.
## Numeric worker never sees Nodes/shape resources. One actual resident
## barrel; all gates fail closed to previous conservative physical collider.
const Art=preload("res://scripts/swiss/swiss_authentic_barrel.gd")
const NumericAdapter=preload("res://tests/swiss_barrel_numeric_worker_adapter.gd")
const Numeric=preload("res://tests/swiss_barrel_numeric_proxy.gd")
const Policy=preload("res://tests/swiss_barrel_physical_queue_policy.gd")
const VALIDATION_BUDGET_USEC:=1000
var jobs=NumericAdapter.new()
var field:SwissTargetField
var body:RigidBody3D
var source:Dictionary={}
var original_shape:Shape3D
var original_tensor:=Basis.IDENTITY
var original_mass:=0.0
var original_com:=Vector3.ZERO
var current_shapes:Array[Shape3D]=[]
var original_ready:=false
var visual_revision:=0
var physical_revision:=0
var source_id:=""
var instance_token:=0
var snapshot_visible:=PackedVector3Array()
var source_normals:=PackedVector3Array()
var source_supports:=PackedFloat32Array()
var source_axis_valid:=false
var expected_cache_sha:=""
var cache_verified:=false
var contact_free_ticks:=0
var last_contact_frame:=-999
var observed_frame:=-999
var allow_install:=false
var transaction_scheduled:=false
var validation:Dictionary={}
var validated_jobs:Dictionary={}
var rollback_handles:Dictionary={}
var next_rollback:=1
var validations:Array[Dictionary]=[]
var transactions:Array[Dictionary]=[]
var following:Array[Dictionary]=[]
var no_contact_observations:=0
var actual_contact_observations:=0
var resident_observations:=0
var validation_max_slice_usec:=0
var held_reason:=""
var residency_lost:=false
var residency_cancelled_worker:=false
var recovery_scheduled:=false
# Explicit QA fault injection only; never used by product/runtime.
var force_postcheck_failure:=false
var _dent_signal:Callable

func prewarm(src:Dictionary)->bool:
	source=src
	var lo:=INF;var hi:=-INF
	for q:Vector3 in src.hull:lo=minf(lo,q.y);hi=maxf(hi,q.y)
	source_axis_valid=true
	for f in Numeric.source_faces(src):
		var n:Vector3=(f[1]-f[0]).cross(f[2]-f[0]).normalized()
		var support:=n.dot(f[0]);source_normals.append(n);source_supports.append(support)
		# Convexity proof: entire axis segment spanning original visible
		# source y lies inside the exact hull. Radial inward vertex motion
		# along segments to this axis therefore remains in original hull.
		source_axis_valid=source_axis_valid and maxf(n.y*lo,n.y*hi)-support<=.000002
	var data:={"hull":src.hull,"indices":src.faces,"visible":src.mesh.get_faces()}
	var visible:PackedVector3Array=data.visible
	for i in visible.size():visible[i]-=Vector3(src.center)
	data.visible=visible
	var expected:=Numeric.prepare(data.hull,data.indices,data.visible)
	if expected.is_empty():return false
	expected_cache_sha=NumericAdapter.digest(expected)
	return jobs.start(data)

func bind_live(f:SwissTargetField,b:RigidBody3D)->bool:
	if not is_instance_valid(b) or not b.get_meta("authentic_swiss_barrel",false) or not b.has_signal("dent_changed") or not jobs.prewarm_done or jobs.cache.is_empty():return false
	cache_verified=NumericAdapter.digest(jobs.cache)==expected_cache_sha
	if not cache_verified:return false
	field=f;body=b;source_id=str(b.get_meta("target_id",""));instance_token=b.get_instance_id()
	var collider:CollisionShape3D=b.get_node_or_null("BarrelSourceHull")
	if collider==null or not collider.shape is ConvexPolygonShape3D:return false
	var factor:float=b.get_meta("barrel_source_scale",0.0)
	if factor<=0.0 or collider.shape.points.size()!=source.hull.size():return false
	for i in source.hull.size():
		if (Vector3(collider.shape.points[i])/factor).distance_to(Vector3(source.hull[i]))>.000002:return false
	original_shape=collider.shape;original_mass=b.mass;original_com=b.center_of_mass;current_shapes=[original_shape]
	_dent_signal=_dent_changed;b.connect("dent_changed",_dent_signal)
	return true

func _resident()->bool:
	if not is_instance_valid(field) or not is_instance_valid(body) or not body.is_inside_tree() or field.live.get(source_id)!=body:return false
	if body.get_instance_id()!=instance_token or field.world.outside_map(body.position):return false
	var tile:Node=field.world.fine.get(field.world._chunk_key(body.position))
	if not is_instance_valid(tile) or not tile.is_inside_tree():return false
	for c in tile.get_children():
		if c is StaticBody3D and c.is_in_group(SwissTerrain.COLLISION_GROUP) and c.collision_layer!=0:
			for shape in c.get_children():
				if shape is CollisionShape3D and not shape.disabled and shape.shape!=null:return true
	return false

func _dent_changed(patches:Array)->void:
	if not _resident() or not cache_verified or not jobs.prewarm_done or jobs.cache.is_empty():return
	visual_revision+=1
	var shell:MeshInstance3D=body.get_node_or_null("BarrelSourceMesh")
	if shell==null or shell.mesh==null:return
	snapshot_visible=shell.mesh.get_faces()
	for i in snapshot_visible.size():snapshot_visible[i]-=Vector3(source.center)
	jobs.request(jobs.policy.stage_epoch,source_id,instance_token,visual_revision,physical_revision,snapshot_visible,patches,float(body.get_meta("barrel_source_scale")),Engine.get_physics_frames())
	validation.clear();validated_jobs.clear()

func _live_state()->PhysicsDirectBodyState3D:
	if not is_instance_valid(body) or not body.is_inside_tree():return null
	return PhysicsServer3D.body_get_direct_state(body.get_rid())

func inertia_local(state:PhysicsDirectBodyState3D)->Basis:
	var b:=state.transform.basis.orthonormalized()
	return (b.inverse()*state.inverse_inertia_tensor*b).inverse()
func tensor_norm(b:Basis)->float:return sqrt(b.x.length_squared()+b.y.length_squared()+b.z.length_squared())
func errors(before:Basis,after:Basis,w:Vector3)->Dictionary:
	var lb:=before*w;var la:=after*w
	var eb:=.5*w.dot(lb);var ea:=.5*w.dot(la)
	return {"tensor":tensor_norm(Basis(after.x-before.x,after.y-before.y,after.z-before.z))/maxf(tensor_norm(before),.000001),"momentum":(la-lb).length()/maxf(lb.length(),.000001),"energy":absf(ea-eb)/maxf(absf(eb),.000001)}
func _diagonal()->Vector3:return Vector3(original_tensor.x.x,original_tensor.y.y,original_tensor.z.z)
func _finite(state:PhysicsDirectBodyState3D)->bool:
	return state!=null and state.transform.is_finite() and state.linear_velocity.is_finite() and state.angular_velocity.is_finite() and state.inverse_inertia_tensor.is_finite()
func _actual_contact_free(state:PhysicsDirectBodyState3D)->bool:
	return state!=null and body.contact_monitor and body.max_contacts_reported>0 and state.get_contact_count()==0 and body.get_colliding_bodies().is_empty()
func observe(frame:int)->void:
	if frame==observed_frame:return
	var previous:=observed_frame;observed_frame=frame
	var state:=_live_state()
	var resident:=_resident()
	if resident:resident_observations+=1
	if not resident or not _finite(state) or body.freeze or body.sleeping:
		contact_free_ticks=0;last_contact_frame=frame;return
	if not original_ready:
		original_tensor=inertia_local(state);original_ready=original_tensor.is_finite()
	if not body.contact_monitor or body.max_contacts_reported<=0:
		contact_free_ticks=0;last_contact_frame=frame;return
	if _actual_contact_free(state):
		contact_free_ticks=contact_free_ticks+1 if previous==frame-1 else 1
		no_contact_observations+=1
	else:
		contact_free_ticks=0;last_contact_frame=frame;actual_contact_observations+=1

func _begin_validation(j:Dictionary)->bool:
	var result:Dictionary=jobs.results.get(j.result,{})
	if result.is_empty() or j.revision!=visual_revision or j.physical_revision!=physical_revision or not _resident():return false
	var scale:float=body.get_meta("barrel_source_scale")
	var pts:=PackedVector3Array();var checks:Array[Dictionary]=[]
	# Verify every physical point against all original outward planes.
	# Actual visible points use exact convex radial-segment proof: same
	# source y, radial inward and collinear to an axis known inside hull.
	# Recompute every clipped visible support witness independently.
	if not source_axis_valid or snapshot_visible.size()!=jobs.cache.visible.size():return false
	var previous_top:=-INF
	if result.bands.size()!=8:return false
	for i in result.bands.size():
		var b:Dictionary=result.bands[i]
		var count:int=b.points.size()
		if count<4 or count>512 or (is_finite(previous_top) and previous_top-float(b.bottom)<.002):return false
		previous_top=b.top
		for q:Vector3 in b.points:
			if not q.is_finite() or q.y<float(b.bottom)-.000003 or q.y>float(b.top)+.000003:return false
			pts.append(q/scale)
		for clip in b.clips:
			checks.append({"band":i,"clip":clip})
	if checks.is_empty():return false
	validation={"id":j.id,"revision":j.revision,"result":j.result,"points":pts,"index":0,"plane_index":0,"visual_index":0,"visual_valid":true,"visible_direct":{},"direct_count":0,"checks":checks,"check_index":0,"max_outside":0.0,"max_support_error":0.0,"min_backing":INF,"scale":scale,"ticks":0}
	return true

func _step_validation(j:Dictionary,budget:int)->void:
	if validated_jobs.has(j.id):return
	var started:=Time.get_ticks_usec()
	if validation.is_empty() or int(validation.id)!=int(j.id):
		if not _begin_validation(j):validated_jobs[j.id]=false;return
	validation.ticks+=1
	var pts:PackedVector3Array=validation.points
	var stop:=mini(budget,VALIDATION_BUDGET_USEC)
	var original_visible:PackedVector3Array=jobs.cache.visible
	while int(validation.visual_index)<snapshot_visible.size():
		var i:=int(validation.visual_index)
		var a:=original_visible[i];var b:=snapshot_visible[i]
		var ar:=Vector2(a.x,a.z);var br:=Vector2(b.x,b.z)
		var radial_ok:bool=b.is_finite() and absf(a.y-b.y)<=.000001 and absf(ar.cross(br))<=.000001 and ar.dot(br)>=-.000001 and br.length()<=ar.length()+.000001
		if not radial_ok:
			# Imported face order/quantization can differ even with preserved
			# indices. Never infer containment from a failed correspondence;
			# directly check that unique actual deformed point against every
			# exact original source face plane instead.
			if not b.is_finite():validation.visual_valid=false
			elif not validation.visible_direct.has(b):
				validation.visible_direct[b]=true;validation.direct_count+=1
				pts.append(b);validation.points=pts
		validation.visual_index+=1
		if i%32==0 and Time.get_ticks_usec()-started>=stop:break
	while int(validation.visual_index)>=snapshot_visible.size() and int(validation.index)<pts.size() and Time.get_ticks_usec()-started<stop:
		var q:=pts[int(validation.index)]
		var plane:=int(validation.plane_index)
		var end:=mini(plane+32,source_normals.size())
		for i in range(plane,end):
			var distance:=source_normals[i].dot(q)-source_supports[i]
			validation.max_outside=maxf(float(validation.max_outside),distance*float(validation.scale))
		validation.plane_index=end
		if end>=source_normals.size():validation.index+=1;validation.plane_index=0
	while int(validation.visual_index)>=snapshot_visible.size() and int(validation.index)>=pts.size() and int(validation.check_index)<validation.checks.size() and Time.get_ticks_usec()-started<stop:
		var record:Dictionary=validation.checks[int(validation.check_index)]
		var c:Dictionary=record.clip;var b:Dictionary=jobs.cache.slabs[record.band]
		var n:Vector3=c.normal;var support:=-INF
		for i:int in b.direct:support=maxf(support,snapshot_visible[i].dot(n))
		for i in b.fractions.size():
			var q:=snapshot_visible[b.edges[i*2]].lerp(snapshot_visible[b.edges[i*2+1]],b.fractions[i])
			support=maxf(support,q.dot(n))
		validation.max_support_error=maxf(validation.max_support_error,absf(support-float(c.visual_support))*float(validation.scale))
		validation.min_backing=minf(validation.min_backing,(float(c.support)-support)*float(validation.scale))
		validation.check_index+=1
	validation_max_slice_usec=maxi(validation_max_slice_usec,Time.get_ticks_usec()-started)
	if int(validation.visual_index)>=snapshot_visible.size() and int(validation.index)>=pts.size() and int(validation.check_index)>=validation.checks.size():
		var pass_ok:bool=bool(validation.visual_valid) and float(validation.max_outside)<=.000003 and float(validation.max_support_error)<=.000003 and float(validation.min_backing)>=-.000001
		validated_jobs[j.id]=pass_ok
		validations.append({"job":j.id,"revision":j.revision,"passed":pass_ok,"ticks":validation.ticks,"points":pts.size(),"visible_containment_valid":validation.visual_valid,"visible_direct_fallback_points":validation.direct_count,"visible_points":snapshot_visible.size(),"outside":validation.max_outside,"support_error":validation.max_support_error,"backing":validation.min_backing})
		validation.clear()

func _shape_matches()->bool:
	if not cache_verified or not is_instance_valid(body) or not body.get_meta("authentic_swiss_barrel",false) or body.get("mesh_source")!=source.mesh:return false
	var shapes:Array[Shape3D]=[]
	for child in body.get_children():
		if child is CollisionShape3D and not child.disabled:shapes.append(child.shape)
	return shapes==current_shapes and body.mass==original_mass and body.center_of_mass==original_com

func _observation(j:Dictionary,frame:int)->Dictionary:
	var state:=_live_state();var finite:=_finite(state);var resident:=_resident()
	var actual_free:=finite and resident and not body.freeze and not body.sleeping and _actual_contact_free(state)
	var preflight:Dictionary={}
	if original_ready and finite:
		preflight=errors(original_tensor,Basis.from_scale(_diagonal()),state.transform.basis.inverse()*state.angular_velocity)
	return {"epoch":jobs.policy.stage_epoch,"target":source_id,"instance":instance_token,"visual_revision":visual_revision,"physical_revision":physical_revision,"resident":resident,"source_matches":_shape_matches(),"result_token":j.result,"frozen":not is_instance_valid(body) or body.freeze,"sleeping":not is_instance_valid(body) or body.sleeping,"finite_pose":finite,"contact_observed":actual_free,"contact_free_ticks":contact_free_ticks if actual_free else 0,"last_contact_frame":last_contact_frame if actual_free else frame,"geometry_validated":bool(validated_jobs.get(j.id,false)),"inertia_preflight":preflight}

func tick(frame:int,headroom_usec:int)->void:
	var started:=Time.get_ticks_usec()
	observe(frame)
	if not _resident():
		if not residency_lost and instance_token>0:
			residency_lost=true;allow_install=false;validation.clear();validated_jobs.clear()
			residency_cancelled_worker=not jobs.policy.worker.is_empty()
			if not jobs.reset_stage(jobs.policy.stage_epoch+1):held_reason="residency lost during unresolved transaction"
		# Cancel before draining a potentially already-finished worker result.
		jobs.pump(frame)
		return
	jobs.pump(frame)
	if not jobs.policy.held and not jobs.policy.verifying.is_empty():_verify_next(frame)
	if jobs.policy.held:
		# Following failure may already have crossed a solver boundary.
		# Retain old resources and only attempt safe deferred restore if
		# still live and actually separated. Never claim past step undone.
		if not rollback_handles.is_empty() and not recovery_scheduled and contact_free_ticks>=Policy.MIN_CONTACT_FREE_TICKS:
			recovery_scheduled=true;_recover.call_deferred(frame)
		return
	if not jobs.policy.ready.is_empty():
		var j:Dictionary=jobs.policy.ready[0]
		_step_validation(j,VALIDATION_BUDGET_USEC)
	elif jobs.policy.installing.is_empty() and jobs.policy.verifying.is_empty():validation.clear();validated_jobs.clear()
	if not allow_install or transaction_scheduled or jobs.policy.ready.is_empty():return
	var j:Dictionary=jobs.policy.ready[0]
	if not validated_jobs.has(j.id):return
	var key:=str(j.epoch)+":"+str(j.target)+":"+str(j.instance)
	var remaining:=headroom_usec-(Time.get_ticks_usec()-started)
	var permit:Dictionary=jobs.policy.take_install(frame,remaining,{key:_observation(j,frame)})
	if permit.is_empty():return
	transaction_scheduled=true;_install.call_deferred(permit)

func _install(j:Dictionary)->void:
	transaction_scheduled=false
	var frame:=Engine.get_physics_frames()
	var obs:=_observation(j,frame)
	if not jobs.results.has(j.result):obs.geometry_validated=false
	if not jobs.policy.revalidate_before_mutation(j.id,frame,obs):
		held_reason="pre-mutation gate missed";return
	var started:=Time.get_ticks_usec()
	var result:Dictionary=jobs.results.get(j.result,{})
	var state:=_live_state();var pose:=body.global_transform;var v:=body.linear_velocity;var spin:=body.angular_velocity;var kg:=body.mass;var com:=body.center_of_mass
	var previous_param:=body.inertia
	var old:Array[CollisionShape3D]=[]
	for c in body.get_children():
		if c is CollisionShape3D:old.append(c)
	var new:Array[CollisionShape3D]=[]
	for band in result.bands:
		var c:=CollisionShape3D.new();var shape:=ConvexPolygonShape3D.new();shape.points=band.points;shape.margin=Numeric.MARGIN;c.shape=shape;c.set_meta("geographic_contact_material","metal");new.append(c)
	body.inertia=_diagonal()
	for c in new:body.add_child(c)
	for c in old:body.remove_child(c)
	var actual:=_live_state()
	var e:Dictionary=errors(original_tensor,inertia_local(actual),actual.transform.basis.inverse()*actual.angular_velocity) if _finite(actual) else {}
	var shape_exact:=body.get_shape_owners().size()==new.size()
	for i in new.size():shape_exact=shape_exact and new[i].shape.points==result.bands[i].points and new[i].get_meta("geographic_contact_material")=="metal"
	var post:={"pose_unchanged":body.global_transform==pose,"velocities_unchanged":body.linear_velocity==v and body.angular_velocity==spin,"mass_unchanged":body.mass==kg,"com_unchanged":body.center_of_mass==com,"support_valid":validated_jobs.get(j.id,false) and shape_exact,"errors":e}
	if force_postcheck_failure:post.support_valid=false
	var rollback_token:=next_rollback;next_rollback+=1
	var handle:={"old":old,"new":new,"prior":previous_param,"prior_revision":physical_revision}
	var accepted:bool=post.pose_unchanged and post.velocities_unchanged and post.mass_unchanged and post.com_unchanged and post.support_valid and float(e.get("tensor",INF))<Policy.CONSERVATION_BOUND and float(e.get("momentum",INF))<Policy.CONSERVATION_BOUND and float(e.get("energy",INF))<Policy.CONSERVATION_BOUND
	var rolled:=false
	if not accepted:
		rolled=_restore(handle) and body.global_transform==pose and body.linear_velocity==v and body.angular_velocity==spin and body.mass==kg and body.center_of_mass==com
		if not rolled:rollback_handles[rollback_token]=handle
	else:rollback_handles[rollback_token]=handle
	var elapsed:=Time.get_ticks_usec()-started
	var policy_ok:bool=jobs.policy.complete_install(j.id,Engine.get_physics_frames(),elapsed,post,rolled,rollback_token if accepted or not rolled else 0)
	if policy_ok:
		physical_revision=j.revision;current_shapes.clear()
		for c in new:current_shapes.append(c.shape)
	else:held_reason=jobs.policy.held_reason
	transactions.append({"frame":frame,"accepted":policy_ok,"errors":e,"elapsed_usec":elapsed,"pose_equal":post.pose_unchanged,"velocities_equal":post.velocities_unchanged,"mass_equal":post.mass_unchanged,"com_equal":post.com_unchanged,"contact_free_ticks":contact_free_ticks,"shape_count":body.get_shape_owners().size(),"resident":_resident(),"rolled_back":rolled,"forced_test_failure":force_postcheck_failure})

func _restore(handle:Dictionary)->bool:
	if not _resident() or not _finite(_live_state()) or body.freeze:return false
	var pose:=body.global_transform;var v:=body.linear_velocity;var spin:=body.angular_velocity;var kg:=body.mass;var com:=body.center_of_mass
	for c:CollisionShape3D in handle.new:
		if c.get_parent()==body:body.remove_child(c)
	for c:CollisionShape3D in handle.old:
		if c.get_parent()==null:body.add_child(c)
	body.inertia=handle.prior
	var state:=_live_state()
	var e:Dictionary=errors(original_tensor,inertia_local(state),state.transform.basis.inverse()*state.angular_velocity) if _finite(state) else {}
	var good:bool=body.global_transform==pose and body.linear_velocity==v and body.angular_velocity==spin and body.mass==kg and body.center_of_mass==com and body.inertia==handle.prior and float(e.get("tensor",INF))<Policy.CONSERVATION_BOUND and float(e.get("momentum",INF))<Policy.CONSERVATION_BOUND and float(e.get("energy",INF))<Policy.CONSERVATION_BOUND
	if good:
		physical_revision=int(handle.prior_revision);current_shapes.clear()
		for c:CollisionShape3D in handle.old:current_shapes.append(c.shape)
		for c:CollisionShape3D in handle.new:c.queue_free()
	return good

func _recover(frame:int)->void:
	recovery_scheduled=false
	if Engine.get_physics_frames()!=frame or not _resident() or not _actual_contact_free(_live_state()) or body.freeze or body.sleeping:return
	var j:Dictionary=jobs.policy.verifying
	if j.is_empty():return
	var handle:Dictionary=rollback_handles.get(j.rollback,{})
	if handle.is_empty():return
	if _restore(handle):
		jobs.policy.resolve_held_rollback(j.id,true);rollback_handles.erase(j.rollback)
		held_reason="safe later visual fallback restored; prior solver step not undone"

func _verify_next(frame:int)->void:
	var j:Dictionary=jobs.policy.verifying
	if frame<int(j.get("verify_frame",frame)):return
	var state:=_live_state();var e:Dictionary={}
	if _finite(state):e=errors(original_tensor,inertia_local(state),state.transform.basis.inverse()*state.angular_velocity)
	var valid:bool=jobs.policy.confirm_following(j.id,frame,{"epoch":jobs.policy.stage_epoch,"target":source_id,"instance":instance_token,"physical_revision":physical_revision,"resident":_resident(),"finite_pose":_finite(state),"mass_unchanged":is_instance_valid(body) and body.mass==original_mass,"com_unchanged":is_instance_valid(body) and body.center_of_mass==original_com,"support_valid":bool(validated_jobs.get(j.id,false)) and _shape_matches(),"errors":e})
	following.append({"frame":frame,"valid":valid,"errors":e})
	if valid:
		var handle:Dictionary=rollback_handles.get(j.rollback,{})
		for c in handle.get("old",[]):c.queue_free()
		rollback_handles.erase(j.rollback)
	else:held_reason=jobs.policy.held_reason

func shutdown(frame:int)->void:
	if is_instance_valid(body) and body.is_connected("dent_changed",_dent_signal):body.disconnect("dent_changed",_dent_signal)
	jobs.shutdown(frame)
	# Test adapter shutdown only after scene/body disposal or verified
	# transaction. Never silently free a still-needed fallback handle.
	if not rollback_handles.is_empty():held_reason="rollback handle still retained; no unverified fallback claim"
