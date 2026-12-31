extends RefCounted
## Lower creek centerline derived from actual broad dry-field cross sections,
## not launch outcomes. Non-periodic C² quintic Hermite reaches; the existing
## up-river centerline is exact through x500. No branch or water site invented.
const START:=500.
const END:=840.
# Runtime source parameter contract for canonical terrain, water and art.
const WATER_END_START:=806.
const WATER_END_FINISH:=826.
const WIDTH_BLEND_END:=548.
const POOL_REACHES:=[[548.,31.,1.15],[646.,47.,1.4],[742.,36.,1.7],[802.,24.,1.9]]
const RIFFLE_REACHES:=[[594.,22.,.75],[695.,26.,.55],[776.,22.,.65]]
const POCKET_REACHES:=[[642.,35.,.55],[752.,27.,.45]]
const WIDTH_BOUNDS:=[2.35,7.2]
const BEND_CURVATURE_RANGE:=[.002,.025]
const ARC_FALL_RANGE:=[.105,.155]
const BASE_WIDTH:=3.
const BEND_WIDTH:=1.5
const SLOW_WIDTH:=.38
const FAST_WIDTH:=.3
const OUTER_WIDTH:=1.35
const CURVATURE_SIDE_SCALE:=.024
static func gaussian(x:float,reach:Array)->float:
	return float(reach[2])*exp(-pow((x-float(reach[0]))/float(reach[1]),2.))
# x0, x1, and quintic coefficients t=(x-x0)/(x1-x0).
const REACHES:=[
	[500.,536.,64.177204677747071,21.613340447420676,.514644958852628,-43.140024338552664,45.276728622129347,-15.441894367597083],
	[536.,575.,73.,-3.12,-13.689,-78.2105,102.018,-35.9985],
	[575.,620.,44.,-42.75,5.0625,-81.6375,135.7875,-55.4625],
	[620.,654.,5.,-8.84,11.56,-57.318,77.596,-29.998],
	[654.,700.,-2.,3.68,9.522,47.842,-68.29,25.246],
	[700.,742.,16.,17.64,-3.528,9.914,-22.704,9.678],
	[742.,780.,27.,-1.9,-10.83,-65.134,109.158,-44.294],
	[780.,813.,14.,-3.3,4.356,56.0895,-84.027,32.8815],
	[813.,840.,20.,1.62,-1.8225,-4.2525,7.4925,-3.0375]
]
static func _segment(x:float)->Array:
	for r in REACHES:
		if x<=float(r[1]):return r
	return REACHES.back()
static func center(x:float)->float:
	var r:=_segment(x)
	var t:=clampf((x-float(r[0]))/(float(r[1])-float(r[0])),0.,1.)
	return float(r[2])+t*(float(r[3])+t*(float(r[4])+t*(float(r[5])+t*(float(r[6])+t*float(r[7])))))
static func tangent(x:float)->float:
	var r:=_segment(x);var span:=float(r[1])-float(r[0])
	var t:=clampf((x-float(r[0]))/span,0.,1.)
	return (float(r[3])+t*(2.*float(r[4])+t*(3.*float(r[5])+t*(4.*float(r[6])+t*5.*float(r[7])))))/span
static func second_derivative(x:float)->float:
	var r:=_segment(x);var span:=float(r[1])-float(r[0])
	var t:=clampf((x-float(r[0]))/span,0.,1.)
	return (2.*float(r[4])+t*(6.*float(r[5])+t*(12.*float(r[6])+t*20.*float(r[7]))))/(span*span)
static func curvature(x:float)->float:
	var d:=tangent(x)
	return second_derivative(x)/pow(1.+d*d,1.5)
