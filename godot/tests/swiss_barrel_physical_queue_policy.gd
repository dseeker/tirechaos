extends RefCounted
## HELD: data-only scheduling contract for a future physical shell lane.
## This does not start threads, read Nodes, change shapes, or enable gameplay.
## Worker payload and result tokens refer to immutable owned numeric data;
## actual snapshot lifetime/release is adapter responsibility.
const MAX_PENDING:=8
const MAX_READY:=4
const JOB_TTL_TICKS:=120
const MIN_CONTACT_FREE_TICKS:=3
const INSTALL_INTERVAL_TICKS:=4
const INSTALL_BUDGET_USEC:=2500
const INSTALL_HEADROOM_USEC:=3500
const WORKER_BUDGET_USEC:=15000
const OVERRUN_PAUSE_TICKS:=120
const CONSERVATION_BOUND:=.0002
var stage_epoch:=1
var held:=false
var held_reason:=""
var fatal_held:=false
var pending:Array[Dictionary]=[]
var ready:Array[Dictionary]=[]
var worker:Dictionary={}
var installing:Dictionary={}
var verifying:Dictionary={}
var last_install_frame:=-999
var paused_until:=-1
var next_id:=1
var counters:Dictionary={}
# Tokens are opaque IDs, not payloads. Adapter owns actual immutable data
# and releases everything not present in this bounded live-token snapshot
# after each policy operation. No accumulating release-history queue.

func _count(k:String)->void:counters[k]=int(counters.get(k,0))+1
func _key(j:Dictionary)->String:return str(j.epoch)+":"+str(j.target)+":"+str(j.instance)
func owned_tokens()->Dictionary:
	var snapshots:Array[int]=[];var results:Array[int]=[];var rollback:Array[int]=[]
	for list in [pending,ready,[worker],[installing],[verifying]]:
		for j in list:
			if j.is_empty():continue
			if int(j.get("snapshot",0))>0:snapshots.append(int(j.snapshot))
			if int(j.get("result",0))>0:results.append(int(j.result))
			if int(j.get("rollback",0))>0:rollback.append(int(j.rollback))
	return {"snapshot":snapshots,"result":results,"rollback":rollback}
func _drop(_j:Dictionary,reason:String)->void:_count(reason)
func _expire(frame:int)->void:
	for list in [pending,ready]:
		for i in range(list.size()-1,-1,-1):
			if frame>=int(list[i].expires):
				_drop(list[i],"expired");list.remove_at(i)
func _latest(key:String)->int:
	var result:=0
	for list in [pending,ready,[worker],[installing],[verifying]]:
		for j in list:
			if not j.is_empty() and _key(j)==key:result=maxi(result,int(j.revision))
	return result
func _hold(reason:String)->void:
	held=true;held_reason=reason;_count("held")
	for j in pending:_drop(j,"held_discard")
	for j in ready:_drop(j,"held_discard")
	pending.clear();ready.clear()
	# In-flight worker owns its immutable snapshot until it returns.
	if not worker.is_empty():worker.cancelled=true
func reset_stage(epoch:int)->bool:
	if epoch<=stage_epoch or fatal_held:return false
	if not installing.is_empty() or not verifying.is_empty():_hold("reset_during_transaction");return false
	for j in pending:_drop(j,"stage_discard")
	for j in ready:_drop(j,"stage_discard")
	pending.clear();ready.clear()
	if not worker.is_empty():worker.cancelled=true
	stage_epoch=epoch;held=false;held_reason="";paused_until=-1;last_install_frame=-999
	return true

func request(epoch:int,target:String,instance:int,revision:int,physical_revision:int,snapshot:int,frame:int)->bool:
	_expire(frame)
	var j:Dictionary={"epoch":epoch,"target":target,"instance":instance,"revision":revision,"physical_revision":physical_revision,"snapshot":snapshot,"result":0,"id":next_id,"expires":frame+JOB_TTL_TICKS}
	if held or epoch!=stage_epoch or target.is_empty() or instance<=0 or revision<=physical_revision or physical_revision<0 or snapshot<=0 or owned_tokens().snapshot.has(snapshot):
		_drop(j,"invalid_request");return false
	var key:=_key(j)
	if revision<=_latest(key):_drop(j,"stale_request");return false
	var coalesced:=false
	for list in [pending,ready]:
		for i in range(list.size()-1,-1,-1):
			if _key(list[i])==key:
				j.expires=mini(int(j.expires),int(list[i].expires))
				_drop(list[i],"superseded");list.remove_at(i);coalesced=true
	if not worker.is_empty() and _key(worker)==key:
		j.expires=mini(int(j.expires),int(worker.expires));worker.cancelled=true;coalesced=true
	if frame>=int(j.expires):_drop(j,"expired");return false
	if pending.size()>=MAX_PENDING:_drop(j,"queue_full");return false
	next_id+=1;pending.append(j);_count("queued")
	if coalesced:_count("coalesced")
	return true

