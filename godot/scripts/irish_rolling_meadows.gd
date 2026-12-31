extends RefCounted
## Analytic, authored meadow-scale landforms over the existing surveyed-reference base.
## New hills are not claimed survey geometry. All additions use the one actual heightfield.
const LOWER=preload("res://scripts/irish_lower_brook_plan.gd")
const RIVER_START:=74.0
const RIVER_END:=840.0
const RIVER_HALF_BANK:=25.0
## Near and middle ponds reseated from crest-side slopes to measured dry
## field hollows after actual profile readback, not tire trajectory fitting.
const POND_PLANS:=[{"center":Vector2(130.,-50.),"radii":Vector2(9.,6.)},{"center":Vector2(260.,-70.),"radii":Vector2(15.,10.)},{"center":Vector2(642.,165.),"radii":Vector2(19.,12.)}]
static func allowed()->bool:
	return ExperimentalFeatures.runtime_requested(&"irish_rolling_meadows") and ExperimentalFeatures.unavailable_reason(&"irish_rolling_meadows").is_empty()
static func opening_landforms(x:float,z:float)->float:
	# Leave the actual launch crown, first target and preceding source
	# triangles unchanged. From x8 onward a broad naturally rolling
	# pasture falls into three shallow off-axis hollows, then eases into
	# the kilometre-scale meadow field. No tire/state/trajectory input.
	if x<=8.0 or x>=116.0 or absf(z)>=120.0:return 0.0
	var s:=x-8.0
	var side:=1.-smoothstep(40.,120.,absf(z))
	var fade:=1.-smoothstep(62.,116.,x)
	# A gentle descending field shelf rather than a speed multiplier:
	# average grade varies with the real surface and blends back at x116.
	var downhill:float=-3.4*smoothstep(8.,39.,x)*fade*side
	var envelope:=smoothstep(8.,22.,x)*(1.-smoothstep(58.,112.,x))*side
	var spread:=4.+.20*s
	var left:float=-spread+2.*sin(s*.08)
	var middle:float=1.6*sin(s*.11)
	var right:float=spread+2.2*cos(s*.066+.5)
	var swales:float=-.48*exp(-pow((z-left)/7.,2.))-.35*exp(-pow((z-middle)/7.,2.))-.54*exp(-pow((z-right)/8.5,2.))
	var knolls:float=.72*exp(-pow((s-18.)/13.,2.)-pow((z-12.)/9.,2.))+.58*exp(-pow((s-30.)/18.,2.)-pow((z+18.)/11.,2.))
	var folds:float=.38*sin(s*.18+z*.055)+.18*cos(s*.31-z*.08)
	var bank:float=.38*sin(s*.079+.7)*tanh((z-2.*sin(s*.07))/9.)
	return downhill+envelope*(swales+knolls+folds+bank)
static func rolling(x:float,z:float,lower:bool=false)->float:
	var opening:=opening_landforms(x,z)
	if x<=34.0:return opening
	var envelope:=smoothstep(34.0,98.0,x)
	# Different wavelengths, phases and oblique orientations: no sine-wave
	# train of identical transverse bumps. Two-dimensional alternating aspects.
	var wave:=3.7*sin(x*.049+z*.014+.75*sin(z*.014))+2.15*sin(x*.081-z*.023+1.1)+1.2*cos(x*.027+z*.034)
	var hill:=2.8*sin(x*.021-z*.009)*sin(z*.020+x*.013)
	# Local heaves near the opening transition and small ravels further down.
	var heave:=.80*sin(x*.163+z*.073)*exp(-pow((x-91.)/53.,2.))
	var small:=.24*sin(x*.16-z*.12)+.19*cos(x*.091+z*.16)
	# Cross-flank hollows meander independently of launch angle and vary in
	# width and depth. They are open traversable terrain, not guided lanes.
	var trough0:=-37.+.16*x+24.*sin(x*.012)
	var trough1:=38.-.20*x+31.*sin(x*.009+1.4)
	var hollows:=-1.85*exp(-pow((z-trough0)/24.,2.))-1.55*exp(-pow((z-trough1)/31.,2.))
	var valley_blend:=river_envelope(x,lower)*(1.-smoothstep(18.,65.,absf(z-river_center(x,lower))))
	if lower and x>LOWER.START:
		# Retain the original far pond's full dry shoulder: the old creek's
		# broad valley attenuation reached its lower edge even outside the
		# channel. Fade the moved valley only in physical metres beyond it.
		var pond:Dictionary=POND_PLANS[2]
		var radii:Vector2=pond.radii
		var dist:=((Vector2(x,z)-Vector2(pond.center))/radii).length()
		var mix_lower:=smoothstep(0.,42.,(dist-4.6)*minf(radii.x,radii.y))
		if mix_lower<1.:
			var old_valley:=river_envelope(x,false)*(1.-smoothstep(18.,65.,absf(z-river_center(x,false))))
			valley_blend=old_valley if mix_lower<=0. else lerpf(old_valley,valley_blend,mix_lower)
	# A riparian floodplain softens the field crests instead of making
	# the water run on an isolated raised or deeply cut artificial shelf.
	return opening+envelope*(wave+hill+heave+small+hollows)*(1.-.86*valley_blend)
