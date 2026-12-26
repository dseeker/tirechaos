class_name CalderaRadialRegion
extends CalderaRegion
## Fictional summit-rim volcanic massif. Actual 1m units, all compass
## bearings, eight broad outward catchments with traversable divides.
const CRATER:=Vector2(50.0,0.0)
const START_RIM:=Vector2(-12.0,0.0)
const CRATER_RADIUS:=62.0
const VALLEYS:=8
const RADIAL_POOLS=[Vector4(50.0,0.0,24.0,22.0),Vector4(-680.0,350.0,33.0,43.0),Vector4(500.0,-700.0,42.0,29.0),Vector4(920.0,520.0,45.0,33.0),Vector4(-1190.0,-620.0,38.0,27.0)]
const FEEDERS=[.68,2.25,-1.62]
const FEEDER_WIDTHS=[3.0,3.8,2.7]
const FISSURE_R=[340.0,850.0,1370.0]
const FISSURE_WIDTHS=[2.6,2.4,3.1]
var rugged_geology:=false
var meso_noise:=FastNoiseLite.new()
var fracture_noise:=FastNoiseLite.new()
var flow_noise:=FastNoiseLite.new()
func configure(_index:int=3)->void:
	stage=3
	radial_launch=true
	coarse_spacing_m=32
	minimum=Vector2(-2240,-2240)
	maximum=Vector2(2240,2240)
	finish_x=1860.0
	drop=775.0
	valley_y=48.0
	branch_span=410.0
	coarse_noise.seed=62491
	coarse_noise.frequency=.0046
	coarse_noise.fractal_octaves=3
	fine_noise.seed=77109
	fine_noise.frequency=.053
	fine_noise.fractal_octaves=2
	if "--caldera-dense" in OS.get_cmdline_user_args():enable_dense_geometry()
	meso_noise.seed=815322
	meso_noise.frequency=.024
	meso_noise.fractal_octaves=2
	fracture_noise.seed=68211
	fracture_noise.frequency=.115
	fracture_noise.fractal_octaves=2
	flow_noise.seed=416876
	flow_noise.frequency=.009
	flow_noise.fractal_octaves=2
	if "--caldera-rugged" in OS.get_cmdline_user_args():enable_rugged_geology()

func enable_rugged_geology()->void:
	rugged_geology=true
	# All new relief is actual 1m terrain and exact Jolt height posts.
	if not dense_geometry:enable_dense_geometry()

# Asymmetric eroded volcanic landforms, not a normal-map-only treatment.
# Widths/height offsets are world metres and unrelated to any test route.
func _rugged_outer(x:float,z:float,radius:float,a:float,r:float,core:float,taper:float,hazard_distance:float)->float:
	if not rugged_geology:return 0.0
	var launch_clear:=smoothstep(42.0,150.0,Vector2(x,z).distance_to(START_RIM))
	var lava_clear:=smoothstep(12.0,34.0,hazard_distance)
	# Keep the already-authored broad valley cores navigable without
	# steering, walls, or a reconstructed trajectory. Tall scarps emerge
	# naturally on their shoulders and divides, open to any bearing.
	var core_safety:=1.0-smoothstep(.22,.85,core)
	var shape_mask:=launch_clear*lava_clear*smoothstep(12.0,95.0,r)*taper*core_safety
	if shape_mask<.0001:return 0.0
	var flank:=pow(1.0-core,1.35)
	var flow:=flow_noise.get_noise_2d(x,z)
	var meso:=meso_noise.get_noise_2d(x+flow*37.0,z-flow*29.0)
	var fractured:=fracture_noise.get_noise_2d(x+flow*6.0,z-flow*9.0)
	# Deep radial erosion gullies with warped, unequal branches. Physical
	# width increases gently toward the low basin, not a repeated channel.
	var phase:=a*6.5+.009*r+flow*2.7+.39*sin(a*3.0+.004*r)
	var gully_width:=lerpf(6.0,18.0,clampf(r/1400.0,0.0,1.0))
	var gully_dist:=absf(sin(phase))*maxf(radius/6.5,4.0)
	var gully:float=-exp(-pow(gully_dist/gully_width,2.0))*(3.0+12.0*flank)*(1.0+.45*meso)
	# Oblique resistant volcanic ribs, chunky asymmetrical buttresses.
	var ribs:=pow(maxf(0.0,1.0-absf(meso)*1.8),4.0)
	var buttress:=pow(maxf(0.0,fractured-.11),1.35)
	var rock_ribs:=ribs*(1.15+11.5*flank)*(maxf(0.0,flow+.5))
	# Cooling-flow terraces: short steep noses, broad sloping tops,
	# irregular breaks across their span. Stronger on actual flanks.
	var terrace_phase:=fposmod(radius*.028+flow*.78+.11*sin(a*4.0),1.0)
	var terrace:=smoothstep(.17,.28,terrace_phase)*(1.0-smoothstep(.72,.93,terrace_phase))
	var ledge:=terrace*(.85+5.0*flank)*(0.55+.45*clampf((meso+.5),0.0,1.0))
	# Embedded blocky scree is actual terrain, 3-10m-scale forms.
	var scree:=buttress*(1.8+9.0*flank)
	var broken_face:=meso*(1.2+5.5*flank)
	return (gully+rock_ribs+ledge+scree+broken_face)*shape_mask
