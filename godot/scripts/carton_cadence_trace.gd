class_name CartonCadenceTrace
extends RefCounted
## Opt-in QA raw actual callbacks only. No gameplay or canonical trace writes.
var file:FileAccess
var ordinal:=0
var terminal_closed:=false
func record(path:String,session:int,target_id:String,kind:String,data:Dictionary,active_step:int)->void:
	if terminal_closed or path.is_empty():return
	if file==null:
		file=FileAccess.open(path.get_basename()+".carton-cadence-forensic.jsonl",FileAccess.WRITE)
		if file==null:push_error("Cannot open raw carton cadence forensic sidecar");return
		file.store_line(JSON.stringify({"schema":1,"event":"session_start","session_index":session,"scope":"actual carton manifold/fallback/delivery arrival; no source score or motion change"}))
	ordinal+=1
	file.store_line(JSON.stringify({"event":kind,"ordinal":ordinal,"target":target_id,"actual_engine_tick":Engine.get_physics_frames(),"actual_process_frame":Engine.get_process_frames(),"actual_active_step":active_step,"actual_monotonic_usec":Time.get_ticks_usec(),"data":data}))
	file.flush()
func close()->void:
	if terminal_closed:return
	terminal_closed=true
	if file!=null:
		file.store_line(JSON.stringify({"event":"session_end","actual_record_count":ordinal}))
		file.flush();file.close();file=null
