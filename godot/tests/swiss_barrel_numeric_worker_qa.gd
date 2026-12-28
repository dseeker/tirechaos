extends SceneTree
# Compact actual source visual dents, then real numeric worker only. No
# physical proxy installation or runtime gameplay integration.
const Art=preload("res://scripts/swiss/swiss_authentic_barrel.gd")
const Dents=preload("res://scripts/swiss/swiss_barrel_dent_body.gd")
const Swiss=preload("res://scripts/swiss/swiss_nextgen_stage.gd")
const Proxy=preload("res://tests/swiss_barrel_physical_proxy_feasibility.gd")
const Worker=preload("res://tests/swiss_barrel_numeric_worker.gd")
const Adapter=preload("res://tests/swiss_barrel_numeric_worker_adapter.gd")
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(v:bool,s:String)->void:
	checks+=1;bad+=int(not v);print("PASS " if v else "FAIL ",s)
func run()->void:
	var w:=SwissTerrain.new();root.add_child(w)
	var field:=SwissTargetField.new();field.world=w;field.visual=true;root.add_child(field)
	var spec:Dictionary={}
	for p in [Vector2.ZERO,Vector2(70,50),Vector2(-30,-90),Vector2(250,250)]:
		var candidate:={"id":"QA-AUTHENTIC-BARREL","category":"resort_barrel","radius":.65,"mass":14.0,"position":p}
		if not Art.plan(candidate,w).is_empty():spec=candidate;break
	var body:=field._spawn(spec);var source:=Art.source();var shell:MeshInstance3D=body.get_node("BarrelSourceMesh")
	var sh:CollisionShape3D=body.get_node("BarrelSourceHull");var original_shape:Shape3D=sh.shape
	var stage=Swiss.new();stage.targets=field;stage.ledger=CareerHitLedger.new();stage.ledger.reset(4);stage.ledger.begin_launch();stage.state="RUNNING";stage.elapsed=.5
	stage.geographic_foley=preload("res://scripts/geographic_foley.gd").new();root.add_child(stage.geographic_foley)
	body.position=Vector3(0,20,0);body.freeze=false;body.gravity_scale=0.0
	for i in 12:await physics_frame
	var first:=await shot(body,stage,Vector3.RIGHT)
	var center:Vector3=source.center;var scale:float=body.get_meta("barrel_source_scale")
	var visible1:=snapshot(shell.mesh,center);var patches1:Array=body.dents.duplicate(true)
	var second:=await shot(body,stage,Vector3.BACK)
	var visible2:=snapshot(shell.mesh,center);var patches2:Array=body.dents.duplicate(true)
	check(patches1.size()==1 and patches2.size()>=2 and stage.physical_hits==1 and stage.stage_score==440 and sh.shape==original_shape,"two real source visual dents, original physical hull and unique score unchanged")
	print("NUMERIC_WORKER_VISUAL_PHYSICS ",JSON.stringify({"first":first,"second":second,"score":stage.stage_score,"hits":stage.physical_hits,"body_position":str(body.position),"body_velocity":str(body.linear_velocity),"body_spin":str(body.angular_velocity),"body_basis":str(body.basis),"mass":body.mass,"shape_points":sh.shape.points.size()}))
	var source_data:=Proxy.numeric_source(source)
	var main_cache:=Proxy.prepare(source)
	var expected1:=Proxy.build(source,visible1,patches1,scale);var expected2:=Proxy.build(source,visible2,patches2,scale)
	check(not expected1.is_empty() and not expected2.is_empty() and absf(float(expected1.max_clip_m)-.0246076643222276)<.000001,"refactored synchronous numeric helper preserves exact prior source clip")
	check(Worker.value_only(source_data) and Worker.value_only(main_cache) and Worker.encode({"mesh":source.mesh}).is_empty(),"numeric cache and source are value-only, actual Mesh resource explicitly rejected")
	var node:=Node.new();check(Worker.encode({"node":node}).is_empty(),"actual Node object cannot enter worker packet");node.free()
	var sha1:=Adapter.digest(expected1);var sha2:=Adapter.digest(expected2)
	var adapter=Adapter.new()
	check(adapter.start(source_data),"actual persistent worker starts with encoded source values")
	await wait_until(adapter,func():return adapter.prewarm_done,4000)
	check(adapter.prewarm_done and adapter.cache==main_cache and Adapter.digest(adapter.cache)==Adapter.digest(main_cache),"actual worker-generated immutable numeric source cache exactly equals main cache")
	var frame:=Engine.get_physics_frames()
	check(adapter.request(1,"same",1,1,0,visible1,patches1,scale,frame),"first actual source dent snapshot queued")
	adapter.pump(frame)
	check(adapter.worker.busy() and not adapter.policy.worker.is_empty(),"real worker running/undrained, one input retained")
	check(adapter.request(1,"same",1,2,0,visible2,patches2,scale,frame),"new actual second dent coalesces in-flight first revision")
	await wait_until(adapter,func():return adapter.completions.size()>=2,4000)
	if adapter.completions.size()<2:check(false,"two actual worker completions");adapter.shutdown(Engine.get_physics_frames());stage.free();quit(1);return
	var c1:Dictionary=adapter.completions[0];var c2:Dictionary=adapter.completions[1]
	check(c1.ok and c1.matched and not c1.accepted and c1.geometry_sha==sha1 and c2.ok and c2.matched and c2.geometry_sha==sha2,"actual first worker result stale-discarded, newest second source output exact synchronous geometry")
	check(c2.accepted==(int(c2.elapsed_usec)<=adapter.policy.WORKER_BUDGET_USEC),"actual measured worker budget decides ready vs fallback")
	print("NUMERIC_WORKER_COALESCE ",JSON.stringify({"first":c1,"second":c2,"expected_one_sha":sha1,"expected_two_sha":sha2,"cache_sha":Adapter.digest(main_cache),"cache_bytes":var_to_bytes(main_cache).size(),"source_bytes":var_to_bytes(source_data).size(),"prewarm_usec":adapter.cache_usec}))
	check(adapter.reset_stage(2),"new stage clears ready numeric data")
	frame=Engine.get_physics_frames();adapter.request(2,"old",2,1,0,visible1,patches1,scale,frame);adapter.pump(frame)
	var old_snapshot:int=adapter.policy.worker.snapshot
	check(adapter.reset_stage(3) and adapter.snapshots.has(old_snapshot) and adapter.worker.busy(),"stage cancellation retains actual in-flight snapshot until worker returns")
	adapter.request(3,"new",3,1,0,visible2,patches2,scale,frame)
	await wait_until(adapter,func():return adapter.completions.size()>=4,4000)
	if adapter.completions.size()<4:check(false,"stage cancellation completions");adapter.shutdown(Engine.get_physics_frames());stage.free();quit(1);return
	var old:Dictionary=adapter.completions[2];var new:Dictionary=adapter.completions[3]
	check(old.ok and not old.accepted and old.geometry_sha==sha1 and not adapter.snapshots.has(old_snapshot) and new.ok and new.geometry_sha==sha2,"actual old-stage worker cancels cleanly, new stage gets deterministic geometry without stale ownership")
	check(adapter.reset_stage(4),"fresh stage for bounded burst")
	frame=Engine.get_physics_frames();var admitted:=0
	for i in range(1,33):
		admitted+=int(adapter.request(4,"burst"+str(i),100+i,1,0,visible2,patches2,scale,frame))
	check(admitted==8 and adapter.snapshots.size()==8 and adapter.policy.pending.size()==8,"actual adapter accepts8 of32 numeric snapshots, 24 visual-only fallback")
	await wait_until(adapter,func():return adapter.policy.pending.is_empty() and adapter.policy.worker.is_empty(),5000)
	var generated:=0;var exact:=true;var timings:Array[int]=[];var ready_count:=0
	for i in range(4,adapter.completions.size()):
		var c:Dictionary=adapter.completions[i]
		generated+=1;exact=exact and c.ok and c.matched and c.geometry_sha==sha2
		timings.append(int(c.elapsed_usec));ready_count+=int(c.accepted)
	check(generated>0 and generated<=8 and exact and adapter.policy.ready.size()<=4 and adapter.snapshots.is_empty() and adapter.peak_snapshots<=9 and adapter.peak_results<=4,"real burst worker results exact, owned snapshot/result bounds maintained")
	print("NUMERIC_WORKER_BURST ",JSON.stringify({"admitted":admitted,"generated":generated,"accepted_ready":ready_count,"timings_usec":timings,"peak_snapshots":adapter.peak_snapshots,"peak_results":adapter.peak_results,"policy":adapter.policy.snapshot()}))
	check(adapter.reset_stage(5),"fresh stage for actual shutdown cancellation")
	# Raw malformed value-only packet must fail as data, not crash/strand
	# the persistent worker. No scheduler or engine object is involved.
	check(adapter.worker.submit({"identity":"not-a-dictionary","visible":visible1,"patches":patches1,"scale":scale}),"malformed numeric packet submitted to actual worker failure gate")
	var invalid:Dictionary={};var deadline:=Time.get_ticks_msec()+2000
	while invalid.is_empty() and Time.get_ticks_msec()<deadline:
		await create_timer(.004).timeout;invalid=adapter.worker.take_result()
	check(not invalid.is_empty() and not bool(invalid.ok) and invalid.geometry.is_empty() and not adapter.worker.busy(),"malformed packet returns numeric failure; persistent worker remains reusable")
	frame=Engine.get_physics_frames();adapter.request(5,"shutdown",500,1,0,visible1,patches1,scale,frame);adapter.pump(frame)
	check(adapter.worker.busy() and not adapter.policy.worker.is_empty(),"actual worker has job at shutdown request")
	adapter.shutdown(frame)
	check(not adapter.worker.busy() and adapter.policy.worker.is_empty() and adapter.snapshots.is_empty() and adapter.results.is_empty() and adapter.submission_failures==0,"actual worker joins cleanly; after cancellation no pending engine/thread/token ownership")
	var invalid_source=Adapter.new()
	check(invalid_source.start({"hull":PackedVector3Array(),"indices":PackedInt32Array(),"visible":PackedVector3Array()}),"actual worker can report invalid numeric prewarm safely")
	await wait_until(invalid_source,func():return invalid_source.prewarm_done,2000)
	check(invalid_source.prewarm_done and invalid_source.cache.is_empty() and not invalid_source.request(1,"held",1,1,0,visible1,patches1,scale,Engine.get_physics_frames()),"empty/invalid prewarm fails closed before queuing any physical work")
	invalid_source.shutdown(Engine.get_physics_frames())
	check(not invalid_source.worker.busy() and invalid_source.snapshots.is_empty() and invalid_source.results.is_empty(),"failed prewarm worker also joins without retained ownership")
	stage.free()
	print("SWISS BARREL NUMERIC WORKER QA ",checks," assertions, ",bad," failures")
	quit(1 if bad>0 else 0)

