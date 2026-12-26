extends RefCounted
## Opt-in mountain Avalanche terrain only. All motion is actual gravity and
## physical collision on the same visible triangulated surface.
const FLAG="--avalanche-summit-run"
const X0=-960.0
const X1=600.0
const Z0=-180.0
const Z1=180.0
const STEP=3.0
const LAUNCH_X=-850.0
const FIELD_X=540.0
const FIELD_Z=165.0
const ZONE_STEP=170.0
const BUDGET=270
const NX=520
const NZ=120
const HEIGHT_CACHE_SIZE=(NX+1)*(NZ+1)

static var _enabled:bool=FLAG in OS.get_cmdline_user_args()
static var _legacy_queries:bool="--storm-benchmark-legacy-height" in OS.get_cmdline_user_args()
static func enabled()->bool:return _enabled
static func legacy_queries()->bool:return _legacy_queries

static func _smooth_integral(x:float,center:float,half_width:float)->float:
	var t:=clampf((x-center+half_width)/(2.*half_width),0.,1.)
	if t>=1.:return x-center
	return 2.*half_width*(t*t*t-.5*t*t*t*t)

static func raw(x:float,z:float)->float:
	# Continuous integrated downhill grades: open launch ~32 degrees,
	# rough middle ~23 degrees and accessible lower field ~7 degrees.
	# No speed override, rails, spring/impulse pads or scripted jump.
	var base:=-.58*x+.16*(_smooth_integral(x,-520.,42.)-_smooth_integral(0.,-520.,42.))+.30*(_smooth_integral(x,0.,45.)-_smooth_integral(0.,0.,45.))
	var rough:=smoothstep(-550.,-480.,x)*(1.-smoothstep(-70.,0.,x))
	# Distinct broad angled moraine crests: increasing amplitude/spacing,
	# cross-slope offsets keep real paths different in each launch lane.
	var bump:=0.0
	var centers:=[-460.,-395.,-319.,-231.,-142.,-70.]
	var heights:=[2.5,3.1,3.7,4.2,4.6,2.7]
	var drops:=[3.8,4.3,4.9,5.5,6.0,4.0]
	var lip:=0.0
	var widths:=[12.,13.,14.,15.,17.,13.]
	for i in centers.size():
		var offset:=9.*sin(z*.021+float(i)*.83)+4.*sin(z*.043-float(i)*.72)
		var q:=(x-float(centers[i])-offset)/float(widths[i])
		bump+=float(heights[i])*exp(-q*q)*(0.78+.22*cos(z*.025+float(i)))
		# Broken glacial ledges: irreversible real downhill drops across
		# uneven 6–10m transition, not uphill speed-eating speed bumps.
		var ledge_center:=float(centers[i])+offset+4.*sin(z*.071+float(i))
		lip+=float(drops[i])*(1.-smoothstep(ledge_center-3.,ledge_center+6.,x))
	# Broad real surface relief without steering lanes or high side walls.
	var broad:=2.0*sin(z*.024+x*.003)+.9*sin(z*.034-x*.007)
	var texture:=rough*(.80*sin(x*.085-z*.042)+.54*sin(z*.092+x*.059))
	var field:=smoothstep(-20.,25.,x)*(.58*sin(x*.035+z*.023)+.33*sin(z*.075-x*.014))
	return base+broad+bump*rough+lip+texture+field

static func height(x:float,z:float)->float:
	var u:float=(x-X0)/STEP
	var v:float=(z-Z0)/STEP
	var ix:=floorf(u);var iz:=floorf(v)
	var fx:=u-ix;var fz:=v-iz
	var ax:=X0+ix*STEP;var az:=Z0+iz*STEP
	var a:=raw(ax,az);var b:=raw(ax+STEP,az);var c:=raw(ax,az+STEP);var d:=raw(ax+STEP,az+STEP)
	return a+(b-a)*fx+(c-a)*fz if fx+fz<=1. else d+(c-d)*(1.-fx)+(b-d)*(1.-fz)

# Exact original analytic sample values once, retained in double precision.
# Vector3 mesh creation narrows each vertex exactly as before; gameplay
# interpolation uses the same float64 arithmetic as the legacy height().
static func build_height_cache()->PackedFloat64Array:
	var cache:=PackedFloat64Array()
	cache.resize(HEIGHT_CACHE_SIZE)
	for i in NX+1:
		for j in NZ+1:cache[i*(NZ+1)+j]=raw(X0+i*STEP,Z0+j*STEP)
	return cache

static func height_from_cache(cache:PackedFloat64Array,x:float,z:float)->float:
	# Preserve original analytic extrapolation at/after the outer edge.
	if cache.size()!=HEIGHT_CACHE_SIZE or x<X0 or x>=X1 or z<Z0 or z>=Z1:return height(x,z)
	var u:float=(x-X0)/STEP
	var v:float=(z-Z0)/STEP
	var ix:=floorf(u);var iz:=floorf(v)
	var fx:=u-ix;var fz:=v-iz
	var i:=int(ix)*(NZ+1)+int(iz)
	var j:=i+NZ+1
	var a:=cache[i];var b:=cache[j];var c:=cache[i+1];var d:=cache[j+1]
	return a+(b-a)*fx+(c-a)*fz if fx+fz<=1. else d+(c-d)*(1.-fx)+(b-d)*(1.-fz)
