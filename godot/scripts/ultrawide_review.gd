extends Node
## Opt-in horizontal viewport expansion, not a screen stretch.
## Startup-only presentation setting: no save, camera or world mutation.
const FLAG:="--ultrawide-review"
const NEGATIVE:="--no-ultrawide-review"
var active:=false

func _enter_tree()->void:
	var args:=OS.get_cmdline_user_args()
	if NEGATIVE in args:return
	var requested:=FLAG in args
	if OS.has_feature("web") and not requested:
		requested=bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('ultrawide-review') === '1'"))
	if not requested:return
	var window:=get_tree().root
	# Preserve the existing Canvas Items scale mode and original 1600×900
	# logical base. Horizontal expansion preserves uniform UI scale and
	# the camera's existing vertical FOV; narrower content still letterboxes.
	if window.content_scale_mode!=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS:
		print("ULTRAWIDE REVIEW fallback: existing canvas mode differs")
		return
	window.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP_HEIGHT
	active=true
	print("ULTRAWIDE REVIEW active: horizontal expansion, existing camera/settings unchanged")
