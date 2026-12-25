class_name CareerImpactProfile
extends RefCounted
## Finite-mass direct prop break approximation. Replaces the static collision
## proxy with a moving fragment aggregate. It is not a contact/fracture FEA.
## Initial translational momentum conserved; debris spread uses part of the
## lost kinetic energy rather than magical speed independent of mass.
static func solve(mass:float,before:Vector3,normal:Vector3,fragment_masses:Array[float])->Dictionary:
	if mass<=0 or fragment_masses.is_empty():return {}
	var aggregate:=0.0
	for m in fragment_masses:aggregate+=maxf(m,0.0)
	if aggregate<=0:return {}
	var n:=normal.normalized()
	if n.is_zero_approx() or before.dot(n)<=0:n=before.normalized()
	var vn:=maxf(0.0,before.dot(n))
	var restitution:=.22
	var impulse:=n*((1.0+restitution)*vn/(1.0/mass+1.0/aggregate))
	var tire_after:=before-impulse/mass
	var common:=impulse/aggregate
	var initial_energy:=.5*mass*before.length_squared()
	var common_energy:=.5*aggregate*common.length_squared()
	var tire_energy:=.5*mass*tire_after.length_squared()
	var available:=maxf(0.0,initial_energy-tire_energy-common_energy)
	var spread:Array[Vector3]=[]
	var mean:=Vector3.ZERO
	var side:=n.cross(Vector3.UP).normalized()
	if side.is_zero_approx():side=Vector3.RIGHT
	var vertical:=side.cross(n).normalized()
	for i in fragment_masses.size():
		var a:=float(i)*2.39996323
		var extra:=side*cos(a)+vertical*sin(a)
		spread.append(extra)
		mean+=fragment_masses[i]*extra
	mean/=aggregate
	var spread_energy:=0.0
	for i in spread.size():
		spread[i]-=mean
		spread_energy+=.5*fragment_masses[i]*spread[i].length_squared()
	var scale:=sqrt(.22*available/maxf(spread_energy,.00001))
	var fragment_velocities:Array[Vector3]=[]
	var momentum_after:=tire_after*mass
	var after_energy:=tire_energy
	for i in spread.size():
		var velocity:=common+spread[i]*scale
		fragment_velocities.append(velocity)
		momentum_after+=velocity*fragment_masses[i]
		after_energy+=.5*fragment_masses[i]*velocity.length_squared()
	return {"tire_mass_kg":mass,"fragment_mass_kg":aggregate,
		"tire_before":before,"tire_after":tire_after,"impulse":impulse,"normal":n,
		"fragment_velocities":fragment_velocities,"initial_translation_j":initial_energy,
		"post_translation_j":after_energy,"momentum_error_ns":(momentum_after-before*mass).length()}
