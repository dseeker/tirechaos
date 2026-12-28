class_name RingLandingGoal
extends RefCounted
## Recordless Ring Toss progression: actual solver landing only.
const FLAG:="--ring-landing-goal-review"
const NEGATIVE:="--no-ring-landing-goal-review"
static func requested(args:PackedStringArray,web_positive:=false,web_negative:=false)->bool:
	if NEGATIVE in args or web_negative:return false
	return FLAG in args or web_positive
static func enabled()->bool:
	return ExperimentalFeatures.runtime_requested(&"ring_landing_goal_review")
