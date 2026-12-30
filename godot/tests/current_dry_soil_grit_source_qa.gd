extends SceneTree
## Source/resource qualification only, no simulated collision or renderer claim.
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func run()->void:
	var args:=OS.get_cmdline_user_args()
	var expected:bool="--expect-dry-grit" in args
	var broad:bool="--expect-broad" in args
	var scope:bool="--expect-scope" in args
	var settings_ui:=root.get_node("PlayerSettings")
	if "--seed-dry-grit-on" in args or "--seed-dry-grit-off" in args or "--seed-dry-grit-conflict" in args:
		var want:bool="--seed-dry-grit-off" not in args
		check(settings_ui.set_experimental_value("surface_fx_textured",false),"actual UI preserves independent broad setting")
		check(settings_ui.set_experimental_value("dry_soil_grit",want),"actual UI sets only dry grit preference")
		if "--seed-dry-grit-conflict" in args:check(settings_ui.set_experimental_value("surface_fx_textured",true),"actual conflicting broad setting retained without clearing dry choice")
		check(settings_ui.experimental_persistence_snapshot().config_matches_preferences,"actual ConfigFile persisted")
		print("DRY GRIT SAVED ",FileAccess.get_sha256("user://tirechaos-settings.cfg"))
		quit(int(bad>0));return
	var spec:=ExperimentalFeatures.find(&"dry_soil_grit")
	check(spec!=null and not spec.default_on,"independent default OFF registry")
	check(ExperimentalFeatures.runtime_requested(&"dry_soil_grit")==expected and DrySoilGrit.active()==expected,"actual startup effective feature")
	check(SurfaceParticleAtlas.enabled()==broad,"actual shared rolling backend unchanged")
	check(ImpactContactAtlas.scoped_impact_only_active()==scope,"actual independent hard-impact scope unchanged")
	var status:Dictionary=settings_ui.experimental_snapshot()["dry_soil_grit"]
	check(status.runtime_effective==expected and status.dependency_blocked==broad,"actual typed shared-backend conflict status")
	check(settings_ui.experimental_controls.has("dry_soil_grit") and settings_ui.experimental_controls["dry_soil_grit"].name=="Feature_dry_soil_grit","actual independent UI switch")
	if "--expect-saved-dry-on" in args or "--expect-saved-dry-off" in args:
		var want:bool="--expect-saved-dry-on" in args
		var config:=ConfigFile.new()
		check(config.load("user://tirechaos-settings.cfg")==OK and config.get_value("experimental","dry_soil_grit",not want)==want and settings_ui.experimental_values["dry_soil_grit"]==want,"actual saved choice retained independently")
		print("DRY GRIT SAVED RESTART ",FileAccess.get_sha256("user://tirechaos-settings.cfg"))
	var fx:=TireTerrainFX.new();root.add_child(fx);fx.initialize(false);fx.build_rolling_dust()
	check(is_instance_valid(fx.dry_grit)==expected and fx.dry_grit_snapshot().is_empty()!=expected,"actual optional new component only")
	check(is_instance_valid(fx.dust) and fx.dust.amount==42 and is_equal_approx(fx.dust.lifetime,.82) and fx.dust.mesh is QuadMesh and fx.dust.mesh.size==Vector2(.44,.44),"unchanged actual fine dust mesh density/life")
	check(fx.dust_material.shader.resource_path=="res://shaders/impact_dust.gdshader" and fx.dust.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"unchanged fine alpha material / shadow behavior")
	# Real source mesh assembly using the exact same component. No artificial
	# contact or actor setup; these are static resource and formula checks.
	var source:=DrySoilGrit.new();root.add_child(source);source.configure(true)
	check(source.pools.size()==6 and DrySoilGrit.TOTAL_CAP==32,"actual six fixed source mesh pools")
	var total:=0
	var textures:Dictionary={}
	for i in source.pools.size():
		var p:=source.pools[i];var mm:=p.multimesh
		total+=mm.instance_count
		var mesh:=mm.mesh as ArrayMesh
		var mat:=mesh.surface_get_material(0) as StandardMaterial3D
		var arr:=mesh.surface_get_arrays(0)
		var src:=mat.albedo_texture.resource_path
		textures[src]=true
		check(mesh!=null and arr[Mesh.ARRAY_VERTEX].size()>0 and arr[Mesh.ARRAY_NORMAL].size()>0 and arr[Mesh.ARRAY_TEX_UV].size()>0 and mat!=null and not mat.emission_enabled and mat.roughness>=.9 and mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED,"actual closed textured lit rough source geometry variant "+str(i))
		check(mm.instance_count==DrySoilGrit.POOL_CAPS[i] and mm.visible_instance_count==0 and p.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"actual empty bounded native pool "+str(i))
	check(total==32 and textures.size()==2 and textures.has("res://assets/terrain/grass_path_2_albedo.jpg") and textures.has("res://assets/terrain/rock_ground_02_albedo.jpg"),"exact two existing source textures and cap; no fake blocks")
	var low:=DrySoilGrit.contact_profile(.207,8.28,.02,1.02)
	var loaded:=DrySoilGrit.contact_profile(.207,9.40,.48,2.07)
	check(not low.pulse and loaded.pulse and loaded.birth_rate_per_s>low.birth_rate_per_s and loaded.ejection_mps>low.ejection_mps,"pure pressure-driven visual size/rate policy using actual witnessed input ranges")
	check(not DrySoilGrit.support_pulse(8.483443,1.367928495) and DrySoilGrit.support_pulse(8.362295,3.585365754),"unchanged pressure pulse threshold tested with separate prior actual strongest versus total-support witnesses")
	check(low.min_extent_m>=.012 and loaded.max_extent_m<=.031,"representative child tire grit under 31mm, no giant blocks")
	check(source.snapshot().births==0 and source.snapshot().physical_colliders==0 and not source.snapshot().original_fine_dust_replaced,"no physical source or contact generated in resource fixture")
	print("DRY SOURCE ",checks," checks, ",bad," failures")
	quit(int(bad>0))
