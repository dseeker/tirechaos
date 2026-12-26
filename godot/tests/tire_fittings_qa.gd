extends SceneTree
const Fittings=preload("res://scripts/tire_fittings.gd")
const Progress=preload("res://scripts/career_progress.gd")
const Art=preload("res://scripts/career_tire_art.gd")
const Runtime=preload("res://scripts/career_runtime.gd")
var passed:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	if ok:passed+=1
	else:failed+=1
	print(("PASS " if ok else "FAIL ")+label)
func run()->void:
	var fresh:=Progress.new()
	var earned:=Progress.new()
	# Synthetic pure-policy fixtures, not a played or persisted career record.
	earned.clean_stars.assign([2,2,2,2,2,2])
	earned.mastery_stars.assign([3,3,3,3,3,3])
	earned.records["mastery:irish_meadows:quarry_loader"]={"best_stars":2,"clears":1}
	earned.records["mastery:irish_meadows:mining_truck"]={"best_stars":3,"clears":1}
	var before:=earned.clean_stars.duplicate()
	var score_before:=earned.records.duplicate(true)
	check(earned.mastery_unlocked() and not fresh.mastery_unlocked(),"actual mastery policy distinguishes full clean silver from new game")
	var compatibility_count:=0
	var variants:=0
	var levels_ok:=true
	for tire in Progress.TIRE_IDS:
		var options:=Fittings.level_catalog(tire)
		levels_ok=levels_ok and options.size()==3 and options[0].fitting_id=="stock" and options[1].fitting_id!=options[2].fitting_id
		for level in range(3):
			levels_ok=levels_ok and Fittings.level_for_id(tire,Fittings.id_for_level(tire,level))==level
			for style in range(3):variants+=1
	check(levels_ok and variants==135,"15 classes × 3 real fitting levels × 3 independent style slots = 135 combinations")
	var gate_pass:=true
	for id in Fittings.IDS:
		var data:=Fittings.lookup(id)
		for tire in Progress.TIRE_IDS:
			var compatible:=Fittings.compatible(id,tire)
			if id!="stock" and compatible:compatibility_count+=1
			for mode in [Progress.Mode.CAREER,Progress.Mode.MASTERY,Progress.Mode.PRACTICE,Progress.Mode.EXPLORE]:
				for recordless in [true,false]:
					var result:=Fittings.allowed(id,tire,earned,mode,recordless)
					var expected:bool=compatible and (id=="stock" or (earned.can_select_tire(tire) and recordless and mode!=Progress.Mode.CAREER))
					gate_pass=gate_pass and result==expected
					if id!="stock":gate_pass=gate_pass and not Fittings.allowed(id,tire,fresh,mode,recordless)
		if id!="stock":
			gate_pass=gate_pass and float(data.mass_fraction)>0.0 and float(data.mass_fraction)<=.15
			for multiplier in data.grip.values():gate_pass=gate_pass and float(multiplier)>=.75 and float(multiplier)<=1.50
	check(gate_pass,"all 600 earned/unearned mode/class/records policy combinations and modifier bounds")
	check(compatibility_count==30,"exactly two alternatives per all 15 tire classes")
	check(not Fittings.compatible("unrecognized","suv") and not Fittings.compatible("stock","fake_tire"),"unknown fitting/tire fails closed")
	check(Fittings.resolve("snow_chains","suv",fresh,Progress.Mode.PRACTICE,true).fitting_id=="stock","unauthorized request resolves stock")
	check(Fittings.resolve("snow_chains","suv",earned,Progress.Mode.PRACTICE,true).fitting_id=="snow_chains","eligible sandbox selection resolves named fitting")
	check(Fittings.resolve("snow_chains","suv",earned,Progress.Mode.MASTERY,false).fitting_id=="stock","ordinary scored mastery replay stays stock")
	check(Fittings.resolve("snow_chains","suv",earned,Progress.Mode.MASTERY,true).fitting_id=="snow_chains","explicit recordless mastery replay eligible")
	var mass_ok:=true
	var grip_ok:=true
	var visual_ok:=true
	var poses_ok:=true
	var stock_ok:=true
	var instance_total:=0
	var inspected:=0
	for id in Fittings.IDS:
		if id=="stock":continue
		for tire_id in Progress.TIRE_IDS:
			if not Fittings.compatible(id,tire_id):continue
			var spec:=Art.lookup(tire_id)
			var index:=Progress.TIRE_IDS.find(tire_id)
			spec.bounce=Runtime.BOUNCE[index]
			spec.friction=Runtime.FRICTION[index]
			var original:=spec.duplicate(true)
			var stock_inertia:=Runtime.ring_inertia(spec)
			var gate:=earned.can_select_tire(tire_id)
			var adjusted:=Fittings.adjusted_spec(spec,id,earned,Progress.Mode.PRACTICE,true)
			var inertia:=Fittings.ring_inertia(spec,stock_inertia,id,earned,Progress.Mode.PRACTICE,true)
			stock_ok=stock_ok and Fittings.adjusted_spec(spec,id,earned,Progress.Mode.CAREER,true)==spec and Fittings.ring_inertia(spec,stock_inertia,id,earned,Progress.Mode.MASTERY,false)==stock_inertia
			if gate:
				print("FIT_STATS "+JSON.stringify({"tire":tire_id,"level":Fittings.level_for_id(tire_id,id),"fitting":id,"stock_mass_kg":spec.mass,"mass_kg":adjusted.mass,"stock_bounce":spec.bounce,"bounce":adjusted.bounce,"stock_inertia":str(stock_inertia),"inertia":str(inertia),"stock_friction":spec.friction,"ice_friction":spec.friction*.30*Fittings.grip_multiplier(id,tire_id,"ICE",earned,Progress.Mode.PRACTICE,true),"snow_friction":spec.friction*.68*Fittings.grip_multiplier(id,tire_id,"POWDER",earned,Progress.Mode.PRACTICE,true)}))
				mass_ok=mass_ok and float(adjusted.mass)>float(spec.mass) and float(adjusted.mass)<=float(spec.mass)*1.15 and inertia.z>stock_inertia.z and inertia.x>stock_inertia.x and adjusted.bounce<spec.bounce and adjusted.bounce>=spec.bounce*.80
			else:
				mass_ok=mass_ok and adjusted==spec and inertia==stock_inertia
			var copy_adjusted:=adjusted.duplicate(true)
			copy_adjusted.mass=spec.mass
			copy_adjusted.bounce=spec.bounce
			mass_ok=mass_ok and copy_adjusted==spec and spec==original
			for surf in ["ICE","POWDER","GRASS","DIRT","BASALT","LAVA","WATER","UNKNOWN"]:
				var mult:=Fittings.grip_multiplier(id,tire_id,surf,earned,Progress.Mode.PRACTICE,true)
				var expected:float=Fittings.lookup(id).grip.get(surf,1.0) if gate else 1.0
				grip_ok=grip_ok and is_equal_approx(mult,expected)
				stock_ok=stock_ok and Fittings.grip_multiplier(id,tire_id,surf,earned,Progress.Mode.CAREER,true)==1.0
			var art:=Fittings.build_visual(id,tire_id)
			root.add_child(art)
			visual_ok=visual_ok and art.get_child_count()==1 and art.find_children("*","CollisionObject3D",true,false).is_empty()
			var batch:MultiMeshInstance3D=art.get_child(0)
			visual_ok=visual_ok and batch.multimesh.mesh!=null and batch.material_override is StandardMaterial3D and batch.multimesh.instance_count>0 and batch.multimesh.instance_count<=600
			instance_total+=batch.multimesh.instance_count
			inspected+=1
			# Actual authored position construction tested directly: headless
			# dummy RendererServer doesn't expose uploaded instance transforms.
			var outer:Array=Art.profile(spec).positive_outer
			for angle in [0.0,1.2,3.8,5.9]:
				var z:=float(spec.width)*.20
				var r:=Fittings._section_radius(spec,z,outer)
				var pose:=Fittings._pose(angle,z,r,Vector3.ONE)
				poses_ok=poses_ok and pose.origin.is_finite() and pose.basis.determinant()>0.0 and is_equal_approx(pose.origin.z,z) and is_equal_approx(Vector2(pose.origin.x,pose.origin.y).length(),r) and r<=float(spec.radius) and r>=float(spec.bead_radius)
			art.queue_free()
	check(mass_ok,"authorized mass/inertia additions physically bounded, all other spec keys unchanged")
	check(grip_ok,"surface-specific grip, unrecognized surfaces/water/lava unchanged")
	check(stock_ok,"stock or locked fitting exact base physics, even in scored mastery")
	check(is_equal_approx(Fittings.yield_energy_multiplier("ice_studs","mini_car","brittle_wood",true,earned,Progress.Mode.PRACTICE,true),.90),"studs may reduce actual brittle yield energy by at most 10%")
	var contact_ok:=true
	for material in ["stone","animal","rigid_steel","unknown"]:
		contact_ok=contact_ok and Fittings.yield_energy_multiplier("ice_studs","mini_car",material,true,earned,Progress.Mode.PRACTICE,true)==1.0
	check(contact_ok and Fittings.yield_energy_multiplier("ice_studs","mini_car","brittle_wood",false,earned,Progress.Mode.PRACTICE,true)==1.0 and Fittings.yield_energy_multiplier("ice_studs","mini_car","brittle_wood",true,earned,Progress.Mode.CAREER,true)==1.0,"sidewall, other materials and clean career never alter yield")
	check(visual_ok and inspected==compatibility_count and instance_total>0,"all %d actual batched visual resources (%d instances), no collision/damage nodes"%[inspected,instance_total])
	check(poses_ok,"attachment positions use real profile and Z axle, finite positive bases")
	var stock:=Fittings.build_visual("stock","suv")
	var invalid:=Fittings.build_visual("snow_chains","child_bike")
	check(stock.get_child_count()==0 and invalid.get_child_count()==0,"stock and incompatible visual remain empty")
	stock.free();invalid.free()
	check(earned.clean_stars==before and earned.records==score_before and earned.active_attempt.is_empty(),"no mutation of progression, scored records or attempt")
	await process_frame
	print("TIRE FITTINGS QA %d assertions, %d failures"%[passed+failed,failed])
	quit(1 if failed>0 else 0)
