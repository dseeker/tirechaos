extends SceneTree
## Small actual Jolt launch/rolling/contact fixture. Qualification history
## is deterministic profile evidence, not a claimed natural career clear.
const Runtime=preload("res://scripts/career_runtime.gd")
const P=Runtime.Progress
class ProbeBody extends TireDeformableBody:
	var measured_inverse_mass:=0.0
	var measured_inverse_inertia:=Vector3.ZERO
	func _integrate_forces(state:PhysicsDirectBodyState3D)->void:
		super(state)
		measured_inverse_mass=state.inverse_mass
		measured_inverse_inertia=state.inverse_inertia
var checks:=0
var fails:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label);if not ok:fails+=1
func qualify(p:P)->void:
	for stage in range(6):
		var a:=p.begin_attempt(stage,"child_bike",P.Mode.CAREER)
		if not a.is_empty():p.finish_attempt(a.serial,ceili(1.15*P.target_for(stage)),false,"RUN COMPLETE",10)
func fixed_box(host:Node3D,name_text:String,pos:Vector3,extent:Vector3)->StaticBody3D:
	var body:=StaticBody3D.new();body.name=name_text;body.position=pos;body.collision_layer=1;body.collision_mask=4
	var shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=extent;shape.shape=box;body.add_child(shape);host.add_child(body);return body
func make_body(host:Node3D,r:Runtime,s:Dictionary)->ProbeBody:
	var b:=ProbeBody.new();b.freeze=true;b.collision_layer=4;b.collision_mask=1;b.contact_monitor=true;b.max_contacts_reported=16;b.continuous_cd=true;b.position=Vector3(-1.6,float(s.radius)+.04,0)
	b.linear_damp=.035;b.angular_damp=.035;b.deformation.configure(s,0)
	var collider:=CollisionShape3D.new();var shell:=CylinderShape3D.new();shell.radius=s.radius;shell.height=s.width;collider.shape=shell;collider.rotation.x=PI*.5;b.add_child(collider)
	var m:=MeshInstance3D.new();m.mesh=Runtime.Art.build(s,64);m.material_override=Runtime.livery_material(s,r.livery_for());b.add_child(m);host.add_child(b)
	check(r.install_ready_fitting(b,m,s,"ICE"),"actual frozen solver body accepts revalidated fitting")
	return b
