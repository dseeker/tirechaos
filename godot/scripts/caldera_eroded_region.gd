class_name CalderaErodedRegion
extends CalderaRadialRegion
## Opt-in weathered fictional massif. Retain the authoritative rim, major
## relief, outlets and hazard SDF; replace pathological metre-scale cliffs
## from radius-amplified noise with distance-space volcanic erosion.
## Not real DEM or a real-world geotechnical prediction.
var formation:=FastNoiseLite.new()
var talus:=FastNoiseLite.new()
var strata:=FastNoiseLite.new()
func configure(index:int=3)->void:
	super.configure(index)
	enable_rugged_geology()
	formation.seed=76521;formation.frequency=.0078;formation.fractal_octaves=2
	talus.seed=519732;talus.frequency=.048;talus.fractal_octaves=2
	strata.seed=481827;strata.frequency=.0038;strata.fractal_octaves=2

func _rugged_outer(x:float,z:float,radius:float,a:float,r:float,core:float,taper:float,hazard_distance:float)->float:
	if not rugged_geology:return 0.0
	var launch_clear:=smoothstep(42.0,150.0,Vector2(x,z).distance_to(START_RIM))
	var lava_clear:=smoothstep(12.0,47.0,hazard_distance)
	var core_safety:=1.0-smoothstep(.22,.85,core)
	var mask:=launch_clear*lava_clear*smoothstep(12.0,95.0,r)*taper*core_safety
	if mask<.0001:return 0.0
	var flank:=pow(1.0-core,1.35)
	var drift:=strata.get_noise_2d(x,z)
	var broad:=formation.get_noise_2d(x+drift*13.0,z-drift*17.0)
	var small:=talus.get_noise_2d(x,z)
	# One continuous, broad dendritic incision rhythm, with meander in
	# metres rather than multiplying short-scale noise by radial distance.
	# At 1.5km the old angular warp could translate a gully by tens of metres
	# per one physical post. This form has bounded lateral drift at all r.
	var phase:=a*6.0+.34*sin(r/210.0)+.21*sin(a*3.0+r/470.0)
	var lateral:=sin(phase)*maxf(radius/6.0,4.0)+drift*17.0
	var width:=lerpf(13.0,36.0,smoothstep(110.0,1450.0,r))*(.87+.22*broad)
	var gully:float=-exp(-pow(lateral/width,2.0))*(3.0+12.0*flank)*(1.0+.22*drift)
	# Broad resistant lava units form asymmetric rounded interfluves, not
	# narrow sawteeth. Their exposed small blocks remain real terrain and
	# existing separate collision-capable scanned/voxel outcrops.
	var ribs:=smoothstep(-.30,.52,broad)*(1.4+10.5*flank)
	var terrace_phase:=fposmod(radius*.014+drift*.22+.09*sin(a*4.0),1.0)
	var terrace:=smoothstep(.10,.42,terrace_phase)*(1.0-smoothstep(.64,.99,terrace_phase))
	var ledge:=terrace*(1.0+4.4*flank)*(0.64+.36*smoothstep(-.4,.4,broad))
	var scree:float=small*(.35+1.00*flank)
	var shoulders:=drift*(1.7+6.6*flank)
	return (gully+ribs+ledge+scree+shoulders)*mask

func _rugged_inside(x:float,z:float,radius:float,a:float,rim_radius:float,hazard_distance:float)->float:
	if not rugged_geology:return 0.0
	var launch_clear:=smoothstep(26.0,74.0,Vector2(x,z).distance_to(START_RIM))
	var lava_clear:=smoothstep(12.0,23.0,hazard_distance)
	var wall:=smoothstep(.38,.57,radius/rim_radius)*(1.0-smoothstep(.91,1.0,radius/rim_radius))
	var mask:=launch_clear*lava_clear*wall
	if mask<.0001:return 0.0
	var broad:=formation.get_noise_2d(x*1.7,z*1.7)
	var drift:=strata.get_noise_2d(x,z)
	var lateral:=sin(a*7.0+.40*sin(a*3.0))*radius/7.0+drift*1.7
	var gully:float=-5.0*exp(-pow(lateral/5.5,2.0))
	var ribs:=smoothstep(-.32,.42,broad)*4.4
	var shelf:=fposmod(radius*.092+.10*drift,1.0)
	var ledge:=2.8*smoothstep(.11,.42,shelf)*(1.0-smoothstep(.67,.99,shelf))
	return (gully+ribs+ledge+talus.get_noise_2d(x,z)*.75+broad*2.7)*mask
