class_name DolomiteRadialTerrain
extends RegionalTerrainScale
## Authored eight-catchment limestone massif, metres, no directional rails.
const ORIGIN:=Vector2(-12.0,0.0)
const SECTORS:=8
func configure(_index:int=2)->void:
	super.configure(2)
	radial_launch=true
	coarse_spacing_m=32
	minimum=Vector2(-2560,-2560)
	maximum=Vector2(2560,2560)
	finish_x=1980.0
	drop=790.0
	valley_y=42.0
	coarse_noise.frequency=.0035
	fine_noise.frequency=.047
func radius_at(a:float)->float:
	return 1980.0+180.0*sin(a)+125.0*cos(2.0*a)+75.0*sin(3.0*a)
func radial_site(a:float,r:float)->Vector2:
	return ORIGIN+Vector2(sin(a),-cos(a))*r
func progress_distance(p:Vector3)->float:
	return Vector2(p.x,p.z).distance_to(ORIGIN)
func height(x:float,z:float)->float:
	var offset:=Vector2(x,z)-ORIGIN
	var r:=offset.length()
	var a:=atan2(offset.x,-offset.y)
	var f:=r/radius_at(a)
	# Symmetric smooth crown, then genuine radial gravity descent.
	var crown_r:=sqrt(r*r+18.0*18.0)-18.0
	var t:=clampf(crown_r/radius_at(a),0.0,1.45)
	var main:=valley_y+drop*(1.0-.82*t-.18*smoothstep(.03,.91,t))
	var basin:=valley_y+pow((f-1.0),2.0)*280.0+maxf(0.0,1.0-f)*125.0
	var base:=lerpf(main,basin,smoothstep(.84,1.025,f))
	var fade:=smoothstep(.025,.20,f)
	var meander:=.15*sin(f*PI*2.0+.7*sin(a*3.0))*smoothstep(.08,.38,f)
	var valley:=.5+.5*cos((a-meander)*SECTORS)
	var ridge:=pow(1.0-valley,2.1)
	var broad:=coarse_noise.get_noise_2d(x,z)
	var fine:=fine_noise.get_noise_2d(x,z)
	var relief:float=fade*(ridge*(45.0+70.0*maxf(0.0,broad))*(1.0-.65*smoothstep(.78,1.1,f))-valley*18.0+broad*22.0+fine*.38)
	var bench:=maxf(0.0,sin(x*.018+z*.007)*sin(x*.005-z*.011)-.35)*12.0
	return base+relief+bench*fade*(1.0-valley*.7)+authored_micro_relief(x,z,.14)
func destination(p:Vector3)->int:
	var offset:=Vector2(p.x,p.z)-ORIGIN
	var a:=atan2(offset.x,-offset.y)
	var f:=offset.length()/radius_at(a)
	if f<.89 or f>1.17 or p.y>height(p.x,p.z)+3.0 or height(p.x,p.z)>145.0:return -1
	return posmod(roundi(a/TAU*SECTORS),SECTORS)
func destination_positions()->Array[Vector3]:
	var out:Array[Vector3]=[]
	for i in SECTORS:
		var a:=TAU*float(i)/SECTORS
		var q:=radial_site(a,radius_at(a))
		out.append(Vector3(q.x,height(q.x,q.y),q.y))
	return out
