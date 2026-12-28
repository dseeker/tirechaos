class_name SpeedIntentionalLaunch
extends RefCounted
## First visible timing portal tests a real release bearing. Only a genuine
## swept trajectory crosses its existing physical acceptance plane.
const FLAG:="--speed-intentional-launch-review"
const NEGATIVE:="--no-speed-intentional-launch-review"
const REVISION:=4
# Facing +X, camera right is +Z (D), camera left is -Z (A).
const OFFSETS:=[3.8,-4.5,5.0]
const HALF_WIDTHS:=[2.3,2.1,1.9]
static func requested(args:PackedStringArray,web_positive:=false,web_negative:=false)->bool:
	if NEGATIVE in args or web_negative:return false
	return FLAG in args or web_positive
static func enabled()->bool:
	var positive:=false;var negative:=false
	if OS.has_feature("web"):
		positive=JavaScriptBridge.eval("new URLSearchParams(location.search).get('speed-intentional-launch-review') === '1'")==true
		negative=JavaScriptBridge.eval("new URLSearchParams(location.search).get('no-speed-intentional-launch-review') === '1'")==true
	return requested(OS.get_cmdline_user_args(),positive,negative)
static func lateral_offset(stage:int)->float:return OFFSETS[clampi(stage,0,2)]
static func half_width(stage:int)->float:return HALF_WIDTHS[clampi(stage,0,2)]
static func side(stage:int)->String:return "RIGHT" if lateral_offset(stage)>0.0 else "LEFT"
