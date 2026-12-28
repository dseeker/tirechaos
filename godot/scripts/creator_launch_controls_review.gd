extends RefCounted
## Optional Creator-only launch controls using existing meter/dial components.
const FLAG:="--creator-launch-controls-review"
const NEGATIVE:="--no-creator-launch-controls-review"
static func requested(args:PackedStringArray,web_positive:=false,web_negative:=false)->bool:
	if NEGATIVE in args or web_negative:return false
	return FLAG in args or web_positive
static func enabled()->bool:
	var positive:=false;var negative:=false
	if OS.has_feature("web"):
		positive=JavaScriptBridge.eval("new URLSearchParams(location.search).get('creator-launch-controls-review') === '1'")==true
		negative=JavaScriptBridge.eval("new URLSearchParams(location.search).get('no-creator-launch-controls-review') === '1'")==true
	return requested(OS.get_cmdline_user_args(),positive,negative)
