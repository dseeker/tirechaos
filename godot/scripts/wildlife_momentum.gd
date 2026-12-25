class_name WildlifeMomentum
extends RefCounted
## Analytic two-body impulse applied at a real tire/animal proxy contact.
## The animal is articulated only after its scored proxy is disabled. Thus
## the static proxy's solver response must be replaced, not added a second time.
static func contact(tire_center: Vector3, target: DescentTarget, relative: Vector3) -> Dictionary:
	var size: Vector3=DescentTarget.ANIMAL_SIZES[target.kind-3]
	var local_center:=Vector3(0,size.y*0.5-0.53,0)
	var local_tire:=target.to_local(tire_center)-local_center
	var half:=size*0.5
	var closest:=Vector3(clampf(local_tire.x,-half.x,half.x),clampf(local_tire.y,-half.y,half.y),clampf(local_tire.z,-half.z,half.z))
	var point:=target.to_global(local_center+closest)
	var toward:=point-tire_center
	var approach:=Vector3(relative.x,0,relative.z)
	if approach.length_squared()<0.0001: approach=relative
	var planar:=Vector3(toward.x,0,toward.z)
	if planar.length_squared()<0.0001 or planar.dot(approach)<=0.001:
		planar=approach
	# A round tire contacting below the torso imparts a slight upward component
	# to the animal. This is part of the same opposed impulse, not free lift.
	var torso:=target.to_global(local_center)
	var rise:=clampf((torso.y-tire_center.y)*0.25,-0.10,0.22)
	var n: Vector3=(planar.normalized()+Vector3.UP*rise).normalized()
	if relative.dot(n)<=0.01: n=relative.normalized()
	return {"normal":n,"point":point}

static func solve(m_tire: float,m_animal: float,v_tire: Vector3,v_animal: Vector3,n: Vector3,restitution: float) -> Dictionary:
	var normal:=n.normalized()
	var relative:=v_tire-v_animal
	var closing:=maxf(0.0,relative.dot(normal))
	var e:=clampf(restitution,0.0,0.95)
	var inverse_mass:=1.0/m_tire+1.0/m_animal
	var impulse:=normal*((1.0+e)*closing/inverse_mass)
	var after_tire:=v_tire-impulse/m_tire
	var after_animal:=v_animal+impulse/m_animal
	var p_before:=m_tire*v_tire+m_animal*v_animal
	var p_after:=m_tire*after_tire+m_animal*after_animal
	var k_before:=0.5*(m_tire*v_tire.length_squared()+m_animal*v_animal.length_squared())
	var k_after:=0.5*(m_tire*after_tire.length_squared()+m_animal*after_animal.length_squared())
	return {"tire_mass":m_tire,"animal_mass":m_animal,"tire_before":v_tire,"animal_before":v_animal,
		"tire_after":after_tire,"animal_after":after_animal,"normal":normal,"impulse":impulse,
		"closing_speed":closing,"restitution":e,"separation_speed":(after_animal-after_tire).dot(normal),
		"momentum_error":p_before.distance_to(p_after),"energy_before_j":k_before,"energy_after_j":k_after}
