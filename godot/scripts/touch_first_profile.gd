class_name TouchFirstProfile
extends RefCounted
## Only explicit product/profile selection changes the absent preference.
## No user-agent detection; an existing saved OFF is authoritative.
static func default_requested()->bool:
	if OS.has_feature("tc_touch_first"):return true
	if not OS.has_feature("web"):return false
	return bool(JavaScriptBridge.eval("window.__tireChaosTouchProfileRequested === true || new URLSearchParams(location.search).get('touch-controls') === '1'"))
