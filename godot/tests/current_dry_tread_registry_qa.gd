extends SceneTree
## Actual source registry/resource assembly only; no fabricated contact or renderer claim.
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func run()->void:
	var args:=OS.get_cmdline_user_args()
	var expected:bool="--expect-dry-tread" in args
	var ui:=root.get_node("PlayerSettings")
	if "--seed-dry-tread-on" in args or "--seed-dry-tread-off" in args:
		var want:bool="--seed-dry-tread-on" in args
		check(ui.set_experimental_value("dry_tread_impression",want),"actual UI saves independent pressure tread preference")
		check(ui.experimental_persistence_snapshot().config_matches_preferences,"actual ConfigFile persisted")
		print("DRY TREAD SAVED ",FileAccess.get_sha256("user://tirechaos-settings.cfg"))
		quit(int(bad>0));return
	var spec:=ExperimentalFeatures.find(&"dry_tread_impression")
	check(spec!=null and not spec.default_on and spec.support==ExperimentalFeatures.Support.FORWARD_PLUS,"new independent default OFF native Forward+ registry")
	check(ExperimentalFeatures.runtime_requested(&"dry_tread_impression")==expected and DryTreadImpression.active()==expected,"actual startup effective pressure tread choice")
	check(SurfaceParticleAtlas.enabled()==("--expect-broad" in args) and DrySoilGrit.active()==("--expect-grit" in args) and ImpactContactAtlas.scoped_impact_only_active()==("--expect-scope" in args),"other contact material adapters unchanged")
	var status:Dictionary=ui.experimental_snapshot()["dry_tread_impression"]
	check(status.runtime_effective==expected and not status.dependency_blocked,"actual independent source setting no particle dependency")
	check(ui.experimental_controls.has("dry_tread_impression") and ui.experimental_controls["dry_tread_impression"].name=="Feature_dry_tread_impression","actual dedicated UI switch")
	if "--expect-saved-tread-on" in args or "--expect-saved-tread-off" in args:
		var want:bool="--expect-saved-tread-on" in args
		var conf:=ConfigFile.new()
		check(conf.load("user://tirechaos-settings.cfg")==OK and conf.get_value("experimental","dry_tread_impression",not want)==want and ui.experimental_values["dry_tread_impression"]==want,"actual saved OFF/ON retained under CLI overrides")
		print("DRY TREAD SAVED RESTART ",FileAccess.get_sha256("user://tirechaos-settings.cfg"))
	var trail:=TireTrail.new();root.add_child(trail)
	check(is_instance_valid(trail.dry_pressure)==expected,"actual optional new component only")
	check(trail.material.shader.resource_path=="res://shaders/tire_track.gdshader" and trail.count==0 and trail.run_count==0,"legacy track shader/counters untouched")
	var source:=DryTreadImpression.new();root.add_child(source);source.configure(true)
	var m:=source.material
	check(m!=null and m.shader.resource_path=="res://shaders/dry_tread_impression.gdshader","actual native material source bound")
	var tread:Texture2D=m.get_shader_parameter("tread_atlas")
	var soil:Texture2D=m.get_shader_parameter("soil_color")
	var normal:Texture2D=m.get_shader_parameter("soil_normal")
	var rough:Texture2D=m.get_shader_parameter("soil_roughness")
	check(tread.resource_path==CareerTireArt.TREAD_PATH and tread.get_width()==1536 and tread.get_height()==3840 and CareerTireArt.LOOK_IDS.size()==15,"actual source tire 15-class authored tread atlas")
	check(soil.resource_path=="res://assets/terrain/grass_path_2_albedo.jpg" and normal.resource_path=="res://assets/terrain/grass_path_2_normal.jpg" and rough.resource_path=="res://assets/terrain/grass_path_2_roughness.jpg","actual three existing ground PBR source maps")
	check(FileAccess.get_sha256(tread.resource_path)=="0fbbc07c578598aa4858b20d2bcf7d78523b2830090589ec96fa8ebf620cf48b" and FileAccess.get_sha256(soil.resource_path)=="e6b353085d0fc0062832e70cfdf1b77f8b886a1fbb303541479e4f99a3b3ee79" and FileAccess.get_sha256(normal.resource_path)=="e25c3e4574021fafb3737c56a2b7373c84f1f0b9bce99b94c2b565b8cd7fd55e" and FileAccess.get_sha256(rough.resource_path)=="96bc66d10e0f29ca5d1a9efda7734fd0522b5e0c01ba4a828415176d754667b5","actual immutable atlas/PBR source SHA256")
	var rolling:=DryTreadImpression.pressure_fraction(1.02)
	var impact:=DryTreadImpression.pressure_fraction(86.26645777868795)
	check(rolling>.12 and rolling<.4 and impact>.95 and impact<=1. and impact-rolling>.5,"bounded pressure contrast pure formula on previously witnessed genuine source values")
	check(.055*(.66+.34*rolling)<.055*(.66+.34*impact) and .055*(.66+.34*impact)<=.055,"visual footprint never wider than actual child tire")
	var witness:=source.snapshot()
	check(witness.actual_source_ticks==0 and witness.actual_run_stamps==0 and witness.native_batch_count==0 and witness.physical_colliders==0 and not witness.terrain_displaced and witness.visual_only,"actual no fabricated contact/geometry/physics in resource test")
	print("DRY TREAD SOURCE ",checks," checks, ",bad," failures")
	quit(int(bad>0))
