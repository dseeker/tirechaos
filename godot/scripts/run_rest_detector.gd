class_name RunRestDetector
extends RefCounted
## Physical settle detector shared by authored mountains and geographic Swiss Alps/Everest.
## No position/elapsed-run threshold. Requires supported body or Jolt sleep,
## low translational AND rim speed, and bounded position drift over two seconds.
## A tire creeping slowly, still rotating, bouncing or passing its apex is not rest.
const LINEAR_LIMIT:=0.18 # m/s
const RIM_LIMIT:=0.18 # m/s; scale angular motion by actual carcass radius
const DRIFT_LIMIT:=0.08 # metres over full rest interval, not per-tick displacement
const HOLD_SECONDS:=2.0
var duration:=0.0
var anchor:=Vector3.ZERO
var drift:=0.0
var linear_speed:=0.0
var rim_speed:=0.0
var supported:=false
var sleeping:=false

func reset()->void:
	duration=0.0
	anchor=Vector3.ZERO
	drift=0.0
	linear_speed=0.0
	rim_speed=0.0
	supported=false
	sleeping=false

func step(position:Vector3,velocity:Vector3,angular_velocity:Vector3,radius:float,has_support:bool,is_sleeping:bool,delta:float)->bool:
	linear_speed=velocity.length()
	rim_speed=angular_velocity.length()*maxf(radius,0.01)
	supported=has_support
	sleeping=is_sleeping
	if not position.is_finite() or not velocity.is_finite() or not angular_velocity.is_finite() or not (has_support or is_sleeping) or linear_speed>LINEAR_LIMIT or rim_speed>RIM_LIMIT:
		duration=0.0
		drift=0.0
		return false
	if duration==0.0:anchor=position
	drift=position.distance_to(anchor)
	if drift>DRIFT_LIMIT:
		anchor=position
		duration=0.0
		drift=0.0
		return false
	duration+=delta
	return duration>=HOLD_SECONDS

func observe(body:RigidBody3D,radius:float,delta:float,fluid_support:=false)->bool:
	return step(body.global_position,body.linear_velocity,body.angular_velocity,radius,body.get_contact_count()>0 or fluid_support,body.sleeping,delta)

func snapshot()->Dictionary:
	return {"rest_seconds":duration,"rest_drift_m":drift,"linear_mps":linear_speed,"rim_mps":rim_speed,"supported":supported,"sleeping":sleeping}
