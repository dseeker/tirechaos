class_name CareerPairTireSource
extends RefCounted
## First independently reviewed bicycle pair; later groups remain separate. One active class uses one authored atlas
## and at most one observed-photo sampler. No source blending or physics.
enum Kind { NONE, BIKE }
static func selected(id:String)->int:
	if CareerBikeTireSource.active(id):return Kind.BIKE
	return Kind.NONE
static func profile(kind:int,id:String)->Array[Vector2]:
	match kind:
		Kind.BIKE:return CareerBikeTireSource.profile(id)
	return []
static func tread_path(kind:int)->String:
	match kind:
		Kind.BIKE:return CareerBikeTireSource.TREAD_PATH
	return ""
static func tread_row(kind:int,id:String)->int:
	match kind:
		Kind.BIKE:return CareerBikeTireSource.tread_row(id)
	return -1
static func tread_crown(kind:int,row:int,height:float)->float:
	match kind:
		Kind.BIKE:return CareerBikeTireSource.tread_crown(row,height)
	return smoothstep(.58,.93,height)
static func sidewall_raise(kind:int,row:int,height:float,theta:float,width:float)->float:
	match kind:
		Kind.BIKE:return CareerBikeTireSource.sidewall_raise(row,height,theta,width)
	return 0.
static func photo_path(kind:int,id:String)->String:
	match kind:
		Kind.BIKE:return CareerBikeTireSource.ROOT+id+"-residual.png"
	return ""
static func source_settings(kind:int,id:String)->Vector3:
	match kind:
		Kind.BIKE:return CareerBikeTireSource.source_settings(id)
	return Vector3.ZERO
static func mold_gains(kind:int)->Vector3:
	# Preserve each reviewed branch's original shader numbers.
	match kind:
		Kind.BIKE:return Vector3(.19,1.04,.28)
	return Vector3.ZERO

