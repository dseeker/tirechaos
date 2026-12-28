extends SceneTree
## Actual real Speed session. No injected position, force or score; all
## launches use normal controls and actual swept gate crossings.
var game:AdvancedTireTrials
var checks:=0
var failures:=0
var outcomes:Array=[]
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
	var stage:=game.stage;var flag:=game.speed_intent_review;var cp:=game.checkpoints[0];var width:=game.checkpoint_half_widths[0]
	var expected_offset:=SpeedIntentionalLaunch.lateral_offset(stage) if flag else 0.0
	var expected_width:=SpeedIntentionalLaunch.half_width(stage) if flag else float([5.5,5.1,4.7][stage])
	check(absf(cp.z-game._course_center(cp.x)-expected_offset)<.00001 and absf(width-expected_width)<.00001 and cp.x==12.0,"actual first scored gate center and acceptance width")
	check(game.camera.global_basis.x.dot(Vector3.BACK)>.5,"actual ready camera right side is +Z, positive aim D/right")
	var posts:=0;var bar:=0;var labels:=0
	for n in game.world_node.get_children():
		if n is Label3D and absf(n.position.x-(cp.x-.09))<.001 and absf(n.position.z-cp.z)<.001:
			if n.text==("GATE 01 / "+SpeedIntentionalLaunch.side(stage) if flag else "GATE 01"):labels+=1
		if n is Node3D and absf(n.position.x-cp.x)<.001 and n.get_child_count()==1 and n.get_child(0) is MeshInstance3D:
			var mi:MeshInstance3D=n.get_child(0)
			if not mi.mesh is BoxMesh:continue
			if mi.mesh.size.is_equal_approx(Vector3(.10,2.4,.10)) and absf(absf(n.position.z-cp.z)-width)<.001 and not n is CollisionObject3D:posts+=1
			if mi.mesh.size.is_equal_approx(Vector3(.12,.15,width*2.0)) and absf(n.position.z-cp.z)<.001 and not n is CollisionObject3D:bar+=1
	check(posts==2 and bar==1 and labels==1,"two visible posts, exact-width bar and matching first gate label from score geometry")
	check(game.world_node.find_children("*","CollisionObject3D",true,false).size()==1,"only existing physical course, no invisible gate barrier or additional physical obstacle")
	check(game.power==2.0 and game.power_slider.min_value==2.0 and game.aim==0.0 and game.angle_slider.min_value==-35.0 and game.angle_slider.max_value==35.0,"ordinary launch starts neutral at minimum power, preserves accessible range")
	if flag:
		check(game.choice.recordless() and game._course_revision()==4 and game.status_label.text=="FIRST GATE / AIM "+SpeedIntentionalLaunch.side(stage),"review visibly recordless and correct aim side prompt")
	var physical:StaticBody3D=game.world_node.get_node("PhysicalCourse");var collider:Array=[];var later:Array=[];var bad:=0
	for n in physical.get_children():
		if not n is CollisionShape3D or not n.shape is ConcavePolygonShape3D:bad+=1;continue
		collider.append({"pos":v3(n.position),"faces":n.shape.get_faces().size()/3,"sha256":byte_hash(var_to_bytes(n.shape.get_faces()))})
	var count:int=[14,21,30][stage]
	for i in range(1,game.checkpoints.size()):
		var x:=28.0+(game.course_len-50.0)*float(i)/float(count-1)
		var w:=game.course_width*(.44 if i%3!=1 else (.42-.012*stage));var z:=game._course_center(x)
		var g:=game.checkpoints[i]
		if absf(g.x-x)>.0005 or absf(g.z-z)>.00005 or absf(g.y-game._height(x,z))>.0005 or absf(game.checkpoint_half_widths[i]-w)>.00001:bad+=1
		later.append([v3(g),game.checkpoint_half_widths[i]])
	check(bad==0 and game.checkpoints.size()==count,"original every later checkpoint and physical tiled course preserved")
	print("SPEED_LAYOUT_COMMON ",JSON.stringify({"stage":stage+1,"course_len":game.course_len,"course_width":game.course_width,"course_drop":game.course_drop,"lie":v3(game.lie),"goal":v3(game.goal),"physical_tiles":game.physical_course_tiles,"physical_triangles":game.physical_course_triangles,"friction":physical.physics_material_override.friction,"bounce":physical.physics_material_override.bounce,"collider":collider,"later":later},"",true,true))
	print("SPEED_LAYOUT_FIRST ",JSON.stringify({"stage":stage+1,"first":v3(cp),"width":width,"posts":posts,"bar":bar,"label":labels,"camera_right":v3(game.camera.global_basis.x),"active":flag}))
