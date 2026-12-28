extends SceneTree
# Startup-only actual headless native settings/persistence checks. Physical
# window projection and actual browser query are separate rendered gates.
const KEY="ultrawide_review"
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func run()->void:
	var arm:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--ultra-arm="):arm=arg.trim_prefix("--ultra-arm=")
	await process_frame
	var settings:=root.get_node("PlayerSettings")
	var adapter:=root.get_node("UltrawideReview")
	var initial:Dictionary=settings.experimental_snapshot()[KEY]
	var expected_active:bool=arm in ["saved-on","positive","reset"]
	var expected_saved:bool=arm in ["saved-on","negative","capture","reset"]
	var locked:bool=arm in ["positive","negative","capture"]
	check(ExperimentalFeatures.definitions().size()==16 and ExperimentalFeatures.defaults()[KEY]==false,"existing registry plus one default-off feature")
	check(root.content_scale_mode==Window.CONTENT_SCALE_MODE_CANVAS_ITEMS and root.content_scale_size==Vector2i(1600,900),"actual root preserves canonical Canvas Items and logical base")
	check(adapter.active==expected_active and bool(initial.backend_active)==expected_active and (root.content_scale_aspect==Window.CONTENT_SCALE_ASPECT_KEEP_HEIGHT)==expected_active,"actual startup root aspect and backend state agree")
	if not expected_active:check(root.content_scale_aspect==Window.CONTENT_SCALE_ASPECT_KEEP,"actual original root aspect unchanged")
	check(bool(initial.saved)==expected_saved and bool(initial.runtime_effective)==expected_active and bool(initial.cli_locked)==locked,"canonical saved/current/CLI precedence")
	check(settings.experimental_controls[KEY].disabled==locked and settings.experimental_controls[KEY].button_pressed==(expected_active if locked else expected_saved),"actual Experimental Features control reflects lock and choice")
	var original_aspect:=root.content_scale_aspect
	var original_backend:bool=adapter.active
	match arm:
		"default-save","saved-off":
			check(settings.set_experimental_value(KEY,true),"actual saved preference set ON")
		"saved-on":
			check(settings.set_experimental_value(KEY,false),"actual saved preference set OFF")
		"negative","positive","capture":
			check(not settings.set_experimental_value(KEY,not expected_saved),"explicit/QA lock denies live preference mutation")
		"reset":
			settings.restore_experimental_defaults()
		_:
			check(false,"recognized test arm")
	var next_saved:bool=arm in ["default-save","saved-off","negative","capture"]
	var after:Dictionary=settings.experimental_snapshot()[KEY]
	check(bool(after.saved)==next_saved and bool(after.backend_active)==original_backend and bool(after.runtime_effective)==original_backend and root.content_scale_aspect==original_aspect,"preference action does not mutate live viewport or cached request")
	if not locked:
		check(bool(after.pending_restart) and bool(after.next_effective)==next_saved,"actual next-startup choice requires restart")
		var file:Dictionary=settings.experimental_persistence_snapshot()
		check(bool(file.config_matches_preferences),"actual canonical ConfigFile matches all validated preferences")
	settings.load_settings()
	adapter.apply_startup_request()
	check(root.content_scale_aspect==original_aspect and adapter.active==original_backend and bool(settings.experimental_snapshot()[KEY].saved)==next_saved,"public reload and repeated startup callback cannot mutate current viewport")
	print("ULTRAWIDE REGISTRY STARTUP QA ",checks," assertions, ",failures," failures arm=",arm)
	quit(failures)

