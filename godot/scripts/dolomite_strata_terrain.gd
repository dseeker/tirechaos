class_name DolomiteStrataTerrain
extends DolomiteRadialTerrain
## Experimental fictional carbonate massif: broad stepped bedrock buttresses,
## talus aprons and incised shoulder gullies in real metre-space. Retains
## summit crown, valley floors, original outlet geometry and map boundary.
var formation:=FastNoiseLite.new()
var strata:=FastNoiseLite.new()
var scree:=FastNoiseLite.new()
func configure(index:int=2)->void:
	super.configure(index)
	formation.seed=41529;formation.frequency=.0060;formation.fractal_octaves=2
	strata.seed=98049;strata.frequency=.0033;strata.fractal_octaves=2
	scree.seed=64139;scree.frequency=.038;scree.fractal_octaves=2

func height(x:float,z:float)->float:
	var base:=super.height(x,z)
	var q:=Vector2(x,z)-ORIGIN;var r:=q.length()
	var a:=atan2(q.x,-q.y);var f:=r/radius_at(a)
	# All original safe launch crown, radial destinations and perimeter
	# remain exact, including the 1m/2m physics grid. No camera dependence.
	var envelope:=smoothstep(150.0,320.0,r)*(1.0-smoothstep(.69,.93,f))
	if envelope<.0001:return base
	var meander:=.15*sin(f*PI*2.0+.7*sin(a*3.0))*smoothstep(.08,.38,f)
	var phase:=(a-meander)*4.0
	var valley:=.5+.5*cos((a-meander)*8.0)
	var ridge_mask:=smoothstep(.18,.95,1.0-valley)
	if ridge_mask<.0001:return base
	var drift:=strata.get_noise_2d(x,z)
	var broad:=formation.get_noise_2d(x+drift*15.0,z-drift*13.0)
	# Transverse metric distance, no radius-amplified fine angular noise.
	# Broad plateau tops with locally interrupted eroded shoulder slopes.
	var lateral:=absf(cos(phase))*maxf(r/4.0,8.0)
	var width:=lerpf(37.0,79.0,smoothstep(220.0,1120.0,r))*(.90+.17*drift)
	var plateau:=1.0-smoothstep(width*.60,width*1.86,lateral)
	var persistence:=smoothstep(-.52,.40,broad)
	var bastion:=plateau*(20.0+34.0*persistence)*(1.0+.15*drift)
	# Successive beds have broad ledges and short rounded shoulders; the
	# slowly warped bed phase avoids identical ring terraces at each sector.
	var bed:=fposmod(r/91.0+drift*.29+.08*sin(a*3.0),1.0)
	var shelf:=smoothstep(.10,.39,bed)*(1.0-smoothstep(.67,.99,bed))
	var ledge:=shelf*(4.0+8.0*persistence)*smoothstep(width*.27,width*.82,lateral)*(1.0-smoothstep(width*1.23,width*2.2,lateral))
	# The fallen bedrock accumulates in broad aprons, asymmetric with
	# exposure. Narrow gully cross-section is bounded in world metres.
	var talus:=exp(-pow((lateral-width*1.50)/maxf(18.0,width*.67),2.0))*(3.0+8.0*persistence)
	var gullies:=sin(a*7.0+.27*sin(r/190.0)+.17*sin(a*5.0+r/430.0))*maxf(r/7.0,4.0)+drift*12.0
	var g_width:=lerpf(12.0,28.0,smoothstep(200.0,1400.0,r))
	var incision:float=-exp(-pow(gullies/g_width,2.0))*(4.0+9.0*persistence)*smoothstep(width*.42,width*1.02,lateral)
	var rough:=scree.get_noise_2d(x,z)*(.32+1.10*persistence)
	var delta:float=(bastion+ledge+talus+incision+rough)*ridge_mask*envelope
	# Keep the real launch crown the high reference. Smoothly compress
	# positive new relief when an existing upper divide is close to it.
	if delta>0.0:
		var headroom:=maxf(0.0,valley_y+drop-2.0-base)
		if headroom<=.001:delta=0.0
		else:delta=headroom*tanh(delta/headroom)
	return base+delta