func shoot(setup:Vector3,label:String)->Dictionary:
	game.power_slider.value=setup.x;game.angle_slider.value=setup.y;game.offset_slider.value=setup.z
	check(absf(game.aim-setup.y)<.26 and absf(game.power-setup.x)<.26 and absf(game.offset-setup.z)<.06,label+" actual selected controls accepted")
	root.gui_release_focus();var e:=InputEventKey.new();e.keycode=KEY_SPACE;e.pressed=true;game._unhandled_key_input(e)
	check(game.state==AdvancedTireTrials.State.RUNNING,label+" public Space launches true rigid tire")
	if game.state!=AdvancedTireTrials.State.RUNNING:return {}
	for i in ceili(game.course_limit*120)+1200:
		await physics_frame
		if game.state!=AdvancedTireTrials.State.RUNNING:break
	check(game.state==AdvancedTireTrials.State.RESULT and not game.last_result.is_empty() and game.tire.position.is_finite(),label+" actual natural terminal finite physics")
	var r:Dictionary=game.last_result.duplicate(true);var w:Dictionary=r.get("launch_gate",{})
	if not w.is_empty():
		check(absf(w.crossing[0]-12.0)<.00001 and absf(w.gate[2]-game.checkpoints[0].z)<.00001 and absf(w.half_width-game.checkpoint_half_widths[0])<.00001,label+" witnessed exact actual swept crossing of first score plane")
	var row:Dictionary={"stage":game.stage+1,"label":label,"setup":[setup.x,setup.y,setup.z],"result":r};outcomes.append(row);print("SPEED_INTENT_ACTUAL ",JSON.stringify(row));return r
func retry()->void:game.advance();await ticks(4);check(game.state==AdvancedTireTrials.State.AIM,"normal retry/advance returns to ready")
func run()->void:
	check(not SpeedIntentionalLaunch.requested(PackedStringArray([])) and SpeedIntentionalLaunch.requested(PackedStringArray([SpeedIntentionalLaunch.FLAG])) and not SpeedIntentionalLaunch.requested(PackedStringArray([SpeedIntentionalLaunch.FLAG,SpeedIntentionalLaunch.NEGATIVE])) and SpeedIntentionalLaunch.requested(PackedStringArray([]),true,false) and not SpeedIntentionalLaunch.requested(PackedStringArray([]),true,true),"independent default/active/negative flag and Web source selection")
	var record_path:="user://tire_trials_records.cfg";var existed:=FileAccess.file_exists(record_path);var before:=FileAccess.get_file_as_bytes(record_path) if existed else PackedByteArray()
	game=load("res://scenes/speed_demon.tscn").instantiate();root.add_child(game);await ticks(4)
	var layout_only:="--qa-speed-intent-layout-only" in OS.get_cmdline_user_args()
	if layout_only:
		for stage in 3:
			if stage!=0:game.stage=stage;game._build_stage();await ticks(4)
			inspect()
		print("SPEED INTENT LAYOUT %d assertions, %d failures"%[checks,failures]);quit(1 if failures>0 else 0);return
	check(game.speed_intent_review,"active design explicitly requested")
	# Demonstrate a distinct reasonable deliberate launch, not one exact
	# hardcoded winning setting; reset normal UI, then play the progression.
	var alt:=await shoot(Vector3(10.5,13.5,.4),"alternate_stage1")
	check(alt.get("success",false) and alt.distance_m>=1200 and alt.launch_gate.accepted,"different reasonable deliberate launch naturally completes stage1")
	game._reset();await ticks(4)
	for stage in 3:
		check(game.stage==stage,"actual progression stage "+str(stage+1));inspect()
		if stage==0:
			var minimal:=await shoot(Vector3(2,0,0),"minimum_neutral_stage1")
			check(not minimal.get("success",false) and minimal.checkpoints==0,"ordinary untouched minimum neutral does not solve")
			await retry()
		var before_score:=game.score
		var neutral:=await shoot(Vector3(9,0,0),"neutral")
		check(neutral.reason=="MISSED CHECKPOINT" and neutral.checkpoints==0 and not neutral.launch_gate.accepted and neutral.launch_gate.lateral_error>neutral.launch_gate.half_width and game.score==before_score,"old neutral 9m/s genuinely misses shifted first gate, no points")
		await retry();check(game.stage==stage,"miss preserves actual same stage")
		var desired:Vector3=[Vector3(9,12,.8),Vector3(9,-15,-.8),Vector3(9,17,.8)][stage]
		var wrong:=await shoot(Vector3(9,-desired.y,-desired.z),"wrong_side")
		check(wrong.reason=="MISSED CHECKPOINT" and wrong.checkpoints==0 and not wrong.launch_gate.accepted and wrong.launch_gate.lateral_error>wrong.launch_gate.half_width and game.score==before_score,"deliberate wrong side truly misses, no points")
		await retry();check(game.stage==stage,"wrong side retry preserves stage")
		var ok:=await shoot(desired,"deliberate")
		check(ok.success and ok.launch_gate.accepted and ok.checkpoints==ok.required and ok.distance_m>=[1200.0,1950.0,2800.0][stage] and ok.reached_section==7 and ok.duration_s>35.0,"chosen bearing naturally finishes entire original route and all gates")
		game.advance();await ticks(4)
	check(game.state==AdvancedTireTrials.State.COMPLETE and game.score==6935,"actual normal progression reaches complete across all three courses")
	check(FileAccess.file_exists(record_path)==existed and (not existed or FileAccess.get_file_as_bytes(record_path)==before),"experimental session left prior scored record bytes untouched")
	print("SPEED INTENT REVIEW %d assertions, %d failures"%[checks,failures]);quit(1 if failures>0 else 0)
