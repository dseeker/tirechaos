extends SceneTree
## Three tiny actual independent startup processes sharing an isolated
## profile. No game scene, no native renderer. Actual real settings API.
func _initialize()->void:call_deferred("run")
func run()->void:
 var mode:="";var path:=""
 for a in OS.get_cmdline_user_args():
  if a.begins_with("--save-arm="):mode=a.trim_prefix("--save-arm=")
  elif a.begins_with("--capture-path="):path=a.trim_prefix("--capture-path=")
 if mode not in ["write-on","write-off","verify-off"] or path.is_empty():quit(2);return
 var settings:=root.get_node("PlayerSettings");var before:bool=settings.experimental_values["swiss_roof_source_albedo"];var active:=ExperimentalFeatures.runtime_requested(&"swiss_roof_source_albedo")
 assert(ExperimentalFeatures.cli_decision(&"swiss_roof_source_albedo")==null and not ExperimentalFeatures.find(&"swiss_roof_source_albedo").default_on)
 if mode=="write-on":
  assert(not before and not active and settings.set_experimental_value("swiss_roof_source_albedo",true))
  assert(settings.experimental_values["swiss_roof_source_albedo"] and not ExperimentalFeatures.runtime_requested(&"swiss_roof_source_albedo"))
 elif mode=="write-off":
  assert(before and active and settings.set_experimental_value("swiss_roof_source_albedo",false))
  assert(not settings.experimental_values["swiss_roof_source_albedo"] and ExperimentalFeatures.runtime_requested(&"swiss_roof_source_albedo"))
 else:assert(not before and not active)
 var persisted:=ConfigFile.new();assert(persisted.load(settings.SAVE_PATH)==OK)
 var saved:Variant=persisted.get_value("experimental","swiss_roof_source_albedo",null)
 assert(saved is bool and saved==(mode=="write-on") and settings.experimental_persistence_snapshot().config_matches_preferences)
 var q={"mode":mode,"before":before,"startup_active":active,"after":settings.experimental_values["swiss_roof_source_albedo"],"persisted":saved,"active_still_latched":ExperimentalFeatures.runtime_requested(&"swiss_roof_source_albedo")==active,"actual_profile_sha":FileAccess.get_sha256(settings.SAVE_PATH),"actual_profile_path":"user://tirechaos-settings.cfg","actual_native_render_claim":false}
 var f:=FileAccess.open(path,FileAccess.WRITE);f.store_string(JSON.stringify(q));f.close();print("SWISS ROOF SOURCE ALBEDO ACTUAL SAVED PREF ",JSON.stringify(q));quit(0)