func run()->void:
	check(ProjectSettings.get_setting("physics/3d/physics_engine")=="Jolt Physics","fixture uses Jolt Physics")
	var host:=Node3D.new();root.add_child(host)
	fixed_box(host,"Floor",Vector3(0,-.5,0),Vector3(12,1,6));var crate:=fixed_box(host,"BrittleCrateFixture",Vector3(-.25,1.0,0),Vector3(.30,2.,5.))
	var r:=Runtime.new();qualify(r.progress);check(r.progress.mastery_unlocked(),"eligibility fixture has full genuine profile clean medals")
	check(r.progress.select_fitting_preference("child_bike",2),"earned fitting preference selected")
	var stock:=r.stock_spec();check(r.spec()==stock and r.resolved_fitting_id()=="stock","scored clean mode preserves bit-exact stock spec")
	check(r.set_mode(P.Mode.MASTERY) and r.spec()==stock and r.resolved_fitting_id()=="stock","scored mastery still stock")
	var neutral:=make_body(host,r,stock);check(is_equal_approx(neutral.mass,float(stock.mass)) and neutral.inertia==Runtime.ring_inertia(stock) and is_equal_approx(neutral.physics_material_override.bounce,float(stock.bounce)) and not neutral.get_child(1).has_node("MechanicalFitting"),"scored actual frozen body retains stock mass/inertia/restitution and no fitting overlay")
	neutral.queue_free();await process_frame
	check(r.set_mode(P.Mode.PRACTICE) and r.resolved_fitting_id()=="ice_studs","recordless practice resolves class-specific studs")
	var fitted:=r.spec();var expected_mass:=float(stock.mass)*1.035;var expected_inertia:=Runtime.ring_inertia(stock)+Vector3(.5*float(stock.mass)*.035*pow(float(stock.radius),2.)+float(stock.mass)*.035*pow(float(stock.width),2.)/12.,.5*float(stock.mass)*.035*pow(float(stock.radius),2.)+float(stock.mass)*.035*pow(float(stock.width),2.)/12.,float(stock.mass)*.035*pow(float(stock.radius),2.))
	check(absf(float(fitted.mass)-expected_mass)<1e-6 and r.fitted_inertia(fitted).distance_to(expected_inertia)<1e-6,"fitted mass and exterior ring inertia computed once")
	var b:=make_body(host,r,fitted);var mesh:=b.get_child(1) as MeshInstance3D
	check(mesh.has_node("MechanicalFitting") and mesh.get_node("MechanicalFitting").get_child_count()>0,"actual roll mesh carries class-specific stud geometry")
	check(is_equal_approx(b.physics_material_override.bounce,float(stock.bounce)*.94) and is_equal_approx(b.physics_material_override.friction,float(stock.friction)*1.48),"actual material restitution and ice friction adjusted")
	check(r.begin(0) and r.resolved_fitting_id()=="ice_studs","launch locks revalidated fitting token")
	check(not r.choose_fitting_preference("child_bike",0) and not r.set_developer_livery_preview(false),"midroll fitting or DEV context selection denied")
	r.temporary_fittings["child_bike"]=0;check(r.resolved_fitting_id()=="ice_studs","attempt token prevents mutable preference from changing current fitting")
	check(r.install_ready_fitting(b,mesh,r.spec(),"ICE"),"actual launch revalidates matching frozen installed fitting")
	b.freeze=false;b.linear_velocity=Vector3(6,0,0);b.angular_velocity=Vector3(0,0,-6./float(fitted.radius))
	check(not r.install_ready_fitting(b,mesh,r.spec(),"ICE"),"no mass/inertia mutation on released body")
	var initial:=b.position;var evidence:Dictionary={};var changed_grip:=false
	for tick in range(180):
		await physics_frame
		if not changed_grip and b.position.x>-.8:
			changed_grip=r.update_rolling_fitting_grip(b,"DIRT",float(stock.friction))
			check(changed_grip and is_equal_approx(b.physics_material_override.friction,float(stock.friction)*.94),"actual rolling body material follows dirt grip, replacing ice multiplier")
		var hit:=b.fitting_tread_evidence(crate)
		if not hit.is_empty():evidence=hit;break
	check(b.position.distance_to(initial)>.3 and b.linear_velocity.is_finite(),"actual Jolt tire moves from release")
	check(absf(b.measured_inverse_mass-1./expected_mass)<.001 and b.measured_inverse_inertia.distance_to(Vector3(1./expected_inertia.x,1./expected_inertia.y,1./expected_inertia.z))<.05,"direct Jolt state reports actual fitted inverse mass and inertia post launch")
	print("ACTUAL FITTING SOLVER measurement mass=",1./b.measured_inverse_mass," inertia=",Vector3(1./b.measured_inverse_inertia.x,1./b.measured_inverse_inertia.y,1./b.measured_inverse_inertia.z)," bounce=",b.physics_material_override.bounce," friction=",b.physics_material_override.friction," pos=",b.position)
	check(not evidence.is_empty() and evidence.tread_contact and evidence.impulse_ns>0 and evidence.normal_work_j>0,"actual Jolt brittle-crate tread patch records positive impulse and normal work estimate")
	print("ACTUAL FITTING CONTACT ",evidence)
	check(is_equal_approx(r.fitting_yield("brittle_wood",true),.9) and is_equal_approx(r.fitting_yield("brittle_wood",false),1.) and is_equal_approx(r.fitting_yield("animal",true),1.) and is_equal_approx(r.fitting_yield("stone",true),1.),"stud-only brittle tread yield gate excludes animals, stone and non-tread")
	if not evidence.is_empty():
		var measured:=float(evidence.normal_work_j);var standard_yield:=measured*1.04
		check(r.brittle_fitting_yield(standard_yield,measured,evidence,"brittle_wood",true)<standard_yield and r.brittle_fitting_yield(standard_yield,measured,evidence,"stone",true)==standard_yield and r.brittle_fitting_yield(standard_yield,measured,{},"brittle_wood",true)==standard_yield and r.brittle_fitting_yield(standard_yield,measured,evidence,"brittle_wood",false)==standard_yield,"measured actual contact can lower only calibrated brittle-work threshold, no evidence or momentum no effect")
	# Separate real sidewall-on-crate impact; keep the cylinder's axis
	# aligned to incoming travel with no ground perturbation in this fixture.
	b.freeze=true;b.collision_layer=0;b.collision_mask=0
	var side:=make_body(host,r,fitted);side.position=Vector3(-1.6,.65,0);side.rotation.y=PI*.5;side.gravity_scale=0.;side.freeze=false;side.linear_velocity=Vector3(6,0,0)
	var side_contact:=false;var side_tread:=false
	for t in range(90):
		await physics_frame
		for m in side.surface_manifolds:
			if m.collider==crate and m.impulse>0:side_contact=true
		if not side.fitting_tread_evidence(crate).is_empty():side_tread=true
		if side_contact:break
	check(side_contact and not side_tread,"actual sidewall solver impact cannot qualify as stud tread contact")
	var before_records:=r.progress.records.duplicate(true);var result:=r.finish(0,false,"RUN COMPLETE")
	check(not result.recorded and r.progress.records==before_records,"actual recordless fitting launch can't add career score or medals")
	var dev:=Runtime.new();dev.setup_exploration();dev.set_developer_livery_preview(true);check(dev.choose_fitting_preference("child_bike",2) and dev.resolved_fitting_id()=="ice_studs" and dev.progress.records.is_empty(),"explicit read-only DEV recordless override works without forged medals")
	dev.developer_livery_preview=false;check(dev.resolved_fitting_id()=="stock","DEV override removed resolves stock immediately when no current attempt")
	host.queue_free();await process_frame
	print("CAREER FITTING PHYSICS QA ",checks," checks, ",fails," failures")
	quit(1 if fails else 0)
