class_name RegionalTerrainScale
extends RefCounted
## Designed kilometre-scale landscapes, not claimed real survey data.
## 1 Godot unit = 1 m. Three broad catchments remain fully traversable
## across their divides. No route rails, steering or invisible walls.
const TILE:=160
var stage:=1
var radial_launch:=false
var coarse_spacing_m:=16
var fine_spacing_m:=2
var dense_geometry:=false
var micro_noise:=FastNoiseLite.new()
var minimum:=Vector2(-160,-1120)
var maximum:=Vector2(2720,1120)
var finish_x:=1840.0
var drop:=430.0
var valley_y:=35.0
var branch_span:=540.0
var coarse_noise:=FastNoiseLite.new()
var fine_noise:=FastNoiseLite.new()
func configure(index:int)->void:
	stage=index
	if stage==2:
		minimum=Vector2(-160,-1440);maximum=Vector2(4000,1440)
		finish_x=2720.0;drop=850.0;valley_y=42.0;branch_span=780.0
	coarse_noise.seed=8831+stage*185
	coarse_noise.frequency=.004 if stage==1 else .006
	coarse_noise.fractal_octaves=3
	fine_noise.seed=23711+stage*90
	fine_noise.frequency=.062 if stage==1 else .075
	fine_noise.fractal_octaves=2
func enable_dense_geometry()->void:
	# Explicit preview, not a renderer-specific change of physics.
	dense_geometry=true
	fine_spacing_m=1
	micro_noise.seed=99417+stage*79
	micro_noise.frequency=.29
	micro_noise.fractal_octaves=2
func authored_micro_relief(x:float,z:float,amplitude:float)->float:
	if not dense_geometry:return 0.0
	# Authored local weathered rock/soil relief. No claim to add surveyed
	# detail. Noise vanishes at the launch crown and grows gradually.
	return micro_noise.get_noise_2d(x,z)*amplitude*smoothstep(25.0,120.0,Vector2(x+12.0,z).length())
func progress_distance(p:Vector3)->float:
	return maxf(0.0,p.x+12.0)
func dimensions()->Vector2:
	return maximum-minimum
func catchment(x:float,branch:int)->float:
	var f:=clampf((x+12.0)/(finish_x+12.0),0.0,1.3)
	var fan:=smoothstep(.035,.76,f)
	if branch==0:return -branch_span*fan+42.0*sin(f*PI*2.7)*fan
	if branch==1:return 44.0*sin(f*PI*2.0)*fan
	return branch_span*fan+55.0*sin(f*PI*2.1+1.4)*fan
func height(x:float,z:float)->float:
	var f:float=(x+12.0)/(finish_x+12.0)
	var t:=clampf(f,-.1,1.35)
	var main:=valley_y+drop*(1.0-.82*t-.18*smoothstep(.03,.91,t))
	var basin:=valley_y+pow((x-finish_x)/maxf(1.0,maximum.x-finish_x),2.0)*(52.0 if stage==1 else 89.0)
	if x<finish_x:basin=valley_y+(finish_x-x)*(.12 if stage==1 else .16)
	var base:=lerpf(main,basin,smoothstep(.84,1.04,f))
	var fan:=smoothstep(.01,.17,f)
	var side_ratio:=absf(z)/maximum.y
	var broad:=coarse_noise.get_noise_2d(x,z)
	var finest:=fine_noise.get_noise_2d(x,z)
	var channels:=0.0
	var ridge:=0.0
	var width:=110.0 if stage==1 else 145.0
	for i in 3:
		var offset:=z-catchment(x,i)
		channels+=exp(-pow(offset/width,2.0))
		if i<2:
			var midpoint:=(catchment(x,i)+catchment(x,i+1))*.5
			ridge+=exp(-pow((z-midpoint)/(width*.80),2.0))
	var flank:float=(pow(side_ratio,1.6)*(46.0 if stage==1 else 115.0)+ridge*(16.0 if stage==1 else 47.0)-channels*(9.0 if stage==1 else 25.0))*fan
	var core:=smoothstep(.45,1.0,channels)
	var geology:=broad*(14.0 if stage==1 else 41.0)*fan*lerpf(1.0,.62,core)
	# Keep the summit saddle open and continuously sloping for realistic
	# light tire release. Local bumps/erosion grow farther down the mountain.
	var fine:=finest*(.36 if stage==1 else .82)*(.32+.68*fan)*lerpf(1.0,.38,core)
	if stage==2:
		# Oblique resistant limestone benches, rounded over tens of metres.
		# Individual branches cross these at different heights and angles.
		var bench:=sin(x*.023+z*.007)*sin(x*.007-z*.004)
		geology+=maxf(0.0,bench-.23)*15.0*fan
		# Taller angular limestone divides are confined to the actual high flanks.
		geology+=ridge*ridge*(30.0+62.0*maxf(0.0,broad))*fan*(1.0-core)
	return base+flank+geology+fine+authored_micro_relief(x,z,.065 if stage==1 else .13)
