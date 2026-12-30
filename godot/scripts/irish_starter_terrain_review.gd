extends RefCounted
## Authored gentle opening field only. Analytic macro landforms resolved
## by existing exact two-metre render/collision triangles. No tire forces,
## heightfield resampling, score or lane constraints. Not surveyed new data.
static func allowed()->bool:
	return ExperimentalFeatures.runtime_requested(&"irish_starter_terrain_review") and not OS.has_feature("web") and not OS.has_feature("mobile")
static func relief(x:float,z:float)->float:
	var s:=x+12.0
	if s<=8.0 or s>=260.0 or absf(z)>=145.0:return 0.0
	var side:=1.0-smoothstep(50.0,145.0,absf(z))
	var envelope:=smoothstep(8.0,28.0,s)*(1.0-smoothstep(150.0,260.0,s))*side
	var fan:=smoothstep(10.0,38.0,s)
	var spread:float=(3.0+.135*maxf(s,0.0))*fan
	var left:float=-spread+2.2*sin((s-12.0)*.057)*fan
	var middle:float=1.6*sin((s-18.0)*.063)*fan
	var right:float=spread+2.8*sin((s+4.0)*.045+1.0)*fan
	# Broad, overlapping, asymmetrical shallow swales, never constrained paths.
	var swale:float=-.52*(.82*exp(-pow((z-left)/6.5,2.0))+.52*exp(-pow((z-middle)/7.6,2.0))+.90*exp(-pow((z-right)/8.2,2.0)))
	var folds:float=.20*sin((s+.4*z)*.20+.45*sin(z*.06))+.12*cos(s*.11-z*.16)
	var knolls:float=.38*exp(-pow((s-50.0)/27.0,2.0)-pow((z-9.0)/9.0,2.0))+.47*exp(-pow((s-96.0)/32.0,2.0)-pow((z+13.0)/12.0,2.0))
	# Broad cross-bank naturally falls one way in the opening, other way
	# further downhill. No scripted yaw or applied lateral impulse.
	var banks:float=-.48*exp(-pow((s-43.0)/28.0,2.0))*tanh((z-1.5*sin(s*.035))/7.0)+.35*exp(-pow((s-105.0)/33.0,2.0))*tanh((z+4.0)/9.0)
	var descent:float=-.90*smoothstep(12.0,75.0,s)*(1.0-smoothstep(168.0,260.0,s))*side
	return envelope*(swale+folds+knolls+banks)+descent
