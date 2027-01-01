extends SceneTree
## Genuine unchanged launch and natural actual solver-supported photo grass
## pressure. No direct visual adapter step injection, tire pose or score write.
## QA-only native render pause keeps genuine sampled contact and observers synchronized;
## separate headless observer verifies all observed actual stamp groups with no rendering.
var world:MountainWorld
var game:Node3D
var actor:TireDeformableBody
var adapter:IrishOpenGrassAdapter
var output:=""
var checks:=0
var failures:=0
var observer_mode:=false
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func _capture(name:String,proof:Dictionary)->Dictionary:
	var old_pause:=paused
	var before:=adapter.snapshot()
	var before_pose:=actor.global_transform
	var before_score:int=game.stage_score
	paused=true
	RenderingServer.render_loop_enabled=true
	await process_frame;await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image();var filename:=output.path_join(name+".png");var ok:=image!=null and not image.is_empty() and image.save_png(filename)==OK
	ck(ok,"actual native "+name);RenderingServer.render_loop_enabled=false
	var after:=adapter.snapshot()
	ck(int(after.actual_stamp_groups)==int(before.actual_stamp_groups) and actor.global_transform==before_pose and int(game.stage_score)==before_score,"native sampled contact rendered without advancing actual solver/source/score")
	paused=old_pause
	return {"name":name,"hash":FileAccess.get_sha256(filename) if ok else "","before_render_actual_contact":proof,"after_render_actual_source":after,"camera_position":LabTrace.vec(root.get_camera_3d().global_position),"actual_tire":LabTrace.vec(actor.global_position)}
func _match(history:Array,point:Vector3,impulse:float)->bool:
	for rows:Array in history:
		for row:Dictionary in rows:
			if row.collider==world.surface and (row.point as Vector3).distance_to(point)<.0025 and is_equal_approx(float(row.impulse),impulse):return true
	return false
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--base-turf-contact-dir="):output=arg.trim_prefix("--base-turf-contact-dir=")
		if arg=="--base-turf-contact-observer":observer_mode=true
	ck(not output.is_empty() and ((observer_mode and DisplayServer.get_name()=="headless") or (not observer_mode and DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus")),"actual headless solver-contact observer or native Forward+ witness")
	if failures>0:quit(1);return
	DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);current_scene=game
	for i in 12:await physics_frame
	world=game.world;actor=game.tire;adapter=world.regional_upland_landscape.living_meadow.grass_renderer
	var expected:=ExperimentalFeatures.runtime_requested(&"irish_opengrass_original_base_turf_review")
	var ready:=adapter.snapshot()
	ck(game.state=="READY" and game.stage_score==0 and game.career_hits.hits.is_empty() and adapter.calibrated_contact and adapter.actual_source_leaf_review and not adapter.short_pasture_species_review and adapter.base_source_turf_review==expected,"actual ordinary child career source READY")
	ck(ready.actual_stamp_groups==0 and ready.actual_solver_support_frames==0,"ordinary READY never creates fake source contact")
	ck(adapter.grass._material.get_shader_parameter("trail_map")==adapter.grass._trails.texture and adapter.grass._material.get_shader_parameter("use_trails")==true,"actual same solver source trail texture drives all prior/new leaf and tuft geometry")
	var launch_speed:float=game.speed;var launch_aim:float=game.aim
	var e:=InputEventKey.new();e.pressed=true;e.keycode=KEY_SPACE;game._unhandled_input(e)
	ck(game.state=="RUNNING" and game.speed==launch_speed and game.aim==launch_aim,"ordinary Space launch untouched actual aim/power")
	var history:Array=[];var groups:=0;var matched:=0;var unmatched:=0;var unsupported_new:=0;var formula_errors:=0;var skipped_groups:=0;var evidence:Array=[];var frames:Array=[]
	for i in 360:
		await physics_frame
		history.append(actor.surface_manifolds.duplicate(true))
		if history.size()>4:history.pop_front()
		var s:=adapter.snapshot();var count:=int(s.actual_stamp_groups)
		if count>groups:
			var delta_groups:=count-groups
			if delta_groups!=1:skipped_groups+=delta_groups-1
			groups=count # consume actual observed group before any native capture await
			if not s.current_solver_support:unsupported_new+=delta_groups
			else:
				var p:Array=s.contact_point;var point:=Vector3(float(p[0]),float(p[1]),float(p[2]));var impulse:float=s.contact_impulse_ns;var pressure:float=s.current_source_trail_pressure
				var actual_match:=_match(history,point,impulse)
				if actual_match:matched+=1
				else:unmatched+=1
				var expected_load:=IrishOpenGrassAdapter.contact_strength(float(s.current_load_ratio),float(s.current_nominal_pressure_pa))
				if not is_equal_approx(float(s.current_stamp_strength),expected_load):formula_errors+=1
				var proof:Dictionary={"tick":Engine.get_physics_frames(),"point":p,"impulse_ns":impulse,"actual_direct_solver_match":actual_match,"actual_trail_pressure":pressure,"load_ratio":s.current_load_ratio,"stamp_strength":s.current_stamp_strength,"source_tread_at":adapter.grass.flattened_at(point),"actual_source_mask_covers":adapter.covers(Vector2(point.x,point.z))}
				evidence.append(proof)
				if not observer_mode and actual_match and pressure>.03 and frames.size()<2 and (frames.is_empty() or count>=8):frames.append(await _capture("actual-supported-tread-"+str(frames.size()),proof))
		if i>=120 and (observer_mode or frames.size()==2):break
		if game.state!="RUNNING":break
	ck(groups>=2 and matched==groups and unmatched==0 and skipped_groups==0 and unsupported_new==0 and formula_errors==0,"every actual source stamp group independently observed and matched direct solver, no unsupported/skipped/formula mutation")
	ck((observer_mode and frames.is_empty()) or (not observer_mode and frames.size()==2),"headless has no images or actual native camera source supported tread two frames")
	ck(adapter.find_children("*","CollisionObject3D",true,false).is_empty(),"source density adds no physical collider")
	print("IRISH_ORIGINAL_BASE_TURF_CONTACT_QA "+JSON.stringify({"expected":expected,"actual_ready":ready,"actual_final":adapter.snapshot(),"actual_groups":groups,"observer_mode":observer_mode,"skipped_groups":skipped_groups,"matched_direct_groups":matched,"unmatched_observed_groups":unmatched,"unsupported_new_groups":unsupported_new,"formula_errors":formula_errors,"actual_source_contact_evidence":evidence,"frames":frames,"score":game.stage_score,"checks":checks,"failures":failures}))
	game.trace.close();quit(1 if failures>0 else 0)
