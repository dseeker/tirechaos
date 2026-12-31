class_name IrishNearMeadowLandforms
extends RefCounted
## Near Irish first-view source-derived asymmetric shoulders and a central
## actual shallow roll, from the existing complete native 2m OPW contours.
## Geographically inspired composite, not a local mapped survey.
## No launch state, trajectory fit, force, collision override or obstacle.
const OPW=preload("res://scripts/irish_opw_field_relief.gd")
const M=preload("res://scripts/irish_rolling_meadows.gd")
const SECTORS:=[
	{"id":"west_grassy_shoulder","world":Vector2(76.,-92.),"source":"suir_a","source_center":Vector2(120.,140.),"radii":Vector2(43.,50.),"angle_deg":-20.,"vertical_gain":1.0,"bias":.6},
	{"id":"east_meadow_fold","world":Vector2(82.,48.),"source":"west_e","source_center":Vector2(142.,62.),"radii":Vector2(43.,38.),"angle_deg":12.,"vertical_gain":1.25,"bias":.3},
	{"id":"central_rolling_saddle","world":Vector2(126.,8.),"source":"donegal_f","source_center":Vector2(210.,66.),"radii":Vector2(38.,42.),"angle_deg":-12.,"vertical_gain":1.9,"bias":.25}
]
const LIMIT:=3.1
static func allowed()->bool:
	return ExperimentalFeatures.runtime_requested(&"irish_near_meadow_landforms") and ExperimentalFeatures.unavailable_reason(&"irish_near_meadow_landforms").is_empty()
static func guard(x:float,z:float,lower:bool)->float:
	# Entire existing launch crown and initial authored physical fan exact.
	if x<=44. or x>=184. or absf(z)>=150.:return 0.
	var weight:=smoothstep(44.,65.,x)*(1.-smoothstep(164.,184.,x))*(1.-smoothstep(120.,150.,absf(z)))
	# Preserve the existing actual main creek, broad dry shoulders and all
	# pond sites/levels. The near source must not generate new water.
	if x>=M.RIVER_START:
		var bank:=M.river_bank_extent(x,lower)+7.
		weight*=smoothstep(bank,bank+22.,absf(z-M.river_center(x,lower)))
	var q:=Vector2(x,z)
	for plan in M.POND_PLANS:
		var r:Vector2=plan.radii
		var d:=((q-Vector2(plan.center))/r).length()
		weight*=smoothstep(0.,24.,(d-4.6)*minf(r.x,r.y))
		if weight<=0.:return 0.
	return weight
static func local_weight(q:Vector2,s:Dictionary)->float:
	var offset:=q-Vector2(s.world)
	var radii:Vector2=s.radii
	if absf(offset.x)>maxf(radii.x,radii.y) or absf(offset.y)>maxf(radii.x,radii.y):return 0.
	var local:=offset.rotated(-deg_to_rad(float(s.angle_deg)))
	return 1.-smoothstep(.18,1.,(local/radii).length())
static func correction(x:float,z:float,source:OPW,lower:bool)->float:
	var protect:=guard(x,z,lower)
	if protect<=0.:return 0.
	var q:=Vector2(x,z);var total:=0.
	for s:Dictionary in SECTORS:
		var w:=local_weight(q,s)
		if w<=0.:continue
		var local:Vector2=(q-Vector2(s.world)).rotated(-deg_to_rad(float(s.angle_deg)))
		var v:float=source.local_source_contour(String(s.source),Vector2(s.source_center)+local)
		if is_finite(v):total+=w*LIMIT*tanh((v-float(s.bias))*float(s.vertical_gain)/LIMIT)
	return protect*clampf(total,-LIMIT,LIMIT)
