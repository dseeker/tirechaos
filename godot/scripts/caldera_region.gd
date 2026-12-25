class_name CalderaRegion
extends RegionalTerrainScale
## Fictional metre-scale volcanic massif. Shared streamed collision, three
## broad traversable catchments (no hidden walls or steering).
const POOLS=[Vector4(480.0,-230.0,33.0,23.0),Vector4(820.0,180.0,43.0,31.0),Vector4(1200.0,-70.0,36.0,24.0),Vector4(1650.0,365.0,48.0,29.0)]
const CROSS_CENTERS=[335.0,910.0,1490.0]
const CROSS_SLOPES=[.19,-.24,.15]
const CROSS_WIDTHS=[2.5,2.1,2.8]
const CROSS_PHASES=[0.0,1.3,2.6]
func configure(_index:int=3)->void:
	stage=3
	minimum=Vector2(-160,-800)
	maximum=Vector2(2560,800)
	finish_x=1920.0
	drop=710.0
	valley_y=48.0
	branch_span=410.0
	coarse_noise.seed=62491
	coarse_noise.frequency=.0046
	coarse_noise.fractal_octaves=3
	fine_noise.seed=77109
	fine_noise.frequency=.053
	fine_noise.fractal_octaves=2

func catchment(x:float,branch:int)->float:
	var f:=clampf((x+12.0)/(finish_x+12.0),0.0,1.3)
	var fan:=smoothstep(.015,.78,f)
	match branch:
		0:return -branch_span*fan+46.0*sin(f*PI*2.7)*fan
		1:return -32.0*sin(f*TAU*1.12)*fan
		_:return branch_span*fan+62.0*sin(f*PI*2.0+1.6)*fan

func height(x:float,z:float)->float:
	var f:float=(x+12.0)/(finish_x+12.0)
	var t:=clampf(f,-.1,1.35)
	var main:=valley_y+drop*(1.0-.78*t-.22*smoothstep(.04,.93,t))
	var basin:=valley_y+pow((x-finish_x)/maxf(1.0,maximum.x-finish_x),2.0)*52.0
	if x<finish_x:basin=valley_y+(finish_x-x)*.14
	var base:=lerpf(main,basin,smoothstep(.82,1.04,f))
	var fan:=smoothstep(.012,.19,f)
	var taper:=1.0-smoothstep(.91,1.10,f)
	var channels:=0.0
	var divides:=0.0
	for i in 3:
		channels+=exp(-pow((z-catchment(x,i))/115.0,2.0))
		if i<2:
			var mid:=(catchment(x,i)+catchment(x,i+1))*.5
			divides+=exp(-pow((z-mid)/88.0,2.0))
	var core:=smoothstep(.42,1.0,channels)
	var broad:=coarse_noise.get_noise_2d(x,z)
	var fine:=fine_noise.get_noise_2d(x,z)
	var flank:float=(pow(absf(z)/maximum.y,1.55)*72.0+divides*(20.0+28.0*maxf(0.0,broad))-channels*13.0)*fan*taper
	var broken_rock:=broad*23.0*fan*lerpf(1.0,.48,core)*taper
	var ridged:=maxf(0.0,sin(x*.020+z*.008)*sin(x*.006-z*.011)-.37)*14.0*fan*taper*(1.0-core*.65)
	var ripples:=fine*.43*(.28+.72*fan)*lerpf(1.0,.40,core)
	# Extinct side crater and basalt buttress are actual terrain.
	var crater_dist:=Vector2(x-620.0,z+415.0).length()
	var crater:=18.0*exp(-pow((crater_dist-72.0)/24.0,2.0))-16.0*exp(-pow(crater_dist/57.0,2.0))
	var mesa:=22.0*exp(-pow((x-1180.0)/130.0,2.0)-pow((z-316.0)/70.0,2.0))
	var molten_cut:=0.0
	var d:=lava_signed_distance(x,z)
	if d<5.0:molten_cut=.22*(1.0-smoothstep(-1.5,5.0,d))
	return base+flank+broken_rock+ridged+ripples+(crater+mesa)*taper-molten_cut

# Signed distance approximation in metres. Mirrored exactly in both ground
# shaders for visible / physical consistency. No new fatal heat threshold.
func lava_signed_distance(x:float,z:float)->float:
	var distance:=1e6
	if x>75.0 and x<1830.0:
		var feeder_z:=140.0+85.0*sin(x*.0035+.65)+35.0*sin(x*.012)
		distance=minf(distance,absf(z-feeder_z)-3.4)
	for i in 3:
		var center:float=CROSS_CENTERS[i]+CROSS_SLOPES[i]*z+18.0*sin(z*.014+CROSS_PHASES[i])
		var edge:float=absf(x-center)-CROSS_WIDTHS[i]
		var lateral:float=absf(z-[35.0,-85.0,95.0][i])-[330.0,390.0,355.0][i]
		distance=minf(distance,maxf(edge,lateral))
	for pool in POOLS:
		var rel:=(Vector2(x,z)-Vector2(pool.x,pool.y))/Vector2(pool.z,pool.w)
		distance=minf(distance,(rel.length()-1.0)*minf(pool.z,pool.w))
	return distance

func is_lava(x:float,z:float)->bool:return lava_signed_distance(x,z)<0.0

func nearest_lava(p:Vector3,radius:float=24.0)->Vector3:
	var best:=Vector3.INF
	var best_d:=radius+.001
	for ix in range(-6,7):
		for iz in range(-6,7):
			var x:=p.x+ix*4.0
			var z:=p.z+iz*4.0
			var d:=Vector2(x-p.x,z-p.z).length()
			if d<best_d and is_lava(x,z):
				best_d=d
				best=Vector3(x,height(x,z),z)
	return best

func outside(p:Vector3)->bool:
	return p.x<minimum.x or p.x>maximum.x or p.z<minimum.y or p.z>maximum.y or p.y<height(p.x,p.z)-10.0

func destination(p:Vector3)->int:
	if p.x<finish_x-100.0 or p.x>finish_x+350.0 or p.y>height(p.x,p.z)+3.0:return -1
	for branch in 3:
		if absf(p.z-catchment(p.x,branch))<180.0:return branch
	return -1
