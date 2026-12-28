extends Node
## Opt-in horizontal viewport expansion, not a screen stretch.
## Explicit launch request can apply early. Saved state is resolved exactly
## once after PlayerSettings canonical config/journal startup, before the game.
const FEATURE:=&"ultrawide_review"
var active:=false
var _startup_settled:=false

func _enter_tree()->void:
	var explicit:Variant=ExperimentalFeatures.cli_decision(FEATURE)
	if explicit is bool and explicit:_apply()

func apply_startup_request()->void:
	if _startup_settled:return
	_startup_settled=true
	if ExperimentalFeatures.runtime_requested(FEATURE):_apply()

func _apply()->void:
	if active:return
	var window:=get_tree().root
	# Preserve existing Canvas Items mode, original 1600×900 logical base,
	# uniform UI scale and camera vertical FOV. Narrow displays letterbox.
	if window.content_scale_mode!=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS:
		print("ULTRAWIDE REVIEW fallback: existing canvas mode differs")
		return
	window.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP_HEIGHT
	active=true
	print("ULTRAWIDE REVIEW active: horizontal expansion, existing camera/settings unchanged")
