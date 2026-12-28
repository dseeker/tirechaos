extends SceneTree
## Focused integration QA on actual game scenes and public input. The
## physical and visual backend-specific proof remains in existing suites.
## No career/tire/save fabrication. A process must exit successfully after
## real return and ordinary process frames, not inside frame_post_draw.
const NEW_IDS:Array[String]=["surface_fx_textured","material_shard_tier","stable_regional_ground_stream","hud_motion_review","real_carton_material"]
var tests:=0
var failed:=0
var phase:="configure-new"
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	tests+=1;failed+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func frames(n:=4)->void:
	for i in n:await process_frame
func key(code:Key)->void:
	var e:=InputEventKey.new();e.keycode=code;e.pressed=true;root.push_input(e,true)
	await frames(2);e=InputEventKey.new();e.keycode=code;e.pressed=false;root.push_input(e,true);await frames(4)
func click(c:Control)->void:
	check(is_instance_valid(c) and c.is_visible_in_tree() and c.get_global_rect().size.x>0.,"actual visible control "+str(c.name))
	var p:=c.get_global_rect().get_center()
	var m:=InputEventMouseMotion.new();m.position=p;m.global_position=p;root.push_input(m,true)
	var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=p;e.global_position=p;e.pressed=true;root.push_input(e,true)
	await frames(2);e=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=p;e.global_position=p;e.pressed=false;root.push_input(e,true);await frames(4)
