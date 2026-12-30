class_name FirstCareerImpactFeedback
extends RefCounted
## Pure presentation eligibility. No collision, impulse, scoring or target writes.
const AUDIO_ATTENTION_DB:float=2.5
const MIN_RELATIVE_SPEED_MPS:float=1.8
const MIN_IMPULSE_NS:float=.07
const MIN_SPECIFIC_IMPULSE_MPS:float=.45
const MIN_RELATIVE_ENERGY_J:float=.15
static func enabled()->bool:
	return ExperimentalFeatures.runtime_requested(&"first_career_impact_feedback")
static func context(requested:bool,stage:int,clean:bool,tire_id:String,running:bool,paused:bool,used:bool,manual_camera:int,reduce_motion:bool,slow_allowed:bool,camera_busy:bool,cooldown:float,previous_auto:int)->bool:
	return requested and stage==0 and clean and tire_id=="child_bike" and running and not paused and not used and manual_camera==0 and not reduce_motion and slow_allowed and not camera_busy and cooldown<=0. and previous_auto==0
static func accepted_contact(new_hit:bool,direct:bool,same_actor:bool,evidence:String,speed:float,impulse:float,energy:float,mass:float,point:Vector3,incoming:Vector3)->bool:
	if not new_hit or not direct or not same_actor or evidence not in ["solver_manifold","solver_body_delta"]:return false
	if not is_finite(speed) or not is_finite(impulse) or not is_finite(energy) or not is_finite(mass) or not point.is_finite() or not incoming.is_finite() or mass<=0. or incoming.length()<.1:return false
	return speed>=MIN_RELATIVE_SPEED_MPS and impulse>=MIN_IMPULSE_NS and energy>=MIN_RELATIVE_ENERGY_J and impulse/mass>=MIN_SPECIFIC_IMPULSE_MPS
