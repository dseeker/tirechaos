extends SceneTree
## Actual desktop settings UI and saved restart, no world unlock or tire
## launch. Separate disposable user profile required; no capture-mode
## override of saved startup choices.
const KEY:=&"geographic_formation_acquisition"
var checks:=0
var bad:=0
var phase:="fresh"
func _initialize()->void:call_deferred("run")
func check(v:bool,s:String)->void:
	checks+=1;bad+=int(not v);print("PASS " if v else "FAIL ",s)
func frames(n:=4)->void:
	for i in n:await process_frame
func click(c:Control)->void:
	var r:=c.get_global_rect()
	check(c.is_visible_in_tree() and root.get_visible_rect().encloses(r),"actual visible original desktop control "+str(c.name))
	if bad>0:return
	var p:=r.get_center()
	var m:=InputEventMouseMotion.new();m.position=p;m.global_position=p;root.push_input(m,true);await frames(2)
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new();e.position=p;e.global_position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=pressed
		root.push_input(e,true);await frames(2)
func key(code:Key)->void:
	for pressed in [true,false]:
		var e:=InputEventKey.new();e.keycode=code;e.pressed=pressed;root.push_input(e,true);await frames(2)
func saved_hash()->String:return FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
func finish(p:Node,before:String)->void:
	check(saved_hash()==before,"ordinary career save bytes unchanged")
	print("GEOGRAPHIC FORMATION PREF ",JSON.stringify({"phase":phase,"actual":ExperimentalFeatures.status(KEY,p.experimental_values),"checks":checks,"failures":bad}))
	quit(int(bad>0))
func run()->void:
	if OS.get_environment("GEOGRAPHIC_FORMATION_PREF_ISOLATED")!="1" or not OS.get_environment("XDG_DATA_HOME").contains("geographic-formation-pref-qa"):
		quit(2);return
	var args:=OS.get_cmdline_user_args()
	if "--capture-mode" in args or "--baseline-world-preview" in args:quit(2);return
	for arg in args:
		if arg.begins_with("--geographic-formation-pref-phase="):phase=arg.trim_prefix("--geographic-formation-pref-phase=")
	var p:=root.get_node("PlayerSettings")
	var before:=saved_hash()
	var state:=ExperimentalFeatures.status(KEY,p.experimental_values)
	var expect_saved:=phase in ["on","negative","disable"]
	var expect_runtime:=phase in ["on","disable"]
	check(phase in ["fresh","on","negative","disable","off"],"known actual settings restart phase")
	check(state.available and not state.default_on and state.saved==expect_saved and state.runtime_effective==expect_runtime,"actual startup-latched saved request and default/negative")
	check(ExperimentalFeatures.requested(KEY,PackedStringArray(["--geographic-formation-acquisition","--no-geographic-formation-acquisition"]),false)==false,"explicit negative wins")
	check(p.experimental_controls.has(String(KEY)),"real existing settings control")
	if bad>0:finish(p,before);return
	if phase in ["on","off"]:
		check(state.saved==state.runtime_effective and not state.pending_restart,"actual next startup applies exactly saved choice")
		finish(p,before);return
	var old_values:Dictionary=p.values.duplicate(true)
	var err:=change_scene_to_file("res://scenes/tire_lab.tscn");check(err==OK,"actual light public Lab scene")
	if err!=OK:finish(p,before);return
	await scene_changed;await frames(5)
	await key(KEY_F12)
	check(p.panel.visible and paused,"actual public Settings opens")
	await click(p.experimental_button)
	check(p.experimental_visible and p.experimental_column.visible,"actual existing Experimental Features opens")
	var item:CheckButton=p.experimental_controls[String(KEY)]
	p.experimental_scroll.ensure_control_visible(item);await frames(5)
	check(p.experimental_scroll.get_global_rect().encloses(item.get_global_rect()),"actual checkbox fully visible in real Settings list")
	if phase=="negative":
		check(item.disabled and state.cli_locked and state.saved and not state.runtime_effective,"actual explicit negative locks original checkbox, persisted ON retained")
		await click(item)
		check(bool(p.experimental_values[String(KEY)]) and not ExperimentalFeatures.runtime_requested(KEY),"actual locked click cannot mutate saved or active feature")
	else:
		check(not item.disabled,"actual optional geographic Formation launch acquisition preference can be changed")
		await click(item)
		var changed:Dictionary=ExperimentalFeatures.status(KEY,p.experimental_values)
		check(changed.saved==(phase=="fresh") and changed.runtime_effective==expect_runtime and changed.pending_restart,"actual Settings changes saved choice but current runtime remains latched")
		var config:=ConfigFile.new()
		check(config.load("user://tirechaos-settings.cfg")==OK and bool(config.get_value("experimental",String(KEY),not changed.saved))==changed.saved,"actual ConfigFile persisted exact choice")
	check(p.values==old_values,"unrelated preferences unchanged")
	finish(p,before)
