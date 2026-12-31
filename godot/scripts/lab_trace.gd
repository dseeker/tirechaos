class_name LabTrace
extends RefCounted

# Local, opt-in JSONL; no network, personal identifiers or system input.
static var session_counts: Dictionary={}
var session_index:=0
var file: FileAccess
var path := ""
var seq := 0
var stride := 12
var vertices := false
# A source-side trace canonicalization only. Durable sidecar preserves
# real callback arrival order/timestamps for each grouped fragment contact.
var fragment_callbacks:FileAccess
var fragment_callback_path:=""
var fragment_callback_ordinal:=0
var fragment_batch_id:=0
var pending_fragment_contacts:Array[Dictionary]=[]

func start() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--trace="):
			path = arg.trim_prefix("--trace=")
		elif arg.begins_with("--trace-stride="):
			stride = maxi(1,arg.trim_prefix("--trace-stride=").to_int())
		elif arg == "--trace-vertices":
			vertices = true
	if path.is_empty():
		return
	# Keep every scene's trace during a running process (tutorial, campaign,
	# resume, test scene transitions). The first session uses the chosen file;
	# later sessions use sibling files rather than truncating earlier logs.
	session_index=int(session_counts.get(path,0))+1
	session_counts[path]=session_index
	if session_index>1:
		var extension:=path.get_extension()
		path=path.get_basename()+".session%02d"%session_index+("."+extension if not extension.is_empty() else "")
	file = FileAccess.open(path,FileAccess.WRITE)
	if file == null:
		push_error("Cannot open lab trace: "+path)
		return
	fragment_callback_ordinal=0
	fragment_batch_id=0
	pending_fragment_contacts.clear()
	fragment_callback_path=path.get_basename()+".fragment-callback-order.jsonl"
	fragment_callbacks=FileAccess.open(fragment_callback_path,FileAccess.WRITE)
	if fragment_callbacks==null:
		# Fail openly to the original immediate trace; never canonicalize
		# contact callback order without its durable raw sidecar.
		push_error("Cannot open fragment callback trace: "+fragment_callback_path)
	else:
		fragment_callbacks.store_line(JSON.stringify({"schema":1,"event":"session_start","session_index":session_index,"scope":"real contiguous identical-payload same-tick Fragment_N contact callback arrival order"}))
		fragment_callbacks.flush()
		if fragment_callbacks.get_error()!=OK:
			push_error("Cannot durably initialize fragment callback trace")
			fragment_callbacks.close()
			fragment_callbacks=null
	write("session_start",0,{"schema":1,"session_index":session_index,"engine":Engine.get_version_info().string,"physics_hz":Engine.physics_ticks_per_second,"renderer":RenderingServer.get_current_rendering_method(),"sample_stride":stride,"soft_vertices":vertices,"display_driver":DisplayServer.get_name()})

# Only ordinary trace contact telemetry with these three exact data keys.
# Any different event, payload, physics tick or trial is a hard boundary.
# Fragment_N is the game's stable named rigid fragment, not an anonymous
# physics body; never rename/drop it or touch physical/scoring callbacks.
static func fragment_contact_id(event:String,data:Dictionary)->int:
	if event!="contact" or data.size()!=3 or not data.has("speed") or not data.has("position") or not data.get("body") is String:return -1
	var body:String=data.body
	if not body.begins_with("Fragment_"):return -1
	var suffix:=body.trim_prefix("Fragment_")
	if not suffix.is_valid_int():return -1
	var id:=suffix.to_int()
	return id if id>0 and str(id)==suffix else -1

func _store(event:String,attempt:int,data:Dictionary,tick:int)->void:
	seq+=1
	# Canonical main stream uses actual write time. Raw callback capture
	# timestamp and exact ordinal are preserved separately in the sidecar.
	var record:Dictionary={"seq":seq,"event":event,"trial":attempt,"physics_tick":tick,"monotonic_usec":Time.get_ticks_usec(),"data":data}
	file.store_line(JSON.stringify(record))
	if event!="sample":file.flush()

func _flush_fragment_contacts()->void:
	if pending_fragment_contacts.is_empty():return
	# Stable numeric fragment ID order only for this identical-payload batch.
	# Equal repeated IDs remain separate and retain their raw arrival order.
	pending_fragment_contacts.sort_custom(func(a:Dictionary,b:Dictionary)->bool:
		if int(a.id)==int(b.id):return int(a.ordinal)<int(b.ordinal)
		return int(a.id)<int(b.id))
	for row in pending_fragment_contacts:
		_store("contact",int(row.attempt),row.data,int(row.tick))
	pending_fragment_contacts.clear()

func write(event: String, attempt: int, data: Dictionary = {}) -> void:
	if file == null:return
	var tick:=Engine.get_physics_frames()
	var observed_usec:=Time.get_ticks_usec()
	var id:=fragment_contact_id(event,data)
	if id>=0 and fragment_callbacks!=null:
		if not pending_fragment_contacts.is_empty():
			var first:Dictionary=pending_fragment_contacts[0]
			if int(first.tick)!=tick or int(first.attempt)!=attempt or first.data.speed!=data.speed or first.data.position!=data.position:
				_flush_fragment_contacts()
		if pending_fragment_contacts.is_empty():fragment_batch_id+=1
		fragment_callback_ordinal+=1
		var copy:=data.duplicate(true)
		# Preserve original actual arrival data immediately, before sorting.
		fragment_callbacks.store_line(JSON.stringify({"event":event,"trial":attempt,"physics_tick":tick,"raw_callback_ordinal":fragment_callback_ordinal,"batch_id":fragment_batch_id,"raw_batch_ordinal":pending_fragment_contacts.size()+1,"raw_monotonic_usec":observed_usec,"data":copy}))
		fragment_callbacks.flush()
		if fragment_callbacks.get_error()!=OK:
			push_error("Cannot durably preserve fragment callback arrival; disabling canonicalization")
			_flush_fragment_contacts()
			fragment_callbacks.close()
			fragment_callbacks=null
			_store(event,attempt,data,tick)
			return
		pending_fragment_contacts.append({"tick":tick,"attempt":attempt,"id":id,"ordinal":fragment_callback_ordinal,"data":copy})
		return
	_flush_fragment_contacts()
	_store(event,attempt,data,tick)

func close() -> void:
	if file != null:
		write("session_end",0)
		file.flush()
		file.close()
		file = null
	if fragment_callbacks!=null:
		fragment_callbacks.store_line(JSON.stringify({"event":"session_end","raw_callback_count":fragment_callback_ordinal}))
		fragment_callbacks.flush()
		fragment_callbacks.close()
		fragment_callbacks=null

static func vec(v: Vector3) -> Array:
	return [v.x,v.y,v.z]
