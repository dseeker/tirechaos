class_name CareerLoaderSuvTireSource
extends RefCounted
## Real class photographs supply high-pass luminance only; original tread and
## carcass preserve existing nominal envelope and game physics.
const FLAG="--tire-loader-suv-source-v1"
const IDS=["suv","quarry_loader"]
const ROOT="res://assets/career_tires/source_art/loader_suv_v1/"
const TREAD_PATH=ROOT+"loader_suv_tread.png"
static func enabled()->bool:return WorldPreviewProfile.enabled(FLAG)
static func active(id:String)->bool:return enabled() and id in IDS
static func profile(id:String)->Array[Vector2]:
	match id:
		"suv":
			# Road all-terrain radial, rounded tread shoulders with broad sidewall.
			return [Vector2(1,0),Vector2(.997,.13),Vector2(.983,.27),Vector2(.944,.38),Vector2(.855,.46),Vector2(.68,.50),Vector2(.46,.484),Vector2(.28,.432),Vector2(.12,.38),Vector2(.022,.335),Vector2(0,.305)]
		"quarry_loader":
			# Load-bearing wide severe-duty crown and stout, comparatively upright shoulders.
			return [Vector2(1,0),Vector2(.999,.13),Vector2(.994,.27),Vector2(.982,.39),Vector2(.936,.469),Vector2(.80,.498),Vector2(.59,.50),Vector2(.40,.47),Vector2(.18,.408),Vector2(.045,.375),Vector2(0,.35)]
	return []
static func source_settings(id:String)->Vector3:
	match id:
		"suv":return Vector3(0.,.20,26.)
		"quarry_loader":return Vector3(.10,.12,24.)
	return Vector3.ZERO
static func tread_row(id:String)->int:return IDS.find(id) if active(id) else -1
static func tread_crown(row:int,height:float)->float:
	match row:
		0:return smoothstep(.56,.92,height)
		1:return smoothstep(.54,.91,height)
	return smoothstep(.58,.93,height)
static func sidewall_raise(row:int,height:float,theta:float,width:float)->float:
	# Original protective bead guard and sidewall shoulder ribs, inside width.
	match row:
		0:return width*(exp(-pow((height-.20)/.038,2.))*.0021+exp(-pow((height-.52)/.048,2.))*.0018)
		1:return width*(exp(-pow((height-.20)/.038,2.))*.0045+exp(-pow((height-.50)/.055,2.))*(.60+.40*cos(theta*20.))*.0030)
	return 0.
