class_name TireDeformableBody
extends RigidBody3D
## Read-only physics contact telemetry. Actual collision response remains
## Godot/Jolt's default rigid solver. No custom force integration.
var deformation:=TireContactDeformer.new()
# Optional next-gen DEM snow contact sink. No change to default tire response.
var snow_contact_sink:Callable
var everest_target_contact_sink:Callable
var snow_previous_velocity:=Vector3.ZERO
var snow_previous_angular:=Vector3.ZERO
# Read-only actual solver manifold for visual-only terrain effects.
var surface_manifolds:Array[Dictionary]=[]
# Bounded read-only real manifold cache; deferred destructible callbacks
# can query only recent measured tread contact, never a guessed approach.
var fitting_contact_tick:=0
var fitting_contact_manifolds:Dictionary={}
# Actual solver witness for the scored wildlife proxy replacement. The
# strongest contact is retained briefly across body_entered/deferred ordering.
var wildlife_witnesses:Dictionary={}
# Explicit QA-only paired direct solver source evidence, never score/motion.
var carton_cadence_forensic:=OS.get_cmdline_user_args().has("--irish-carton-cadence-forensic")
var carton_solver_queue_enabled:=false
# QA-only exact tire manifold/deformation input and output recorder.
var deformation_forensic:=OS.get_cmdline_user_args().has("--irish-tire-deformation-forensic")
var deformation_forensic_file:FileAccess
var deformation_forensic_ordinal:=0
var deformation_forensic_closed:=false
func _deformation_forensic_record(state:PhysicsDirectBodyState3D,raw:Array[Dictionary],used:Array[Dictionary])->void:
	if not deformation_forensic or deformation_forensic_closed:return
	if deformation_forensic_file==null:
		deformation_forensic_file=FileAccess.open("user://irish-tire-deformation-raw.jsonl",FileAccess.WRITE)
		if deformation_forensic_file==null:push_error("Cannot open actual raw deformation input trace");return
		deformation_forensic_file.store_line(JSON.stringify({"schema":1,"event":"session_start","scope":"actual original finite solver input order and deformation output; no score/motion changes"}))
	var derived:Array=[]
	for item in used:derived.append({"point":LabTrace.vec(item.point),"normal":LabTrace.vec(item.normal),"impulse":item.impulse})
	var pose:=deformation.snapshot()
	deformation_forensic_ordinal+=1
	deformation_forensic_file.store_line(JSON.stringify({"event":"actual_tire_deformation_callback","ordinal":deformation_forensic_ordinal,"engine_tick":Engine.get_physics_frames(),"process_frame":Engine.get_process_frames(),"active_step":_contact_clock_frame(),"actual_solver_contact_count":state.get_contact_count(),"raw_finite":raw,"used":derived,"dt":state.step,"mass":mass,"gravity":state.total_gravity.length(),"transform":[LabTrace.vec(state.transform.basis.x),LabTrace.vec(state.transform.basis.y),LabTrace.vec(state.transform.basis.z),LabTrace.vec(state.transform.origin)],"actual_deformation_point_a":LabTrace.vec(pose.point_a),"actual_deformation_point_b":LabTrace.vec(pose.point_b),"actual_deformation_patch_a":[pose.a.x,pose.a.y,pose.a.z,pose.a.w],"actual_deformation_patch_b":[pose.b.x,pose.b.y,pose.b.z,pose.b.w]}))
func close_deformation_forensic()->void:
	if deformation_forensic_closed:return
	deformation_forensic_closed=true
	if deformation_forensic_file!=null:
		deformation_forensic_file.store_line(JSON.stringify({"event":"session_end","actual_record_count":deformation_forensic_ordinal}))
		deformation_forensic_file.flush();deformation_forensic_file.close();deformation_forensic_file=null
func wildlife_contact_witness(target:Node)->Dictionary:
	if not is_instance_valid(target):return {}
	var witness:Dictionary=wildlife_witnesses.get(target.get_instance_id(),{})
	if witness.is_empty() or _contact_clock_frame()-int(witness.frame)>3:return {}
	return witness.duplicate()

func _contact_clock_frame()->int:
	return int(get_meta("irish_fixed_space_active_step",Engine.get_physics_frames()))

