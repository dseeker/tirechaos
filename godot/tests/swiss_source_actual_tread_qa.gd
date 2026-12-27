extends SceneTree
# Actual normal public source road release, identical source-contact FX and
# track helper scene setup. Reference observer disabled only after READY.
const Runtime=preload("res://scripts/career_runtime.gd")
const Q:=Vector2(3618.6,893.)
const HEADING:=313.3
const POWER:=14.0
var failures:=0
var passes:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	print(("PASS " if ok else "FAIL ")+label)
	if ok:passes+=1
	else:failures+=1
func run()->void:
	var arm:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--source-tread-arm="):arm=arg.trim_prefix("--source-tread-arm=")
	if not arm in ["baseline","candidate"]:quit(2);return
	var runtime:CareerRuntime=Runtime.new();runtime.setup_exploration();set_meta("swiss_stage_runtime",runtime)
	var game:Node3D=load("res://scenes/swiss_nextgen_stage.tscn").instantiate();root.add_child(game)
	for i in 12:await physics_frame
	if not is_instance_valid(game.source_ground_track) or game.state!="READY":check(false,"native opt-in source tracks available in actual scene");quit(1);return
	var track:Node3D=game.source_ground_track
	check(track.find_children("*","CollisionObject3D",true,false).is_empty(),"visual contact tracks add no colliders")
	game.heading=HEADING
	var placed:Dictionary=await game.explore_place(Q,"suv")
	if not placed.get("ok",false):check(false,"actual normal source road placement");quit(1);return
	if is_instance_valid(game.exploration_panel):game.exploration_panel.close()
	for i in 6:await physics_frame
	check(track.snapshot().stamps==0 and game.state=="READY","no source contact marks before ordinary release")
	if arm=="baseline":game.source_ground_track=null
	await process_frame
	if not game.launch(POWER,HEADING):check(false,"actual ordinary source road release");quit(1);return
	var rows:Array[Dictionary]=[];var witnesses:Array[Dictionary]=[]
	var previous_count:=0;var previous_pixels:=0;var bad_airborne:=0;var latest_tick:=-1
	var initial_mass:float=game.tire.mass;var material:PhysicsMaterial=game.tire.physics_material_override
	for i in 260:
		await physics_frame
		if game.state!="RUNNING":break
		var tick:int=game.sample_tick
		if tick<=0 or tick==latest_tick:continue
		if tick>180:break
		latest_tick=tick
		var fx:Dictionary=game.source_ground_fx.snapshot()
		var tread:Dictionary=track.snapshot()
		rows.append({"tick":tick,"position":LabTrace.vec(game.tire.position),"velocity":LabTrace.vec(game.tire.linear_velocity),"angular_velocity":LabTrace.vec(game.tire.angular_velocity),"score":game.stage_score,"hits":game.hit_ids.keys(),"contact":fx.last_actual_contact,"actual_impulse_ns":fx.last_positive_impulse_ns,"role":fx.last_role,"actual_physical_surface":game.world.surface_kind(game.tire.position.x,game.tire.position.z)})
		if int(tread.raster_written_pixels)>previous_pixels and not fx.last_actual_contact:bad_airborne+=1
		previous_pixels=int(tread.raster_written_pixels)
		if int(tread.stamps)>previous_count:
			if not fx.last_actual_contact or float(fx.last_positive_impulse_ns)<=0. or not tread.last_new:bad_airborne+=1
			witnesses.append({"tick":tick,"actual_contact":fx.last_actual_contact,"positive_impulse_ns":fx.last_positive_impulse_ns,"role":fx.last_role,"source_point":fx.last_contact_point,"track":tread})
		previous_count=int(tread.stamps)
		if tick==180:break
	var data:Dictionary=track.snapshot()
	check(rows.size()==180 and rows[0].tick==1 and rows[-1].tick==180,"actual samples every native physical tick 1..180")
	check(bad_airborne==0 and data.bridged_airborne_gaps==0,"no new marks from absent positive solver contact or airborne gaps")
	if arm=="candidate":
		check(data.stamps>0 and data.single_contact_stamps>0 and data.continuous_stamps>0 and data.no_contact_ticks>0 and data.positive_source_contact_ticks>0,"actual genuine landing and continuous mapped gravel marks made by solver contacts")
		check(data.integrated_source_compaction and int(data.raster_written_pixels)>0 and int(data.raster_geometry_count)==0 and int(data.raster_atlas_bytes)==524288 and int(data.resident_stamps)<=256 and int(data.batches)<=8,"actual source terrain mask bounded and positive rasterized marks with no overlay geometry")
		check(absf(float(data.tread_width_min_m)-float(game.spec.width))<.000001 and absf(float(data.tread_width_max_m)-float(game.spec.width))<.000001 and float(data.max_visual_seat_offset_m)<=.0101 and int(data.max_visual_batches)==8,"exact actual selected tread width and bounded visual-only source seating")
	else:check(data.stamps==0,"identical source reference helper emits no marks when observer disabled")
	check(game.tire.mass==initial_mass and game.tire.physics_material_override==material and runtime.read_only,"physical source body/material and read-only mode unchanged")
	print("SWISS SOURCE TREAD REAL ARM ",JSON.stringify({"arm":arm,"launch":{"x":Q.x,"z":Q.y,"heading":HEADING,"speed":POWER},"path_m":game.path_length,"score":game.stage_score,"hits":game.hit_ids.keys(),"rows":rows,"track":data,"source_contact":game.source_ground_fx.snapshot(),"actual_tread_width_m":game.spec.width,"bad_airborne_marks":bad_airborne,"witnesses":witnesses}))
	print("SWISS SOURCE TREAD QA ",passes,"/",passes+failures);quit(failures)