static func natural_banks_allowed()->bool:
	return allowed() and ExperimentalFeatures.runtime_requested(&"irish_meadow_natural_banks") and ExperimentalFeatures.unavailable_reason(&"irish_meadow_natural_banks").is_empty()
static func pool_riffle_allowed()->bool:
	return natural_banks_allowed() and ExperimentalFeatures.runtime_requested(&"irish_meadow_pool_riffle") and ExperimentalFeatures.unavailable_reason(&"irish_meadow_pool_riffle").is_empty()
static func lower_brook_allowed()->bool:
	return pool_riffle_allowed() and ExperimentalFeatures.runtime_requested(&"irish_lower_brook_meander") and ExperimentalFeatures.unavailable_reason(&"irish_lower_brook_meander").is_empty()
static func pond_distance(p:Vector2,site:Dictionary,natural:bool=false)->float:
	var rel:Vector2=(p-Vector2(site.center))/Vector2(site.radii)
	var angle:=atan2(rel.y,rel.x)
	if natural:
		# Individual broad bay, inward shoulder and lower lobe. Angles vary
		# by site; no regular repeated teeth or trajectory-conditioned edits.
		# The maximum boundary radius is <1.33; the same signed contour
		# defines the bed, playable water query and canonical render mask.
		var phase:=float(site.level)*.041+float(Vector2(site.center).x)*.013
		var outline:=1.+.18*exp(8.*(cos(angle-phase)-1.))-.16*exp(10.*(cos(angle-phase-1.6)-1.))+.11*exp(6.*(cos(angle-phase-3.05)-1.))+.025*sin(angle*5.+.4)
		return rel.length()/outline
	# Match MountainWorld's actual existing water shader shoreline.
	return rel.length()/(1.+.07*sin(angle*3.+float(site.level)*.041)+.04*cos(angle*5.-.8))
static func pond_ground(original:float,p:Vector2,site:Dictionary,natural:bool=false)->float:
	var center:Vector2=site.center;var radii:Vector2=site.radii
	var cutoff:=4.4 if natural else 3.65
	if absf(p.x-center.x)>radii.x*cutoff or absf(p.y-center.y)>radii.y*cutoff:return original
	var d:=pond_distance(p,site,natural)
	if d>=3.2:return original
	var level:float=site.level
	# Shallow physical basin, no invisible walls. Smooth shoulders blend
	# across wider rolling wetland shoulders, leaving a broad fordable edge.
	# Actual v1 profile reads showed a −0.930 grade near the far pond's
	# former 1.1–2.2-radii blend. Broaden only the dry shoulder; water bed
	# and shoreline inside d<=1.1 remain exactly the same.
	var bed:=level-.25*(1.-smoothstep(.0,1.0,d))+.45*smoothstep(1.0,1.5,d)
	return lerpf(bed,original,smoothstep(1.15,3.2,d))
static func river_center(x:float,lower:bool=false)->float:
	if lower and x>LOWER.START:return LOWER.center(x)
	return 67.+22.*sin(x*.011+.7)+15.*sin(x*.024+.5)
static func river_curvature(x:float,lower:bool=false)->float:
	if lower and x>LOWER.START:return LOWER.curvature(x)
	# True signed planform curvature of the exact existing centerline.
	var tangent:float=22.*.011*cos(x*.011+.7)+15.*.024*cos(x*.024+.5)
	var second:float=-22.*pow(.011,2.)*sin(x*.011+.7)-15.*pow(.024,2.)*sin(x*.024+.5)
	return second/pow(1.+tangent*tangent,1.5)