func take_worker(frame:int)->Dictionary:
	_expire(frame)
	if held or frame<paused_until or not worker.is_empty() or pending.is_empty():return {}
	worker=pending.pop_front()
	# Return copy: worker gets numeric snapshot token, never this policy's state.
	return worker.duplicate(true)

func worker_complete(job_id:int,epoch:int,result_token:int,geometry_ok:bool,elapsed_usec:int,frame:int)->bool:
	_expire(frame)
	if worker.is_empty() or int(worker.id)!=job_id or int(worker.epoch)!=epoch:
		# Caller retains unexpected data; it is absent from owned_tokens().
		_count("unexpected_worker_completion");return false
	var j:=worker;worker={}
	# Source snapshot no longer live after actual worker completion.
	j.snapshot=0;j.result=result_token
	var key:=_key(j)
	if held or epoch!=stage_epoch or bool(j.get("cancelled",false)) or int(j.revision)<_latest(key):
		_drop(j,"stale_worker");return false
	if frame>=int(j.expires):_drop(j,"expired");return false
	if not geometry_ok or result_token<=0 or elapsed_usec<0 or owned_tokens().result.has(result_token):
		_drop(j,"worker_geometry_failed");return false
	if elapsed_usec>WORKER_BUDGET_USEC:
		_drop(j,"worker_overrun");paused_until=maxi(paused_until,frame+OVERRUN_PAUSE_TICKS);return false
	if ready.size()>=MAX_READY:_drop(j,"ready_full");return false
	ready.append(j);_count("ready");return true

func _gate_errors(errors:Dictionary)->bool:
	for k in ["tensor","momentum","energy"]:
		if not errors.has(k):return false
		var value:=float(errors[k])
		if not is_finite(value) or value<0.0 or value>=CONSERVATION_BOUND:return false
	return true
func _identity(j:Dictionary,s:Dictionary)->bool:
	return int(s.get("epoch",-1))==int(j.epoch) and str(s.get("target",""))==str(j.target) and int(s.get("instance",-1))==int(j.instance) and int(s.get("visual_revision",-1))==int(j.revision) and int(s.get("physical_revision",-1))==int(j.physical_revision) and bool(s.get("resident",false)) and bool(s.get("source_matches",false)) and int(s.get("result_token",-1))==int(j.result)
func _state_gate(j:Dictionary,s:Dictionary,frame:int)->String:
	if not _identity(j,s):return "stale_install"
	if bool(s.get("frozen",true)) or bool(s.get("sleeping",true)) or not bool(s.get("finite_pose",false)):return "unsafe_install"
	if not bool(s.get("contact_observed",false)) or int(s.get("contact_free_ticks",0))<MIN_CONTACT_FREE_TICKS or frame-int(s.get("last_contact_frame",frame))<MIN_CONTACT_FREE_TICKS:return "wait_separation"
	if not bool(s.get("geometry_validated",false)) or not _gate_errors(s.get("inertia_preflight",{})):return "preflight_failed"
	return ""

func take_install(frame:int,headroom_usec:int,observations:Dictionary)->Dictionary:
	_expire(frame)
	if held or not installing.is_empty() or not verifying.is_empty() or frame<paused_until or frame-last_install_frame<INSTALL_INTERVAL_TICKS or headroom_usec<INSTALL_HEADROOM_USEC:return {}
	var i:=0
	while i<ready.size():
		var j:Dictionary=ready[i]
		var key:=_key(j)
		var state:Dictionary=observations.get(key,{})
		# Missing observation is not permission. Wait until actual main
		# thread evidence arrives, or the job expires.
		if state.is_empty():i+=1;continue
		var gate:=_state_gate(j,state,frame)
		if gate=="wait_separation":i+=1;continue
		ready.remove_at(i)
		if not gate.is_empty():_drop(j,gate);continue
		j.install_frame=frame;installing=j;last_install_frame=frame;_count("permit")
		return installing.duplicate(true)
	return {}