func _rugged_inside(x:float,z:float,radius:float,a:float,rim_radius:float,hazard_distance:float)->float:
	if not rugged_geology:return 0.0
	var launch_clear:=smoothstep(26.0,74.0,Vector2(x,z).distance_to(START_RIM))
	var lava_clear:=smoothstep(12.0,23.0,hazard_distance)
	var wall:=smoothstep(.38,.57,radius/rim_radius)*(1.0-smoothstep(.91,1.0,radius/rim_radius))
	var mask:=launch_clear*lava_clear*wall
	if mask<.0001:return 0.0
	var flow:=flow_noise.get_noise_2d(x,z)
	var n:=meso_noise.get_noise_2d(x+flow*8.0,z-flow*7.0)
	var cracks:=fracture_noise.get_noise_2d(x,z)
	# Scalloped crater wall, eroded narrow vertical gullies and shelves,
	# preserving the real rim lip, pool and all breached escape sectors.
	var gully_dist:=absf(sin(a*7.0+1.6*n+.3*sin(a*3.0)))*radius/7.0
	var gullies:float=-5.0*exp(-pow(gully_dist/3.2,2.0))
	var ribs:=pow(maxf(0.0,1.0-absf(n)*1.65),3.0)*5.5
	var stage_ledge:=fposmod(radius*.16+.32*n,1.0)
	var ledge:=3.4*smoothstep(.12,.30,stage_ledge)*(1.0-smoothstep(.69,.96,stage_ledge))
	return (gullies+ribs+ledge+cracks*2.6+n*3.8)*mask

func _angle_diff(a:float,b:float)->float:
	return atan2(sin(a-b),cos(a-b))

func _route_angle(radius:float,index:int)->float:
	var f:=clampf(radius/1900.0,0.0,1.3)
	return -PI*.5+TAU*index/VALLEYS+.09*sin(f*PI*2.7+float(index)*.62)*smoothstep(.02,.31,f)

func route_point(distance:float,branch:int,offset:float=0.0)->Vector2:
	var angle:=_route_angle(distance,branch)
	var axis:=Vector2(cos(angle),sin(angle))
	return CRATER+axis*distance+axis.orthogonal()*offset

func progress_distance(p:Vector3)->float:
	return Vector2(p.x-START_RIM.x,p.z-START_RIM.y).length()

