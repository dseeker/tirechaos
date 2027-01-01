extends SceneTree
const P=preload("res://scripts/irish_regional_terrain.gd")
const F=preload("res://scripts/experimental_features.gd")
const SETTINGS:="user://tirechaos-settings.cfg"
func _initialize()->void:
	call_deferred("run")
func run()->void:
	var args:=OS.get_cmdline_user_args()
	var settings:=root.get_node_or_null("PlayerSettings")
	if settings==null or not FileAccess.file_exists(SETTINGS):quit(2);return
	var before:=FileAccess.get_sha256(SETTINGS)
	var saved:Dictionary=settings.experimental_values
	var config:=ConfigFile.new()
	if config.load(SETTINGS)!=OK:quit(2);return
	var early_expected:=not args.has("--no-irish-early-meadow-district") and not args.has("--no-irish-starter-terrain-review")
	var near_expected:=not early_expected and not args.has("--no-irish-near-meadow-landforms") and not args.has("--no-irish-starter-terrain-review")
	var non_latched_early:=F._effective_requested_from(&"irish_early_meadow_district",args,true,saved)
	var non_latched_near:=F._effective_requested_from(&"irish_near_meadow_landforms",args,true,saved)
	var p:=P.new();p.configure()
	var e:=F.status(&"irish_early_meadow_district",saved);var n:=F.status(&"irish_near_meadow_landforms",saved)
	var gates={
		"actual_config_sourced_both":config.get_value("format","version",0)==1 and config.get_value("experimental","irish_early_meadow_district",false) and config.get_value("experimental","irish_near_meadow_landforms",false),
		"saved_both_unchanged":e.saved and n.saved and saved.irish_near_meadow_landforms and saved.irish_early_meadow_district and before==FileAccess.get_sha256(SETTINGS),
		"unlatched_policy":non_latched_early==early_expected and non_latched_near==near_expected,
		"actual_startup_latched_policy":F.runtime_requested(&"irish_early_meadow_district")==early_expected and F.runtime_requested(&"irish_near_meadow_landforms")==near_expected,
		"actual_source_policy":p.early_district_active==early_expected and p.near_landforms_active==near_expected and not (p.near_landforms_active and p.early_district_active),
		"next_settings_policy":e.next_effective==early_expected and n.next_effective==near_expected and bool(n.conflict_blocked)==early_expected,
		"actual_reason":not early_expected or String(n.reason).contains("takes precedence")
	}
	var ok:bool=gates.values().all(func(v):return v)
	print("EARLY_GEOGRAPHY_FULL_CONFLICT "+JSON.stringify({"gates":gates,"pass":ok,"early":e,"near":n,"actual_early":p.early_district_active,"actual_near":p.near_landforms_active,"settings_sha256":before}));quit(0 if ok else 1)
