extends SceneTree
# Pure actual source UI and progression truth table. No use of game saves or injected live score.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func ck(label:String,ok:bool)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func result_for(score:int,hits:int,reason:String)->Dictionary:
	var p:=CareerProgress.new()
	var attempt:=p.begin_attempt(0,"child_bike",CareerProgress.Mode.CAREER,"")
	if attempt.is_empty():return {}
	return p.finish_attempt(attempt.serial,score,true,reason,hits)
func run()->void:
	ck("actual source stage goal1100, unique three hits",CareerProgress.target_for(0)==1100 and CareerHitLedger.hit_goal_for(0)==3)
	ck("actual both requirements before first launch",CareerMissionReadout.stage_line(0,0,0)=="STAGE CLEAR  •  0/1100 PTS  •  0/3 HITS")
	ck("actual uncapped display preserves earned counts",CareerMissionReadout.stage_line(0,1321,9)=="STAGE CLEAR  •  1321/1100 PTS  •  9/3 HITS")
	ck("invalid stage never displays fictitious requirement",CareerMissionReadout.stage_line(-1,5,6).is_empty())
	ck("clean bonus visibly distinct",CareerMissionReadout.bonus_line("CLEAN ROLL  •  3/3 HITS  |  0 POWERS","RINGS 2/8")=="BONUS  •  CLEAN ROLL  •  3/3 HITS  |  0 POWERS  |  RINGS 2/8")
	ck("completed bonus not double-labelled",CareerMissionReadout.bonus_line("BONUS OBJECTIVE COMPLETE","")=="BONUS OBJECTIVE COMPLETE")
	var cases:Array=[
		[689,3,"RUN COMPLETE",false,"RUN COMPLETE  •  NEED 411 PTS"],
		[1200,1,"RUN COMPLETE",false,"RUN COMPLETE  •  NEED 2 HITS"],
		[689,1,"RUN COMPLETE",false,"RUN COMPLETE  •  NEED 411 PTS + 2 HITS"],
		[1099,2,"RUN COMPLETE",false,"RUN COMPLETE  •  NEED 1 PTS + 1 HIT"],
		[1200,3,"OUT OF MAP",false,"OUT OF MAP  •  REST REQUIRED"],
		[1200,3,"UNSTABLE",false,"UNSTABLE  •  RUN NOT CLEARED"],
		[1100,3,"RUN COMPLETE",true,"STAGE CLEARED  •  +80 DISTANCE"],
		[1550,6,"RUN COMPLETE",true,"STAGE CLEARED  •  +80 DISTANCE"]]
	for row in cases:
		var r:=result_for(row[0],row[1],row[2]);var before:=r.duplicate(true)
		ck("actual source progression outcome "+str(row),not r.is_empty() and r.passed==row[3] and r.score==row[0] and r.hits==row[1])
		ck("actual terminal UI explanations and no result mutation "+str(row),CareerMissionReadout.result_line(r,0,row[2],80)==row[4] and r==before)
	ck("unavailable actual result cannot invent success",CareerMissionReadout.result_line({},0,"RUN COMPLETE",80)=="RUN RESULT UNAVAILABLE  •  RETRY")
	ck("default OFF and explicit negative wins",not ExperimentalFeatures.requested(CareerMissionReadout.ID,PackedStringArray([]),false) and ExperimentalFeatures.requested(CareerMissionReadout.ID,PackedStringArray(["--career-mission-readout-review"]),false) and not ExperimentalFeatures.requested(CareerMissionReadout.ID,PackedStringArray(["--career-mission-readout-review","--no-career-mission-readout-review"]),false))
	print("CAREER_MISSION_READOUT_PURE_QA %d/%d"%[checks-failures,checks]);quit(0 if failures==0 else 1)
