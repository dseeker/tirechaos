class_name CareerIndustrialTireSource
extends RefCounted
## Real pneumatic class photographs supply high-pass luminance only; original
## tread/carcass preserves existing nominal envelope and game physics.
const FLAG="--tire-industrial-source-v1"
const IDS=["forklift","skid_steer"]
const ROOT="res://assets/career_tires/source_art/industrial_v1/"
const TREAD_PATH=ROOT+"industrial_tread.png"
static func enabled()->bool:return WorldPreviewProfile.enabled(FLAG)
static func active(id:String)->bool:return enabled() and id in IDS
static func profile(id:String)->Array[Vector2]:
	match id:
		"forklift":
			# Narrow pneumatic load-carrying crown, tall reinforced carcass.
			return [Vector2(1,0),Vector2(.998,.13),Vector2(.985,.27),Vector2(.95,.39),Vector2(.87,.46),Vector2(.68,.494),Vector2(.48,.50),Vector2(.31,.463),Vector2(.13,.402),Vector2(.03,.362),Vector2(0,.35)]
		"skid_steer":
			# Broad squared traction shoulders and exposed sidewall belly.
			return [Vector2(1,0),Vector2(.999,.13),Vector2(.995,.27),Vector2(.983,.39),Vector2(.94,.47),Vector2(.79,.498),Vector2(.56,.50),Vector2(.37,.465),Vector2(.17,.405),Vector2(.04,.375),Vector2(0,.35)]
	return []
static func source_settings(id:String)->Vector3:
	match id:
		"forklift":return Vector3(.20,.17,24.)
		"skid_steer":return Vector3(.18,.16,29.)
	return Vector3.ZERO
static func tread_row(id:String)->int:return IDS.find(id) if active(id) else -1
static func tread_crown(row:int,height:float)->float:
	match row:
		0:return smoothstep(.57,.90,height)
		1:return smoothstep(.52,.90,height)
	return smoothstep(.58,.93,height)
static func sidewall_raise(row:int,height:float,theta:float,width:float)->float:
	# Original protective bead guard and sidewall shoulder ribs, inside width.
	match row:
		0:return width*(exp(-pow((height-.20)/.038,2.))*.0035+exp(-pow((height-.48)/.038,2.))*.0018)
		1:return width*(exp(-pow((height-.20)/.045,2.))*.0045+exp(-pow((height-.54)/.060,2.))*(.55+.45*cos(theta*17.))*.0032)
	return 0.
