extends SceneTree
# Actual native compound startup/registry/CPU image witness; native shadow
# activation must remain false. Dedicated Web shadow policy is tested purely
# here, actual Web raster qualification is the independent hosted proof.
const Art=preload("res://scripts/career_tire_art.gd")
const R8:=&"tire_height_r8_review"
const LAKE:=&"lake_impact_uniform_reuse"
const SAVE:="user://tirechaos-settings.cfg"
const SOURCE_SHA:="0d20abefcc2cda615234db5ce2bb0a3f4e1992d2f94a26f3f2933e9c8f5de6ba"
func _initialize()->void:call_deferred("run")
func raw_sha(data:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(data);return h.finish().hex_encode()
func run()->void:
	assert(not OS.has_feature("web") and DisplayServer.get_name()=="headless")
	var args:=OS.get_cmdline_user_args()
	var r8:bool="--tire-height-r8-review" in args and "--no-tire-height-r8-review" not in args
	var lake:bool="--lake-impact-uniform-reuse" in args and "--no-lake-impact-uniform-reuse" not in args
	var shadow_policy:bool="--web-shadow-ray-reuse-review" in args and "--no-web-shadow-ray-reuse-review" not in args and WebProfile.ipad_full_quality_requested(true,args)
	var stored:bool="--efficiency-composition-stored-off" in args
	var defaults:=ExperimentalFeatures.defaults()
	assert(defaults.size()==19 and defaults.has(String(R8)) and defaults.has(String(LAKE)) and not defaults[String(R8)] and not defaults[String(LAKE)])
	assert(not defaults.has("web_shadow_ray_reuse_review") and not defaults.has("web-shadow-ray-reuse-review"))
	var config:=ConfigFile.new();var loaded:=config.load(SAVE)==OK
	var before:=FileAccess.get_sha256(SAVE) if loaded else "absent"
	if stored:
		assert(loaded and config.has_section_key("experimental",String(R8)) and config.has_section_key("experimental",String(LAKE)))
		assert(config.get_value("experimental",String(R8))==false and config.get_value("experimental",String(LAKE))==false)
	else:assert(not loaded)
	var settings:Variant=root.get_node("PlayerSettings")
	var ss:Dictionary=settings.experimental_snapshot()
	var r:Dictionary=ss[String(R8)];var l:Dictionary=ss[String(LAKE)]
	assert(not r.saved and not l.saved and r.runtime_effective==r8 and l.runtime_effective==lake)
	assert(r.cli_locked==("--tire-height-r8-review" in args or "--no-tire-height-r8-review" in args))
	assert(l.cli_locked==("--lake-impact-uniform-reuse" in args or "--no-lake-impact-uniform-reuse" in args))
	if stored:assert(not r.cli_locked and not l.cli_locked and not r.pending_restart and not l.pending_restart)
	assert(Art._height_r8_review_requested()==r8 and LakeImpactUniformsReview.enabled()==lake)
	assert(not WebStableGroundShadows.ray_reuse_requested_for(false,false,args))
	assert(not WebStableGroundShadows.ray_reuse_requested_for(true,false,args))
	# Test exact pure dedicated profile predicate separately from native.
	assert(WebStableGroundShadows.ray_reuse_requested_for(true,WebProfile.ipad_full_quality_requested(true,args),args)==shadow_policy)
	var tex:=load(Art.TREAD_PATH) as Texture2D;var original:=tex.get_image()
	assert(original.get_format()==Image.FORMAT_RGBA8 and original.get_size()==Vector2i(1536,3840) and raw_sha(original.get_data())==SOURCE_SHA)
	original=null
	Art.ensure_height()
	var cache:Image=Art._height
	assert(cache.get_format()==(Image.FORMAT_R8 if r8 else Image.FORMAT_RGBA8) and cache.get_data().size()==(5898240 if r8 else 23592960))
	var final_image:=tex.get_image()
	assert(final_image.get_format()==Image.FORMAT_RGBA8 and final_image.get_size()==Vector2i(1536,3840) and raw_sha(final_image.get_data())==SOURCE_SHA)
	assert(Engine.physics_ticks_per_second==120 and settings.values.quality==2)
	var after:=FileAccess.get_sha256(SAVE) if FileAccess.file_exists(SAVE) else "absent"
	assert(after==before)
	print("EFFICIENCY COMPOSITION STARTUP QA ",JSON.stringify({"actual_r8":r8,"actual_lake":lake,"actual_native_shadow":false,"pure_dedicated_shadow_policy":shadow_policy,"actual_r8_locked":r.cli_locked,"actual_lake_locked":l.cli_locked,"actual_saved_off_both":stored,"actual_saved_r8":r.saved,"actual_saved_lake":l.saved,"actual_cpu_bytes":cache.get_data().size(),"actual_source_rgba":SOURCE_SHA,"actual_quality":settings.values.quality,"actual_physics_hz":Engine.physics_ticks_per_second,"settings_hash_before":before,"settings_hash_after":after,"hardware_claim":false,"actual_web_claim":false}))
	quit(0)
