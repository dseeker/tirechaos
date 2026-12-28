extends RefCounted
## Independent native-only optical-range review. Does not adjust fog color,
## sky, exposure, light, near volumetric fog, camera or geometry.
const FEATURE:="--review-quarry-clear-air"
const NEGATIVE:="--no-review-quarry-clear-air"
const OLD_DENSITY:=0.00065
const MOR_METRES:=30000.0
const TRANSMISSION_THRESHOLD:=0.05
static func density_for_mor(metres:float)->float:
	return -log(TRANSMISSION_THRESHOLD)/metres
static func apply(env:Environment,args:PackedStringArray=OS.get_cmdline_user_args())->bool:
	if env==null or not FEATURE in args or NEGATIVE in args or OS.has_feature("web") or WebProfile.compatibility():return false
	# Refuse other environment modes or other atmosphere treatments; no silent
	# override of a different preset and no source-distance clipping.
	if not env.fog_enabled or env.fog_mode!=Environment.FOG_MODE_EXPONENTIAL or absf(env.fog_density-OLD_DENSITY)>.00000001:return false
	env.fog_density=density_for_mor(MOR_METRES)
	return true
