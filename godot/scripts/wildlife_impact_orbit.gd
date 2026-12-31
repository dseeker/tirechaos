class_name WildlifeImpactOrbit
extends RefCounted
## Unscaled four-second shot around the real animal body and tire impact.
## This does not move/freeze either physical body. Existing camera director
## is resumed in chase mode once the orbit expires.
const DURATION:=4.0
const SLOW_FACTOR:=0.30
var target: DescentTarget
var elapsed:=0.0
var physics_previous_elapsed:=0.0
var physics_elapsed_ticks:=0
var active:=false
var center:=Vector3.ZERO
var contact_point:=Vector3.ZERO
var start_angle:=0.0
var direction_sign:=1.0
var last_focus:=Vector3.ZERO

func start(animal: DescentTarget, point: Vector3, cam: DescentCamera, incoming: Vector3) -> void:
	target=animal
	contact_point=point
	center=animal.global_position
	last_focus=center
	var angle_axis:=cam.global_position-center
	start_angle=atan2(angle_axis.z,angle_axis.x)
	direction_sign=1.0 if Vector3(cos(start_angle),0,sin(start_angle)).cross(incoming).y>=0 else -1.0
	elapsed=0.0
	physics_previous_elapsed=0.0
	physics_elapsed_ticks=0
	active=true
	cam.water_shot=false
	cam.water_cooldown=0.0
	cam.shot=DescentCamera.Shot.HERO
	cam.shot_age=0.0

func update(dt: float,cam: DescentCamera,tire_position: Vector3,world: MountainWorld) -> bool:
	if not active: return false
	elapsed=minf(DURATION,elapsed+maxf(0.0,dt))
	_render_pose(dt,cam,tire_position,world,elapsed)
	if elapsed>=DURATION:
		finish(cam)
		return false
	return true

func step_physics_clock(real_step:float)->void:
	if not active:return
	physics_previous_elapsed=elapsed
	physics_elapsed_ticks+=1
	elapsed=minf(DURATION,float(physics_elapsed_ticks)*real_step)

func render_physics_pose(dt:float,cam:DescentCamera,tire_position:Vector3,world:MountainWorld,fraction:float)->void:
	if not active:return
	_render_pose(dt,cam,tire_position,world,lerpf(physics_previous_elapsed,elapsed,clampf(fraction,0.,1.)))

func _render_pose(dt:float,cam:DescentCamera,tire_position:Vector3,world:MountainWorld,visual_elapsed:float)->void:
	var phase:=visual_elapsed/DURATION
	var live:=center
	if is_instance_valid(target):
		live=target.ragdoll.center_world() if is_instance_valid(target.ragdoll) else target.global_position
	# Keep the animal centered while including nearby rebounding tire. Ease
	# attention toward the tire at the end before handing over to chase.
	var near_tire:=tire_position.distance_to(live)
	var blend:=0.26+smoothstep(0.72,1.0,phase)*0.60
	var desired_focus:=live.lerp(tire_position,blend) if near_tire<16.0 or phase>0.72 else live
	center=center.lerp(desired_focus,1.0-exp(-dt*5.5))
	last_focus=center
	var angle:=start_angle+direction_sign*lerpf(0.0,0.55 if cam.reduce_motion else 2.2,smoothstep(0.0,1.0,phase))
	var size: float=DescentTarget.ANIMAL_SIZES[target.kind-3].length() if is_instance_valid(target) else 2.3
	# True 50–80 mm detail optics need more camera-to-subject distance
	# than the previous arbitrary 45–63 degree FOV. Widen only as needed
	# for a nearby rebounding tire; follow the animal until handoff.
	var paired:=near_tire<8.5
	var lens_mm:=lerpf(72.0,50.0,smoothstep(1.7,7.8,near_tire)) if paired else 68.0
	lens_mm=lerpf(lens_mm,50.0,smoothstep(.72,1.0,phase))
	var span:=size+minf(near_tire,8.5)*.8 if paired or phase>.72 else size
	var radius:=clampf(3.0+span*1.50,5.2,16.0)
	var dest:=center+Vector3(cos(angle)*radius,1.4+size*.42+minf(near_tire,10.0)*.10,sin(angle)*radius)
	dest.y=maxf(dest.y,world.height(dest.x,dest.z)+0.8)
	var ray:=PhysicsRayQueryParameters3D.create(center+Vector3.UP*0.3,dest,1)
	var obstruction:=cam.get_world_3d().direct_space_state.intersect_ray(ray)
	if not obstruction.is_empty(): dest=obstruction.position+Vector3.UP*0.72
	var smooth:=1.0-exp(-dt*7.5)
	cam.global_position=cam.global_position.lerp(dest,smooth)
	cam.global_position.y=maxf(cam.global_position.y,world.height(cam.global_position.x,cam.global_position.z)+0.66)
	# Resolve actual final smoothed eye against the intended live subject,
	# not necessarily the tire when this is an intentional wildlife closeup.
	var focus_subject:=live.lerp(tire_position,smoothstep(.71,1.0,phase)*.92)
	cam.ensure_subject_visible(world,focus_subject,maxf(.25,size*.25))
	cam.focal=center
	if cam.global_position.distance_to(center)>0.1: cam.look_at(center)
	cam.shot=DescentCamera.Shot.HERO
	cam.initialized=true
	cam.apply_cinematic_lens(dt,world,lens_mm,2.4,focus_subject,false,"WILDLIFE_ORBIT_DETAIL")
	# Composition remains a real orbit. Prioritize the moving subject, then
	# rack and hand off to the tire before the four-second clock expires.
	cam.ensure_framed(focus_subject)

func finish(cam: DescentCamera) -> void:
	active=false
	target=null
	cam.hit_time=0.0
	cam.water_shot=false
	cam.post_hit_chase=2.0
	cam.shot_age=99.0
	cam.shot=DescentCamera.Shot.CHASE
	cam.initialized=true

func reset() -> void:
	active=false
	target=null
	elapsed=0.0
	physics_previous_elapsed=0.0
	physics_elapsed_ticks=0
