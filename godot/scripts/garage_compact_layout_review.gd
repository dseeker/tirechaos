extends RefCounted
## Independent optional compact logical-canvas layout; no registry runtime edit.
const FLAG:="--garage-compact-layout-review"
const NEGATIVE:="--no-garage-compact-layout-review"
static func requested(args:PackedStringArray,web_positive:=false,web_negative:=false)->bool:
	if NEGATIVE in args or web_negative:return false
	return FLAG in args or web_positive
static func enabled()->bool:
	var positive:=false;var negative:=false
	if OS.has_feature("web"):
		positive=JavaScriptBridge.eval("new URLSearchParams(location.search).get('garage-compact-layout-review') === '1'")==true
		negative=JavaScriptBridge.eval("new URLSearchParams(location.search).get('no-garage-compact-layout-review') === '1'")==true
	return requested(OS.get_cmdline_user_args(),positive,negative)
static func compact(w:float,h:float)->bool:return w<=1100.0 and h<=640.0
