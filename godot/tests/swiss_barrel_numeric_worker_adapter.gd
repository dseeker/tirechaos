extends RefCounted
## Held, numeric-only test adapter around real worker and existing bounded
## policy. Deliberately never takes an install permit or creates shapes.
const Worker=preload("res://tests/swiss_barrel_numeric_worker.gd")
const Policy=preload("res://tests/swiss_barrel_physical_queue_policy.gd")
var worker=Worker.new()
var policy=Policy.new()
var snapshots:Dictionary={}
var results:Dictionary={}
var cache:Dictionary={}
var cache_usec:=0
var prewarm_done:=false
var next_token:=1
var completions:Array[Dictionary]=[]
var submission_failures:=0
var peak_snapshots:=0
var peak_results:=0

static func digest(data:Dictionary)->String:
	var ctx:=HashingContext.new();ctx.start(HashingContext.HASH_SHA256);ctx.update(var_to_bytes(data));return ctx.finish().hex_encode()

func start(source:Dictionary)->bool:return worker.start(source)
func request(epoch:int,target:String,instance:int,revision:int,physical:int,visible:PackedVector3Array,patches:Array,scale:float,frame:int)->bool:
	if prewarm_done and cache.is_empty():return false
	var packet:=Worker.encode({"visible":visible,"patches":patches,"scale":scale})
	if packet.is_empty():return false
	var token:=next_token;next_token+=1
	var allowed:bool=policy.request(epoch,target,instance,revision,physical,token,frame)
	if allowed:snapshots[token]=packet
	_prune()
	return allowed

func reset_stage(epoch:int)->bool:
	var ok:bool=policy.reset_stage(epoch);_prune();return ok
func _prune()->void:
	var live:Dictionary=policy.owned_tokens()
	for k in snapshots.keys():
		if not live.snapshot.has(k):snapshots.erase(k)
	for k in results.keys():
		if not live.result.has(k):results.erase(k)
	peak_snapshots=maxi(peak_snapshots,snapshots.size());peak_results=maxi(peak_results,results.size())

func pump(frame:int)->void:
	var output:Dictionary=worker.take_result()
	if not output.is_empty():
		if not prewarm_done:
			prewarm_done=true;cache_usec=int(output.get("elapsed_usec",0))
			if output.get("kind")=="cache" and bool(output.get("ok",false)):cache=output.cache
		else:
			var j:Dictionary=policy.worker.duplicate(true)
			if not j.is_empty():
				var identity:Dictionary=output.get("identity",{})
				var matched:bool=identity==_identity(j)
				var result_token:=next_token;next_token+=1
				var geometry:Dictionary=output.get("geometry",{})
				var ok:bool=matched and bool(output.get("ok",false)) and not geometry.is_empty()
				if ok:results[result_token]=geometry
				var accepted:bool=policy.worker_complete(j.id,j.epoch,result_token,ok,int(output.get("elapsed_usec",0)),frame)
				completions.append({"identity":identity,"matched":matched,"ok":ok,"accepted":accepted,"elapsed_usec":output.get("elapsed_usec",0),"geometry_sha":digest(geometry) if ok else ""})
				if completions.size()>64:completions.pop_front()
		_prune()
	if not prewarm_done or cache.is_empty() or worker.busy():return
	var j:Dictionary=policy.take_worker(frame)
	if j.is_empty():_prune();return
	var snapshot:PackedByteArray=snapshots.get(j.snapshot,PackedByteArray())
	var payload:Variant=bytes_to_var(snapshot) if not snapshot.is_empty() else null
	if not payload is Dictionary:
		submission_failures+=1;policy.worker_complete(j.id,j.epoch,0,false,0,frame);_prune();return
	payload["identity"]=_identity(j)
	if not worker.submit(payload):
		submission_failures+=1;policy.worker_complete(j.id,j.epoch,0,false,0,frame)
	_prune()

func _identity(j:Dictionary)->Dictionary:
	return {"job_id":j.id,"epoch":j.epoch,"target":j.target,"instance":j.instance,"revision":j.revision,"physical_revision":j.physical_revision,"snapshot":j.snapshot}

func shutdown(frame:int)->void:
	# Cancel stage first; join actual worker before releasing its input.
	policy.reset_stage(policy.stage_epoch+1)
	worker.shutdown()
	if not policy.worker.is_empty():
		var j:Dictionary=policy.worker
		policy.worker_complete(j.id,j.epoch,0,false,0,frame)
	_prune()
