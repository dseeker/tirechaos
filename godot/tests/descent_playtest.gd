extends SceneTree
const CompactTargets=preload("res://tests/compact_target_contract.gd")
var game: Node3D
var assertions:=0
var failures:=0
var capture_path:=""
var rendered:=false
var brief_capture:=false

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a=="--brief-capture": brief_capture=true
		if a.begins_with("--capture-dir="):
			capture_path=a.trim_prefix("--capture-dir=")
			rendered=true
	call_deferred("run")

func check(condition: bool,label: String) -> void:
	assertions+=1
	if not condition: failures+=1
	print(("PASS " if condition else "FAIL ")+label)

func frame(count:=1) -> void:
	for i in count:
		await physics_frame
		await process_frame

func capture(label: String) -> void:
	if not rendered: return
	if brief_capture and not (label.ends_with("summit") or label=="0-03-impact"): return
	RenderingServer.render_loop_enabled=true
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	var result:=image.save_png(capture_path+"/"+label+".png")
	check(result==OK,"capture "+label)
	RenderingServer.render_loop_enabled=false

func run() -> void:
	if rendered:
		DirAccess.make_dir_recursive_absolute(capture_path)
		RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	game.practice_mode=true
	await frame(2)
	for b in MountainWorld.BIOMES.size():
		if b!=0:
			game.load_stage(b,true)
			await frame(2)
		check(CompactTargets.matches(game.world),"stage %d exact original and authored catalog target IDs in central and flank pockets"%b)
		check(game.world.height(MountainWorld.START,0)-game.world.height(game.world.finish_x,0)>float(MountainWorld.BIOMES[b].drop)*0.70,"stage %d genuine descent"%b)
		check(game.tire.freeze,"stage %d preview frozen"%b)
		await capture("%d-01-summit"%b)
		if b>=4:
			game._select_tire(1)
			game.power_slider.value=12.0
			game.aim_slider.value=6.0
		game.launch()
		check(game.shots==4 and game.state=="RUNNING","stage %d spends exactly one tire"%b)
		var visited:=false
		var captured_hit:=false
		var max_x: float=game.tire.position.x
		var slow_seen:=false
		var previous_score:=0
		var monotonic:=true
		for i in 8200:
			await frame()
			max_x=maxf(max_x,game.tire.position.x)
			if game.stage_score<previous_score: monotonic=false
			previous_score=game.stage_score
			if game.slow_time>0: slow_seen=true
			if game.tire.position.x>0 and not visited:
				visited=true
				await capture("%d-02-descent"%b)
			if game.impact_count>0 and not captured_hit:
				captured_hit=true
				await capture("%d-03-impact"%b)
			if game.state=="RESULTS": break
		check(max_x>0.0,"stage %d travels downhill (%0.1f)"%[b,max_x])
		# On the revised Swiss stage, a real shallow-water entry is also
		# a physical contact, so a clear water-focused route need not hit props.
		check(game.impact_count>0 or game.fixed_hit_count>0 or (b==4 and game.water_entries>0),"stage %d real contact (targets %d, fixed %d, water %d)"%[b,game.impact_count,game.fixed_hit_count,game.water_entries])
		check(game.stage_score>0 and monotonic,"stage %d monotonic score (%d)"%[b,game.stage_score])
		check(slow_seen,"stage %d automatic slow motion"%b)
		check(game.state=="RESULTS","stage %d reaches bounded result"%b)
		check(is_finite(game.distance),"stage %d finite physics state"%b)
		print("STAGE %d score %d distance %.1f impacts %d shots %d result %s"%[b,game.stage_score,game.distance,game.impact_count,game.shots,game.state])
		if game.state=="RESULTS":
			var score: int=game.stage_score
			game.start_replay()
			check(game.replaying,"stage %d starts highlight replay"%b)
			game._play_replay(999.0)
			check(not game.replaying and game.stage_score==score,"stage %d replay restores score"%b)
			await capture("%d-04-results"%b)
			var old_stage: int=game.biome
			var passed: bool=score>=int(MountainWorld.BIOMES[b].target) and not game.run_failed
			game.advance()
			await frame(2)
			check(game.state=="READY" and (game.biome!=(old_stage) if passed else game.shots==4),"stage %d progression / retry"%b)
	print("DESCENT QA %d assertions, %d failures"%[assertions,failures])
	quit(1 if failures>0 else 0)