func snapshot(mesh:Mesh,center:Vector3)->PackedVector3Array:
	var pts:=mesh.get_faces()
	for i in pts.size():pts[i]-=center
	return pts

func wait_until(adapter:RefCounted,condition:Callable,timeout_ms:int)->void:
	var end:=Time.get_ticks_msec()+timeout_ms
	while not bool(condition.call()) and Time.get_ticks_msec()<end:
		adapter.pump(Engine.get_physics_frames())
		await create_timer(.004).timeout
	adapter.pump(Engine.get_physics_frames())

func shot(body:RigidBody3D,stage:Node,local_dir:Vector3)->Dictionary:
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
	tire.global_transform=Transform3D(Basis(direction,up,direction.cross(up)),body.position-direction*2.7)
	tire.linear_velocity=direction*10.0+body.linear_velocity
	var peak:=0.
	for i in 65:
		await physics_frame
		stage._apply_target_hits()
		peak=maxf(peak,body.linear_velocity.length())
	var strongest:Dictionary={}
	for hit in actual:
		if strongest.is_empty() or float(hit.impulse)>float(strongest.impulse):strongest=hit
	var result:={"strongest":strongest,"manifolds":actual.size(),"peak":peak,"tire_position":str(tire.position),"tire_velocity":str(tire.linear_velocity),"barrel_position":str(body.position),"barrel_velocity":str(body.linear_velocity),"barrel_spin":str(body.angular_velocity)}
	tire.everest_target_contact_sink=Callable();tire.queue_free();await process_frame
	return result
