extends SceneTree
## Natural ordinary career launch, no injected velocity, terrain or score.
## Report measured visibility and actual unique hits; an organically missed
## family is a valid gameplay result, not a fabricated collision success.
func _initialize()->void:call_deferred("run")
func run()->void:
	var game=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game)
	for i in 4:await physics_frame
	for i in 6:game.career.progress.clean_stars[i]=2 if i<3 else 0
	if not game._career_set_stage(3,CareerProgress.Mode.CAREER):quit(1);return
	for i in 4:await physics_frame
	var family:Array=game.world.voxel_outcrops
	if family.size()<6:quit(1);return
	game._select_tire(5);game.slow_enabled=false
	var angle:=0.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--bearing="):angle=arg.trim_prefix("--bearing=").to_float()
	game.aim_slider.value=angle;game.power_slider.value=game.power_slider.max_value;game.launch()
	if game.state!="RUNNING":quit(1);return
	var observations:Dictionary={}
	for arch in family:observations[str(arch.name)]={"min_m":99999.0,"framed":0,"near_samples":0,"branch":arch.get_meta("radial_catchment",-1)}
	for i in 21600:
		await physics_frame
		if i%3==0:
			for arch in family:
				var d:float=game.tire.position.distance_to(arch.position)
				var row:Dictionary=observations[str(arch.name)];row.min_m=minf(row.min_m,d)
				if d<90.0:
					row.near_samples+=1
					if game.camera.is_position_in_frustum(arch.global_position):row.framed+=1
		if game.state!="RUNNING" or game.total_path>1750.0:break
	var edits:Array[Dictionary]=[]
	var unique:=true
	for arch in family:
		if arch.edit_state>0:
			var id:="rigid:"+str(arch.name)
			var hit:bool=game.career_hits.hits.has(id)
			unique=unique and hit
			edits.append({"id":id,"ledger":hit,"contact":arch.last_edit})
	var visible_frames:=0
	for row in observations.values():visible_frames+=row.framed
	print("NATURAL FAMILY OBSERVED bearing=",angle," path=",game.total_path," state=",game.state," score=",game.stage_score," visible_frames=",visible_frames," actual_edit_count=",edits.size()," unique_hit_ledger=",unique," observations=",JSON.stringify(observations)," genuine_edits=",JSON.stringify(edits))
	game.queue_free();await process_frame;quit(0 if unique else 1)
