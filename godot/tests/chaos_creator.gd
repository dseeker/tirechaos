extends SceneTree
var game: ChaosCreator
var checks:=0
var failures:=0
func _initialize() -> void: call_deferred("_run")
func check(ok:bool,label:String) -> void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures+=1
func ticks(n:int) -> void:
	for i in n: await physics_frame
func launch() -> void:
	check(game.launch(),"unlimited launch accepts a real rigid body")
	await ticks(3)
	for i in 4800:
		await physics_frame
		if not game.running: break
	check(not game.running,"physics run settles or exits terrain")
func _run() -> void:
	game=load("res://scenes/chaos_creator.tscn").instantiate()
	root.add_child(game)
	await ticks(5)
	check(game.terrain.get_child_count()==2,"editable hill contains mesh and real static collider")
	check(game.height_at(-8,0)>game.height_at(50,0),"physical hill descends toward valley")
	var low:=game.height_at(-8,0)
	game.drop=15
	game.roughness=0
	game._rebuild_terrain()
	await ticks(5)
	check(game.height_at(-8,0)>low,"editable drop changes physical terrain")
	check(game.add_object(0,4,0),"place rigid crate on natural launch line")
	check(game.add_object(1,9,3),"place barrel on side slope")
	check(game.add_object(2,17,-4),"place fixed boulder")
	check(game.add_object(3,24,2),"place physical ramp")
	await ticks(5)
	check(game.props.get_child_count()==4,"four physically instantiated editor props")
	check(not game.add_object(1,999,0),"out of bounds placement refused")
	var code:=game.encode_layout()
	var saved_layout:=game.layout.duplicate(true)
	check(not game.decode_layout("not-a-valid-code") and game.layout==saved_layout,"malformed code cannot mutate current layout")
	# Explicit version/bounds/count validation prevents arbitrary scene paths.
	var invalid:=Marshalls.utf8_to_base64(JSON.stringify({"version":1,"drop":100,"roughness":0,"objects":[]}))
	check(not game.decode_layout(invalid) and game.layout==saved_layout,"invalid hill parameters rejected atomically")
	game.layout.clear()
	game._rebuild_props()
	check(game.props.get_child_count()==0,"editable map can clear props")
	check(game.decode_layout(code) and game.layout==saved_layout,"portable layout roundtrip restores original shape and props")
	await ticks(6)
	check(game.props.get_child_count()==4 and game.drop==15,"import rebuilds actual physical terrain and objects")
	game.power=12
	game.heading=0
	var crate:RigidBody3D=game.props.get_child(0)
	var before:=crate.position
	await launch()
	print("SANDBOX FIRST RUN CONTACTS ",game.last_hits," END ",game.tire.position," CRATE ",crate.position)
	check(game.last_hits>0 and crate.position.distance_to(before)>0.25,"real launched tire collides with and moves placed crate")
	check(game.foley.recorded_bank_count==19 and game.foley.audio_events>=game.last_hits*2,"creator real contacts trigger recorded physical foley")
	var previous:=game.launches
	game.current_tire=TireSpec.SPECS.size()-1
	game.heading=25
	await launch()
	check(game.launches==previous+1 and is_equal_approx(game.tire.mass,TireSpec.SPECS[game.current_tire].mass),"repeat unrestricted launch with last available garage tire")
	check(game.layout.size()==4 and game.encode_layout()==code,"launches never modify saved editor layout")
	print("CHAOS CREATOR QA %d assertions, %d failures"%[checks,failures])
	quit(1 if failures>0 else 0)
