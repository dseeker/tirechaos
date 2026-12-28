class_name BowlingRackCoherence
extends RefCounted
## Keep moving racks coherent before a legitimate player release. Apply one
## shared translation to every frozen pin, preserving real pair separation;
## no velocity, score, force or post-launch motion injection.
const FLAG:="--bowling-rack-coherence-review"
const NEGATIVE:="--no-bowling-rack-coherence-review"
static func requested(args:PackedStringArray,web_positive:=false,web_negative:=false)->bool:
	if NEGATIVE in args or web_negative:return false
	return FLAG in args or web_positive
static func enabled()->bool:
	var positive:=false;var negative:=false
	if OS.has_feature("web"):
		positive=JavaScriptBridge.eval("new URLSearchParams(location.search).get('bowling-rack-coherence-review') === '1'")==true
		negative=JavaScriptBridge.eval("new URLSearchParams(location.search).get('no-bowling-rack-coherence-review') === '1'")==true
	return requested(OS.get_cmdline_user_args(),positive,negative)
static func amplitude(round_index:int)->float:return minf(float(round_index)*.28,.92)
static func translation(clock:float,round_index:int)->float:
	return sin(clock*(1.1+round_index*.33))*amplitude(round_index)
