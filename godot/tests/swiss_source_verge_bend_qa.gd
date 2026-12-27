extends SceneTree
# Measured source verge route, public Explore placement and legal release.
# Selection: actual original 0.5m DTM and 10cm mask, 5m predicted segment
# max 10.9deg, source-tree-site min distance 5.76m, mean source RGB
# [0,254,0], actual ~.32m downhill geometry. No steering or injected forces.
const Runtime=preload("res://scripts/career_runtime.gd")
const LIVE=preload("res://scripts/swiss/swiss_last_light_road_live_turf.gd")
const Q:=Vector2(3623.,900.5)
const HEADING:=310.0
const POWER:=5.0
var passes:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	print(("PASS " if ok else "FAIL ")+label)
	if ok:passes+=1
	else:failures+=1

func run_arm(bend:bool)->Dictionary:
	var runtime:CareerRuntime=Runtime.new();runtime.setup_exploration()
	set_meta("swiss_stage_runtime",runtime)
	var game:Node3D=load("res://scenes/swiss_nextgen_stage.tscn").instantiate();root.add_child(game)
	for i in 12:await physics_frame
	if not is_instance_valid(game.source_ground_fx) or game.state!="READY":return {}
	game.heading=HEADING
	var placed:Dictionary=await game.explore_place(Q,"suv")
	if not placed.get("ok",false):printerr("Actual source mapped verge placement rejected ",placed);return {}
	if is_instance_valid(game.exploration_panel):game.exploration_panel.close()
	for i in 6:await physics_frame
	var field:Node3D
	if bend:
		# Headless fixture mounts the exact real source material and cells,
		# without a framebuffer. Native stage uses its existing turf binding.
		field=LIVE.new();root.add_child(field)
		if not field.configure(game.world):return {}
		field.sync(game.tire.position)
		for k in 6000:
			if field.settled():break
			await process_frame
		if not field.settled() or not game.bind_source_blade_contact_turf(field):return {}
		check(field.positions.size()>3000 and field.find_children("*","CollisionObject3D",true,false).is_empty(),"actual existing genuine live source turf, no colliders")
		check(game.source_blade_bend.snapshot(true).actual_shader_count==0,"no resting source blade bend before release")
	## Both arms launch from the same real process-frame phase after all
	# optional cosmetic preparation. No physics advancement is fabricated.
	await process_frame
	if not game.launch(POWER,HEADING):printerr("Actual legal source verge release rejected");return {}
	var rows:Array[Dictionary]=[]
	var witnesses:Array[Dictionary]=[]
	var actual_peak_seats:=0
	var actual_recovering:=0
	var latest_tick:=-1
	var initial_mass:float=game.tire.mass
	var material:PhysicsMaterial=game.tire.physics_material_override
	for i in 260:
		await physics_frame
		if game.state!="RUNNING":break
		if bend:field.sync(game.tire.position)
		var tick:int=game.sample_tick
		if tick<=0 or tick==latest_tick:continue
		if tick>180:break
		latest_tick=tick
		var fx:Dictionary=game.source_ground_fx.snapshot()
		rows.append({"tick":tick,"position":LabTrace.vec(game.tire.position),"velocity":LabTrace.vec(game.tire.linear_velocity),"angular_velocity":LabTrace.vec(game.tire.angular_velocity),"score":game.stage_score,"hits":game.hit_ids.keys(),"contact":fx.last_actual_contact,"actual_impulse_ns":fx.last_positive_impulse_ns,"role":fx.last_role,"actual_physical_surface":game.world.surface_kind(game.tire.position.x,game.tire.position.z)})
		if bend:
			var b:Dictionary=game.source_blade_bend.snapshot(false)
			if b.last_new_stamp or (b.live_marks>0 and tick%12==0):
				b=game.source_blade_bend.snapshot(true)
				actual_peak_seats=maxi(actual_peak_seats,int(b.actual_affected_source_seats))
				actual_recovering=maxi(actual_recovering,int(b.recovering_marks))
				witnesses.append({"tick":tick,"actual_body":LabTrace.vec(game.tire.position),"actual_contact":fx.last_actual_contact,"fx_positive_impulse_ns":fx.last_positive_impulse_ns,"blade":b})
		if tick==180:break
	var final:Dictionary=game.source_ground_fx.snapshot()
	var bend_final:Dictionary={}
	if bend:
		bend_final=game.source_blade_bend.snapshot(true)
		check(bend_final.contacts>0 and bend_final.no_contact_ticks>0 and bend_final.stamps>0 and bend_final.no_contact_stamps==0 and bend_final.peak_live_marks<=8,"verified ordinary verge contacts alone produced bounded visual blade press")
		check(actual_peak_seats>0 and actual_recovering>0,"actual existing source leaf roots affected and recovering marks observed")
		check(bend_final.actual_shader_count==bend_final.live_marks and field.blade_source.source_material.get_shader_parameter("blade_color")!=null,"actual source material and real uniform state")
		game.source_blade_bend.stop()
		check(game.source_blade_bend.snapshot().actual_shader_count==0,"no permanent source blade deformation after cleanup")
		field.queue_free()
	check(game.tire.mass==initial_mass and game.tire.physics_material_override==material and runtime.read_only,"physical source body/material and read-only mode unchanged")
	var out:Dictionary={"rows":rows,"path_m":game.path_length,"score":game.stage_score,"hits":game.hit_ids.keys(),"contact":final,"bend":bend_final,"actual_affected_seats_peak":actual_peak_seats,"actual_recovering_marks_peak":actual_recovering,"witnesses":witnesses}
	game.queue_free()
	for i in 3:await process_frame
	return out
