extends SceneTree
## Actual game contact graph and score witnesses. Real ordinary launches
## and retry/advance; no force, body arrangement or score manipulation.
var g:AdvancedTireTrials
var checks:=0
var failures:=0
var earned:=0
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func v3(v:Vector3)->Array:return [v.x,v.y,v.z]
func byte_hash(bytes:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(bytes);return h.finish().hex_encode()
func inspect():
	var stage:=g.stage;var body:StaticBody3D=g.world_node.get_node("PhysicalCourse");var collider:Array=[];var props:Array=[];var bad:=0
	for c in body.get_children():
		if not c is CollisionShape3D or not c.shape is ConcavePolygonShape3D:bad+=1;continue
		collider.append({"pos":v3(c.position),"sha":byte_hash(var_to_bytes(c.shape.get_faces()))})
	for b in g.chain_bodies:
		var shape:CollisionShape3D=b.get_child(0);var data:Array=[]
		if shape.shape is BoxShape3D:data=v3(shape.shape.size)
		elif shape.shape is CylinderShape3D:data=[shape.shape.radius,shape.shape.height]
		else:bad+=1
		props.append({"position":v3(b.position),"shape":shape.shape.get_class(),"dimensions":data,"shape_rotation":v3(shape.rotation),"mass":b.mass,"friction":b.physics_material_override.friction,"bounce":b.physics_material_override.bounce,"layer":b.collision_layer,"mask":b.collision_mask})
	check(bad==0 and g.chain_bodies.size()==16+stage*5,"actual original physical prop/collider layout count")
	check(g.power==2.0 and g.aim==0.0 and g.offset==0.0 and g.power_slider.min_value==2.0 and g.angle_slider.min_value==-35.0 and g.angle_slider.max_value==35.0,"original neutral minimum input and legal aim preserved")
	if g.artist_goals_review:check(g.choice.recordless() and g.status_label.text=="TARGET %d OBJECTS / CHAIN %d+"%[ArtistChainGoals.objects(stage),ArtistChainGoals.depth(stage)],"active explicit goal prompt and recordless review")
	print("ARTIST_LAYOUT_COMMON ",JSON.stringify({"stage":stage+1,"course_len":g.course_len,"course_width":g.course_width,"lie":v3(g.lie),"goal":v3(g.goal),"collider":collider,"props":props},"",true,true))
func fire(label:String,power:float,aim:=0.0,offset:=0.0)->Dictionary:
	var score_before:=g.score;g.power_slider.value=power;g.angle_slider.value=aim;g.offset_slider.value=offset
	check(absf(g.power-power)<.26 and absf(g.aim-aim)<.26 and absf(g.offset-offset)<.06,label+" actual normal controls accepted")
	root.gui_release_focus();var e:=InputEventKey.new();e.keycode=KEY_SPACE;e.pressed=true;g._unhandled_key_input(e)
	check(g.state==AdvancedTireTrials.State.RUNNING,label+" public Space launches live rigid tire and props")
	if g.state!=AdvancedTireTrials.State.RUNNING:return {}
	for i in 4200:
		await physics_frame
		if g.state==AdvancedTireTrials.State.RESULT:break
	check(g.state==AdvancedTireTrials.State.RESULT and g.tire.position.is_finite(),label+" real natural finite terminal")
	var r:Dictionary=g.last_result.duplicate(true);var actual_points:=0;var actual_depth:=0;var indirect_count:=0;var finite:=true
	for level in g.chain_labels.values():
		actual_points+=20+10*mini(int(level)-1,9);actual_depth=maxi(actual_depth,int(level));indirect_count+=int(level>1)
	for b in g.chain_bodies:
		if not b.position.is_finite():finite=false
	check(finite and r.objects==g.chain_labels.size() and r.chain_depth==actual_depth and r.points==actual_points and g.score==score_before+actual_points,label+" original real chain credit and score formula exact")
	earned+=actual_points
	if g.artist_goals_review:
		var should:=ArtistChainGoals.met(g.stage,r.objects,r.chain_depth,r.direct)
		check(r.success==should and r.goal_met==should and r.goal_objects==ArtistChainGoals.objects(g.stage) and r.goal_depth==ArtistChainGoals.depth(g.stage) and r.recordless,label+" success derives only from measured qualifying physical chain")
		if not should:check(g.launch_button.text=="RETRY LEVEL",label+" actual retry visible")
		else:check(g.launch_button.text=="CONTINUE ▶" and indirect_count>0,label+" actual qualifying indirect chain and continue visible")
	print("ARTIST_REVIEW_ACTUAL ",JSON.stringify({"label":label,"stage":g.stage+1,"input":[power,aim,offset],"actual_scored_labels":g.chain_labels.size(),"indirect_labels":indirect_count,"body_finite":finite,"contact_graph_entries":g.chain_contacts.size(),"result":r}));return r
func retry(stage:int,score:int)->void:
	g.advance();await ticks(4)
	check(g.stage==stage and g.state==AdvancedTireTrials.State.AIM and g.score==score,"actual failed goal retries same stage and preserves real earned points")
func run()->void:
	check(not ArtistChainGoals.requested(PackedStringArray([])) and ArtistChainGoals.requested(PackedStringArray([ArtistChainGoals.FLAG])) and not ArtistChainGoals.requested(PackedStringArray([ArtistChainGoals.FLAG,ArtistChainGoals.NEGATIVE])) and ArtistChainGoals.requested(PackedStringArray([]),true,false) and not ArtistChainGoals.requested(PackedStringArray([]),true,true),"independent default/active/negative flag and Web source selection")
	var record_path:="user://tire_trials_records.cfg";var existed:=FileAccess.file_exists(record_path);var before:=FileAccess.get_file_as_bytes(record_path) if existed else PackedByteArray()
	g=load("res://scenes/avalanche_artist.tscn").instantiate();root.add_child(g);await ticks(4)
	if "--qa-artist-baseline-only" in OS.get_cmdline_user_args():
		for stage in 5:
			if stage!=0:g.stage=stage;g._build_stage();await ticks(4)
			inspect()
		# Historical default/negative behavior: actual minimum zero-contact
		# shots still consume each stage. This is a rollback witness, not
		# approval of the ordinary progression gap.
		g._reset();await ticks(4)
		for stage in 5:
			var miss:=await fire("baseline_zero_progression",2.0)
			check(not g.artist_goals_review and not miss.success and miss.objects==0 and miss.points==0,"ordinary zero-contact baseline misses")
			g.advance();await ticks(4)
			check(g.stage==stage+1,"ordinary original miss progression reproduced")
		check(g.state==AdvancedTireTrials.State.COMPLETE and g.score==0,"ordinary baseline original zero-score completion reproduced")
		print("ARTIST GOAL BASELINE %d assertions, %d failures"%[checks,failures]);quit(1 if failures>0 else 0);return
	check(g.artist_goals_review and g.choice.recordless(),"active Artist progression explicitly recordless")
	var accepted:=0;var observed_partial:=0
	for stage in 5:
		check(g.stage==stage and g.state==AdvancedTireTrials.State.AIM,"actual normal progression reaches stage "+str(stage+1));inspect()
		var minimal:=await fire("untouched_minimum",2.0)
		check(not minimal.success and minimal.objects==0 and minimal.points==0,"ordinary untouched minimum truly misses")
		await retry(stage,g.score)
		var neutral:=await fire("neutral_9",9.0)
		check(not neutral.success and neutral.objects<neutral.goal_objects,"old neutral route cannot qualify")
		if neutral.objects>0:observed_partial+=1
		await retry(stage,g.score)
		if stage in [2,3,4]:
			var side:=signf(g.chain_bodies[0].position.z)
			var partial:=await fire("legal_tail_partial",9.0,side*10.0,-side*1.6)
			check(not partial.success and partial.objects>0 and partial.points>0,"actual nonzero partial physical chain insufficient to clear material goal")
			if not partial.success and partial.objects>0:observed_partial+=1
			await retry(stage,g.score)
		var qualified:=false
		for variant in [Vector2(9.0,0.0),Vector2(9.5,0.0),Vector2(10.0,.25),Vector2(8.75,0.0)]:
			var r:=await fire("intentional_starter",variant.x,variant.y,g.chain_bodies[0].position.z)
			if r.success:
				check(r.objects>=ArtistChainGoals.objects(stage) and r.chain_depth>=ArtistChainGoals.depth(stage) and r.objects>r.direct and g.chain_contacts.size()>0,"actual qualifying physical cascade clears goal")
				qualified=true;accepted+=1;break
			await retry(stage,g.score)
		check(qualified,"natural deliberate chain can clear level "+str(stage+1))
		if not qualified:quit(1);return
		g.advance();await ticks(4)
	check(accepted==5 and g.state==AdvancedTireTrials.State.COMPLETE and g.stage==5 and g.score==earned,"all five actual qualifying layouts complete, cumulative real score conserved")
	check(observed_partial>=2,"concrete late real partial-score misses proven")
	check(FileAccess.file_exists(record_path)==existed and (not existed or FileAccess.get_file_as_bytes(record_path)==before),"active progression leaves prior normal score bytes untouched")
	print("ARTIST GOALS REVIEW %d assertions, %d failures"%[checks,failures]);quit(1 if failures>0 else 0)