func _integrate_forces(state:PhysicsDirectBodyState3D) -> void:
	var contacts:Array[Dictionary]=[]
	var actual_raw:Array[Dictionary]=[]
	surface_manifolds.clear()
	fitting_contact_tick+=1
	for key in fitting_contact_manifolds.keys():
		if fitting_contact_tick-int(fitting_contact_manifolds[key].tick)>2:fitting_contact_manifolds.erase(key)
	var frame:=_contact_clock_frame()
	for id in wildlife_witnesses.keys():
		if frame-int(wildlife_witnesses[id].frame)>3:wildlife_witnesses.erase(id)
	var center:=state.transform.origin
	for i in state.get_contact_count():
		var point:=state.get_contact_local_position(i) # world, per class reference
		var normal:=state.get_contact_local_normal(i)
		var impulse:=state.get_contact_impulse(i)
		if carton_cadence_forensic or carton_solver_queue_enabled:
			var carton:=state.get_contact_collider_object(i) as CareerLightCarton
			if is_instance_valid(carton) and carton_solver_queue_enabled and carton.solver_queue_enabled:
				carton.offer_tire_solver_manifold(self,state,i)
			if is_instance_valid(carton) and carton.cadence_forensic:
				carton._cadence("tire_manifold",{"index":i,"actual_tire_body_position":LabTrace.vec(center),"tire_velocity":LabTrace.vec(state.linear_velocity),"tire_angular":LabTrace.vec(state.angular_velocity),"tire_previous_velocity":LabTrace.vec(snow_previous_velocity),"tire_previous_angular":LabTrace.vec(snow_previous_angular),"carton_actual_velocity":LabTrace.vec(carton.linear_velocity),"carton_actual_angular":LabTrace.vec(carton.angular_velocity),"carton_previous_velocity":LabTrace.vec(carton.previous_velocity),"carton_mass_kg":carton.mass,"tire_point":LabTrace.vec(point),"carton_point":LabTrace.vec(state.get_contact_collider_position(i)),"raw_normal":LabTrace.vec(normal),"actual_impulse":LabTrace.vec(impulse),"actual_impulse_length_ns":impulse.length(),"actual_state_step":state.step})
		if not point.is_finite() or not normal.is_finite() or not impulse.is_finite(): continue
		if deformation_forensic and not deformation_forensic_closed:
			var other:=state.get_contact_collider_position(i)
			var collider:=state.get_contact_collider_object(i) as Node
			actual_raw.append({"original_index":i,"collider":str(collider.name) if is_instance_valid(collider) else "","collider_class":collider.get_class() if is_instance_valid(collider) else "","point":LabTrace.vec(point),"other_point":LabTrace.vec(other) if other.is_finite() else [],"normal":LabTrace.vec(normal),"impulse":LabTrace.vec(impulse),"shape":state.get_contact_local_shape(i),"other_shape":state.get_contact_collider_shape(i)})
		var offset:=point-center
		if normal.length_squared()<0.01 or offset.length_squared()<0.000001: continue
		normal=normal.normalized()
		# Jolt returns the contact normal globally. Orient outward toward the
		# manifold position; this avoids depending on backend normal sign.
		if normal.dot(offset)<0.0: normal=-normal
		var j:=absf(impulse.dot(normal))
		if j>0.00001:
			var collider:=state.get_contact_collider_object(i)
			if is_instance_valid(collider):
				if get_meta("mechanical_fitting_id","stock")=="ice_studs":
					var local:Vector3=state.transform.basis.inverse()*offset
					var normal_local:Vector3=state.transform.basis.inverse()*normal
					# A cylindrical collision proxy often reports its rim edge at
					# +/- half width even on a tread-on-wall hit. Require a radial
					# normal, not the sidewall axis, and actual outer tread radius.
					var tread:=Vector2(local.x,local.y).length()>=deformation.radius*.75 and absf(local.z)<=deformation.width*.55 and absf(normal_local.z)<.35
					var approach:=maxf(0.,(snow_previous_velocity+snow_previous_angular.cross(offset)).dot(normal))
					if tread and approach>0.0:
						var k:=collider.get_instance_id();var work:=.5*j*approach
						var old:Dictionary=fitting_contact_manifolds.get(k,{})
						if old.is_empty() or work>=float(old.normal_work_j):fitting_contact_manifolds[k]={"tick":fitting_contact_tick,"impulse_ns":j,"normal_approach_mps":approach,"normal_work_j":work,"point":point,"tread_contact":true}
				if collider.is_in_group("wildlife_proxy"):
					var id:int=collider.get_instance_id()
					var old:Dictionary=wildlife_witnesses.get(id,{})
					if old.is_empty() or int(old.frame)!=frame or j>float(old.solver_impulse_ns):
						wildlife_witnesses[id]={"frame":frame,"contact":point,"normal":normal,"incoming":snow_previous_velocity,"solver_after":state.linear_velocity,"solver_impulse":impulse,"solver_impulse_ns":j,"normal_slip":snow_previous_velocity.dot(normal)}
				var slip:float=maxf((state.linear_velocity+state.angular_velocity.cross(offset)).slide(normal).length(),(snow_previous_velocity+snow_previous_angular.cross(offset)).slide(normal).length())
				if collider is StaticBody3D:
					surface_manifolds.append({"collider":collider,"point":point,"incoming":snow_previous_velocity,"velocity":state.linear_velocity,"impulse":j,"slip":slip,"dt":state.step})
				if snow_contact_sink.is_valid() and collider.is_in_group("everest_snow_surface"):
					snow_contact_sink.call(point,snow_previous_velocity,j,mass,deformation.radius,state.step,state.linear_velocity,deformation.width,slip)
				if everest_target_contact_sink.is_valid() and collider.is_in_group("everest_nextgen_target"):
					everest_target_contact_sink.call(collider,point,snow_previous_velocity,j)
			contacts.append({"point":point,"normal":normal,"impulse":j})
	deformation.advance(state.transform,contacts,mass,state.total_gravity.length(),state.step)
	if deformation_forensic:_deformation_forensic_record(state,actual_raw,contacts)

	snow_previous_velocity=state.linear_velocity
	snow_previous_angular=state.angular_velocity

func fitting_tread_evidence(body:Node)->Dictionary:
	if not is_instance_valid(body):return {}
	var measured:Dictionary=fitting_contact_manifolds.get(body.get_instance_id(),{})
	if measured.is_empty() or fitting_contact_tick-int(measured.tick)>2:return {}
	return measured.duplicate(true)
