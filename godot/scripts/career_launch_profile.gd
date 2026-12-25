class_name CareerLaunchProfile
extends RefCounted
## Scale-aware launch staging; no steering, path rails or force cheats.
## Speeds are game design launch brackets, not manufacturer specifications.
static func speed_range(spec:Dictionary)->Vector2:
	var high:=float(spec.max_launch_speed)
	var low:=2.0
	match str(spec.id):
		"quarry_loader": high=7.0;low=.8
		"mining_truck": high=5.5;low=.6
		"ultra_mining_truck":high=4.0;low=.5
	return Vector2(low,high)
static func apparatus(spec:Dictionary)->String:
	var mass:=float(spec.mass)
	if mass<10.0:return "HAND RELEASE"
	if mass<120.0:return "ROLL RELEASE"
	if mass<300.0:return "ASSISTED RELEASE"
	return "HEAVY EQUIPMENT RELEASE"
static func required_center_height(world:MountainWorld,x:float,z:float,r:float,w:float,aim:float)->float:
	# Solve vertical support of the horizontal-axis cylinder against sampled
	# terrain across the whole footprint at the player's launch yaw. Retain the
	# underlying collision model and start location; we don't carve a lane.
	var result:=world.height(x,z)+r
	var forward:=Vector2(cos(aim),sin(aim))
	var axis:=Vector2(-sin(aim),cos(aim))
	for i in 13:
		var theta:float=lerpf(-PI*.5,PI*.5,float(i)/12.0)
		var lower:float=r*cos(theta)
		for j in [-.5,-.25,0.,.25,.5]:
			var p:=Vector2(x,z)+forward*r*sin(theta)+axis*w*float(j)
			result=maxf(result,world.height(p.x,p.y)+lower)
	return result
static func seated_y(world:MountainWorld,x:float,z:float,spec:Dictionary,aim:float)->float:
	var flat:=world.height(x,z)+float(spec.radius)
	var minimum:=required_center_height(world,x,z,float(spec.radius),float(spec.width),aim)
	# Keep the already validated small-tire release unchanged for tiny
	# support differences; nominal 12cm gap still has ample clearance.
	var correction:=maxf(0.0,minimum-flat-.018)
	return flat+.12+correction
static func motion_energy(mass:float,inertia:Vector3,velocity:Vector3,local_spin:Vector3)->Dictionary:
	# Real SI units. Inertia is explicit annular proxy in kg m².
	var translational:=.5*mass*velocity.length_squared()
	var rotational:=.5*(inertia.x*local_spin.x*local_spin.x+inertia.y*local_spin.y*local_spin.y+inertia.z*local_spin.z*local_spin.z)
	return {"mass_kg":mass,"translation_j":translational,"rotation_j":rotational,"total_j":translational+rotational,"momentum_ns":mass*velocity.length()}
static func launch_spin(speed:float,radius:float)->float:
	# Godot/Jolt per-project solver limit (default 47.124 rad/s). Setting it
	# during _ready is too late; don't change legacy physics globally.
	# High-speed small carcasses may initially slide as a real shove can.
	var limit:=float(ProjectSettings.get_setting("physics/jolt_physics_3d/limits/max_angular_velocity",47.12389))
	return minf(speed/maxf(radius,.001),limit)
static func displayed_energy(spec:Dictionary,inertia:Vector3,velocity:float)->String:
	var j:float=motion_energy(spec.mass,inertia,Vector3(velocity,0,0),Vector3(0,0,launch_spin(velocity,float(spec.radius)))).total_j
	return "%.1f kJ"%(j/1000.0) if j>=1000.0 else "%.1f J"%j
