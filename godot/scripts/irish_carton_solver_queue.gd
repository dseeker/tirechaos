class_name IrishCartonSolverQueue
extends RefCounted
## Only actual source solver/body-enter records are accepted. Stable target
## and active solver step ownership; never steer, fabricate, or do physics.
var pending:Dictionary={}
var scheduled:Dictionary={}
func clear()->void:pending.clear();scheduled.clear()
func offer(step:int,body:CareerLightCarton,record:Dictionary)->void:
	var id:=str(body.target.get("target_id"))
	if id.is_empty() or step<0:return
	if not pending.has(step):pending[step]={}
	var batch:Dictionary=pending[step]
	if not batch.has(id):batch[id]={"body":body,"records":[]}
	var entry:Dictionary=batch[id]
	if entry.body!=body:return
	entry.records.append(record)
func schedule_due(active_step:int)->Array[int]:
	var due:Array[int]=[]
	for key in pending.keys():
		var step:=int(key)
		if step<=active_step and not scheduled.has(step):
			scheduled[step]=true;due.append(step)
	due.sort()
	return due
func take(step:int)->Dictionary:
	scheduled.erase(step)
	var batch:Dictionary=pending.get(step,{})
	pending.erase(step)
	return batch
static func _physical(record:Dictionary,snapshot:Dictionary,body:CareerLightCarton)->Dictionary:
	if record.get("kind")!="manifold" or snapshot.is_empty():return {}
	var actor:=record.get("actor") as RigidBody3D
	if not is_instance_valid(actor):return {}
	var point:Vector3=record.point
	var normal:Vector3=record.normal
	var impulse:Vector3=record.impulse
	var incoming:Vector3=record.incoming
	var before:Vector3=snapshot.body_before
	if not point.is_finite() or not normal.is_finite() or normal.length_squared()<.01 or not impulse.is_finite() or not incoming.is_finite() or not before.is_finite():return {}
	var relative:=incoming-before
	var j:=impulse.length()
	var reduced_mass:=body.mass*actor.mass/(body.mass+actor.mass)
	var energy:=.5*reduced_mass*relative.length_squared()
	# Exact inherited CareerLightCarton seam thresholds, unchanged.
	if relative.length()<1.2 or j<CareerLightCarton.MIN_IMPULSE or energy<CareerLightCarton.MIN_ENERGY:return {}
	var result:Dictionary={"impulse_ns":j,"evidence_type":"solver_manifold","relative_speed":relative.length(),"relative_energy_j":energy,"incoming":incoming,"actor":actor,"direct":bool(record.direct),"contact":point,"transform":snapshot.transform,"body_velocity":snapshot.body_velocity,"body_spin":snapshot.body_spin,"body_before":before,"body_spin_before":snapshot.body_spin_before,"tire_spin_before":record.tire_spin_before,"tire_spin":record.tire_spin,"tire_velocity":record.tire_velocity}
	return {"data":result,"source":record.source,"raw_normal":normal,"raw_impulse":impulse,"other_contact":record.other_contact}
static func _prefer(a:Dictionary,b:Dictionary)->bool:
	if b.is_empty():return true
	var x:Dictionary=a.data;var y:Dictionary=b.data
	if float(x.impulse_ns)!=float(y.impulse_ns):return float(x.impulse_ns)>float(y.impulse_ns)
	if bool(x.direct)!=bool(y.direct):return bool(x.direct)
	var p:Vector3=x.contact;var q:Vector3=y.contact
	if p.x!=q.x:return p.x<q.x
	if p.y!=q.y:return p.y<q.y
	if p.z!=q.z:return p.z<q.z
	return str(x.actor.name)<str(y.actor.name)
static func select(body:CareerLightCarton,step:int,records:Array)->Dictionary:
	# Same-tick actual body-owned direct state is mandatory. A missing
	# source callback must never be replaced by a guessed post motion.
	var snapshot:Dictionary=body.carton_solver_snapshot(step)
	var tire_best:Dictionary={};var carton_direct:Dictionary={};var carton_indirect:Dictionary={}
	for value in records:
		var record:Dictionary=value
		var candidate:=_physical(record,snapshot,body)
		if candidate.is_empty():continue
		if candidate.data.direct:
			if record.source=="tire":
				if _prefer(candidate,tire_best):tire_best=candidate
			elif _prefer(candidate,carton_direct):carton_direct=candidate
		elif _prefer(candidate,carton_indirect):carton_indirect=candidate
	# The actual tire-side direct manifold is authoritative when available;
	# paired carton-side delivery is a corroboration, not another hit.
	# If the tire-side witness is absent, the original genuine carton-side
	# direct source still qualifies through the exact inherited thresholds.
	var best:Dictionary=tire_best if not tire_best.is_empty() else carton_direct
	if not carton_indirect.is_empty() and _prefer(carton_indirect,best):best=carton_indirect
	return best
static func fallback(records:Array)->Dictionary:
	# Original genuine body-enter fallback, kept distinct from direct solver.
	# Stable actor choice only when no qualified real manifold exists.
	var best:Dictionary={}
	for value in records:
		var record:Dictionary=value
		if record.get("kind")!="body_enter" or not is_instance_valid(record.get("actor")):continue
		if best.is_empty() or (bool(record.direct) and not bool(best.direct)) or (bool(record.direct)==bool(best.direct) and str(record.actor.name)<str(best.actor.name)):best=record
	return best
