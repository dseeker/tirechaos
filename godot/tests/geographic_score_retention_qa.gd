extends SceneTree
# Pure telemetry retention probe, never attached to a scene or passed to
# progression. Synthetic diagnostic and point event records are not a played
# launch, a physical score or proof of a career award.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func run()->void:
	for path in ["res://scripts/swiss/swiss_nextgen_stage.gd","res://scripts/everest/everest_nextgen_stage.gd"]:
		var script:Script=load(path)
		if not script.can_instantiate():check(false,"real geographic adapter compiles "+path);continue
		var stage:Node=script.new()
		for i in 4097:stage._event("diagnostic_probe",{"id":i})
		stage._event("physical_target_hit",{"id":"RETENTION-PROBE","base_points":350})
		stage._event("ledger_reward",{"label":"RETENTION-PROBE","points":25})
		check(stage.events.size()==4096 and stage.score_events.size()==2,"score evidence retained past diagnostic cap "+path)
		check(stage.event_counts.diagnostic_probe==4097 and stage.score_events[0].data.base_points==350 and stage.score_events[1].data.points==25,"distinct telemetry and score event data preserved")
		check(stage.stage_score==0 and stage.hit_ids.is_empty() and stage.career.progress.records.is_empty(),"synthetic telemetry never creates actual gameplay score, hit or award")
		stage.free()
	print("GEOGRAPHIC SCORE RETENTION QA %d/%d (%d failed)"%[checks-failures,checks,failures])
	quit(1 if failures>0 else 0)
