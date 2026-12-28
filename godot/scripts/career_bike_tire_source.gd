class_name CareerBikeTireSource
extends RefCounted
## Real class photographs supply high-pass luminance only; original authored
## tread/carcass preserves existing nominal envelope and game physics.
const FLAG="--tire-bike-source-v1"
const IDS=["child_bike","adult_bike"]
const ROOT="res://assets/career_tires/source_art/bike_v1/"
const TREAD_PATH=ROOT+"bike_tread.png"
static var _sources_available:=-1
static func enabled()->bool:
	if not ExperimentalFeatures.runtime_requested(&"tire_bike_source_v1"):return false
	if _sources_available<0:
		_sources_available=int(ResourceLoader.exists(TREAD_PATH) and ResourceLoader.exists(ROOT+"child_bike-residual.png") and ResourceLoader.exists(ROOT+"adult_bike-residual.png"))
	return _sources_available==1
static func active(id:String)->bool:return enabled() and id in IDS
static func profile(id:String)->Array[Vector2]:
	match id:
		"child_bike":
			# High-volume balloon utility carcass and rounded tread shoulders.
			return [Vector2(1,0),Vector2(.992,.14),Vector2(.951,.28),Vector2(.853,.40),Vector2(.70,.483),Vector2(.52,.50),Vector2(.34,.472),Vector2(.20,.39),Vector2(.085,.325),Vector2(.018,.28),Vector2(0,.239)]
		"adult_bike":
			# Narrow touring crown and smoothly tapered sidewalls.
			return [Vector2(1,0),Vector2(.965,.14),Vector2(.89,.28),Vector2(.75,.40),Vector2(.60,.48),Vector2(.43,.50),Vector2(.30,.46),Vector2(.18,.39),Vector2(.075,.325),Vector2(.018,.28),Vector2(0,.239)]
	return []
static func source_settings(id:String)->Vector3:
	match id:
		"child_bike":return Vector3(.20,.10,24.)
		"adult_bike":return Vector3(.17,.18,36.)
	return Vector3.ZERO
static func tread_row(id:String)->int:return IDS.find(id) if active(id) else -1
static func tread_crown(row:int,height:float)->float:
	match row:
		0:return smoothstep(.49,.86,height)
		1:return smoothstep(.59,.93,height)
	return smoothstep(.58,.93,height)
static func sidewall_raise(row:int,height:float,theta:float,width:float)->float:
	# Modest original mold seam and protective bead rib, not inferred photo geometry.
	match row:
		0:return width*(exp(-pow((height-.20)/.03,2.))*.002+exp(-pow((height-.47)/.04,2.))*.001)
		1:return width*(exp(-pow((height-.24)/.04,2.))*.0025+exp(-pow((height-.54)/.028,2.))*.0015)
	return 0.