func normal_at(x:float,z:float)->Vector3:
	var h:=.25
	return Vector3(height(x-h,z)-height(x+h,z),h*2.0,height(x,z-h)-height(x,z+h)).normalized()
func collision_height(x:float,z:float)->float:
	# Fine grid and identical diagonal to the actual mesh.
	var spacing:=float(fine_spacing_m)
	var gx:=floorf(x/spacing)*spacing
	var gz:=floorf(z/spacing)*spacing
	var u:=(x-gx)/spacing
	var v:=(z-gz)/spacing
	var a:=height(gx,gz)
	var b:=height(gx+spacing,gz)
	var c:=height(gx,gz+spacing)
	if u+v<=1.0:return a+(b-a)*u+(c-a)*v
	var d:=height(gx+spacing,gz+spacing)
	return d+(c-d)*(1.0-u)+(b-d)*(1.0-v)
# Visual grass only: same original collision_height fine-grid diagonal,
# exact dynamic profile.height() corner values, no approximation. Caller
# supplies a fresh immutable-source cache for one visual cell generation.
# The authoritative collision_height() and all physical calls stay unchanged.
func visual_collision_height_cached(x:float,z:float,cache:Dictionary)->float:
	var spacing:=float(fine_spacing_m)
	var ix:=floori(x/spacing);var iz:=floori(z/spacing)
	var gx:=floorf(x/spacing)*spacing
	var gz:=floorf(z/spacing)*spacing
	var u:=(x-gx)/spacing
	var v:=(z-gz)/spacing
	var a:=_visual_corner_height(cache,Vector2i(ix,iz),gx,gz)
	var b:=_visual_corner_height(cache,Vector2i(ix+1,iz),gx+spacing,gz)
	var c:=_visual_corner_height(cache,Vector2i(ix,iz+1),gx,gz+spacing)
	if u+v<=1.0:return a+(b-a)*u+(c-a)*v
	var d:=_visual_corner_height(cache,Vector2i(ix+1,iz+1),gx+spacing,gz+spacing)
	return d+(c-d)*(1.0-u)+(b-d)*(1.0-v)
func _visual_corner_height(cache:Dictionary,key:Vector2i,x:float,z:float)->float:
	if cache.has(key):return float(cache[key])
	var h:=height(x,z);cache[key]=h;return h

func outside(p:Vector3)->bool:
	return p.x<minimum.x or p.x>maximum.x or p.z<minimum.y or p.z>maximum.y or p.y< -35.0
func destination(p:Vector3)->int:
	if p.x<finish_x-100.0 or p.x>finish_x+350.0 or p.y>height(p.x,p.z)+3.0:return -1
	for branch in 3:
		if absf(p.z-catchment(p.x,branch))<(165.0 if stage==1 else 210.0):return branch
	return -1
func destination_positions()->Array[Vector3]:
	var results:Array[Vector3]=[]
	for branch in 3:
		var z:=catchment(finish_x,branch)
		results.append(Vector3(finish_x,height(finish_x,z),z))
	return results
