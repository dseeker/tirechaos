extends SceneTree
const Selection=preload("res://scripts/mode_tire_selection.gd")
var good:=0
var bad:=0
func check(ok:bool,msg:String)->void:
	if ok:good+=1
	else:bad+=1
	print(("PASS " if ok else "FAIL ")+msg)
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func check_body(body:RigidBody3D,spec:Dictionary,horizontal:bool,open_body:bool=false)->bool:
	if not is_instance_valid(body):return false
	var shapes:=0;var exact:=false
	for c in body.get_children():
		if c is CollisionShape3D:
			shapes+=1
			if c.shape is CylinderShape3D:exact=is_equal_approx(c.shape.radius,float(spec.radius)) and is_equal_approx(c.shape.height,float(spec.width))
	var inertia:=CareerRuntime.ring_inertia(spec)
	if horizontal:inertia=Vector3(inertia.x,inertia.z,inertia.y)
	return absf(body.mass-float(spec.mass))<.001 and body.inertia.is_equal_approx(inertia) and ((shapes==24) if open_body else exact)
func run()->void:
	var normal:=Selection.new();normal.configure(PackedStringArray(["--capture-mode"]))
	check(normal.available_ids()==["child_bike"] and not normal.choose("mining_truck"),"fresh read-only profile cannot select locked career tire")
	var dev:=Selection.new();dev.configure(PackedStringArray(["--dev-trial-tires"]))
	check(dev.available_ids().size()==15 and dev.recordless() and dev.choose("ultra_mining_truck"),"DEV all fifteen available, always recordless")
	var manual:=Selection.new();manual.progress.clean_stars=[3,3,3,3,3,3]
	check(manual.choose("child_bike") and not manual.recordless(),"normal earned career tire can record separately")
	manual.mark_launch();check(manual.choose("adult_bike") and not manual.recordless(),"previewing another tire alone does not invalidate record")
	manual.mark_launch();check(manual.recordless(),"actually launching a different tire mid-match invalidates mixed record without deleting run score")
	# Production CHAOSDEV navigation uses this global transient flag, not
	# command-line developer options. Do not mask the actual regression.
	check("--dev-trial-tires" not in OS.get_cmdline_user_args() and "--dev-all-tires" not in OS.get_cmdline_user_args(),"actual standalone suite has no command-line developer entitlement")
	DeveloperSandboxSession.enabled=true
	var session:=Selection.new();session.configure(PackedStringArray([]))
	check(session.developer and session.available_ids().size()==15 and session.recordless(),"actual global developer session grants all 15 temporary tire choices without CLI")
	for mode in [0,1]:
		var g:TireTrials=load("res://scenes/tire_bowling.tscn" if mode==0 else "res://scenes/tire_curling.tscn").instantiate()
		root.add_child(g);await ticks(2)
		check(is_equal_approx(g.power,g.power_slider.min_value) and g.aim==0. and g.offset==0. and g.choice.picker.item_count==16,"real Bowling/Curling starts at minimum neutral input; one challenge plus15 selectable tire entries")
		var id:="child_bike" if mode==0 else "forklift"
		check(g.choice.developer and g.choice.recordless() and g.choose_tire(id),"actual mode accepts session DEV career choice "+id)
		check(g.tire_choice_label.text.contains("DEV / RECORDLESS"),"actual mode selector labels temporary entitlement as recordless")
		g.power_slider.value=7.;var spec:=g.choice.spec();check(g.launch(),"actual mode launch")
		await ticks(30)
		check(check_body(g.active_tire,spec,mode==1) and g.active_tire.position.x>TireTrials.START_X+.15,"actual selected body mass, inertia and radius/width; Jolt moves after release")
		check(not g.choose_tire("adult_bike") and g.choice.picker.disabled,"cannot change physical body mid-run")
		root.remove_child(g);g.queue_free();await process_frame
	for entry in [["ring_toss","child_bike",true],["tire_golf","luxury_car",false],["avalanche_artist","heavy_truck",false]]:
		var g:AdvancedTireTrials=load("res://scenes/"+entry[0]+".tscn").instantiate()
		root.add_child(g);await ticks(2)
		check(g.power==g.power_slider.min_value and g.aim==0. and g.offset==0.,"actual advanced mode begins at minimum neutral power "+entry[0])
		check(g.choice.developer and g.choice.recordless() and g.choose_tire(entry[1]),"actual advanced mode global DEV choice "+entry[1])
		check(g.tire_choice_label.text.contains("DEV / RECORDLESS"),"actual advanced selector labels temporary entitlement "+entry[0])
		var spec:=g.choice.spec();g.power_slider.value=6.;g.extra_slider.value=30.
		check(g.launch(),"actual advanced legal launch")
		await ticks(30)
		check(check_body(g.tire,spec,entry[2],entry[2]) and g.tire.position.x>g.lie.x+.05,"actual selected advance body size/mass/inertia and real motion "+entry[0])
		check(not g.choose_tire("adult_bike"),"no mid-flight tire substitution")
		check(g._record_section().ends_with(" / TIRE "+entry[1]) and g.choice.recordless(),"distinct class record key, DEV records blocked")
		if entry[2]:
			g.stage=7;check(not g.choice.valid("child_bike"),"later ring pole rejects too-small actual bead rather than rescale")
		root.remove_child(g);g.queue_free();await process_frame
	# Long courses use exact same creation and launch helper. Verify actual
	# compatible physical body without allocating kilometer course geometry.
	var simulated:=AdvancedTireTrials.new();simulated.mode=AdvancedTireTrials.Mode.DERBY;simulated.choice.configure(PackedStringArray([]));simulated.choice.fit=simulated._fit_tire
	check(not simulated.choice.valid("child_bike") and simulated.choice.choose("mining_truck"),"Derby real passenger bore/width fit, child rejected")
	simulated.rubber_mat=ShaderMaterial.new()
	var spec:=simulated.choice.spec();var b:=simulated._new_tire(float(spec.radius),float(spec.width),true,false)
	check(check_body(b,spec,false,true),"actual selected Derby compound physical bore and mass")
	b.free();simulated.mode=AdvancedTireTrials.Mode.SPEED
	check(simulated.choice.choose("ultra_mining_truck"),"Speed admits actual large tire, no silent resize")
	spec=simulated.choice.spec();b=simulated._new_tire(float(spec.radius),float(spec.width),false,false)
	check(check_body(b,spec,false),"actual Speed selected giant tire collider and inertia")
	b.free();simulated.free()
	var creator:ChaosCreator=load("res://scenes/chaos_creator.tscn").instantiate();root.add_child(creator);await ticks(2)
	check(creator.power==2. and creator.choice.developer and creator.choice.recordless() and creator.choose_tire("tractor"),"actual Creator minimum power and session DEV tire selection")
	creator.power=6.;var cs:=creator.choice.spec()
	check(creator.launch(),"actual Creator physical launch")
	await ticks(30)
	check(check_body(creator.tire,cs,false),"Creator uses actual career mass/dimension/inertia")
	root.remove_child(creator);creator.queue_free();await process_frame
	DeveloperSandboxSession.enabled=false
	var restored:=Selection.new();restored.configure(PackedStringArray(["--capture-mode"]))
	check(not restored.developer and restored.available_ids()==["child_bike"] and not restored.choose("mining_truck"),"leaving global developer session restores original standalone locks")
	print("MODE TIRE SELECTION QA ",good,"/",good+bad)
	quit(bad)
