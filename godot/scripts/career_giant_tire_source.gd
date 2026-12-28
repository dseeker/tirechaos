class_name CareerGiantTireSource
extends RefCounted
## Opt-in separately photographed, uncalibrated surface detail and newly
## authored meridians based on class references. Nominal size, mass, inertia,
## livery/fittings and actual solver remain owned by existing runtime.
const FLAG="--tire-class-source-v3"
const IDS=["monster_truck","mining_truck","ultra_mining_truck"]
const ROOT="res://assets/career_tires/source_art/giant_v3/"
const TREAD_PATH=ROOT+"giant_tread.png"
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

static func tread_row(id:String)->int:return IDS.find(id) if active(id) else -1
static func tread_crown(row:int,height:float)->float:
	match row:
		0:return smoothstep(.50,.90,height)
		1:return smoothstep(.54,.91,height)
		2:return smoothstep(.57,.93,height)
	return smoothstep(.58,.93,height)
static func sidewall_raise(row:int,height:float,theta:float,width:float)->float:
	# Original molded external guard ribs, within existing section envelope.
	# Height bands deliberately stop short of bead seat/crown; no radial
	# change, no inner liner displacement, no physical solver change.
	var shoulder:=0.
	var bead:=0.
	match row:
		0:
			bead=exp(-pow((height-.18)/.027,2.))*.0038
			shoulder=exp(-pow((height-.48)/.045,2.))*(.55+.45*cos(theta*16.))*.0018
		1:
			bead=exp(-pow((height-.20)/.038,2.))*.0050
			shoulder=exp(-pow((height-.43)/.062,2.))*(.58+.42*cos(theta*36.))*.0036
		2:
			bead=exp(-pow((height-.18)/.036,2.))*.0057+exp(-pow((height-.27)/.025,2.))*.0039
			shoulder=exp(-pow((height-.48)/.084,2.))*(.60+.40*cos(theta*19.))*.0030
	return width*(bead+shoulder)