func run()->void:
	var baseline:Dictionary=await run_arm(false)
	if baseline.is_empty():check(false,"actual unmodified source verge legal witness");quit(1);return
	var candidate:Dictionary=await run_arm(true)
	if candidate.is_empty():check(false,"actual source contact plant legal witness");quit(1);return
	var same:bool=baseline.rows.size()==180 and candidate.rows.size()==180
	var first_difference:Dictionary={}
	check(baseline.rows.size()==180 and candidate.rows.size()==180,"both ordinary releases sampled exact actual physics ticks 1 through 180")
	var peak_delta:=0.0
	if same:
		for i in baseline.rows.size():
			var a:Dictionary=baseline.rows[i];var b:Dictionary=candidate.rows[i]
			var delta:=Vector3(float(a.position[0]),float(a.position[1]),float(a.position[2])).distance_to(Vector3(float(b.position[0]),float(b.position[1]),float(b.position[2])))
			peak_delta=maxf(peak_delta,delta)
			var avel:=Vector3(float(a.velocity[0]),float(a.velocity[1]),float(a.velocity[2]));var bvel:=Vector3(float(b.velocity[0]),float(b.velocity[1]),float(b.velocity[2]))
			var aang:=Vector3(float(a.angular_velocity[0]),float(a.angular_velocity[1]),float(a.angular_velocity[2]));var bang:=Vector3(float(b.angular_velocity[0]),float(b.angular_velocity[1]),float(b.angular_velocity[2]))
			if a.tick!=i+1 or b.tick!=i+1 or delta>.001 or avel.distance_to(bvel)>.001 or aang.distance_to(bang)>.001 or a.score!=b.score or a.hits!=b.hits or a.contact!=b.contact or a.role!=b.role:
				same=false
				if first_difference.is_empty():first_difference={"row":i,"baseline":a,"candidate":b,"body_delta_m":delta}
	check(same and absf(float(baseline.path_m)-float(candidate.path_m))<.001 and baseline.score==candidate.score and baseline.hits==candidate.hits,"exact ordinary physical route, angular/linear movement, actual contacts, score and hits unaffected by source leaf bend")
	print("SWISS SOURCE VERGE REAL WITNESS ",JSON.stringify({"launch":{"x":Q.x,"z":Q.y,"heading":HEADING,"speed":POWER},"path_m":candidate.path_m,"score":candidate.score,"max_actual_body_delta_m":peak_delta,"first_difference":first_difference,"baseline_rows":baseline.rows,"rows":candidate.rows,"contact":candidate.contact,"bend":candidate.bend,"actual_source_seats_peak":candidate.actual_affected_seats_peak,"actual_recovering_marks_peak":candidate.actual_recovering_marks_peak,"witnesses":candidate.witnesses}))
	print("SWISS SOURCE VERGE BEND QA ",passes,"/",passes+failures);quit(failures)
