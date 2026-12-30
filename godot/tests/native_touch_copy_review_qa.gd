extends SceneTree
## Actual registry/helper only. Run from a fresh named isolated profile.
var checks:=0
var failures:=0
func _initialize()->void:
	call_deferred("_run")

func check(ok:bool,label:String)->void:
	checks+=1
	failures+=int(not ok)
	print(("PASS " if ok else "FAIL ")+label)

func _run()->void:
	if OS.get_environment("TOUCH_JOURNEY_ISOLATED")!="1" or not OS.get_environment("XDG_DATA_HOME").contains("native-copy-qa"):
		push_error("Use a named disposable native-copy-qa profile")
		quit(2)
		return
	var arm:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--native-copy-qa-arm="):arm=arg.trim_prefix("--native-copy-qa-arm=")
	if arm not in ["stock","positive","touch-only","copy-negative","touch-negative","saved-off"]:
		push_error("Select explicit native copy fixture arm")
		quit(2)
		return
	var settings:Variant=root.get_node_or_null("PlayerSettings")
	if not is_instance_valid(settings):
		push_error("Actual PlayerSettings autoload required")
		quit(2)
		return
	var original:Dictionary=settings.experimental_values.duplicate(true)
	var file:="user://tirechaos-settings.cfg"
	var before:=FileAccess.get_sha256(file) if FileAccess.file_exists(file) else ""
	var spec:=ExperimentalFeatures.find(&"touch_copy_review")
	check(spec!=null and not spec.default_on and spec.support==ExperimentalFeatures.Support.ANY,"new independent experimental presentation choice remains default OFF")
	check(ExperimentalFeatures.cli_decision(&"touch_copy_review",PackedStringArray(["--touch-copy-review","--no-touch-copy-review"]))==false,"explicit wording negative beats positive")
	check(ExperimentalFeatures.cli_decision(&"touch_copy_review",PackedStringArray(["--unrelated-touch-copy-review"]))==null,"unrelated launch option ignored")
	check(not ExperimentalFeatures.effective_requested(&"touch_copy_review",PackedStringArray(["--touch-copy-review","--no-touch-first-controls"]),false),"direct touch negative blocks positive wording")
	check(ExperimentalFeatures.effective_requested(&"touch_copy_review",PackedStringArray(["--touch-copy-review","--touch-first-controls"]),false),"both explicit positives enable wording dependency")
	var direct_expected:=arm in ["positive","touch-only","copy-negative"]
	var copy_expected:=arm=="positive"
	check(ExperimentalFeatures.runtime_requested(&"touch_first_controls")==direct_expected,"actual startup-latched direct touch arm matches")
	check(ExperimentalFeatures.runtime_requested(&"touch_copy_review")==copy_expected,"actual startup-latched wording arm matches")
	check(TouchCopyReview.active()==copy_expected,"actual pure wording helper follows effective pair")
	check(TouchCopyReview.label("DESKTOP","TOUCH")==("TOUCH" if copy_expected else "DESKTOP"),"actual stock wording preserved when inactive")
	var stock_hint:="A/D aim · W/S power · Q/E line · ESC pause"
	check(TouchCopyReview.trial_hint(true,false,false,false,false,true,"LAUNCH")==("SET AIM/POWER · TAP LAUNCH" if copy_expected else stock_hint),"actual available direct aim and launch wording")
	check(TouchCopyReview.trial_hint(true,false,true,true,true,false,"LAUNCH")==("SELECT A COMPATIBLE TIRE" if copy_expected else stock_hint),"actual unavailable launch not advertised")
	check(TouchCopyReview.trial_hint(false,true,false,false,false,true,"")==("TOUCH ACTIONS: CAMERA / PAUSE" if copy_expected else stock_hint),"actual running wording")
	check(TouchCopyReview.trial_hint(false,false,false,false,false,true,"RETRY ▶")==("TAP RETRY" if copy_expected else stock_hint),"actual result action wording")
	var status:=ExperimentalFeatures.status(&"touch_copy_review",original)
	check(bool(status.runtime_effective)==copy_expected,"actual registry reports effective wording truthfully")
	if arm=="saved-off":
		var conf:=ConfigFile.new()
		check(conf.load(file)==OK and conf.has_section_key("experimental","touch_first_controls") and conf.get_value("experimental","touch_first_controls")==false,"actual supplied saved explicit OFF remains false")
		check(not ExperimentalFeatures.runtime_requested(&"touch_first_controls") and not TouchCopyReview.active(),"actual saved OFF blocks copy without reenabling adapter")
	check(settings.experimental_values==original and (FileAccess.get_sha256(file) if FileAccess.file_exists(file) else "")==before,"no fixture mutation of saved choices")
	print("NATIVE TOUCH COPY QA %s: %d checks, %d failures"%[arm,checks,failures])
	quit(0 if failures==0 else 1)