static func river_width(x:float,side:float=0.,natural:bool=false,morph:bool=false,lower:bool=false)->float:
	var base:=3.8+.65*sin(x*.022)+.35*cos(x*.039)
	if not natural:return base
	if morph:
		# Pools widen where the actual channel bends, narrower riffley
		# reaches follow stronger longitudinal fall/straighter sections.
		# Broad localized reach envelopes are authored naturalistic shapes
		# and not repeated lattice or measured survey/route reconstruction.
		var curvature:=river_curvature(x)
		var bend:=smoothstep(.001,.009,absf(curvature))
		var fall:float=(river_level(x-3.)-river_level(x+3.))/6.
		var fast:=smoothstep(.125,.165,fall)
		var reach_width:=3.05+1.65*bend-.45*fast+.22*(1.-fast)
		var pools:=exp(-pow((x-213.)/46.,2.))+1.25*exp(-pow((x-516.)/73.,2.))+.85*exp(-pow((x-704.)/37.,2.))
		var riffles:=.40*exp(-pow((x-350.)/31.,2.))+.55*exp(-pow((x-620.)/37.,2.))
		# Outside bends broaden the main flow; inside bends gain gentler
		# point-bank shallows. Local side pockets vary along the reach.
		var outer:float=-side*1.05*clampf(curvature/.009,-1.,1.)
		var pocket:float=side*.45*(exp(-pow((x-190.)/45.,2.))-exp(-pow((x-492.)/62.,2.))+exp(-pow((x-730.)/43.,2.)))
		var legacy:=clampf(reach_width+pools-riffles+outer+pocket,2.25,6.6)
		if lower and x>LOWER.START:
			# Lower water follows the actual broad dry-field swale. Use true
			# arc-length fall and C² reach curvature. Broad one-off pools,
			# narrow riffles and lower marsh shelves, without periodic teeth.
			var d:=LOWER.tangent(x);var c:=LOWER.curvature(x)
			var real_bend:=smoothstep(float(LOWER.BEND_CURVATURE_RANGE[0]),float(LOWER.BEND_CURVATURE_RANGE[1]),absf(c))
			var real_fall:float=fall/sqrt(1.+d*d)
			var fast_lower:=smoothstep(float(LOWER.ARC_FALL_RANGE[0]),float(LOWER.ARC_FALL_RANGE[1]),real_fall)
			var pool_lower:=LOWER.gaussian(x,LOWER.POOL_REACHES[0])+LOWER.gaussian(x,LOWER.POOL_REACHES[1])+LOWER.gaussian(x,LOWER.POOL_REACHES[2])+LOWER.gaussian(x,LOWER.POOL_REACHES[3])
			var riffle_lower:=LOWER.gaussian(x,LOWER.RIFFLE_REACHES[0])+LOWER.gaussian(x,LOWER.RIFFLE_REACHES[1])+LOWER.gaussian(x,LOWER.RIFFLE_REACHES[2])
			var outer_lower:float=-side*LOWER.OUTER_WIDTH*clampf(c/LOWER.CURVATURE_SIDE_SCALE,-1.,1.)
			var pocket_lower:float=side*(LOWER.gaussian(x,LOWER.POCKET_REACHES[0])-LOWER.gaussian(x,LOWER.POCKET_REACHES[1]))
			var width_lower:=LOWER.BASE_WIDTH+LOWER.BEND_WIDTH*real_bend+LOWER.SLOW_WIDTH*(1.-fast_lower)+pool_lower-riffle_lower-LOWER.FAST_WIDTH*fast_lower+outer_lower+pocket_lower
			return lerpf(legacy,clampf(width_lower,float(LOWER.WIDTH_BOUNDS[0]),float(LOWER.WIDTH_BOUNDS[1])),smoothstep(LOWER.START,LOWER.WIDTH_BLEND_END,x))
		return legacy
	# Meandering pool/riffle pattern. Broad alternating bank pockets
	# rather than parallel ribbons; grade and central stream bed retained.
	var pools:=.64*sin(x*.015+1.2)+.36*cos(x*.027-.7)
	var flank:=side*(.56*sin(x*.019+.5)+.22*cos(x*.039+1.2))
	return clampf(base+pools+flank,2.4,6.1)
