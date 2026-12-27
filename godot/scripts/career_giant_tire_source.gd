class_name CareerGiantTireSource
extends RefCounted
## Opt-in separately photographed, uncalibrated surface detail and newly
## authored meridians based on class references. Nominal size, mass, inertia,
## livery/fittings and actual solver remain owned by existing runtime.
const FLAG="--tire-class-source-v3"
const IDS=["monster_truck","mining_truck","ultra_mining_truck"]
const ROOT="res://assets/career_tires/source_art/giant_v3/"
static func enabled()->bool:return WorldPreviewProfile.enabled(FLAG)
static func active(id:String)->bool:return enabled() and id in IDS
static func profile(id:String)->Array[Vector2]:
	# Observed class silhouette, not a reconstruction of photographed
	# manufacturer mould. Radius, section width, bead seat exact via caller.
	match id:
		"monster_truck":
			# Flotation carcass: wide rounded shoulders and pronounced belly.
			return [Vector2(1,0),Vector2(.998,.13),Vector2(.981,.26),Vector2(.950,.365),Vector2(.874,.455),Vector2(.70,.493),Vector2(.48,.50),Vector2(.29,.446),Vector2(.12,.32),Vector2(.025,.25),Vector2(0,.23)]
		"mining_truck":
			# Deep angular industrial crown, ribbed sidewall near shoulder,
			# thick bead guard within existing outside envelope.
			return [Vector2(1,0),Vector2(1,.13),Vector2(.999,.27),Vector2(.988,.39),Vector2(.942,.47),Vector2(.806,.497),Vector2(.60,.50),Vector2(.415,.467),Vector2(.185,.39),Vector2(.04,.375),Vector2(0,.35)]
		"ultra_mining_truck":
			# Massive radial sidewall, flatter crown and full shoulders;
			# taller radial transitions and broad lower-sidewall guard.
			return [Vector2(1,0),Vector2(1,.13),Vector2(1,.27),Vector2(.992,.397),Vector2(.965,.466),Vector2(.849,.499),Vector2(.68,.50),Vector2(.42,.482),Vector2(.18,.414),Vector2(.045,.382),Vector2(0,.35)]
	return []
static func source_settings(id:String)->Vector3:
	# Bounded artistic high-pass luminance only; source metres absent.
	match id:
		"monster_truck":return Vector3(.20,.20,24.)
		"mining_truck":return Vector3(.25,0.,34.)
		"ultra_mining_truck":return Vector3(.26,0.,48.)
	return Vector3.ZERO
