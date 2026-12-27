class_name WorldPreviewProfile
extends RefCounted
## Vetted world tour: native release export feature or explicit launch flag.
## Editor and explicit baseline checks remain unchanged. No setting, save
## data, score, physics parameters or optional plugin support is modified.
const FLAG:="--v04-world-preview"
const NATIVE_RELEASE_FEATURE:="tc_v04_world_preview"
const BASELINE_FLAG:="--baseline-world-preview"
## Named native-only opt-in for the actual previously verified Schlern
## terrain configuration. Eleven positive flags and suppression of the
## authored strata default are exactly the tested twelve-flag combination.
const DOLOMITE_GEOGRAPHIC_FLAG:="--dolomite-geographic-native"
const DOLOMITE_GEOGRAPHIC_FLAGS:PackedStringArray=[
	"--dolomite-survey","--dolomite-survey-art","--dolomite-survey-cliffs",
	"--dolomite-survey-fractures","--dolomite-survey-native-ortho",
	"--dolomite-survey-whole-ortho","--dolomite-survey-directional-strata",
	"--dolomite-survey-forest-density","--dolomite-survey-mapped-plateau",
	"--dolomite-survey-geographic-horizon","--dolomite-survey-geographic-landcover"
]
const DOLOMITE_DEPENDENT_NEGATIVES={
	"--dolomite-survey-fractures":["--no-dolomite-survey-cliffs"],
	"--dolomite-survey-forest-density":["--no-dolomite-survey-art"],
	"--dolomite-survey-mapped-plateau":["--no-dolomite-survey-art"],
	"--dolomite-survey-geographic-landcover":["--no-dolomite-survey-geographic-horizon"]
}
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

static func dolomite_geographic_named(args:PackedStringArray=OS.get_cmdline_user_args(),web:bool=OS.has_feature("web"))->bool:
	return not web and DOLOMITE_GEOGRAPHIC_FLAG in args and "--no-dolomite-geographic-native" not in args
static func dolomite_geographic_active(args:PackedStringArray=OS.get_cmdline_user_args(),web:bool=OS.has_feature("web"))->bool:
	return dolomite_geographic_named(args,web) and "--no-dolomite-survey" not in args
static func dolomite_authored_fallback(args:PackedStringArray=OS.get_cmdline_user_args(),native_release:bool=OS.has_feature(NATIVE_RELEASE_FEATURE))->bool:
	# Restore the underlying authored policy when the native named survey
	# cannot be verified. Explicit radial/negative requests still win.
	if "--no-dolomite-strata" in args:return false
	if "--dolomite-strata" in args:return true
	return active(args,native_release) and "--dolomite-radial" not in args

static func enabled(flag:String,args:PackedStringArray=OS.get_cmdline_user_args(),native_release:bool=OS.has_feature(NATIVE_RELEASE_FEATURE),web:bool=OS.has_feature("web"))->bool:
	# An explicit negative always wins, including against the named bundle.
	if "--no-"+flag.trim_prefix("--") in args:return false
	if flag==TajogaiteSurveyRegion.FLAG:return not web and flag in args
	if flag==DOLOMITE_GEOGRAPHIC_FLAG:return dolomite_geographic_active(args,web)
	if flag in DOLOMITE_GEOGRAPHIC_FLAGS:
		# Survey resources are intentionally absent in the browser export.
		# Never activate geographic native layers there or under the parent
		# survey negative override.
		if web or "--no-dolomite-survey" in args:return false
		for negative in DOLOMITE_DEPENDENT_NEGATIVES.get(flag,[]):
			if negative in args:return false
		return flag in args or dolomite_geographic_active(args,web)
	# Geographic and authored strata are exclusive named terrain choices.
	# Outside the named bundle, preserve historical explicit co-selection.
	if flag=="--dolomite-strata" and dolomite_geographic_active(args,web):return false
	if flag in args:return true
	if not active(args,native_release) or flag not in DEFAULTS:return false
	for alternative in EXCLUSIVE_DEFAULTS.get(flag,[]):
		if alternative in args:return false
	for baseline in BASELINE_OVERRIDES.get(flag,[]):
		if baseline in args:return false
	return true

static func dolomite_geographic_selected(args:PackedStringArray=OS.get_cmdline_user_args(),native_release:bool=OS.has_feature(NATIVE_RELEASE_FEATURE),web:bool=OS.has_feature("web"))->PackedStringArray:
	var result:=PackedStringArray()
	for flag in DOLOMITE_GEOGRAPHIC_FLAGS:
		if enabled(flag,args,native_release,web):result.append(flag)
	return result

static func selected(args:PackedStringArray=OS.get_cmdline_user_args(),native_release:bool=OS.has_feature(NATIVE_RELEASE_FEATURE),web:bool=OS.has_feature("web"))->PackedStringArray:
	var result:=PackedStringArray()
	for flag in DEFAULTS:
		if enabled(flag,args,native_release,web):result.append(flag)
	result.append_array(dolomite_geographic_selected(args,native_release,web))
	if enabled(TajogaiteSurveyRegion.FLAG,args,native_release,web):result.append(TajogaiteSurveyRegion.FLAG)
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
