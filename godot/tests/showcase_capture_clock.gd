extends RefCounted
## Editor QA-only capture schedule witness. It never simulates or interpolates
## an image, body or camera. Engine fixed FPS still supplies actual steps.
const FPS:=30
const PHYSICS_HZ:=120
const TICKS_PER_FRAME:=4
const STEP:=1.0/FPS
const TOL:=.002
const WARM_FRAMES:=3
const WARM_LIMIT:=12
var started:=false
var saved_jitter:=0.5
var next_scale:=1.0
var last_process:=-1
var last_physics:=-1
var warm_count:=0
var warm:Array[Dictionary]=[]
var frames:Array[Dictionary]=[]
var cumulative_unscaled:=0.0
var cumulative_ticks:=0
func begin()->bool:
	if started:return false
	if not OS.has_feature("editor") or Engine.physics_ticks_per_second!=PHYSICS_HZ or not is_equal_approx(Engine.time_scale,1.0):return false
	saved_jitter=Engine.physics_jitter_fix
	# Godot's fixed FPS still passes through physics jitter/deficit smoothing.
	# In this isolated editor take only, disable it; restore on every exit.
	Engine.physics_jitter_fix=0.
	next_scale=Engine.time_scale;started=true
	return true
func restore()->void:
	if started:Engine.physics_jitter_fix=saved_jitter
	started=false
func sample_process(node:Node)->Dictionary:
	# The main loop caches the previous frame's time scale before physics;
	# don't divide by a newly changed cinematic factor after _process.
	var scaled:=node.get_process_delta_time()
	var frame:=Engine.get_process_frames();var tick:=Engine.get_physics_frames()
	var unscaled:=scaled/maxf(.001,next_scale)
	var valid:=started and is_equal_approx(Engine.physics_jitter_fix,0.0) and is_finite(unscaled) and next_scale>0.0 and absf(unscaled-STEP)<TOL and last_process>=0 and frame-last_process==1 and tick-last_physics==TICKS_PER_FRAME
	return {"process_frame":frame,"physics_tick":tick,"actual_scaled_delta":scaled,"actual_step_scale":next_scale,"actual_unscaled_delta":unscaled,"process_advance":frame-last_process if last_process>=0 else 0,"physics_advance":tick-last_physics if last_physics>=0 else 0,"valid_process":valid}
func complete_frame(sample:Dictionary,warmup:bool)->bool:
	# Native caller invokes only from actual frame_post_draw, never by
	# substituting a duplicate image. Small headless fixture uses a real
	# post-process observer and is explicitly not a render qualification.
	var post_frame:=Engine.get_process_frames();var post_tick:=Engine.get_physics_frames()
	var scale_after:=Engine.time_scale
	var same_frame:bool=post_frame==sample.process_frame and post_tick==sample.physics_tick
	var exact:bool=sample.valid_process and same_frame and is_finite(scale_after) and scale_after>0.
	if warmup:exact=exact and is_equal_approx(sample.actual_step_scale,1.) and is_equal_approx(scale_after,1.)
	var row:=sample.duplicate();row["post_process_frame"]=post_frame;row["post_physics_tick"]=post_tick;row["actual_time_scale_after"]=scale_after;row["accepted"]=exact
	last_process=sample.process_frame;last_physics=sample.physics_tick;next_scale=scale_after
	if warmup:
		warm.append(row);warm_count=warm_count+1 if exact else 0
	else:
		frames.append(row);cumulative_unscaled+=float(sample.actual_unscaled_delta);cumulative_ticks+=int(sample.physics_advance)
	return exact
func ready()->bool:return warm_count>=WARM_FRAMES
func complete(expected:int)->bool:
	if not ready() or frames.size()!=expected or cumulative_ticks!=expected*TICKS_PER_FRAME or absf(cumulative_unscaled-float(expected)*STEP)>=TOL:return false
	for row in frames:
		if not row.accepted:return false
	return true
func snapshot()->Dictionary:
	return {"definition":"actual Godot process/physics observations; not synthesized timeline","fps":FPS,"physics_hz":PHYSICS_HZ,"expected_ticks":TICKS_PER_FRAME,"prior_jitter":saved_jitter,"warmup_consecutive":warm_count,"warmup_rows":warm,"frame_rows":frames,"actual_unscaled_total":cumulative_unscaled,"actual_physics_ticks":cumulative_ticks}
