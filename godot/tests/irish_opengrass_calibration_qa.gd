extends SceneTree
## Actual ordinary first-stage source load/geometry witnesses. Visual-reader
## contact recheck is headless-only; real gameplay and score remain normal.
var failures:=0
var checks:=0
var game:Node3D
var actor:TireDeformableBody
var adapter:IrishOpenGrassAdapter
var world:MountainWorld
var native:=false
var output:=""
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func _match(rows:Array[Dictionary],point:Vector3,impulse:float)->bool:
	for row in rows:
		if row.collider==world.surface and (row.point as Vector3).distance_to(point)<.0025 and is_equal_approx(float(row.impulse),impulse):return true
	return false
func _pressure_spec(spec:Dictionary)->float:
	var radius:=maxf(.04,float(spec.radius))
	var half_width:=maxf(.008,float(spec.width)*.5)
	var nominal_length:=sqrt(maxf(.0004,2.0*radius*.016))
	return float(spec.mass)*9.81/maxf(.001,4.0*half_width*nominal_length)
func _pure()->void:
	var art:=&"irish_opengrass_art_calibration";var contact:=&"irish_opengrass_contact_calibration"
	var defaults:=ExperimentalFeatures.defaults()
	ck(defaults[String(art)]==false and defaults[String(contact)]==false,"art/contact independently default OFF")
	var base:=PackedStringArray(["--irish-living-meadow","--irish-opengrass-renderer"])
	var a:=base.duplicate();a.append("--irish-opengrass-art-calibration")
	var c:=base.duplicate();c.append("--irish-opengrass-contact-calibration")
	ck(ExperimentalFeatures.effective_requested(art,a,false) and not ExperimentalFeatures.effective_requested(contact,a,false),"art positive contact OFF")
	ck(ExperimentalFeatures.effective_requested(contact,c,false) and not ExperimentalFeatures.effective_requested(art,c,false),"contact positive art OFF")
	var both:=a.duplicate();both.append("--irish-opengrass-contact-calibration");both.append("--no-irish-opengrass-art-calibration")
	ck(not ExperimentalFeatures.effective_requested(art,both,false) and ExperimentalFeatures.effective_requested(contact,both,false),"explicit art negative wins independent contact")
	both.append("--no-irish-opengrass-renderer")
	ck(not ExperimentalFeatures.effective_requested(art,both,false) and not ExperimentalFeatures.effective_requested(contact,both,false),"explicit renderer OFF gate retains both choices")
	var saved:=defaults.duplicate();saved["irish_living_meadow"]=true;saved["irish_opengrass_renderer"]=true;saved[String(contact)]=true;saved[String(art)]=false
	ck(not ExperimentalFeatures._effective_requested_from(art,PackedStringArray(),true,saved) and ExperimentalFeatures._effective_requested_from(contact,PackedStringArray(),true,saved),"saved explicit OFF art respected, independent contact saved ON")
	var refs:=CareerTireArt.references()
	ck(refs.size()==15,"actual career reference tire catalog")
	var child:=0.0;var heavy:=0.0
	for spec in refs:
		var pressure:=_pressure_spec(spec);var prior:=0.0
		for ratio in [0.2,0.5,1.0,2.0,4.0,6.0,8.0,20.0]:
			var strength:=IrishOpenGrassAdapter.contact_strength(float(ratio),pressure)
			ck(strength>=prior and strength>=.18 and strength<=.98,"actual catalog "+str(spec.id)+" monotonic visual load "+str(ratio))
			prior=strength
		if spec.id=="child_bike":child=IrishOpenGrassAdapter.contact_strength(1.0,pressure)
		if spec.id=="ultra_mining_truck":heavy=IrishOpenGrassAdapter.contact_strength(1.0,pressure)
	ck(child<.33 and heavy>child+.10 and heavy<.60,"ordinary child leaves faint trace and larger real footprint retains heavier pressure")
