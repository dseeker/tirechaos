class_name IrishRegionalTerrain
extends RegionalTerrainScale
## Gentle kilometre-scale Wicklow-inspired first hillside. Source field is
## an adapted existing Copernicus GLO-30 reference, not a 1:1 real location.
## 1 m world units; open fan and naturally varied rolling grass shoulders.
const WICKLOW=preload("res://assets/elevation/wicklow_reference.tres")
const STARTER_REVIEW=preload("res://scripts/irish_starter_terrain_review.gd")
var starter_relief_active:=false
func configure(_index:int=0)->void:
	stage=0
	starter_relief_active=STARTER_REVIEW.allowed()
	minimum=Vector2(-160,-480)
	maximum=Vector2(1280,480)
	finish_x=900.0
	drop=135.0
	valley_y=9.0
	branch_span=185.0
	coarse_noise.seed=13628
	coarse_noise.frequency=.007
	coarse_noise.fractal_octaves=3
	fine_noise.seed=19328
	fine_noise.frequency=.085
	fine_noise.fractal_octaves=2
func catchment(x:float,branch:int)->float:
	var t:=clampf((x+12.0)/(finish_x+12.0),0.0,1.3)
	var fan:=smoothstep(.055,.81,t)
	if branch==0:return -branch_span*fan+17.0*sin(t*PI*2.7)*fan
	if branch==1:return 22.0*sin(t*PI*2.3)*fan
	return branch_span*fan+24.0*sin(t*PI*1.9+1.4)*fan
func height(x:float,z:float)->float:
	var f:float=(x+12.0)/(finish_x+12.0)
	var t:=clampf(f,-.20,1.4)
	var main:=valley_y+drop*(1.0-.82*t-.18*smoothstep(.03,.94,t))
	var basin:=valley_y+pow((x-finish_x)/(maximum.x-finish_x),2.0)*23.0
	if x<finish_x:basin=valley_y+(finish_x-x)*.095
	var base:=lerpf(main,basin,smoothstep(.85,1.05,f))
	var fan:=smoothstep(.015,.22,f)
	var side_ratio:=absf(z)/maximum.y
	var broad:=coarse_noise.get_noise_2d(x,z)
	var channels:=0.0
	var ridge:=0.0
	for i in 3:
		channels+=exp(-pow((z-catchment(x,i))/53.0,2.0))
		if i<2:ridge+=exp(-pow((z-(catchment(x,i)+catchment(x,i+1))*.5)/47.0,2.0))
	var core:=smoothstep(.36,1.0,channels)
	# Existing real relief informs rolling lateral landforms but is scaled
	# to the gentle game hill rather than importing a steep survey ridge.
	var sx:=clampf(x*.86-180.0,-930.0,950.0)
	var source_delta:float=WICKLOW.sample(sx,z*.94)-WICKLOW.sample(sx,0.0)
	var source_relief:=12.0*tanh(source_delta*.034/12.0)
	var flank:float=(13.0*pow(side_ratio,1.5)+ridge*4.6-channels*2.1+source_relief*lerpf(1.0,.38,core)+broad*3.1)*fan
	# Much smaller near-field irregularities relative to the 360g
	# child's bicycle; no fake rail or speed boost down the easy lines.
	var fine:=fine_noise.get_noise_2d(x,z)*.105*lerpf(1.0,.24,core)*(.42+.58*fan)
	var original:float=base+flank+fine+authored_micro_relief(x,z,.024)
	if not starter_relief_active:return original
	var extra:=STARTER_REVIEW.relief(x,z)
	return original if extra==0.0 else original+extra
func destination(p:Vector3)->int:
	if p.x<finish_x-55.0 or p.x>finish_x+190.0 or p.y>height(p.x,p.z)+3.0:return -1
	for branch in 3:
		if absf(p.z-catchment(p.x,branch))<75.0:return branch
	return -1
