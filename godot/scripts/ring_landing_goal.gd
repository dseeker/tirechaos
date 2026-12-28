class_name RingLandingGoal
extends RefCounted
## Recordless Ring Toss progression: actual solver landing only.
const FLAG:="--ring-landing-goal-review"
const NEGATIVE:="--no-ring-landing-goal-review"
static func requested(args:PackedStringArray,web_positive:=false,web_negative:=false)->bool:
	if NEGATIVE in args or web_negative:return false
	return FLAG in args or web_positive
static func enabled()->bool:
	var positive:=false;var negative:=false
	if OS.has_feature("web"):
		positive=JavaScriptBridge.eval("new URLSearchParams(location.search).get('ring-landing-goal-review') === '1'")==true
		negative=JavaScriptBridge.eval("new URLSearchParams(location.search).get('no-ring-landing-goal-review') === '1'")==true
	return requested(OS.get_cmdline_user_args(),positive,negative)
