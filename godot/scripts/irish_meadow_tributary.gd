class_name IrishMeadowTributary
extends RefCounted
## A small lower-west rill following a measured downhill D8 flow path
## on the actual Irish game profile. Not a real surveyed watercourse.
## Monotonic Hermite center/level, separately varied slope-bank widths.
## Existing main channel site and old wet core take priority.
const M=preload("res://scripts/irish_rolling_meadows.gd")
const START:=560.
const END:=658.
const GROUND_END:=662.
const BANK_MAX:=9.
const WIDTH_BLEND_END:=569.
const JOIN_LEVEL_BLEND_START:=650.
const MIN_WATER_WIDTH:=.28
# x, measured D8 z, monotonic z tangent, source-derived water datum, y tangent.
const REACHES:=[
	[560.,-68.,1.,61.139986400,-.182604025],
	[580.,-48.,1.,56.469194800,-.275355073],
	[600.,-28.,.729729730,49.760981000,-.189456533],
	[610.,-22.,0.,48.355642700,-.137806936],
	[630.,-22.,0.,45.664770500,-.180669480],
	[640.,-18.,.533333333,43.175299100,-.259802468],
	[650.,-10.,.610169492,40.458822600,-.194438453],
	[658.,-6.,.366666667,39.228125200,-.101476964]
]
# Variable independent banks: x, left/right half-widths, dry shoulder extents.
# Broader low-gradient x610–630, narrow riffley reaches, uneven natural banks.
const BANKS:=[
	[560.,1.65,1.8,3.8,4.7],[580.,1.7,2.1,3.8,4.9],
	[600.,2.05,1.65,4.2,3.5],[610.,2.6,2.8,4.7,5.2],
	[620.,2.85,2.2,4.9,3.8],[630.,1.95,3.05,3.6,5.4],
	[640.,1.7,1.9,3.5,4.2],[650.,2.3,2.05,4.6,3.8],
	[658.,2.15,2.25,4.5,4.5]
]
static func allowed()->bool:
	return ExperimentalFeatures.runtime_requested(&"irish_meadow_tributary") and ExperimentalFeatures.unavailable_reason(&"irish_meadow_tributary").is_empty()
static func hermite(a:float,b:float,ma:float,mb:float,t:float,dx:float)->float:
	var t2:=t*t;var t3:=t2*t
	return (2.*t3-3.*t2+1.)*a+(t3-2.*t2+t)*ma*dx+(-2.*t3+3.*t2)*b+(t3-t2)*mb*dx
static func _curve(x:float,vi:int,mi:int)->float:
	var q:=clampf(x,START,END)
	for i in range(REACHES.size()-1):
		var a:Array=REACHES[i];var b:Array=REACHES[i+1]
		if q<=float(b[0]):
			var span:float=float(b[0])-float(a[0])
			return hermite(float(a[vi]),float(b[vi]),float(a[mi]),float(b[mi]),(q-float(a[0]))/span,span)
	return float(REACHES.back()[vi])
static func center(x:float)->float:return _curve(x,1,2)
static func level(x:float)->float:
	var data:=_curve(x,3,4)
	if x>=END:return M.river_level(END)
	return lerpf(data,M.river_level(x),smoothstep(JOIN_LEVEL_BLEND_START,END,x))
static func _bank(x:float,index:int)->float:
	var q:=clampf(x,START,END)
	for i in range(BANKS.size()-1):
		var a:Array=BANKS[i];var b:Array=BANKS[i+1]
		if q<=float(b[0]):return lerpf(float(a[index]),float(b[index]),smoothstep(float(a[0]),float(b[0]),q))
	return float(BANKS.back()[index])
static func half_width(x:float,side:float)->float:
	return _bank(x,1 if side<0. else 2)*smoothstep(START,WIDTH_BLEND_END,x)
static func shoulder(x:float,side:float)->float:return _bank(x,3 if side<0. else 4)
static func main_left_edge(x:float)->float:return M.river_center(x,true)-M.river_water_width(x,-1.,true,true,true)
static func water_bounds(x:float)->Vector2:
	if x<START or x>END:return Vector2(INF,-INF)
	var c:=center(x)
	# Exact per-x canonical west shore clipping: no overlapping opaque
	# ribbon through the existing brook. Surface datum blends at joining.
	var lo:=c-half_width(x,-1.)
	var hi:=minf(c+half_width(x,1.),main_left_edge(x))
	return Vector2(lo,maxf(lo,hi))
static func distance(x:float,z:float)->float:
	if x<START or x>END:return 999.
	var c:=center(x);var w:=half_width(x,signf(z-c))
	if w<MIN_WATER_WIDTH:return 999.
	# Main site has priority, including any visible confluence overlap.
	var d:=absf(z-c)/w
	if z>main_left_edge(x):return 999.
	return d
static func ground(original:float,x:float,z:float)->float:
	if x<=START or x>=GROUND_END:return original
	var c:=center(x);var offset:=absf(z-c);var side:=signf(z-c)
	if offset>=BANK_MAX:return original
	# Hard preservation of actual main wet footprint at source posts.
	if M.river_distance(x,z,true,true,true)<1. and original<M.river_level(x)-.025:return original
	var w:=maxf(.25,half_width(x,side));var sh:=shoulder(x,side)
	var extent:=minf(BANK_MAX,w+sh+1.)
	if offset>=extent:return original
	var cut:=.18*(1.-smoothstep(w*.72,w+2.8,offset))
	var lift:=.22+.04*smoothstep(600.,630.,x)
	var bed:=level(x)-cut+lift*smoothstep(w+1.6,w+sh+1.,offset)
	var blend:float=(1.-smoothstep(w+.8,extent,offset))*smoothstep(START,START+8.,x)*(1.-smoothstep(END,GROUND_END,x))
	return lerpf(original,bed,blend)
static func render_sections()->Array[float]:
	var result:Array[float]=[]
	for x in range(int(START),int(END)+1):result.append(float(x))
	return result
static func build_water_mesh(profile:RegionalTerrainScale)->ArrayMesh:
	# Production visual strip uses exact clipped canonical water bounds
	# and the actual authoritative collision-height bathymetry. No collider.
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const CROSS:=8
	var sections:=render_sections()
	for x in sections:
		var b:=water_bounds(x);var y:=level(x)
		var dy:=level(x-.25)-level(x+.25)
		var normal:=Vector3(dy,.5,0.).normalized()
		for j in CROSS+1:
			var u:=float(j)/float(CROSS)
			var z:=lerpf(b.x,b.y,u)
			var depth:=clampf(y-profile.collision_height(x,z),0.,1.) if b.y-b.x>.01 else 0.
			st.set_normal(normal);st.set_uv(Vector2(x*.1,u));st.set_color(Color(depth,0,0,1));st.add_vertex(Vector3(x,y,z))
	for i in range(sections.size()-1):
		for j in CROSS:
			var v:=i*(CROSS+1)+j;var w:=v+CROSS+1
			for k in [v,w,v+1,w,w+1,v+1]:st.add_index(k)
	return st.commit()
