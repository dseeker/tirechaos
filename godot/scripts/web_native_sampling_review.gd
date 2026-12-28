extends RefCounted
## Opt-in high-tier Web-only render scale; no preference migration and no AA claim.
const FLAG:="--web-native-sampling-review"
const NEGATIVE:="--no-web-native-sampling-review"

static func requested(args:PackedStringArray,web_positive:=false,web_negative:=false)->bool:
	return not (NEGATIVE in args or web_negative) and (FLAG in args or web_positive)

static func enabled()->bool:
	if not OS.has_feature("web"): return false
	var positive:bool=JavaScriptBridge.eval("new URLSearchParams(location.search).get('web-native-sampling-review') === '1'")
	var negative:bool=JavaScriptBridge.eval("new URLSearchParams(location.search).get('no-web-native-sampling-review') === '1'")
	return requested(OS.get_cmdline_user_args(),positive,negative)
