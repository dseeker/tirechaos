class_name IrishGlacialMeadowRelief
extends RefCounted
## Local geographically placed pastoral knolls and shallow saddles from
## already verified native 2m OPW source contours, not invented sine waves.
## Source geography is a game composite: no claim of mapped glacial origin.
## All three independent dry sectors fixed by source/landform inspection
## before actual gameplay routes. Shared physical and rendered height.
const OPW=preload("res://scripts/irish_opw_field_relief.gd")
const SECTORS:=[
	{"id":"west_pasture","world":Vector2(248.,-166.),"source":"suir_a","source_center":Vector2(120.,140.),"radii":Vector2(66.,52.),"angle_deg":-18.,"vertical_gain":1.45,"bias":.45},
	{"id":"east_meadow","world":Vector2(430.,142.),"source":"west_e","source_center":Vector2(142.,62.),"radii":Vector2(42.,48.),"angle_deg":12.,"vertical_gain":3.0,"bias":.85},
	{"id":"lower_west_saddle","world":Vector2(690.,-140.),"source":"suir_b","source_center":Vector2(360.,260.),"radii":Vector2(44.,58.),"angle_deg":0.,"vertical_gain":3.6,"bias":2.5}
]
const LIMIT:=6.5
static func allowed()->bool:
	return ExperimentalFeatures.runtime_requested(&"irish_glacial_meadow_relief") and ExperimentalFeatures.unavailable_reason(&"irish_glacial_meadow_relief").is_empty()
static func local_weight(q:Vector2,s:Dictionary)->float:
	var offset:Vector2=q-Vector2(s.world)
	var radii:Vector2=s.radii
	if absf(offset.x)>maxf(radii.x,radii.y) or absf(offset.y)>maxf(radii.x,radii.y):return 0.
	var local:Vector2=offset.rotated(-deg_to_rad(float(s.angle_deg)))
	return 1.-smoothstep(.24,1.,(local/radii).length())
static func correction(x:float,z:float,source:OPW,lower:bool)->float:
	var q:=Vector2(x,z)
	var sum:=0.
	for s:Dictionary in SECTORS:
		var w:=local_weight(q,s)
		if w<=0.:continue
		var m:=OPW.protection(x,z,lower)
		if m<=0.:continue
		# 1:1 horizontal mapping; every native source query stays in the
		# complete verified source field. Restrained signed vertical gain.
		var local:Vector2=(q-Vector2(s.world)).rotated(-deg_to_rad(float(s.angle_deg)))
		var v:float=source.local_source_contour(String(s.source),Vector2(s.source_center)+local)
		if is_finite(v):sum+=m*w*LIMIT*tanh((v-float(s.bias))*float(s.vertical_gain)/LIMIT)
	return sum