func snap(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw
	var out:=OS.get_environment("EXPERIMENTAL_OUTPUT")
	if not out.is_empty():check(root.get_texture().get_image().save_png(out+"/"+name+".png")==OK,"real framebuffer "+name)
	# Move subsequent input/exit out of the rendering callback.
	await frames(4)
func career_hash()->String:return FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "absent"
func scene(path:String)->Node:
	var err:=change_scene_to_file(path)
	if err!=OK:check(false,"load "+path);quit(2);return null
	await scene_changed;await frames(6);return current_scene
func actual_adapters()->Dictionary:
	return {"surface_fx_textured":SurfaceParticleAtlas.enabled(),"material_shard_tier":MaterialShardFX.enabled(),"stable_regional_ground_stream":ExperimentalFeatures.runtime_requested(&"stable_regional_ground_stream"),"hud_motion_review":HUDMotionReview.active(),"real_carton_material":CartonSurfaceArt.enabled()}
func open_experiments(p:Node)->void:
	await key(KEY_F12);check(p.panel.visible and paused,"public F12 opens settings")
	await click(p.experimental_button);check(p.experimental_visible and p.experimental_column.visible,"actual experiment page opened")
	var vr:=root.get_visible_rect()
	check(vr.encloses(p.experimental_column.get_global_rect()) and vr.encloses(p.experimental_scroll.get_global_rect()) and vr.encloses(p.experimental_reset.get_global_rect()) and vr.encloses(p.experimental_back.get_global_rect()),"actual page, scroll and footer within viewport")
	print("ACTUAL LAYOUT ",JSON.stringify({"window":str(DisplayServer.window_get_size()),"viewport":str(vr),"page":str(p.experimental_column.get_global_rect())}))
func choose(p:Node,id:String,value:bool)->void:
	var b:CheckButton=p.experimental_controls[id]
	check(not b.disabled and b.button_pressed!=value,"real selectable "+id)
	if b.disabled or b.button_pressed==value:return
	p.experimental_scroll.ensure_control_visible(b);await frames(5);await click(b)
	check(p.experimental_values[id]==value and p.experimental_persistence_snapshot().config_matches_preferences,"actual click persisted "+id)
func close_experiments(p:Node)->void:
	await key(KEY_ESCAPE);check(p.panel.visible and not p.experimental_visible and paused,"actual Escape to settings")
	await key(KEY_ESCAPE);check(not p.panel.visible and not paused,"actual Escape resumes game")
func finish()->void:
	await frames(8)
	print("COMPOSED NATIVE QA ",phase," ",tests," checks, ",failed," failures, normal process exit requested")
	call_deferred("quit",failed)
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--composed-qa-phase="):phase=arg.trim_prefix("--composed-qa-phase=")
	var p:=root.get_node("PlayerSettings")
	check(p.experimental_values.size()==15 and is_equal_approx(p.values.master,.65),"old normal audio and 15 feature prefs")
	if phase.begins_with("swiss-"):
		var swiss=await scene("res://scenes/swiss_nextgen_stage.tscn")
		var authority:int=swiss.career.get_instance_id();var swiss_id:int=swiss.get_instance_id();var before:=career_hash()
		check(swiss.state=="LOCKED" and not DeveloperSandboxSession.enabled and swiss.stage_score==0,"actual locked source preview, no fabricated unlock")
		check(not is_instance_valid(swiss.terrain3d_visual),"held native Terrain3D remains absent")
		var target_ids:Array[String]=[];var nearest:=INF;var selected:Dictionary={};var peak:Vector3=swiss.world.summit_position()
		for sites in swiss.targets.placements.values():
			for spec in sites:
				target_ids.append(str(spec.id)+"|"+str(spec.mass)+"|"+str(spec.category)+"|"+str(spec.radius)+"|"+str(spec.position))
				if spec.category!="rock":continue
				var distance:float=Vector2(peak.x,peak.z).distance_squared_to(spec.position)
				if distance<nearest:nearest=distance;selected=spec
		target_ids.sort()
		print("SWISS REGISTERED TARGET HASH ",JSON.stringify(target_ids).sha256_text()," count ",target_ids.size())
		check(target_ids.size()>0 and not selected.is_empty(),"actual registered Swiss target identities and source rock")
		if not selected.is_empty():
			var q:Vector2=selected.position
			swiss.targets.sync(Vector3(q.x,swiss.world.height(q.x,q.y),q.y));await frames(5)
			print("SWISS SELECTED SOURCE ",selected.id," ",q)
		var live_ids:Array[String]=[];var scans:=0;var calibrated:=0
		for body in swiss.targets.live.values():
			if is_instance_valid(body):
				live_ids.append(str(body.get_meta("target_id",""))+"|"+str(body.mass)+"|"+str(body.get_meta("base_points",0)))
				scans+=int(body.has_meta("scan_asset"))
		live_ids.sort()
		for en in swiss.find_children("*","WorldEnvironment",true,false):calibrated+=int(en.has_meta(DesktopVisualQuality.SURVEYED_META))
		print("SWISS LIVE TARGET HASH ",JSON.stringify(live_ids).sha256_text()," count ",live_ids.size()," scans ",scans," calibrated ",calibrated)
		var configured:=phase=="swiss-configured"
		check(PhotogrammetryDetail.allowed()==configured and ExperimentalFeatures.runtime_requested(&"surveyed_cinema_lighting")==configured,"actual paired source experiment requests")
		check(not live_ids.is_empty() and (scans>0)==configured,"actual matched live target site uses optional scan hulls only when configured")
		if DisplayServer.get_name()!="headless":check((calibrated>0)==configured,"actual rendered environment uses surveyed lighting only when configured")
		await snap("actual-"+phase+"-preview")
		await key(KEY_G)
		for i in 180:
			if is_instance_valid(current_scene) and current_scene.get_instance_id()!=swiss_id and "career_panel" in current_scene:break
			await process_frame
		check(is_instance_valid(current_scene) and current_scene.get_instance_id()!=swiss_id and "career_panel" in current_scene and current_scene.career.get_instance_id()==authority,"public G hands same CareerRuntime to ordinary garage")
		check(is_instance_valid(current_scene) and "stage_score" in current_scene and career_hash()==before and current_scene.stage_score==0,"Swiss return preserves actual career save and score")
		await snap("actual-"+phase+"-return")
		await finish();return
	var game=await scene(ProjectSettings.get_setting("application/run/main_scene"))
	check(game.state=="READY","actual public campaign READY")
	if phase=="earn-new":
		var old_hash:=career_hash();var old_world:int=game.world.get_instance_id()
		await key(KEY_G)
		check(game.career_panel.visible and game.career_panel.stage_picker.selected==0,"actual public garage selects first earned-career stage")
		var load_button:Button
		for button in game.career_panel.find_children("*","Button",true,false):
			if button.text.begins_with("LOAD MOUNTAIN"):load_button=button;break
		if not is_instance_valid(load_button):check(false,"load button exists");await finish();return
		await click(load_button);await frames(8)
		check(game.state=="READY" and not game.career_panel.visible and game.world.get_instance_id()!=old_world,"actual garage loads fresh same career map")
		var earned_world:int=game.world.get_instance_id()
		await key(KEY_SPACE)
		check(game.state=="RUNNING","actual Space releases starter tire")
		var experienced_hit:=false
		for i in 72000:
			await physics_frame
			if game.stage_score>0 and not game.career_hits.hits.is_empty():experienced_hit=true
			if game.state!="RUNNING":break
			if i%2400==0:print("ACTUAL EARNED NATURAL PROGRESS ",i," distance ",game.distance," score ",game.stage_score)
		var rest:Dictionary=game.run_rest.snapshot()
		check(experienced_hit and game.state=="RESULTS" and not game.run_failed and game.stage_score>0,"natural actual solver hit and physical result without injection")
		check(rest.rest_seconds>=2.0 and (rest.supported or rest.sleeping) and rest.linear_mps<=.18 and rest.rim_mps<=.18 and rest.rest_drift_m<=.08 and not game.world.outside_map(game.tire.global_position),"actual in-bounds supported physical rest")
		print("ACTUAL EARNED TERMINAL ",JSON.stringify({"distance":game.distance,"path":game.total_path,"score":game.stage_score,"hits":game.career_hits.hits.size(),"shots":game.shots,"rest":rest,"result":game.career.last_result}))
		var earned_score:int=game.stage_score;var earned_shots:int=game.shots;var earned_run:int=game.run_id
		for i in 500:
			if game.state=="READY":break
			await physics_frame
		check(game.state=="READY" and game.run_id==earned_run and game.world.get_instance_id()==earned_world and game.stage_score==earned_score and game.shots==earned_shots,"natural timed auto-return preserves actual score and world")
		var earned_hash:=career_hash()
		check(earned_hash.length()==64 and earned_hash!=old_hash,"actual nonempty earned career file is not synthetic")
		print("ACTUAL EARNED PROFILE SHA256 ",earned_hash)
		if failed>0:await finish();return
	var before:=career_hash();var world:int=game.world.get_instance_id();var shots:int=game.shots;var score:int=game.stage_score
	var st:Dictionary=p.experimental_snapshot();var adapters:=actual_adapters()
	print("ACTUAL STARTUP ",JSON.stringify({"phase":phase,"features":st,"adapters":adapters,"career_hash":before,"world":world}))
	if phase=="configure-new" or phase=="earn-new":
		for k in NEW_IDS:check(not adapters[k],"actual legacy default "+k)
		await open_experiments(p);await snap("actual-new-defaults")
		check(p.experimental_controls.material_shard_tier.disabled and st.material_shard_tier.dependency_blocked,"actual blocked dependency control")
		for k in NEW_IDS:
			await choose(p,k,true)
			check(p.experimental_snapshot()[k].pending_restart and not actual_adapters()[k],"pending change cannot mutate live backend "+k)
		await choose(p,"surface_fx_textured",false)
		var d:Dictionary=p.experimental_snapshot().material_shard_tier
		check(d.saved and d.dependency_blocked and not d.next_effective and p.experimental_controls.material_shard_tier.disabled,"disabling source retains saved fragment choice but blocks actual control")
		await choose(p,"surface_fx_textured",true)
		d=p.experimental_snapshot().material_shard_tier
		check(d.saved and not d.dependency_blocked and d.next_effective and not p.experimental_controls.material_shard_tier.disabled,"enabling source restores pending fragment choice")
		# The prior two supported Swiss settings are also selected through
		# public input, for the matched locked source lifecycle comparison.
		for k in ["photogrammetry_detail","surveyed_cinema_lighting"]:
			if not p.experimental_controls[k].disabled:await choose(p,k,true)
		await snap("actual-new-pending");await close_experiments(p)
	elif phase=="verify-new":
		for k in NEW_IDS:check(st[k].saved and st[k].runtime_effective and adapters[k] and not st[k].pending_restart,"actual persisted backend at restart "+k)
		check(game.hud_art is CinematicHUDArt,"actual new HUD instance")
		await open_experiments(p);await snap("actual-new-active");await close_experiments(p)
	elif phase=="negative":
		for k in NEW_IDS:check(st[k].saved and st[k].cli_locked and not st[k].runtime_effective and not adapters[k],"negative overrides saved request "+k)
		check(not game.hud_art is CinematicHUDArt,"real original HUD restored by negative")
		await open_experiments(p)
		for k in NEW_IDS:check(p.experimental_controls[k].disabled,"actual CLI locked control "+k)
		await snap("actual-new-negative");await close_experiments(p)
	elif phase=="reset-new":
		for k in NEW_IDS:check(adapters[k],"actual active before reset "+k)
		await open_experiments(p);await click(p.experimental_reset)
		check(p.experimental_values==ExperimentalFeatures.defaults() and is_equal_approx(p.values.master,.65),"actual reset changes feature section only")
		for k in NEW_IDS:check(actual_adapters()[k],"actual live adapter unchanged by reset "+k)
		await snap("actual-new-reset-pending");await close_experiments(p)
	elif phase=="defaults-new":
		for k in NEW_IDS:check(not st[k].saved and not adapters[k],"actual restored default "+k)
		check(not game.hud_art is CinematicHUDArt,"actual restored default HUD")
	check(game.world.get_instance_id()==world and game.shots==shots and game.stage_score==score and career_hash()==before,"settings preserve actual world, shots, score and save bytes")
	await key(KEY_G)
	check(is_instance_valid(game.career_panel) and game.career_panel.visible,"public G opens actual career garage")
	await snap("actual-"+phase+"-garage")
	await finish()
