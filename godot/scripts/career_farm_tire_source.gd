class_name CareerFarmTireSource
extends RefCounted
## Existing licensed wheelbarrow and tractor photo residuals remain bound.
## These are original visual-only class-specific tread and carcass profiles,
## not scanned tread dimensions. Existing nominal envelope and physics remain.
const FLAG="--tire-farm-source-v1"
const IDS=["wheelbarrow","tractor"]
const TREAD_PATH="res://assets/career_tires/source_art/farm_v1/farm_tread.png"
static func enabled()->bool:return WorldPreviewProfile.enabled(FLAG)
static func active(id:String)->bool:return enabled() and id in IDS
static func profile(id:String)->Array[Vector2]:
	match id:
		"wheelbarrow":
			# Compact ribbed pneumatic utility carcass, rounded shoulder,
			# narrower bead than its generous mid-wall belly.
			return [Vector2(1,0),Vector2(.992,.13),Vector2(.961,.26),Vector2(.898,.38),Vector2(.79,.46),Vector2(.60,.50),Vector2(.40,.49),Vector2(.27,.44),Vector2(.12,.365),Vector2(.035,.316),Vector2(0,.305)]
		"tractor":
			# Tall agricultural radial with broad lug supporting shoulder,
			# sidewall belly and open self-cleaning tread voids.
			return [Vector2(1,0),Vector2(.998,.13),Vector2(.992,.26),Vector2(.968,.38),Vector2(.920,.465),Vector2(.77,.498),Vector2(.55,.50),Vector2(.37,.468),Vector2(.17,.375),Vector2(.045,.335),Vector2(0,.32)]
	return []
static func tread_row(id:String)->int:return IDS.find(id) if active(id) else -1
static func tread_crown(row:int,height:float)->float:
	match row:
		0:return smoothstep(.60,.94,height)
		1:return smoothstep(.48,.89,height)
	return smoothstep(.58,.93,height)
static func sidewall_raise(row:int,height:float,theta:float,width:float)->float:
	match row:
		0:return width*exp(-pow((height-.20)/.038,2.))*.003
		1:return width*(exp(-pow((height-.19)/.043,2.))*.004+exp(-pow((height-.60)/.065,2.))*(.55+.45*cos(theta*24.))*.002)
	return 0.

