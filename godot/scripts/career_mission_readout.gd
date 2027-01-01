class_name CareerMissionReadout
extends RefCounted
## Presentation of the existing authoritative progression conditions only.
## Neither score, hit ledger, attempt, progression nor grants are written here.
const ID:=&"career_mission_readout_review"
static func enabled()->bool:
	return ExperimentalFeatures.runtime_requested(ID) and ExperimentalFeatures.unavailable_reason(ID).is_empty()
static func stage_line(stage:int,score:int,hit_count:int)->String:
	var goal:=CareerProgress.target_for(stage)
	var hit_goal:=CareerHitLedger.hit_goal_for(stage)
	if goal<=0 or hit_goal<=0:return ""
	return "STAGE CLEAR  •  %d/%d PTS  •  %d/%d HITS"%[maxi(0,score),goal,maxi(0,hit_count),hit_goal]
static func bonus_line(status:String,route:String)->String:
	var line:=status if status.begins_with("BONUS") else "BONUS  •  "+status
	return line+("  |  "+route if not route.is_empty() else "")
static func result_line(result:Dictionary,stage:int,reason:String,distance_bonus:int)->String:
	var goal:=CareerProgress.target_for(stage)
	var hit_goal:=CareerHitLedger.hit_goal_for(stage)
	var attempt:Variant=result.get("attempt",{})
	if not attempt is Dictionary or int(attempt.get("stage",-1))!=stage or goal<=0 or hit_goal<=0 or not result.has("score") or not result.has("hits"):
		return "RUN RESULT UNAVAILABLE  •  RETRY"
	if bool(result.get("passed",false)):
		return "STAGE CLEARED  •  +%d DISTANCE"%maxi(0,distance_bonus)
	if reason not in CareerProgress.PASS_REASONS:
		return "OUT OF MAP  •  REST REQUIRED" if reason=="OUT OF MAP" else reason+"  •  RUN NOT CLEARED"
	var score_missing:=maxi(0,goal-int(result.score))
	var hits_missing:=maxi(0,hit_goal-int(result.hits))
	var missing:PackedStringArray=[]
	if score_missing>0:missing.append("%d PTS"%score_missing)
	if hits_missing>0:missing.append("%d HIT%s"%[hits_missing,"S" if hits_missing!=1 else ""])
	if missing.is_empty():return "RUN NOT CLEARED"
	return "RUN COMPLETE  •  NEED "+ " + ".join(missing)
