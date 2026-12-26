extends SceneTree
const Prop=preload("res://scripts/career_movable_prop.gd")
const Art=preload("res://scripts/career_tire_art.gd")
const Runtime=preload("res://scripts/career_runtime.gd")
var passed:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	if ok:passed+=1
	else:failed+=1
	print(("PASS " if ok else "FAIL ")+label)
func strike(tire_id:String,barrel:bool,speed:float)->Dictionary:
	var world:=Node3D.new();root.add_child(world)
	var debris:=Node3D.new();world.add_child(debris)
	var prop:=Prop.new()
	var mat:=StandardMaterial3D.new()
	prop.setup(barrel,mat)
	prop.gravity_scale=0;prop.linear_damp=0;prop.angular_damp=0;world.add_child(prop)
	var spec:=Art.lookup(tire_id)
	var tire:=RigidBody3D.new();tire.mass=spec.mass;tire.inertia=Runtime.ring_inertia(spec)
	tire.gravity_scale=0;tire.linear_damp=0;tire.angular_damp=0;tire.continuous_cd=true
	tire.collision_layer=4;tire.collision_mask=2
	var c:=CollisionShape3D.new();var cylinder:=CylinderShape3D.new();cylinder.radius=spec.radius;cylinder.height=spec.width;c.shape=cylinder;c.rotation.x=PI*.5;tire.add_child(c)
	tire.position=Vector3(-float(spec.radius)-1.2,.05,0)
	world.add_child(tire)
	prop.bind_sources(tire,debris);prop.park(false)
	var contacts:Array[Dictionary]=[]
	var fracture_result:Array[Dictionary]=[]
	prop.solver_contact.connect(func(data:Dictionary):
		contacts.append(data.duplicate())
		if prop.should_fracture(data):
			var result:=prop.fracture(data,debris)
			if not result.is_empty():fracture_result.append(result)
	)
	var before_mesh:PackedVector3Array=prop.shell.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] if barrel else PackedVector3Array()
	await physics_frame
	tire.linear_velocity=Vector3(speed,0,0)
	tire.angular_velocity=Vector3(0,0,-speed/float(spec.radius))
	for i in 150:await physics_frame
	var out:Dictionary={"contacts":contacts.size(),"retired":prop.retired,"displacement":prop.position.length(),"dents":prop.dents.size(),"fragments":debris.get_child_count(),"tire_mass":tire.mass}
	if not contacts.is_empty():
		var d:=contacts[0]
		out.impulse=d.impulse_ns;out.body_after=d.body_after.length();out.energy=d.relative_energy_j
		out.local_contact=str(d.local_contact);out.depth=d.get("dent_depth_m",0.)
		out.evidence=d.evidence_type
	if barrel:out.mesh_changed=before_mesh!=prop.shell.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	if not fracture_result.is_empty():
		var f:=fracture_result[0]
		out.momentum_error=f.momentum_error_ns;out.fragment_mass=f.mass_kg;out.body_energy=f.body_energy_j;out.fragment_energy=f.fragment_energy_j
		var moving:=0
		for fragment in f.fragments:
			if fragment.linear_velocity.length()>.05:moving+=1
		out.moving_fragments=moving
	print("SOLVER_PROP "+tire_id+" "+str(barrel)+" "+JSON.stringify(out))
	world.queue_free()
	await process_frame
	return out
func run()->void:
	check(str(ProjectSettings.get_setting("physics/3d/physics_engine"))=="Jolt Physics","actual project Jolt backend")
	var actual_script:Script=load("res://scripts/descent.gd")
	check(actual_script!=null and actual_script.can_instantiate(),"actual integrated descent script compiles in project context")
	var small_crate:=await strike("child_bike",false,13.)
	check(small_crate.contacts>0 and small_crate.get("body_after",0.)>0.01 and small_crate.displacement>.01 and not small_crate.retired,"small tire displaces real crate without forced fracture")
	var ledger:=CareerHitLedger.new()
	ledger.begin_launch()
	check(ledger.hit("actual-prop","DISPLACED TARGET",13.,small_crate.get("impulse",0.),1.) and not ledger.hit("actual-prop","BROKEN TARGET",13.,small_crate.get("impulse",0.),2.) and ledger.hits.size()==1,"existing unique target ledger prevents repeat score after genuine solver hit")
	var small_barrel:=await strike("child_bike",true,13.)
	check(small_barrel.contacts>0 and small_barrel.get("body_after",0.)>.01 and small_barrel.displacement>.01 and small_barrel.mesh_changed and small_barrel.dents>0 and small_barrel.fragments==0,"small tire displaces barrel and leaves permanent real mesh dent")
	var heavy_crate:=await strike("heavy_truck",false,10.)
	check(heavy_crate.contacts>0 and heavy_crate.retired and heavy_crate.fragments==6 and heavy_crate.get("moving_fragments",0)==6,"heavy real tire fractures crate; all panels continue physical motion")
	check(absf(heavy_crate.get("fragment_mass",-1.)-Prop.CRATE_MASS)<.0001 and heavy_crate.get("momentum_error",999.)<.001 and absf(heavy_crate.get("body_energy",0.)-heavy_crate.get("fragment_energy",1000.))<.02,"actual solver post-contact inherited fragment mass momentum and energy conserved")
	var heavy_barrel:=await strike("heavy_truck",true,10.)
	check(small_barrel.get("energy",999.)<=.5*small_barrel.tire_mass*13.*13.+.001 and heavy_barrel.get("energy",999999.)<=.5*heavy_barrel.tire_mass*10.*10.+.001,"relative translational energy estimate bounded by actual incoming test energy")
	check(heavy_barrel.contacts>0 and heavy_barrel.get("body_after",0.)>small_barrel.get("body_after",0.) and heavy_barrel.get("depth",0.)>small_barrel.get("depth",0.) and heavy_barrel.mesh_changed and heavy_barrel.fragments==0 and not heavy_barrel.retired,"heavy tire produces greater bounded dent and moves intact steel barrel")
	print("MOVABLE PROP QA %d assertions, %d failures"%[passed+failed,failed])
	quit(1 if failed>0 else 0)
