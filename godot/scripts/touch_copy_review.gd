class_name TouchCopyReview
extends RefCounted
## Pure presentation copy. Never handles input, moves Controls, sets touch
## targets, changes focus/routing, or consults device dimensions.
static func active()->bool:
	return ExperimentalFeatures.runtime_requested(&"touch_copy_review") and ExperimentalFeatures.runtime_requested(&"touch_first_controls")
static func label(desktop:String,touch:String)->String:
	return touch if active() else desktop
static func trial_hint(ready:bool,running:bool,offset_available:bool,loft_available:bool,timing_dock:bool,launch_available:bool,result_action:String)->String:
	if not active():return "A/D aim · W/S power · Q/E line · ESC pause"
	if ready:
		if not launch_available:return "SELECT A COMPATIBLE TIRE"
		var words:="DRAG AIM/POWER" if timing_dock else "SET AIM/POWER"
		if offset_available:words+=" · +/- LINE" if timing_dock else " · LINE"
		if loft_available:words+=" · LOFT"
		if not offset_available and not loft_available:words+=" · TAP LAUNCH"
		return words
	if running:return "TOUCH ACTIONS: CAMERA / PAUSE"
	return "TAP "+result_action.replace(" ▶","").strip_edges() if not result_action.strip_edges().is_empty() else "TOUCH ACTIONS: CAMERA / RETRY"
