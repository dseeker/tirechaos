class_name CalderaLithofacies
extends RefCounted
const FLAG:="--caldera-lithofacies"
static func active(profile:RegionalTerrainScale)->bool:return profile is CalderaErodedRegion and FLAG in OS.get_cmdline_user_args()
# CPU mirror for distributed audit and authoring, no physical terrain reads or edits.
static func _hash(p:Vector2)->float:
	var h:=(((int(p.x)+4096)*73856093)^((int(p.y)+4096)*19349663))&0xffffffff
	h=(h^(h>>13))*1274126177&0xffffffff
	return float(h&65535)/65535.0
static func _noise(p:Vector2)->float:
	var i:=p.floor();var f:=p-i;f=f*f*(Vector2(3,3)-f*2.)
	return lerpf(lerpf(_hash(i),_hash(i+Vector2.RIGHT),f.x),lerpf(_hash(i+Vector2.DOWN),_hash(i+Vector2.ONE),f.x),f.y)
static func weights(position:Vector3,normal:Vector3,hazard:float)->Vector4:
	var p:=Vector2(position.x,position.z)
	var drift:=Vector2(_noise(p/283.0+Vector2(12,38)),_noise(p/317.0+Vector2(31,9)))-Vector2.ONE*.5
	var warp:=p+drift*245.
	var broad:=_noise(warp/360.)*.62+_noise(warp/117.+Vector2(7.7,11.3))*.38
	var weather:=_noise(warp/249.+Vector2(27.5,4.7))*.68+_noise(p/67.+Vector2(90.4,8))*.32
	var high:=smoothstep(90.,720.,position.y)
	var fresh:=1.-smoothstep(8.,52.,hazard)
	var exposed:=clampf(smoothstep(.087,.38,1.-absf(normal.normalized().y)+(broad-.5)*.11)*.86+fresh*.82,0.,1.)
	var scoria:=smoothstep(.38,.67,broad+.12*high)*(1.-exposed)*(.88-.28*fresh)
	var ash:=smoothstep(.41,.70,weather+.10*(1.-high))*(1.-exposed-scoria)*(1.-fresh)*.91
	return Vector4(maxf(0.,1.-exposed-scoria-ash),exposed,scoria,ash)
