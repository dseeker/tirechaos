extends RefCounted
## Matched native physical-lighting review only. Existing photographed HDR,
## exposure, shadows, geometry and fixed human-eye camera remain unchanged.
const AMBIENT:="--garage-studio-lighting-review"
const RIM:="--garage-studio-rim-light-review"
const NEGATIVE:="--no-garage-studio-lighting-review"
enum Arm { BASELINE, AMBIENT_ONLY, KEY_RIM }
const REVIEW_AMBIENT:=.54
const LEGACY_EXPOSURE_FLAGS=["--tire-source-studio-v2-light","--tire-source-studio-v4-light"]
static func requested(args:PackedStringArray)->int:
	if NEGATIVE in args:return Arm.BASELINE
	if RIM in args:return Arm.KEY_RIM
	return Arm.AMBIENT_ONLY if AMBIENT in args else Arm.BASELINE
static func effective(args:PackedStringArray,observed_studio:bool,physical:bool,renderer:String,web:bool)->int:
	if not observed_studio or not physical or renderer!="forward_plus" or web:return Arm.BASELINE
	for old in LEGACY_EXPOSURE_FLAGS:
		if old in args:return Arm.BASELINE
	return requested(args)
static func arm_name(arm:int)->String:return ["baseline","ambient-only","key-rim"][clampi(arm,0,2)]
static func lamps(base:Array,arm:int)->Array:
	# B holds the directional fixtures unchanged. C redistributes the same
	# total 7100 lux: front-left key, rear-right rim, reduced front-right fill.
	var result:=base.duplicate(true)
	if arm==Arm.KEY_RIM and result.size()==3:
		result[0][3]=4300.;result[1][3]=2600.;result[2][3]=200.
	return result
