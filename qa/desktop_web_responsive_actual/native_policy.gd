extends SceneTree
## Actual native startup/persistence policy, no simulated OS or forced state.
const KEYS:Array[StringName]=[&"career_launch_instrument",&"career_stock_compact_ready",&"trial_run_hud_review",&"ring_compact_loft_hud"]
const CONFIG_PATH:="user://tirechaos-settings.cfg"
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(v:bool,label:String)->void:
	checks+=1;bad+=int(not v);print("PASS " if v else "FAIL ",label)
func config_hash()->String:return FileAccess.get_sha256(CONFIG_PATH) if FileAccess.file_exists(CONFIG_PATH) else "missing"
func read_arg(args:PackedStringArray,key:String)->String:
	for a in args:
		if a.begins_with(key+"="):return a.trim_prefix(key+"=")
	return ""
func run()->void:
	var args:=OS.get_cmdline_user_args()
	var expected_active:=read_arg(args,"--expect-active")
	var expected_saved:=read_arg(args,"--expect-saved")
	var expected_locked:=read_arg(args,"--expect-locked")
	var set_value:=read_arg(args,"--set-preference")
	check(expected_active in ["on","off"] and expected_saved in ["on","off"] and expected_locked in ["on","off"] and set_value in ["","on","off"],"explicit independent fixture expectations")
	check(not OS.has_feature("web"),"actual native OS no simulated Web")
	var settings:=root.get_node_or_null("PlayerSettings")
	check(is_instance_valid(settings),"actual PlayerSettings autoload")
	if not is_instance_valid(settings):quit(1);return
	var before:=config_hash()
	var logical:=root.content_scale_size
	var witness:Dictionary={}
	for k in KEYS:
		var s:=ExperimentalFeatures.status(k,settings.experimental_values)
		check(s.runtime_effective==(expected_active=="on") and s.saved==(expected_saved=="on") and s.cli_locked==(expected_locked=="on"),"actual startup policy "+String(k))
		check(not s.default_on and s.available,"original optional default OFF "+String(k))
		if set_value!="":
			if expected_locked=="on":
				check(not settings.set_experimental_value(String(k),false),"locked OFF rejected "+String(k))
				check(not settings.set_experimental_value(String(k),true),"locked ON rejected "+String(k))
			else:
				check(settings.set_experimental_value(String(k),set_value=="on"),"actual preference setter "+String(k))
		var after:=ExperimentalFeatures.status(k,settings.experimental_values)
		check(after.runtime_effective==(expected_active=="on"),"actual latched active preserved "+String(k))
		check(after.saved==(expected_saved=="on" if expected_locked=="on" or set_value=="" else set_value=="on"),"actual persisted preference "+String(k))
		witness[String(k)]=after
	if set_value!="" and expected_locked=="off":
		check(settings.experimental_persistence_snapshot().config_matches_preferences and FileAccess.file_exists(CONFIG_PATH),"actual ConfigFile stored")
	if expected_locked=="on":
		check(config_hash()==before,"actual CLI lock unchanged config bytes")
	for i in 12:await process_frame
	check(not is_instance_valid(settings.desktop_web_viewport_owner),"native never instantiates ordinary Web viewport owner")
	check(root.content_scale_size==logical,"native viewport logical size unchanged by owner")
	print("NATIVE WEB RESPONSIVE POLICY ACTUAL ",JSON.stringify({"checks":checks,"failures":bad,"native":not OS.has_feature("web"),"owner_exists":is_instance_valid(settings.desktop_web_viewport_owner),"logical":[logical.x,logical.y],"mode":root.content_scale_mode,"aspect":root.content_scale_aspect,"scale_3d":root.scaling_3d_scale,"before_hash":before,"after_hash":config_hash(),"policies":witness}))
	quit(int(bad>0))
