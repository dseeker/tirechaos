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
	write("session_start",0,{"schema":1,"session_index":session_index,"engine":Engine.get_version_info().string,"physics_hz":Engine.physics_ticks_per_second,"renderer":RenderingServer.get_current_rendering_method(),"sample_stride":stride,"soft_vertices":vertices,"display_driver":DisplayServer.get_name()})

func write(event: String, attempt: int, data: Dictionary = {}) -> void:
	if file == null:
		return
	seq += 1
	var record := {"seq":seq,"event":event,"trial":attempt,"physics_tick":Engine.get_physics_frames(),"monotonic_usec":Time.get_ticks_usec(),"data":data}
	file.store_line(JSON.stringify(record))
	if event != "sample":
		file.flush()

func close() -> void:
	if file != null:
		write("session_end",0)
		file.flush()
		file.close()
		file = null

static func vec(v: Vector3) -> Array:
	return [v.x,v.y,v.z]
