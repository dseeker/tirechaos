class_name DerbySafeTime
extends RefCounted
## Recordless qualification review: physical finish and earned points stay
## independent from whether the natural course time meets this stage badge.
const FLAG:="--derby-safe-time-review"
const NEGATIVE:="--no-derby-safe-time-review"
const TARGET_SECONDS:=[172.0,245.0,337.0]
static func requested(args:PackedStringArray,web_positive:=false,web_negative:=false)->bool:
	if NEGATIVE in args or web_negative:return false
	return FLAG in args or web_positive
static func enabled()->bool:
	var positive:=false;var negative:=false
	if OS.has_feature("web"):
		positive=JavaScriptBridge.eval("new URLSearchParams(location.search).get('derby-safe-time-review') === '1'")==true
		negative=JavaScriptBridge.eval("new URLSearchParams(location.search).get('no-derby-safe-time-review') === '1'")==true
	return requested(OS.get_cmdline_user_args(),positive,negative)
static func target(stage:int)->float:return TARGET_SECONDS[clampi(stage,0,TARGET_SECONDS.size()-1)]
static func qualified(stage:int,physical_finish:bool,safety_stop:bool,elapsed:float)->bool:
	return physical_finish and not safety_stop and is_finite(elapsed) and elapsed>=0.0 and elapsed<=target(stage)