func _capture(name:String)->Dictionary:
	RenderingServer.render_loop_enabled=true
	await process_frame;await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	var snapshot:=adapter.snapshot()
	var path:=output.path_join(name+".png")
	var ok:=img!=null and not img.is_empty() and img.save_png(path)==OK
	ck(ok,"actual native "+name)
	RenderingServer.render_loop_enabled=false
	return {"name":name,"path":name+".png","sha256":FileAccess.get_sha256(path) if ok else "","telemetry":snapshot,"tire_position":LabTrace.vec(actor.global_position),"game_time":game.time}
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--calibration-dir="):output=arg.trim_prefix("--calibration-dir=")
	native=DisplayServer.get_name()!="headless"
	_pure()
	if failures>0:quit(1);return
	if native:RenderingServer.render_loop_enabled=false;DirAccess.make_dir_recursive_absolute(output)
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);current_scene=game
	for i in 12:await physics_frame
	world=game.world;actor=game.tire
	var meadow:=world.regional_upland_landscape.living_meadow as IrishLivingMeadow
	adapter=meadow.grass_renderer
	ck(game.state=="READY" and game.next_gen_career and game.biome==0 and game.career.selected_id=="child_bike" and game.stage_score==0 and is_instance_valid(adapter),"actual ordinary fresh child tire and real base OpenGrass READY")
	if failures>0:quit(1);return
	var expected_art:=ExperimentalFeatures.runtime_requested(&"irish_opengrass_art_calibration")
	var expected_contact:=ExperimentalFeatures.runtime_requested(&"irish_opengrass_contact_calibration")
	var ready:=adapter.snapshot()
	ck(ready.calibrated_art==expected_art and ready.calibrated_contact==expected_contact,"actual independent source flag ownership")
	ck(ready.fixed_density_near==240.0 and ready.fixed_radius_m==28.0 and ready.submitted_blades==295212 and ready.submitted_triangles==1653636,"actual identical fixed source geometry profile")
	ck(is_equal_approx(ready.actual_source_blade_height_m,.09 if expected_art else .12) and is_equal_approx(ready.actual_source_blade_width_m,.0135 if expected_art else .009) and is_equal_approx(ready.actual_source_seed_heads,.003 if expected_art else .012),"actual true-size source blade look only")
	ck(adapter.grass._material.get_shader_parameter("calibrated_short_turf")==expected_art,"actual shader short-lens source guard follows explicit art flag")
	var ecology:=world.regional_upland_landscape.ground_ecology
	for m in ecology.mats:ck(m.get_shader_parameter("replacement_calibrated")==expected_art,"actual older source overlap dither follows explicit art flag")
	var body_count:=world.find_children("*","CollisionObject3D",true,false).size()
	var frames:Array=[]
	if native:frames.append(await _capture("00-actual-ready"))
	var launch:=InputEventKey.new();launch.pressed=true;launch.keycode=KEY_SPACE
	game._unhandled_input(launch);ck(game.state=="RUNNING","actual ordinary Space launch")
	var measured:=0;var matched:=0;var unsupported:=0;var false_groups:=0;var natural_groups:=0;var last_manual_groups:=0;var low:Array=[];var high:Array=[];var accepted:Array[Vector2]=[];var sampled:=0;var actual_formula_errors:=0
	var min_limit:=240 if native else 720
	for i in min_limit:
		await physics_frame
		var sample:=adapter.snapshot()
		var groups_before:=int(sample.actual_stamp_groups)
		if groups_before>last_manual_groups:natural_groups+=groups_before-last_manual_groups
		# Independent exact visual-reader witness only in headless. Every
		# point and impulse are matched to this actual solver state;
		# no manual source call in any native frame.
		if not native and i>=120:
			var rows:Array[Dictionary]=actor.surface_manifolds.duplicate(true)
			adapter.step(1.0/float(Engine.physics_ticks_per_second),actor.global_position,clampf(actor.linear_velocity.length()/8.0,0.0,1.0))
			sample=adapter.snapshot()
			if sample.current_solver_support:
				var p:Array=sample.contact_point
				measured+=1
				if _match(rows,Vector3(p[0],p[1],p[2]),float(sample.contact_impulse_ns)):matched+=1
			elif int(sample.actual_stamp_groups)>groups_before:false_groups+=1
		var groups:=int(sample.actual_stamp_groups)
		if sample.current_solver_support:
			var load_ratio:float=sample.current_load_ratio
			var strength:float=sample.current_stamp_strength
			var pressure:float=sample.current_nominal_pressure_pa
			var expected:=IrishOpenGrassAdapter.contact_strength(load_ratio,pressure) if expected_contact else clampf(load_ratio,.35,1.0)
			if not is_equal_approx(strength,expected):actual_formula_errors+=1
			if groups>last_manual_groups:
				var p:Array=sample.contact_point;var site:=Vector2(float(p[0]),float(p[2]))
				var separate:=true
				for old:Vector2 in accepted:
					if old.distance_squared_to(site)<.0144:separate=false;break
				if separate:
					accepted.append(site)
					var evidence:={"ratio":load_ratio,"strength":strength,"pressure":sample.current_source_trail_pressure,"point":p,"impulse_ns":sample.contact_impulse_ns}
					if load_ratio<=2.5:low.append(evidence)
					if load_ratio>=6.0:high.append(evidence)
			if native and frames.size()<3:
				var name:="01-actual-supported-contact" if frames.size()==1 else "02-actual-moving-tread"
				if (frames.size()==1 and sample.current_source_trail_pressure>.08) or (frames.size()==2 and groups>=10):
					var captured:=await _capture(name)
					if captured.telemetry.current_solver_support and captured.telemetry.current_source_trail_pressure>.01:frames.append(captured)
		else:unsupported+=1
		last_manual_groups=groups;sampled+=1
		if game.state!="RUNNING":break
		if native and frames.size()==3 and sampled>=60:break
	ck(natural_groups>0 and unsupported>0 and actual_formula_errors==0,"actual ordinary source stamps, unsupported samples and exact calibrated formula")
	if not native:
		ck(measured>=20 and matched==measured and false_groups==0,"every actual source reader contact direct solver matched, no unsupported stamps")
		ck(not low.is_empty() and not high.is_empty(),"actual independent ordinary/heavy-impact source pressure samples")
		if expected_contact and not low.is_empty() and not high.is_empty():
			var low_strength:=0.0;var high_strength:=0.0;var low_pressure:=1.0;var high_pressure:=0.0
			for r in low:low_strength+=float(r.strength);low_pressure=minf(low_pressure,float(r.pressure))
			for r in high:high_strength+=float(r.strength);high_pressure=maxf(high_pressure,float(r.pressure))
			ck(high_strength/high.size()>low_strength/low.size()+.20 and high_pressure>low_pressure+.10,"actual measured harder impact gives visibly stronger source texture pressure")
	else:ck(frames.size()==3,"actual ordinary native camera captured rolling source tread windows")
	ck(adapter.find_children("*","CollisionObject3D",true,false).is_empty(),"visual calibration itself adds no actual collision body")
	var out={"native":native,"renderer":RenderingServer.get_current_rendering_method(),"art":expected_art,"contact":expected_contact,"actual_ready":ready,"actual_final":adapter.snapshot(),"actual_world_bodies_ready":body_count,"actual_world_bodies_final":world.find_children("*","CollisionObject3D",true,false).size(),"sampled":sampled,"matched":matched,"measured":measured,"unsupported":unsupported,"false_groups":false_groups,"natural_groups":natural_groups,"formula_errors":actual_formula_errors,"ordinary_load":low,"high_impact_load":high,"frames":frames,"score":game.stage_score,"checks":checks,"failures":failures}
	print("IRISH_OPENGRASS_CALIBRATION "+JSON.stringify(out))
	game.trace.close();Engine.time_scale=1.0;quit(1 if failures>0 else 0)

