extends SceneTree
# Real headless game entry with a normal legal exploration release. No
# injected manifold, no object placements, no forces after launch.
const Runtime=preload("res://scripts/career_runtime.gd")
var passes:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	print(("PASS " if ok else "FAIL ")+label)
	if ok:passes+=1
	else:failures+=1
func run()->void:
	var runtime:CareerRuntime=Runtime.new();runtime.setup_exploration()
	set_meta("swiss_stage_runtime",runtime)
	var game:Node3D=load("res://scenes/swiss_nextgen_stage.tscn").instantiate()
	root.add_child(game)
	for i in 12:await physics_frame
	if not is_instance_valid(game.source_ground_fx) or game.state!="READY":check(false,"native opt-in source effect configured in actual Swiss stage");quit(1);return
	var fx:Node3D=game.source_ground_fx
	check(fx.source_ready and fx.find_children("*","CollisionObject3D",true,false).is_empty(),"visual-only contact effect has no physics bodies")
	var q:=Vector2(3618.6,893.)
	var result:Dictionary=await game.explore_place(q,"suv")
	if not result.get("ok",false):check(false,"actual normal source road exploration placement");quit(1);return
	if is_instance_valid(game.exploration_panel):game.exploration_panel.close()
	for i in 5:await physics_frame
	check(runtime.exploring() and runtime.read_only and game.selected_tire_id=="suv" and game.state=="READY","actual legal read-only source SUV ready")
	check(fx.snapshot().emitted==0 and fx.snapshot().contact_ticks==0,"no emission before real launch")
	if not game.launch(14.,313.3):check(false,"ordinary public launch accepted");quit(1);return
	var actual_mass:float=game.tire.mass;var material:PhysicsMaterial=game.tire.physics_material_override
	var terrain_kinds:Dictionary={};var prior_count:=0;var contact_witness:=0;var off_count:=0;var empty_air:=true;var last_contact:Dictionary={}
	for i in 180:
		await physics_frame
		if game.state!="RUNNING":break
		var witness:Dictionary=fx.snapshot()
		if witness.last_actual_contact:
			contact_witness+=1
			if witness.last_emitted>0:last_contact=witness
			if witness.last_emitted>0:check(witness.last_positive_impulse_ns>0.0,"actual positive Jolt source contact "+str(i))
		else:
			off_count+=1
			if int(witness.emitted)!=prior_count or int(witness.last_emitted)>0:empty_air=false
		prior_count=int(witness.emitted)
		terrain_kinds[game.world.surface_kind(game.tire.position.x,game.tire.position.z)]=true
	var d:Dictionary=fx.snapshot()
	check(contact_witness>0 and d.contact_ticks>0 and d.gravel_contact_ticks>0 and d.emitted>0 and not last_contact.is_empty(),"actual surveyed gravel solver contacts emitted source-role dust")
	check(off_count>0 and empty_air and d.airborne_emissions==0,"all actual no-contact ticks emitted no new puffs")
	check(d.max_live_particles<=d.capacity and d.capacity==72 and d.physical_colliders==0 and game.tire.mass==actual_mass and game.tire.physics_material_override==material,"bounded particles, no material or mass mutation")
	var ledger_points:=0
	for event in game.score_events:
		if String(event.event)=="ledger_reward":ledger_points+=int(event.data.points)
	check(int(game.physical_hits)==0 and game.stage_score==ledger_points and runtime.read_only,"actual unforced ledger score only; no injected target scores")
	print("SWISS SOURCE CONTACT FX WITNESS ",JSON.stringify({"counts":d,"contact":last_contact,"real_path_m":game.path_length,"actual_surface_kinds":terrain_kinds.keys(),"actual_score":game.stage_score,"actual_hits":game.hit_ids.keys()}))
	print("SWISS SOURCE CONTACT FX QA ",passes,"/",passes+failures)
	quit(failures)
