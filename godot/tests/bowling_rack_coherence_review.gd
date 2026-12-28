extends SceneTree
## Actual game contact witnesses, legal moving-rack shots and normal progression.
## Fixtures select existing late racks; never edit pin positions or physics.
var g:TireTrials
var direct:Dictionary={}
var pin_pairs:Dictionary={}
var first_pair:Dictionary={}
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func scene(path:String)->void:
	if is_instance_valid(g):root.remove_child(g);g.queue_free();await process_frame
	g=load("res://scenes/"+path+".tscn").instantiate();root.add_child(g);await ticks(4)
func fixture(r:int)->void:
	await scene("tire_bowling")
	g.round_index=r;g.roll_index=0;g.down_this_round=0;g._rack();g._aim_ready();await ticks(4)
func min_spacing()->float:
	var d:=100.0
	for i in g.pins.size():
		for j in range(i+1,g.pins.size()):
			var a:=g.pins[i].position;var b:=g.pins[j].position;d=minf(d,Vector2(a.x-b.x,a.z-b.z).length())
	return d
func diameter()->float:
	var rad:=0.0
	for p in (g.pin_shape as ConvexPolygonShape3D).points:rad=maxf(rad,Vector2(p.x,p.z).length())
	return 2.0*rad
func pin_contact(other:Node,pin:RigidBody3D)->void:
	if g.state!=TireTrials.State.ROLLING or not other is RigidBody3D:return
	if other==g.active_tire:direct[str(pin.name)]=true
	elif g.pins.has(other):
		var names:=[str(pin.name),str(other.name)];names.sort();pin_pairs["/".join(names)]=true
		if first_pair.is_empty():first_pair={"pins":names,"elapsed":g.shot_clock,"tire_x":g.active_tire.position.x}
func shot(label:String,power:float,aim:float,offset:float)->Dictionary:
	var gap:=min_spacing();var hull:=diameter();var release_clock:=g.clock
	direct.clear();pin_pairs.clear();first_pair.clear()
	for p in g.pins:
		var cb:=pin_contact.bind(p)
		if not p.body_entered.is_connected(cb):p.body_entered.connect(cb)
	g.power_slider.value=power;g.angle_slider.value=aim;g.offset_slider.value=offset
	check(absf(g.power-power)<.26 and absf(g.aim-aim)<.26 and absf(g.offset-offset)<.06,label+" actual player-selected controls")
	root.gui_release_focus();var e:=InputEventKey.new();e.keycode=KEY_SPACE;e.pressed=true;g._unhandled_key_input(e)
	check(g.state==TireTrials.State.ROLLING,label+" real Space launch of rigid tire")
	if g.state!=TireTrials.State.ROLLING:return {}
	var xmax:=-100.0;var min_pin_x:=100.0
	for i in 4200:
		await physics_frame
		xmax=maxf(xmax,g.active_tire.position.x)
		for p in g.pins:min_pin_x=minf(min_pin_x,p.position.x)
		if g.state==TireTrials.State.RESULT:break
	check(g.state==TireTrials.State.RESULT and g.active_tire.position.is_finite(),label+" natural terminal finite physical result")
	var r:Dictionary=g.last_result.duplicate(true);var actual_points:int=r.pins*10+(200 if r.strike else (100 if r.spare else 0))
	check(r.points==actual_points,label+" original strike/spare/physical-count scoring formula")
	var row:Dictionary={"label":label,"rack":g.round_index+1,"input":[power,aim,offset],"launch_clock":release_clock,"pin_gap_m":gap,"collider_diameter_m":hull,"tire_max_x":xmax,"min_pin_x":min_pin_x,"tire_pin_direct_count":direct.size(),"pin_pin_pairs":pin_pairs.keys(),"first_pin_pair":first_pair.duplicate(true),"result":r}
	print("BOWLING_REVIEW_ACTUAL ",JSON.stringify(row));return row
func overlap_witness()->void:
	for r in [3,4]:
		await fixture(r)
		var row:=await shot("same_phase_minimum",3.0,0.0,0.0)
		if row.is_empty():return
		check(row.tire_pin_direct_count==0 and row.tire_max_x<row.min_pin_x-2.0,"same-phase minimum never reaches or directly touches any pin rack "+str(r+1))
		if g.bowling_coherence_review:
			check(row.pin_gap_m>.52 and row.pin_gap_m>row.collider_diameter_m and row.pin_pin_pairs.is_empty() and row.result.pins==0 and row.result.points==0,"corrected actual legal spacing prevents self-hit/free score rack "+str(r+1))
		else:
			check(row.pin_gap_m<row.collider_diameter_m and row.pin_pin_pairs.size()>0 and row.result.pins>0 and row.result.points>0,"historical overlap free-score defect physically reproduced rack "+str(r+1))
func positive_phase()->void:
	for i in 1000:
		if g.pins[0].position.z>.65:break
		await physics_frame
