extends RefCounted
## Test-only single persistent numeric worker. The mailbox contains encoded
## value-only data; worker owns private immutable cache. No Node/Mesh/Shape
## references, no engine resource creation or shape/scene mutation.
const Numeric=preload("res://tests/swiss_barrel_numeric_proxy.gd")
const MAX_PACKET_BYTES:=1048576
var _thread:Thread
var _mutex:=Mutex.new()
var _wake:=Semaphore.new()
var _input:=PackedByteArray()
var _output:=PackedByteArray()
var _output_usec:=0
var _busy:=false
var _stop:=false

static func value_only(v:Variant,depth:=0)->bool:
	if depth>8:return false
	match typeof(v):
		TYPE_NIL,TYPE_BOOL,TYPE_INT,TYPE_FLOAT,TYPE_STRING,TYPE_VECTOR3:return true
		TYPE_PACKED_VECTOR3_ARRAY,TYPE_PACKED_INT32_ARRAY,TYPE_PACKED_FLOAT32_ARRAY:
			return v.size()<=20000
		TYPE_PACKED_BYTE_ARRAY:return v.size()<=MAX_PACKET_BYTES
		TYPE_ARRAY:
			if v.size()>20000:return false
			for item in v:
				if not value_only(item,depth+1):return false
			return true
		TYPE_DICTIONARY:
			if v.size()>64:return false
			for k in v:
				if not k is String or not value_only(v[k],depth+1):return false
			return true
	return false
static func encode(payload:Dictionary)->PackedByteArray:
	if not value_only(payload):return PackedByteArray()
	var result:=var_to_bytes(payload)
	return result if result.size()<=MAX_PACKET_BYTES else PackedByteArray()

func start(source:Dictionary)->bool:
	if _thread!=null:return false
	var packet:=encode(source)
	if packet.is_empty():return false
	_thread=Thread.new();_busy=true;_stop=false
	if _thread.start(_run.bind(packet))!=OK:_thread=null;_busy=false;return false
	return true

func submit(job:Dictionary)->bool:
	var packet:=encode(job)
	if packet.is_empty():return false
	_mutex.lock()
	var accepted:=_thread!=null and _thread.is_alive() and not _stop and not _busy
	if accepted:_busy=true;_input=packet
	_mutex.unlock()
	if accepted:_wake.post()
	return accepted

func take_result()->Dictionary:
	_mutex.lock()
	var bytes:=_output;var elapsed:=_output_usec
	if not bytes.is_empty():_output=PackedByteArray();_output_usec=0;_busy=false
	_mutex.unlock()
	if bytes.is_empty():return {}
	var data:Variant=bytes_to_var(bytes)
	if not data is Dictionary or not value_only(data):return {"kind":"failure","ok":false,"elapsed_usec":elapsed}
	data["elapsed_usec"]=elapsed;return data

func busy()->bool:
	_mutex.lock();var result:=_busy;_mutex.unlock();return result

func shutdown()->void:
	if _thread==null:return
	_mutex.lock();_stop=true;_mutex.unlock();_wake.post()
	_thread.wait_to_finish();_thread=null
	_mutex.lock();_input=PackedByteArray();_output=PackedByteArray();_output_usec=0;_busy=false;_mutex.unlock()

func _publish(result:Dictionary,started:int)->void:
	var packet:=encode(result)
	if packet.is_empty():packet=encode({"kind":"failure","ok":false})
	_mutex.lock();_output=packet;_output_usec=Time.get_ticks_usec()-started;_mutex.unlock()

func _run(source_packet:PackedByteArray)->void:
	# Worker receives/returns only encoded numeric data. Cache stays local to
	# this thread for its lifetime; no shared static mutable worker cache.
	var started:=Time.get_ticks_usec()
	var source:Variant=bytes_to_var(source_packet)
	var cache:Dictionary={}
	if source is Dictionary and value_only(source) and source.get("hull") is PackedVector3Array and source.get("indices") is PackedInt32Array and source.get("visible") is PackedVector3Array:
		cache=Numeric.prepare(source.hull,source.indices,source.visible)
	_publish({"kind":"cache","ok":not cache.is_empty(),"cache":cache},started)
	while true:
		_wake.wait()
		_mutex.lock()
		var done:=_stop;var packet:=_input;_input=PackedByteArray()
		_mutex.unlock()
		if done:break
		if packet.is_empty():continue
		started=Time.get_ticks_usec()
		var job:Variant=bytes_to_var(packet)
		var geometry:Dictionary={};var identity:Dictionary={}
		if job is Dictionary and value_only(job):
			var raw_identity:Variant=job.get("identity",{})
			if raw_identity is Dictionary:
				identity=raw_identity
				var valid_identity:=not str(identity.get("target","")).is_empty()
				for k in ["job_id","epoch","instance","revision","snapshot"]:
					valid_identity=valid_identity and identity.get(k) is int and int(identity.get(k,0))>0
				valid_identity=valid_identity and identity.get("physical_revision") is int and int(identity.get("physical_revision",-1))>=0
				if valid_identity and job.get("visible") is PackedVector3Array and job.get("patches") is Array and typeof(job.get("scale")) in [TYPE_INT,TYPE_FLOAT]:
					geometry=Numeric.build(cache,job.visible,job.patches,float(job.scale))
		_publish({"kind":"geometry","ok":not geometry.is_empty(),"identity":identity,"geometry":geometry},started)