func revalidate_before_mutation(job_id:int,frame:int,state:Dictionary)->bool:
	# Adapter must call immediately before main-thread shape transaction.
	# Wrong frame or stale target aborts without touching engine objects.
	if installing.is_empty() or int(installing.id)!=job_id:return false
	if held or frame!=int(installing.install_frame) or not _state_gate(installing,state,frame).is_empty():
		_drop(installing,"pre_mutation_abort");installing={};return false
	installing.revalidated=true
	return true

func complete_install(job_id:int,frame:int,elapsed_usec:int,postcheck:Dictionary,rollback_confirmed:bool,rollback_token:int=0)->bool:
	if installing.is_empty() or int(installing.id)!=job_id:
		fatal_held=true;_hold("unexpected_install_completion");return false
	var j:=installing;installing={}
	var same_frame:=frame==int(j.install_frame)
	var pass_ok:=not held and bool(j.get("revalidated",false)) and same_frame and elapsed_usec>=0 and rollback_token>0 and bool(postcheck.get("pose_unchanged",false)) and bool(postcheck.get("velocities_unchanged",false)) and bool(postcheck.get("mass_unchanged",false)) and bool(postcheck.get("com_unchanged",false)) and bool(postcheck.get("support_valid",false)) and _gate_errors(postcheck.get("errors",{}))
	j.result=0
	if not pass_ok:
		_count("postcheck_failed")
		if rollback_confirmed and same_frame:_count("rollback_confirmed");_hold("postcheck_failed_rollback")
		else:
			# Keep the opaque rollback handle live for adapter diagnostics or
			# emergency safe restoration; never silently restart this session.
			j.rollback=rollback_token;verifying=j
			fatal_held=true;_hold("rollback_unverified_or_late")
		return false
	# Keep main-thread old-shape/inertia handle until following actual solver
	# state confirms conservation. No worker can access this engine handle.
	j.rollback=rollback_token;j.verify_frame=frame+1
	verifying=j;_count("installed_unverified")
	if elapsed_usec>INSTALL_BUDGET_USEC:
		_count("install_overrun");paused_until=maxi(paused_until,frame+OVERRUN_PAUSE_TICKS)
	return true

func confirm_following(job_id:int,frame:int,state:Dictionary)->bool:
	if verifying.is_empty() or int(verifying.id)!=job_id:
		fatal_held=true;_hold("unexpected_following_check");return false
	var j:=verifying
	var same_target:=int(state.get("epoch",-1))==int(j.epoch) and str(state.get("target",""))==str(j.target) and int(state.get("instance",-1))==int(j.instance) and int(state.get("physical_revision",-1))==int(j.revision)
	var qualified:=not held and frame==int(j.get("verify_frame",-1)) and same_target and bool(state.get("resident",false)) and bool(state.get("finite_pose",false)) and bool(state.get("mass_unchanged",false)) and bool(state.get("com_unchanged",false)) and bool(state.get("support_valid",false)) and _gate_errors(state.get("errors",{}))
	if not qualified:
		# Solver step may already have occurred. Do not claim that a later
		# restoration erases it; hold the lane and retain fallback handle.
		fatal_held=true;_hold("following_check_failed");return false
	verifying={};_count("installed_verified");return true

func resolve_held_rollback(job_id:int,body_disposed_or_safe_restore:bool)->bool:
	if not held or verifying.is_empty() or int(verifying.id)!=job_id or not body_disposed_or_safe_restore:return false
	verifying={};_count("held_rollback_resolved");return true
func snapshot()->Dictionary:
	return {"held":held,"held_reason":held_reason,"pending":pending.size(),"ready":ready.size(),"worker":0 if worker.is_empty() else 1,"installing":0 if installing.is_empty() else 1,"verifying":0 if verifying.is_empty() else 1,"fatal_held":fatal_held,"paused_until":paused_until,"counters":counters.duplicate(true)}
