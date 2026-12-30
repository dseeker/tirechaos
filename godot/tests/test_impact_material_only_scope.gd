extends SceneTree
# Source/registry isolation only. Real solver impact, source-bound material
# and native/Web PNG comparison are separate gates, never claimed here.
var checks:=0
var fails:=0
func _initialize()->void:call_deferred("_run")
func check(ok:bool,label:String)->void:
	checks+=1
	if ok:print("PASS ",label)
	else:fails+=1;push_error("FAIL "+label)
func _run()->void:
	var args:=OS.get_cmdline_user_args()
	check(ExperimentalFeatures.desktop_impact_backend_supported(false,false,"forward_plus",false,true),"actual native Forward+ policy")
	check(ExperimentalFeatures.desktop_impact_backend_supported(false,false,"dummy",true,true),"headless source-only capability")
	check(not ExperimentalFeatures.desktop_impact_backend_supported(true,false,"forward_plus",false,true),"Web never enables explicit desktop impacts")
	check(not ExperimentalFeatures.desktop_impact_backend_supported(true,false,"dummy",true,true),"Web headless cannot override desktop gate")
	check(not ExperimentalFeatures.desktop_impact_backend_supported(false,true,"forward_plus",false,true),"native mobile never enables desktop impacts")
	check(not ExperimentalFeatures.desktop_impact_backend_supported(false,false,"gl_compatibility",false,true),"actual compatibility policy stays stock")
	check(not ExperimentalFeatures.desktop_impact_backend_supported(false,false,"forward_plus",false,false),"physical renderer requirement stays strict")
	check(ExperimentalFeatures.find(&"impact_material_only").support==ExperimentalFeatures.Support.FORWARD_PLUS and ExperimentalFeatures.find(&"impact_textured_dust").support==ExperimentalFeatures.Support.FORWARD_PLUS,"new registry entries native Forward+ only")
	var settings=root.get_node("PlayerSettings")
	var seed:=args.has("--seed-saved-off") or args.has("--seed-saved-on")
	if seed:
		var on:=args.has("--seed-saved-on")
		check(settings.set_experimental_value("impact_material_only",on),"actual UI experimental setter")
		check(settings.set_experimental_value("surface_fx_textured",false),"actual UI retains stock rolling")
		check(settings.experimental_persistence_snapshot().config_matches_preferences,"actual saved ConfigFile")
		print("IMPACT ONLY SAVED ",on," ",FileAccess.get_sha256("user://tirechaos-settings.cfg"))
		quit(0 if fails==0 else 1);return
	var expect_scope:=args.has("--expect-scope")
	var expect_surface:=args.has("--expect-surface")
	var expect_shared_atlas:=args.has("--expect-shared-atlas")
	var expect_shared_shards:=args.has("--expect-shared-shards")
	var spec:=ExperimentalFeatures.find(&"impact_material_only")
	check(spec!=null and not spec.default_on and ExperimentalFeatures.defaults()["impact_material_only"]==false,"independent typed default OFF registry")
	check(settings.experimental_controls.has("impact_material_only") and settings.experimental_controls["impact_material_only"].name=="Feature_impact_material_only","actual experimental UI contains selectable independent control")
	check(ExperimentalFeatures.runtime_requested(&"impact_material_only")==expect_scope and ImpactContactAtlas.scoped_impact_only_active()==expect_scope,"actual scoped feature request and negative precedence")
	check(SurfaceParticleAtlas.enabled()==expect_surface,"existing shared rolling surface adapter preserved")
	check(ImpactContactAtlas.enabled()==expect_shared_atlas,"existing shared atlas adapter preserved for Web ground/powers/feathers")
	check(MaterialShardFX.enabled()==expect_shared_shards,"existing shared material gate/rolling spawn unchanged")
	check(ImpactContactAtlas.hard_impact_enabled()==(expect_scope or expect_shared_atlas),"new hard atlas exact isolated selection")
	check(MaterialShardFX.hard_impact_enabled()==(expect_scope or expect_shared_shards),"new hard solids exact isolated selection")
	var expected_hard_atlas:=expect_scope or expect_shared_atlas
	var chips:=ImpactSpectacle.chip_presentation(0,.65,2.0,not expected_hard_atlas)
	var rubber:=TireTerrainFX.rubber_fleck_presentation(.65,2.0,not expected_hard_atlas)
	check(bool(chips.get("texture_only",false))==expected_hard_atlas and bool(rubber.get("texture_only",false))==expected_hard_atlas,"actual hard contact presentation selection without touching rolling")
	var snapshot:Dictionary=settings.experimental_snapshot()["impact_material_only"]
	check(snapshot.default_on==false,"actual UI shows default OFF")
	if args.has("--expect-saved-off") or args.has("--expect-saved-on"):
		var cfg:=ConfigFile.new();var want:=args.has("--expect-saved-on")
		check(cfg.load("user://tirechaos-settings.cfg")==OK and cfg.get_value("experimental","impact_material_only",not want)==want and cfg.get_value("experimental","surface_fx_textured",true)==false,"actual restart saved scope and stock rolling")
		check(settings.experimental_values["impact_material_only"]==want and settings.experimental_values["surface_fx_textured"]==false,"actual loaded saved values")
		print("IMPACT ONLY SAVED RESTART ",want," ",FileAccess.get_sha256("user://tirechaos-settings.cfg"))
	print("IMPACT ONLY SOURCE ",checks-fails,"/",checks)
	quit(0 if fails==0 else 1)
