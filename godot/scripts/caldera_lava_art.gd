class_name CalderaLavaArt
extends RefCounted
const FLAG:="--caldera-lava-art"
const REFINED_FLAG:="--caldera-lava-art-refined"
static func active(profile:RegionalTerrainScale)->bool:return profile is CalderaErodedRegion and WorldPreviewProfile.enabled(FLAG)
static func refined(profile:RegionalTerrainScale)->bool:return active(profile) and WorldPreviewProfile.enabled(REFINED_FLAG)
# CPU mirror of the exact integer-hashed shader field for deterministic
# geographic coverage and motion tests. No gameplay or physics consumers.
static func _hash(p:Vector2)->float:
	var h:=(((int(p.x)+65536)*73856093)^((int(p.y)+65536)*19349663))&0xffffffff
	h=((h^(h>>13))*1274126177)&0xffffffff
	return float(h&65535)/65535.
static func _noise(p:Vector2)->float:
	var i:=p.floor();var f:=p-i;f=f*f*(Vector2(3,3)-f*2.)
	return lerpf(lerpf(_hash(i),_hash(i+Vector2.RIGHT),f.x),lerpf(_hash(i+Vector2.DOWN),_hash(i+Vector2.ONE),f.x),f.y)
static func direction(p:Vector2)->Vector2:
	var v:=p-CalderaRadialRegion.CRATER;var r:=maxf(v.length(),.1);var down:=v/r
	for pool in CalderaRadialRegion.RADIAL_POOLS:
		var off:=p-Vector2(pool.x,pool.y)
		if (off/Vector2(pool.z,pool.w)).length()<1.12:
			var q:=off/maxf(2.,off.length());return (Vector2(-q.y,q.x)*.75+Vector2(.31,.18)).normalized()
	var a:=v.angle();var ring:=0.
	for i in 3:
		var ridge:=340.+510.*i+27.*sin(a*3.+i*1.2)+12.*sin(a*7.+i*.4)
		ring=maxf(ring,1.-smoothstep(0.,12.,absf(r-ridge)))
	return (down.lerp(Vector2(-down.y,down.x),ring*.83)+Vector2(.001,.002)).normalized()
static func advected(p:Vector2,t:float)->Vector2:return p-direction(p)*t*(.09+.19*_noise(p/31.+Vector2(8.7,19.1)))
static func _plate(p:Vector2)->Vector2:
	var c:=p.floor();var f:=p-c;var a:=100.;var b:=100.;var id:=0.
	for j in range(-1,2):
		for i in range(-1,2):
			var o:=Vector2(i,j);var k:=c+o
			var q:=o+Vector2.ONE*.13+Vector2(_hash(k),_hash(k+Vector2(97,37)))*.74-f
			var d:=q.length_squared()
			if d<a:b=a;a=d;id=_hash(k+Vector2(43,83))
			elif d<b:b=d
	return Vector2(sqrt(b)-sqrt(a),id)
static func field(p:Vector2,sdf:float,clock:float,footprint:float,is_refined:=false)->Vector4:
	var q:=advected(p,clock);var dir:=direction(p)
	var drift:=Vector2(_noise(q/3.7+Vector2(7.1,18.3)),_noise(q/4.2+Vector2(33.9,8.2)))-Vector2.ONE*.5
	var warp:=q+drift*2.35
	if is_refined:warp+=(Vector2(_noise(q/.78+Vector2(51.3,4.2)),_noise(q/.93+Vector2(9.2,81.4)))-Vector2.ONE*.5)*.37
	var broad:=_noise(warp/8.1+Vector2(71.3,12.5))*.64+_noise(warp/2.5+Vector2(29,33))*.36
	var folded:=_noise(Vector2(q.dot(dir)*.34,q.dot(Vector2(-dir.y,dir.x))*2.2)+drift*1.7)
	var heat:=clampf(broad*.75+folded*.13+_noise(q/.68)*.12,0.,1.)
	var plate:=_plate(warp/1.26);var width:=lerpf(.018,.074,heat)*lerpf(.72,1.17,plate.y)
	var aa:=clampf(footprint/1.26*.65,.006,.42)
	var edge:=(1.-smoothstep(maxf(0.,width-aa),width+aa,plate.x))*minf(1.,width/maxf(aa,.001))
	var rupture:=smoothstep(.35,.68,heat+plate.y*.13)
	if is_refined:
		var sealed:=_noise(warp/.46+Vector2(43.6,17.4))*.74+_noise(warp/1.5+Vector2(14.5,73.1))*.26
		rupture*=lerpf(.12,1.0,smoothstep(.33,.69,sealed+heat*.10))
	var opening:=smoothstep(.72,.86,heat)*smoothstep(.28,.65,folded)
	var core:=maxf(0.,-sdf);var rel:=p-CalderaRadialRegion.CRATER;var r:=rel.length();var a:=rel.angle()
	if sdf<0.:
		for i in 3:
			var ridge:=340.+510.*i+27.*sin(a*3.+i*1.2)+12.*sin(a*7.+i*.4)
			if cos(a*2.+i*1.6)>=.08:core=maxf(core,float(CalderaRadialRegion.FISSURE_WIDTHS[i])-absf(r-ridge))
	var interior:=smoothstep(.12,2.2,core)
	var cell:=(q/.95).floor();var local:=q/.95-cell-Vector2(.37+.26*_hash(cell+Vector2(10,83)),.37+.26*_hash(cell+Vector2(21,46)))
	var age:=fposmod(clock*.21+_hash(cell+Vector2(5,9)),1.)
	var bubble:=sin(age*PI)*(1.-smoothstep(.025,.065+minf(.09,aa*.12),absf(local.length()-lerpf(.045,.17,age))))*smoothstep(.89,.99,_hash(cell+Vector2(25,77)))*smoothstep(.53,.73,heat)*minf(1.,.035/maxf(aa,.001))
	var hot:=clampf((edge*rupture*.90+opening*.88+bubble*.26)*lerpf(.30,1.,interior),0.,1.)
	return Vector4(hot,clampf(.27+.68*heat+.18*opening,0.,1.),clampf(.30+.43*plate.y+.27*folded,0.,1.),bubble)

static func bank_weight(p:Vector2,sdf:float)->float:
	if sdf<0.:return 0.
	return 1.-smoothstep(.025,.76+1.62*_noise(p/2.1+Vector2(61.2,19.4)),sdf)
