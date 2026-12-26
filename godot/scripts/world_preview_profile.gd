class_name WorldPreviewProfile
extends RefCounted
## Vetted world tour: native release export feature or explicit launch flag.
## Editor and explicit baseline checks remain unchanged. No setting, save
## data, score, physics parameters or optional plugin support is modified.
const FLAG:="--v04-world-preview"
const NATIVE_RELEASE_FEATURE:="tc_v04_world_preview"
const BASELINE_FLAG:="--baseline-world-preview"
const DEFAULTS:PackedStringArray=[
	"--irish-scale","--highland-scale","--regional-landcover-art",
	"--regional-horizon-art","--highland-light-normal-field",
	"--regional-ground-ecology","--regional-woodland-groves",
	"--dolomite-strata","--caldera-eroded","--caldera-lithofacies","--caldera-expedition-targets",
	"--caldera-lava-art","--caldera-lava-art-refined",
	"--true-scale-swiss","--swiss-survey-detail","--swiss-village-realist","--swiss-surveyed-skyline","--swiss-exterior-dtm",
	"--true-scale-everest"
]
const EXCLUSIVE_DEFAULTS={
	"--dolomite-strata":["--dolomite-radial"],
	"--caldera-eroded":["--caldera-radial","--regional-caldera"],
	"--caldera-lava-art-refined":["--caldera-lava-art"]
}
const BASELINE_OVERRIDES={
	"--regional-landcover-art":["--regional-legacy-material"],
	"--highland-light-normal-field":["--regional-legacy-material"],
	"--swiss-village-realist":["--baseline-swiss-visual","--baseline-swiss-valley","--baseline-swiss-mature"]
}
static func active(args:PackedStringArray=OS.get_cmdline_user_args(),native_release:bool=OS.has_feature(NATIVE_RELEASE_FEATURE))->bool:
	return BASELINE_FLAG not in args and (FLAG in args or native_release)

static func enabled(flag:String,args:PackedStringArray=OS.get_cmdline_user_args(),native_release:bool=OS.has_feature(NATIVE_RELEASE_FEATURE))->bool:
	# Positive explicit flags keep their original meaning, including when
	# historically both variants were given. Negative flags are new and
	# deliberate per-feature opt-outs; they always win over the preset.
	if "--no-"+flag.trim_prefix("--") in args:return false
	if flag in args:return true
	if not active(args,native_release) or flag not in DEFAULTS:return false
	for alternative in EXCLUSIVE_DEFAULTS.get(flag,[]):
		if alternative in args:return false
	for baseline in BASELINE_OVERRIDES.get(flag,[]):
		if baseline in args:return false
	return true

static func selected(args:PackedStringArray=OS.get_cmdline_user_args(),native_release:bool=OS.has_feature(NATIVE_RELEASE_FEATURE))->PackedStringArray:
	var result:=PackedStringArray()
	for flag in DEFAULTS:
		if enabled(flag,args,native_release):result.append(flag)
	return result

# Packaged native extension smoke must use the existing compact Swiss voxel
# fixture, not the geographic Swiss scene. It is an explicit headless QA
# route only; ordinary native/Web/editor, practice, exploration, or direct
# true-scale selection retains its previous route. Stage eligibility is
# checked by the real caller before this predicate is used.
static func compact_swiss_package_qa_requested(args:PackedStringArray=OS.get_cmdline_user_args(),native_release:bool=OS.has_feature(NATIVE_RELEASE_FEATURE),headless:bool=DisplayServer.get_name()=="headless")->bool:
	return native_release and headless and BASELINE_FLAG in args and "--voxel-runtime-qa" in args and not enabled("--true-scale-swiss",args,native_release)

static func swiss_true_scale_route(exploring:bool,capture:bool,normal_career:bool,args:PackedStringArray=OS.get_cmdline_user_args(),native_release:bool=OS.has_feature(NATIVE_RELEASE_FEATURE),headless:bool=DisplayServer.get_name()=="headless")->bool:
	var explicit_smoke:=not exploring and not capture and normal_career and compact_swiss_package_qa_requested(args,native_release,headless)
	return not explicit_smoke and (exploring or not capture or enabled("--true-scale-swiss",args,native_release))
