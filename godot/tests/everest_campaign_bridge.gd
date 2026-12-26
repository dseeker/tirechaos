extends SceneTree
## Explicit capture-mode opt-in handoff test. No natural score claims. The
## prior qualification profile is in-memory only, same authoritative runtime
## must survive selected Stage6 and return to existing garage.
var tests:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	tests+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func frames(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	var runtime:=CareerRuntime.new()
	runtime.read_only=true
	for i in range(5):
		runtime.progress.clean_stars[i]=2
		runtime.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	runtime.progress.selected_tire="tractor";runtime.selected_id="tractor"
	set_meta("everest_return_runtime",runtime);set_meta("everest_return_stage",4)
	change_scene_to_file("res://scenes/descent_next_gen.tscn")
	await scene_changed
	await frames(3)
	var descent=current_scene
	check(descent.career_panel.visible and descent.career_panel.stage_picker.selected==5 and descent.career_panel.stage_picker.get_item_text(5).contains("RECOMMENDED"),"actual garage recommends geographic route rather than ordinary backdrop")
	check(descent.career_panel.hero_metric_tags[2].text.contains("ICE"),"actual fitting preview uses selected geographic surface rather than backdrop")
	check(descent.next_gen_career and descent.biome==4 and descent.career==runtime,"actual next-generation campaign retains authoritative runtime on return scene")
	check(descent._career_set_stage(descent.career_panel.stage_picker.selected,CareerProgress.Mode.CAREER),"earned garage Stage6 selection requests true-scale scene")
	await scene_changed
	await frames(3)
	var stage=current_scene
	check(stage.scene_file_path.ends_with("everest_nextgen_stage.tscn") and stage.world.is_true_scale_everest(),"actual scene handoff reaches true-scale terrain instead of compressed level")
	check(stage.career==runtime and stage.career.progress==runtime.progress and stage.career.mode==CareerProgress.Mode.CAREER and stage.selected_tire_id=="tractor" and stage.state=="READY","same actual runtime, mode, unlocked selected tractor and READY, no forced launch")
	check(stage.stage_score==0 and stage.hit_ids.is_empty() and runtime.progress.clean_stars[5]==0,"scene selection never awards synthetic score or clear")
	# Explicit mode-navigation restart exercises the persistent main menu, not
	# hidden scripts: it preserves same career runtime, enters READY and clears
	# only the deliberately restarted stage; no fake score or launch.
	var nav:=root.get_node_or_null("ModeNavigation")
	check(nav!=null,"persistent main navigation available on actual Stage6 scene")
	if nav!=null:
		nav.restart()
		await scene_changed
		await frames(3)
		stage=current_scene
		check(stage.scene_file_path.ends_with("everest_nextgen_stage.tscn") and stage.career==runtime and stage.state=="READY" and not nav.pending_scene_change,"persistent restart retains runtime and clears pending transition")
		# Mode navigation routes campaign choice back to existing nextgen garage.
		nav.select_mode("res://scenes/descent.tscn")
		await scene_changed
		await frames(3)
		descent=current_scene
		check(descent.scene_file_path.ends_with("descent_next_gen.tscn") and descent.career==runtime and descent.career_panel.visible and not nav.pending_scene_change,"main menu campaign choice returns to existing nextgen garage and same runtime")
	else:
		stage.return_to_career()
		await scene_changed
		await frames(3)
		descent=current_scene
		check(descent.career==runtime and descent.career_panel.visible,"G return restores same runtime in existing garage")
	check(descent.career_panel.stage_picker.selected==5 and descent.career_panel.stage_picker.get_item_text(5).contains("RECOMMENDED"),"return through actual menu preserves authoritative geographic recommendation")
	check(runtime.progress.clean_stars[5]==0 and runtime.attempt_serial==-1,"scene transitions never record an unfinished attempt or grant unsolved stage")
	change_scene_to_file("res://scenes/descent.tscn")
	await scene_changed
	await frames(3)
	var legacy=current_scene
	if legacy.world!=null:
		legacy.load_stage(5,true)
		await frames(3)
	check(not legacy.next_gen_career and legacy.world is MountainWorld and legacy.biome==5,"legacy descent still loads its original MountainWorld Everest")
	print("EVEREST CAMPAIGN BRIDGE QA %d assertions, %d failures"%[tests,failures])
	quit(failures)