func height(x:float,z:float)->float:
	var rel:=Vector2(x,z)-CRATER
	var radius:=rel.length()
	var a:=atan2(rel.y,rel.x)
	# At launch the western rim is exactly the real high saddle. Its
	# tangent paths descend on the outer flank; inward launch goes down
	# the actual crater bowl, with three lower breaches to escape.
	var rim_radius:=CRATER_RADIUS+4.4*sin(a*3.0)+2.5*sin(a*7.0)
	var breach:=28.0*exp(-pow(_angle_diff(a,.15)/.23,2.0))+20.0*exp(-pow(_angle_diff(a,1.67)/.21,2.0))+23.0*exp(-pow(_angle_diff(a,-1.42)/.24,2.0))
	var rim_y:=valley_y+drop-breach
	var r:=radius-rim_radius
	if r<0.0:
		# Interior floor slopes and actual lava pool, not a hollow void.
		var floor_y:=valley_y+drop-72.0+rel.x*.14-rel.y*.05
		var bowl:=lerpf(floor_y,rim_y,smoothstep(maxf(2.0,rim_radius*.20),rim_radius,radius))
		if rugged_geology:bowl+=_rugged_inside(x,z,radius,a,rim_radius,lava_signed_distance(x,z))
		return bowl
	var f:=clampf(r/finish_x,0.0,1.35)
	var main:=valley_y+drop*(1.0-.76*f-.24*smoothstep(.03,.93,f))-breach*(1.0-smoothstep(0.0,140.0,r))
	var basin:=valley_y+pow((r-finish_x)/420.0,2.0)*42.0
	if r<finish_x:basin=valley_y+(finish_x-r)*.15
	var base:=lerpf(main,basin,smoothstep(.80,1.03,f))
	var fan:=smoothstep(24.0,210.0,r)
	var taper:=1.0-smoothstep(.91,1.11,f)
	var channels:=0.0
	var divides:=0.0
	for i in VALLEYS:
		var da:=_angle_diff(a,_route_angle(radius,i))
		var dd:=_angle_diff(a,_route_angle(radius,i)+PI/VALLEYS)
		if absf(da)<PI*.5:channels+=exp(-pow(da*radius/118.0,2.0))
		if absf(dd)<PI*.5:divides+=exp(-pow(dd*radius/91.0,2.0))
	var core:=smoothstep(.35,1.0,channels)
	var broad:=coarse_noise.get_noise_2d(x,z)
	var fine:=fine_noise.get_noise_2d(x,z)
	var ridges:float=(divides*(24.0+42.0*maxf(0.0,broad))-channels*14.0)*fan*taper
	var geology:=broad*27.0*fan*lerpf(1.0,.42,core)*taper
	var basalt:=maxf(0.0,sin(x*.019+z*.007)*sin(x*.005-z*.013)-.42)*15.0*(1.0-core*.56)*fan*taper
	var ripples:=fine*.42*(.28+.72*fan)*lerpf(1.0,.40,core)
	var old_cone:=Vector2(x+620.0,z-440.0).length()
	var old_crater:=23.0*exp(-pow((old_cone-70.0)/26.0,2.0))-16.0*exp(-pow(old_cone/54.0,2.0))
	var hazard_distance:=lava_signed_distance(x,z)
	var cut:=.22*(1.0-smoothstep(-1.5,5.0,hazard_distance))
	# Restrained weathered volcanic rock relief is true terrain geometry;
	# preserve the crater rim, channel cores and safe crossing geometry.
	var relief_amplitude:=lerpf(.23,.095,core)*fan*taper
	if dense_geometry:
		relief_amplitude*=smoothstep(3.0,12.0,hazard_distance)
	var terrain_height:=base+ridges+geology+basalt+ripples+old_crater*taper-cut+authored_micro_relief(x,z,relief_amplitude)+_rugged_outer(x,z,radius,a,r,core,taper,hazard_distance)
	# The old quadratic basin rises indefinitely when the visual-only far
	# ring queries beyond the playable square: a giant smooth bowl wall.
	# Continue the authored geology into varied lower distant ridges,
	# blending continuously from the unchanged actual physical boundary.
	var outside_m:=maxf(maxf(minimum.x-x,x-maximum.x),maxf(minimum.y-z,z-maximum.y))
	if rugged_geology and outside_m>0.0:
		var outer_broad:=flow_noise.get_noise_2d(x*.6,z*.6)
		var skyline:=valley_y+105.0+94.0*outer_broad+48.0*pow(maxf(0.0,broad+.25),1.4)+12.0*fine
		terrain_height=lerpf(terrain_height,skyline,smoothstep(0.0,720.0,outside_m))
	return terrain_height

# Visible / physical hazard parity: exact independent signed-distance
# formulas mirrored in the two mountain shader profiles.
func lava_signed_distance(x:float,z:float)->float:
	var rel:=Vector2(x,z)-CRATER
	var r:=rel.length()
	var a:=atan2(rel.y,rel.x)
	var d:=1e6
	for i in 3:
		if r>65.0 and r<1590.0:
			var angle:float=FEEDERS[i]+.13*sin(r*.006+float(i)*1.7)
			var delta:=_angle_diff(a,angle)
			if absf(delta)<PI*.5:d=minf(d,absf(delta)*r-FEEDER_WIDTHS[i])
		var ridge:float=FISSURE_R[i]+27.0*sin(a*3.0+float(i)*1.2)+12.0*sin(a*7.0+float(i)*.4)
		var arc:=maxf(0.0,.08-cos(a*2.0+float(i)*1.6))*r
		d=minf(d,maxf(absf(r-ridge)-FISSURE_WIDTHS[i],arc-.04))
	for pool in RADIAL_POOLS:
		var q:=(Vector2(x,z)-Vector2(pool.x,pool.y))/Vector2(pool.z,pool.w)
		d=minf(d,(q.length()-1.0)*minf(pool.z,pool.w))
	return d

func destination(p:Vector3)->int:
	if progress_distance(p)<finish_x-100.0 or progress_distance(p)>finish_x+390.0 or p.y>height(p.x,p.z)+3.0:return -1
	var rel:=Vector2(p.x,p.z)-CRATER
	var r:=rel.length()
	var a:=atan2(rel.y,rel.x)
	var best:=-1
	var best_d:=INF
	for i in VALLEYS:
		var d:=absf(_angle_diff(a,_route_angle(r,i)))*r
		if d<best_d:
			best_d=d;best=i
	return best if best_d<260.0 else -1

func destination_positions()->Array[Vector3]:
	var result:Array[Vector3]=[]
	for i in VALLEYS:
		var p:=route_point(finish_x+CRATER_RADIUS,i)
		result.append(Vector3(p.x,height(p.x,p.y),p.y))
	return result
