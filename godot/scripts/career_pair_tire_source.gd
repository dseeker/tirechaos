class_name CareerPairTireSource
extends RefCounted
## Independent reviewed class pairs and giant classes. One active class uses one authored atlas
## and at most one observed-photo sampler. No source blending or physics.
enum Kind { NONE, BIKE, INDUSTRIAL, LOADER_SUV, FARM, GIANT }
static func selected(id:String)->int:
	if CareerBikeTireSource.active(id):return Kind.BIKE
	if CareerIndustrialTireSource.active(id):return Kind.INDUSTRIAL
	if CareerLoaderSuvTireSource.active(id):return Kind.LOADER_SUV
	if CareerFarmTireSource.active(id):return Kind.FARM
	if CareerGiantTireSource.active(id):return Kind.GIANT
	return Kind.NONE
static func profile(kind:int,id:String)->Array[Vector2]:
	match kind:
		Kind.BIKE:return CareerBikeTireSource.profile(id)
		Kind.INDUSTRIAL:return CareerIndustrialTireSource.profile(id)
		Kind.LOADER_SUV:return CareerLoaderSuvTireSource.profile(id)
		Kind.FARM:return CareerFarmTireSource.profile(id)
		Kind.GIANT:return CareerGiantTireSource.profile(id)
	return []
static func tread_path(kind:int)->String:
	match kind:
		Kind.BIKE:return CareerBikeTireSource.TREAD_PATH
		Kind.INDUSTRIAL:return CareerIndustrialTireSource.TREAD_PATH
		Kind.LOADER_SUV:return CareerLoaderSuvTireSource.TREAD_PATH
		Kind.FARM:return CareerFarmTireSource.TREAD_PATH
		Kind.GIANT:return CareerGiantTireSource.TREAD_PATH
	return ""
static func tread_row(kind:int,id:String)->int:
	match kind:
		Kind.BIKE:return CareerBikeTireSource.tread_row(id)
		Kind.INDUSTRIAL:return CareerIndustrialTireSource.tread_row(id)
		Kind.LOADER_SUV:return CareerLoaderSuvTireSource.tread_row(id)
		Kind.FARM:return CareerFarmTireSource.tread_row(id)
		Kind.GIANT:return CareerGiantTireSource.tread_row(id)
	return -1
static func atlas_height(kind:int)->float:return 768. if kind==Kind.GIANT else 512.
static func tread_crown(kind:int,row:int,height:float)->float:
	match kind:
		Kind.BIKE:return CareerBikeTireSource.tread_crown(row,height)
		Kind.INDUSTRIAL:return CareerIndustrialTireSource.tread_crown(row,height)
		Kind.LOADER_SUV:return CareerLoaderSuvTireSource.tread_crown(row,height)
		Kind.FARM:return CareerFarmTireSource.tread_crown(row,height)
		Kind.GIANT:return CareerGiantTireSource.tread_crown(row,height)
	return smoothstep(.58,.93,height)
static func sidewall_raise(kind:int,row:int,height:float,theta:float,width:float)->float:
	match kind:
		Kind.BIKE:return CareerBikeTireSource.sidewall_raise(row,height,theta,width)
		Kind.INDUSTRIAL:return CareerIndustrialTireSource.sidewall_raise(row,height,theta,width)
		Kind.LOADER_SUV:return CareerLoaderSuvTireSource.sidewall_raise(row,height,theta,width)
		Kind.FARM:return CareerFarmTireSource.sidewall_raise(row,height,theta,width)
		Kind.GIANT:return CareerGiantTireSource.sidewall_raise(row,height,theta,width)
	return 0.
static func photo_path(kind:int,id:String)->String:
	match kind:
		Kind.BIKE:return CareerBikeTireSource.ROOT+id+"-residual.png"
		Kind.INDUSTRIAL:return CareerIndustrialTireSource.ROOT+id+"-residual.png"
		Kind.LOADER_SUV:return CareerLoaderSuvTireSource.ROOT+id+"-residual.png"
		Kind.GIANT:return CareerGiantTireSource.ROOT+id+"-residual.png"
	return ""
static func source_settings(kind:int,id:String)->Vector3:
	match kind:
		Kind.BIKE:return CareerBikeTireSource.source_settings(id)
		Kind.INDUSTRIAL:return CareerIndustrialTireSource.source_settings(id)
		Kind.LOADER_SUV:return CareerLoaderSuvTireSource.source_settings(id)
		Kind.GIANT:return CareerGiantTireSource.source_settings(id)
	return Vector3.ZERO
static func mold_gains(kind:int)->Vector3:
	# Preserve each reviewed branch's original shader numbers.
	match kind:
		Kind.BIKE:return Vector3(.19,1.04,.28)
		Kind.INDUSTRIAL:return Vector3(.24,1.10,.30)
		Kind.LOADER_SUV:return Vector3(.23,1.08,.30)
		Kind.GIANT:return Vector3(.28,1.18,.32)
	return Vector3.ZERO

