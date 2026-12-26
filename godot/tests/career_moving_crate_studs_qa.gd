extends SceneTree
## Actual finite Jolt tire and crate, centered isolated impacts near the
## stock 24J gate. DEV context is a deliberate read-only eligibility fixture.
const Prop=preload("res://scripts/career_movable_prop.gd")
const Runtime=preload("res://scripts/career_runtime.gd")
var checks:=0
var fails:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+msg);if not ok:fails+=1
func strike(studs:bool,sidewall:bool,barrel:bool,scored:=false)->Dictionary:
	var host:=Node3D.new();root.add_child(host);var debris:=Node3D.new();host.add_child(debris)
	var p:=Prop.new();p.setup(barrel,StandardMaterial3D.new());p.gravity_scale=0.;p.linear_damp=0.;p.angular_damp=0.;host.add_child(p)
	var rt:=Runtime.new()
	if scored:
		# Genuine profile qualification fixture, not a naturally played campaign.
		for stage in range(6):
			var a:=rt.progress.begin_attempt(stage,"child_bike",Runtime.Progress.Mode.CAREER)
			if not a.is_empty():rt.progress.finish_attempt(a.serial,ceili(1.15*Runtime.Progress.target_for(stage)),false,"RUN COMPLETE",10)
		rt.read_only=true;rt.select(4);rt.progress.select_fitting_preference("mini_car",1)
	else:
		rt.setup_exploration();rt.set_developer_livery_preview(true);rt.select(4)
		if studs:rt.choose_fitting_preference(rt.selected_id,1)
	var spec:=rt.spec();var tire:=TireDeformableBody.new();tire.freeze=true;tire.gravity_scale=0.;tire.linear_damp=0.;tire.angular_damp=0.;tire.continuous_cd=true;tire.contact_monitor=true;tire.max_contacts_reported=16;tire.collision_layer=4;tire.collision_mask=2
	var shape:=CollisionShape3D.new();var cylinder:=CylinderShape3D.new();cylinder.radius=spec.radius;cylinder.height=spec.width;shape.shape=cylinder;shape.rotation.x=PI*.5;tire.add_child(shape)
	tire.position=Vector3(-float(spec.radius)-1.0,0.,0.);if sidewall:tire.rotation.y=PI*.5
	tire.deformation.configure(spec,0);host.add_child(tire)
	check(rt.begin(0) and rt.install_ready_fitting(tire,null,spec,"DIRT"),"actual frozen test body installed and attempt locked")
	p.bind_sources(tire,debris);p.park(false)
	var contacts:Array[Dictionary]=[];var releases:Array[Dictionary]=[]
	p.solver_contact.connect(func(data:Dictionary):
		var gate:=p.fracture_gate(data,rt)
		var witness:=tire.fitting_tread_evidence(p)
		var wrong_point:=data.duplicate();wrong_point.contact=Vector3(data.contact)+Vector3(10,0,0)
		var indirect:=data.duplicate();indirect.direct=false
		var not_solver:=data.duplicate();not_solver.evidence_type="approach_only"
		var rejects_other:bool=not p.fracture_gate(wrong_point,rt).stud_assisted and not p.fracture_gate(indirect,rt).stud_assisted and not p.fracture_gate(not_solver,rt).stud_assisted
		contacts.append({"gate":gate.duplicate(true),"witness":witness.duplicate(true),"evidence_type":data.evidence_type,"body_after":data.body_after.length(),"raw_impulse":data.impulse_ns,"raw_energy":data.relative_energy_j,"rejects_other":rejects_other})
		if gate.fractured:
			var release:=p.fracture(data,debris,rt)
			if not release.is_empty():releases.append(release)
	)
	# Choose centered nominal relative translational energy 23J from the
	# real fitted or stock reduced mass. Actual solver samples determine
	# qualification; no synthetic contact or energy value is sent to gate.
	var reduced:=p.mass*tire.mass/(p.mass+tire.mass);var speed:=sqrt(46./reduced)
	await physics_frame;tire.freeze=false;tire.linear_velocity=Vector3(speed,0,0)
	for i in 150:
		await physics_frame
		if not contacts.is_empty() and i>70:break
	var out:Dictionary={"studs":studs,"sidewall":sidewall,"barrel":barrel,"speed_mps":speed,"tire_mass_kg":tire.mass,"contacts":contacts.size(),"retired":p.retired,"dent_count":p.dents.size(),"fragments":debris.get_child_count(),"body_displacement":p.position.length(),"recordless":rt.fitting_recordless()}
	if not contacts.is_empty():out.merge(contacts[0],true)
	if not releases.is_empty():
		var r:=releases[0];out["fragment_mass"]=r.mass_kg;out["momentum_error"]=r.momentum_error_ns;out["body_energy"]=r.body_energy_j;out["fragment_energy"]=r.fragment_energy_j
	print("ACTUAL NEAR-THRESHOLD PROP ",JSON.stringify(out))
	host.queue_free();await process_frame;return out
func run()->void:
	check(ProjectSettings.get_setting("physics/3d/physics_engine")=="Jolt Physics","actual Jolt backend")
	var stock:=await strike(false,false,false)
	var studs:=await strike(true,false,false)
	var side:=await strike(true,true,false)
	var barrel:=await strike(true,false,true)
	var scored:=await strike(true,false,false,true)
	check(stock.contacts>0 and stock.raw_impulse>=9. and stock.raw_energy>=21.6 and stock.raw_energy<24. and not stock.retired and not stock.gate.stud_assisted,"stock near-threshold actual crate-panel impact displaces crate without fracture")
	check(studs.contacts>0 and studs.raw_impulse>=9. and studs.raw_energy>=21.6 and studs.raw_energy<24. and not studs.witness.is_empty() and studs.gate.stud_assisted and not studs.gate.stock_qualified,"actual studs radial tread witness qualifies near-threshold brittle crate only")
	check(studs.retired and studs.fragments==6 and absf(studs.fragment_mass-Prop.CRATE_MASS)<.0001 and studs.momentum_error<.001 and absf(studs.body_energy-studs.fragment_energy)<.02,"actual stud-assisted crate panels inherit solver mass, momentum and energy")
	check(is_equal_approx(studs.raw_energy,studs.gate.relative_energy_j) and is_equal_approx(studs.raw_impulse,studs.gate.impulse_ns) and not studs.gate.stock_qualified,"stud gate changes threshold not measured energy/impulse or stock score classification")
	check(studs.rejects_other,"same real contact denied stud assist with wrong point, indirect actor or non-solver evidence")
	check(side.contacts>0 and side.witness.is_empty() and not side.gate.stud_assisted and not side.retired,"actual sidewall with stud fitting cannot lower crate threshold")
	check(barrel.contacts>0 and barrel.dent_count>0 and not barrel.gate.stud_assisted and not barrel.retired and barrel.fragments==0,"actual barrel dents normally, no stud fracture assist")
	check(scored.contacts>0 and not scored.recordless and is_equal_approx(scored.tire_mass_kg,stock.tire_mass_kg) and not scored.gate.stud_assisted and not scored.retired,"scored mode ignores saved fitting preference and retains actual stock impact gate")
	var r:=Runtime.new();r.setup_exploration();r.set_developer_livery_preview(true);r.select(4);r.choose_fitting_preference("mini_car",1);check(r.progress.records.is_empty(),"read-only fixture never generates earned score or medal")
	print("MOVING CRATE STUDS QA ",checks," checks, ",fails," failures")
	quit(0 if fails==0 else 1)