static func river_envelope(x:float,lower:bool=false)->float:
	var end_start:=LOWER.WATER_END_FINISH if lower and x>LOWER.START else RIVER_END-32.
	return smoothstep(RIVER_START,RIVER_START+25.,x)*(1.-smoothstep(end_start,RIVER_END,x))
static func river_bank_extent(x:float,lower:bool=false)->float:
	if not lower or x<=LOWER.START:return RIVER_HALF_BANK
	return RIVER_HALF_BANK+smoothstep(LOWER.START,LOWER.WIDTH_BLEND_END,x)*(9.*exp(-pow((x-550.)/62.,2.))+4.*exp(-pow((x-695.)/54.,2.))+6.*exp(-pow((x-804.)/42.,2.)))
static func river_render_end(lower:bool=false)->float:
	return LOWER.WATER_END_FINISH if lower else RIVER_END-32.
static func river_render_sections(lower:bool=false)->Array[float]:
	# Preserve EVERY earlier absolute mesh station exactly. New terminal
	# marsh stations append downstream; never redistribute upstream.
	var first:=RIVER_START+25.
	var old_last:=RIVER_END-32.
	var n:=ceili((old_last-first)/2.)
	var sections:Array[float]=[]
	for i in range(n+1):sections.append(lerpf(first,old_last,float(i)/float(n)))
	if lower:
		for x in range(int(old_last)+2,int(river_render_end(true))+1,2):sections.append(float(x))
	return sections
static func river_level(x:float)->float:
	var t:=clampf((x+12.)/912.,0.,1.)
	# Existing broad descent datum decreases continuously across this brook.
	# Locally varying stream gradient, never an uphill flowing water sheet.
	return 9.+135.*(1.-.82*t-.18*smoothstep(.03,.94,t))-2.3
static func river_water_width(x:float,side:float=0.,natural:bool=false,morph:bool=false,lower:bool=false)->float:
	var end_start:=LOWER.WATER_END_START if lower and x>LOWER.START else RIVER_END-48.
	var end_finish:=LOWER.WATER_END_FINISH if lower and x>LOWER.START else RIVER_END-32.
	return river_width(x,side,natural,morph,lower)*smoothstep(RIVER_START+25.,RIVER_START+42.,x)*(1.-smoothstep(end_start,end_finish,x))
static func river_distance(x:float,z:float,natural:bool=false,morph:bool=false,lower:bool=false)->float:
	var center:=river_center(x,lower)
	var width:=river_water_width(x,signf(z-center),natural,morph,lower)
	if width<.25:return 999.
	return absf(z-center)/width
static func river_ground(original:float,x:float,z:float,natural:bool=false,morph:bool=false,lower:bool=false)->float:
	if x<=RIVER_START or x>=RIVER_END:return original
	var center:=river_center(x,lower)
	var offset:=absf(z-center)
	var bank_extent:=river_bank_extent(x,lower)
	if offset>=bank_extent:return original
	var side:=signf(z-center)
	var level:=river_level(x);var width:=river_width(x,side,natural,morph,lower)
	# Shallow centre .22m; broad grassy shoulders; actual geometry and collision
	# height share these analytic values. Never alter tire force/velocity.
	var shoulder:=4.
	var lift:=.48
	if natural and morph:
		var outer:= -side*clampf(river_curvature(x)/.009,-1.,1.)
		# The inner bank is broad/low with a fordable shelf; the outer bank
		# has a subtly shorter still-soft shoulder, never a hidden wall.
		shoulder=4.4-.8*outer
		lift=.48+.04*outer
		if lower and x>LOWER.START:
			var bow:float=-side*clampf(LOWER.curvature(x)/LOWER.CURVATURE_SIDE_SCALE,-1.,1.)
			var marsh:=smoothstep(760.,805.,x)
			var mix_lower:=smoothstep(LOWER.START,LOWER.WIDTH_BLEND_END,x)
			shoulder=lerpf(shoulder,5.3-.9*bow+1.2*marsh,mix_lower)
			lift=lerpf(lift,.40+.05*bow-.08*marsh,mix_lower)
	var bed:=level-.22*(1.-smoothstep(0.,width,offset))+lift*smoothstep(width,width+shoulder,offset)
	var blend:=1.-smoothstep(width+2.,bank_extent,offset)
	return lerpf(original,bed,blend*river_envelope(x,lower))
