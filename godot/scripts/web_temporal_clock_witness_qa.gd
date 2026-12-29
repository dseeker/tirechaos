extends Node
## Explicit temporal QA sibling only. Actual callback deltas and observed
## scene state, no camera/body/clock/input/plugin writes; no artificial ticks.
const MAX_SOLVER_ROWS:=900
const MAX_PROCESS_ROWS:=900
var solver_rows:Array[Dictionary]=[]
var process_rows:Array[Dictionary]=[]
var event_rows:Array[Dictionary]=[]
var published:=false
var terminal_seen:=false

func _ready()->void:
	process_priority=1000
	process_physics_priority=1000

func _observed(scene:Node,delta:float)->Dictionary:
	if not is_instance_valid(scene) or not "impact_cinematic" in scene or not "tick" in scene or not "tire" in scene or not is_instance_valid(scene.tire) or int(scene.run_id)!=1 or scene.state!="RUNNING":return {}
	var cine:ImpactCinematic=scene.impact_cinematic
	if cine==null:return {}
	var v:Vector3=scene.tire.linear_velocity
	var p:Vector3=scene.tire.global_position
	return {"tick":int(scene.tick),"physics_frame":Engine.get_physics_frames(),"process_frame":Engine.get_process_frames(),"actual_callback_delta":delta,"engine_time_scale":Engine.time_scale,"engine_process_delta":get_process_delta_time(),"engine_physics_delta":get_physics_process_delta_time(),"cine_active":cine.active,"cine_elapsed":cine.elapsed,"cine_factor":cine.time_factor(),"cine_clock_usec":int(scene.cinematic_clock_usec),"cine_trigger":cine.trigger_id,"scene_time":float(scene.time),"position":[p.x,p.y,p.z],"velocity":[v.x,v.y,v.z],"score":int(scene.stage_score),"hits":int(scene.career_hits.hits.size())}

func _physics_process(delta:float)->void:
	if published or solver_rows.size()>=MAX_SOLVER_ROWS:return
	var row:=_observed(get_tree().current_scene,delta)
	if not row.is_empty():solver_rows.append(row)

func _process(delta:float)->void:
	if published:return
	if process_rows.size()<MAX_PROCESS_ROWS:
		var row:=_observed(get_tree().current_scene,delta)
		if not row.is_empty():process_rows.append(row)
	if solver_rows.size()>=MAX_SOLVER_ROWS or terminal_seen:publish()

func observe_event(kind:String,run:int,data:Dictionary,scene:Node)->void:
	if published or run!=1 or not is_instance_valid(scene) or not "tick" in scene:return
	if kind=="run_complete":terminal_seen=true
	if kind not in ["career_hit","career_light_carton_impact","audio_cue","slow_motion_enter","slow_motion_exit","impact_cinematic_enter","impact_cinematic_sample","impact_cinematic_exit","run_complete"]:return
	if event_rows.size()>=64:return
	event_rows.append({"kind":kind,"run_id":run,"tick":int(scene.tick),"physics_frame":Engine.get_physics_frames(),"process_frame":Engine.get_process_frames(),"engine_time_scale":Engine.time_scale,"data":data.duplicate(true)})

func publish()->void:
	if published:return
	published=true
	var payload:Dictionary={"actual_read_only":true,"callback_process_priority":process_priority,"callback_physics_priority":process_physics_priority,"solver_rows":solver_rows,"process_rows":process_rows,"events":event_rows,"terminal_seen":terminal_seen,"solver_bound":MAX_SOLVER_ROWS,"process_bound":MAX_PROCESS_ROWS}
	JavaScriptBridge.eval("window.__tireChaosTemporalClock="+JSON.stringify(payload))
