extends RefCounted
## Curling display-only tactical score feedback from actual pre/post totals.
const FLAG:="--curling-score-feedback-review"
const NEGATIVE:="--no-curling-score-feedback-review"
static func requested(args:PackedStringArray,web_positive:=false,web_negative:=false)->bool:
	if NEGATIVE in args or web_negative:return false
	return FLAG in args or web_positive
static func enabled()->bool:
	var positive:=false;var negative:=false
	if OS.has_feature("web"):
		positive=JavaScriptBridge.eval("new URLSearchParams(location.search).get('curling-score-feedback-review') === '1'")==true
		negative=JavaScriptBridge.eval("new URLSearchParams(location.search).get('no-curling-score-feedback-review') === '1'")==true
	return requested(OS.get_cmdline_user_args(),positive,negative)
static func text(stone_points:int,distance:float,before:Array[int],after:Array[int],player:int)->String:
	var a:=after[0]-before[0];var b:=after[1]-before[1]
	var swing:=a-b if player==0 else b-a
	return "STONE %d  ·  %.2f m FROM CENTRE\nA %+d  /  B %+d  ·  %s LEAD SWING %+d"%[stone_points,distance,a,b,"A" if player==0 else "B",swing]