func run()->void:
	check(not BowlingRackCoherence.requested(PackedStringArray([])) and BowlingRackCoherence.requested(PackedStringArray([BowlingRackCoherence.FLAG])) and not BowlingRackCoherence.requested(PackedStringArray([BowlingRackCoherence.FLAG,BowlingRackCoherence.NEGATIVE])) and BowlingRackCoherence.requested(PackedStringArray([]),true,false) and not BowlingRackCoherence.requested(PackedStringArray([]),true,true),"independent default/active/negative flag and Web source selection")
	var record_path:="user://tire_trials_records.cfg";var existed:=FileAccess.file_exists(record_path);var before:=FileAccess.get_file_as_bytes(record_path) if existed else PackedByteArray()
	await overlap_witness()
	if "--qa-bowling-baseline-only" in OS.get_cmdline_user_args():
		check(not g.bowling_coherence_review,"default/negative explicitly remains original moving animation")
		print("BOWLING RACK BASELINE %d assertions, %d failures"%[checks,failures]);quit(1 if failures>0 else 0);return
	check(g.bowling_coherence_review and g.choice.recordless(),"active Bowling explicitly recordless")
	# Check actual positions through a full visible sway cycle, all rounds.
	for r in 5:
		await fixture(r)
		var min_gap:=100.0;var lo:=100.0;var hi:=-100.0;var amp:=BowlingRackCoherence.amplitude(r)
		for i in ceili(TAU/(1.1+r*.33)*120)+4:
			await physics_frame;min_gap=minf(min_gap,min_spacing());lo=minf(lo,g.pins[0].position.z);hi=maxf(hi,g.pins[0].position.z)
		check(min_gap>.529 and min_gap>diameter(),"actual full-cycle pin spacing stays legal rack "+str(r+1))
		check(absf(lo+amp)<.003 and absf(hi-amp)<.003,"actual full-cycle original moving amplitude preserved rack "+str(r+1))
		print("BOWLING_SWEEP_ACTUAL ",JSON.stringify({"rack":r+1,"min_gap":min_gap,"sway_min":lo,"sway_max":hi,"authored_amplitude":amp,"diameter":diameter()}))
	for r in [3,4]:
		await fixture(r);await positive_phase()
		var wrong:=await shot("wrong_side_moving_rack",12.0,0.0,-2.0)
		check(wrong.tire_pin_direct_count==0 and wrong.result.pins==0 and wrong.result.points==0,"genuine high-power wrong-side miss rack "+str(r+1))
		await fixture(r);await positive_phase()
		var head:=g.pins[0].position.z;check(head>.65,"actual moving head reaches deliberate target line")
		var strike:=await shot("aligned_moving_rack",12.0,0.0,head)
		check(strike.tire_pin_direct_count>0 and strike.result.strike and strike.result.pins==10 and strike.result.points==300,"actual aimed moving rack strike "+str(r+1))
	# Natural pin collisions may differ with preceding legal runs. Try a
	# finite set of genuine glancing shots, and use the actual remaining
	# pin positions for the ordinary 2nd throw. No score or state injection.
	var real_spares:=0;var real_partials:=0
	for glance in [.38,.72,1.0,.55]:
		await fixture(3);await positive_phase()
		var first:=await shot("spare_first_glance",12.0,0.0,g.pins[0].position.z+glance)
		if first.result.pins<=0 or first.result.pins>=10:continue
		real_partials+=1;check(first.tire_pin_direct_count>0 and not first.result.strike,"actual first partial leaves genuine standing pins")
		g.advance();await ticks(4);check(g.roll_index==1 and g.pins.size()==10-first.result.pins,"real second roll preserves remaining actual pins")
		var last_pin:=g.pins[0];var off:=clampf(last_pin.position.z,-2.1,2.1);var heading:=rad_to_deg(atan2(last_pin.position.z-off,last_pin.position.x-TireTrials.START_X))
		var second:=await shot("spare_real_second",12.0,heading,off)
		if second.result.spare and second.result.total==10 and second.result.score==200 and second.tire_pin_direct_count>0:real_spares+=1;break
	check(real_partials>0 and real_spares>0,"at least one true second roll clears actual rack, original spare points")
	# Normal full five-rack progression, choosing the moving head line.
	await scene("tire_bowling")
	while g.state!=TireTrials.State.COMPLETE:
		if g.round_index>0 and g.roll_index==0:
			var want:=BowlingRackCoherence.amplitude(g.round_index)*.7
			for i in 800:
				if g.pins[0].position.z>want:break
				await physics_frame
		var z:=g.pins[0].position.z;var x:=g.pins[0].position.x;var line:=clampf(z,-2.1,2.1);var bearing:=rad_to_deg(atan2(z-line,x-TireTrials.START_X));var real:=await shot("normal_five_rack_progression",12.0,bearing,line)
		check(real.tire_pin_direct_count>0,"legitimate contact in ordinary five-rack progression")
		g.advance();await ticks(4)
	check(g.round_index==5 and g.state==TireTrials.State.COMPLETE and g.bowling_score>0,"actual whole five-rack progression finishes")
	# The Bowling flag must not affect Curling physics or local entitlement.
	await scene("tire_curling")
	check(not g.bowling_coherence_review and not g.choice.recordless(),"Bowling flag does not affect normal Curling mode or entitlement")
	g.power_slider.value=7.25;root.gui_release_focus();var e:=InputEventKey.new();e.keycode=KEY_SPACE;e.pressed=true;g._unhandled_key_input(e)
	for i in 4200:
		await physics_frame
		if g.state==TireTrials.State.RESULT:break
	check(g.state==TireTrials.State.RESULT and g.last_result.points==100,"unchanged legitimate calibrated Curling physical 100 ring")
	check(FileAccess.file_exists(record_path)==existed and (not existed or FileAccess.get_file_as_bytes(record_path)==before),"prior normal score record bytes untouched")
	print("BOWLING RACK REVIEW %d assertions, %d failures"%[checks,failures]);quit(1 if failures>0 else 0)
