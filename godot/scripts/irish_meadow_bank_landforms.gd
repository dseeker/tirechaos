class_name IrishMeadowBankLandforms
extends RefCounted
## Real-source-informed dry bank erosion and depositional shoulder relief.
## Does not move the canonical main centerline or existing wet core.
## Protects exact old legal fords and the separate tributary corridor.
const M=preload("res://scripts/irish_rolling_meadows.gd")
const OPW=preload("res://scripts/irish_opw_field_relief.gd")
const T=preload("res://scripts/irish_meadow_tributary.gd")
const WICKLOW=preload("res://assets/elevation/wicklow_reference.tres")
const FORD_X:=[440.,620.,740.,800.]
const FORD_EXACT:=18.
const FORD_FADE:=30.
const CORE_LIMIT:=.8
const BANK_START:=.85
const BANK_END:=11.
const LIMIT:=.48
static func allowed()->bool:
	return ExperimentalFeatures.runtime_requested(&"irish_meadow_bank_landforms") and ExperimentalFeatures.unavailable_reason(&"irish_meadow_bank_landforms").is_empty()
static func guard(x:float,z:float,tributary:bool)->float:
	var f:=1.
	for cross in FORD_X:f*=smoothstep(FORD_EXACT,FORD_FADE,absf(x-float(cross)))
	if tributary and x>=T.START-4. and x<=T.GROUND_END+4.:
		f*=smoothstep(T.BANK_MAX+4.,T.BANK_MAX+8.,absf(z-T.center(x)))
	return f
static func core_protected(x:float,z:float)->bool:
	# A 2m native post can belong to a triangle whose interior lies in
	# the channel. Conservative neighbouring-source check protects the
	# actual core's entire interpolated surface, not just wet post IDs.
	for dx in [-2.,0.,2.]:
		for dz in [-2.,0.,2.]:
			if M.river_distance(x+dx,z+dz,true,true,true)<CORE_LIMIT:return true
	return false
static func _wicklow(q:Vector2)->float:
	return WICKLOW.sample(clampf(q.x*.86-180.,-930.,950.),q.y*.94)
static func source_field(q:Vector2,source:OPW)->Vector3:
	# Published native OPW contours are sampled from actual verified
	# complete source patch bounds, without the broad hydrology mask.
	# High-pass and cross-bank derivative shape real local imperfections.
	var high:=0.;var slope:=0.;var total:=0.
	for spec:Dictionary in OPW.FIELD_SPECS:
		var local:=q-Vector2(spec.origin)
		var extent:Vector2=Vector2(float(spec.height-1),float(spec.width-1))*2. if bool(spec.transpose) else Vector2(float(spec.width-1),float(spec.height-1))*2.
		var margin:=minf(minf(local.x,local.y),minf(extent.x-local.x,extent.y-local.y))
		var weight:=smoothstep(8.,40.,margin)
		if weight<=0.:continue
		var id:=String(spec.id)
		var a:float=source.local_source_contour(id,local)
		var west:float=source.local_source_contour(id,local-Vector2(8.,0.))
		var east:float=source.local_source_contour(id,local+Vector2(8.,0.))
		var north:float=source.local_source_contour(id,local-Vector2(0.,8.))
		var south:float=source.local_source_contour(id,local+Vector2(0.,8.))
		if not is_finite(a+west+east+north+south):continue
		high+=(a-.25*(west+east+north+south))*weight
		slope+=(south-north)/16.*weight;total+=weight
	# Existing licensed GLO30 source gives genuine broader nonperiodic
	# fallback where no complete native field contour is available.
	var w0:=_wicklow(q);var w1:=_wicklow(q-Vector2(20.,0.));var w2:=_wicklow(q+Vector2(20.,0.))
	var w3:=_wicklow(q-Vector2(0.,20.));var w4:=_wicklow(q+Vector2(0.,20.))
	var fallback_high:float=(w0-.25*(w1+w2+w3+w4))*.06
	var fallback_slope:float=(w4-w3)/40.*.06
	if total<=0.:return Vector3(fallback_high,fallback_slope,0.)
	var mix_native:=clampf(total,0.,1.)
	return Vector3(lerpf(fallback_high,high/total,mix_native),lerpf(fallback_slope,slope/total,mix_native),mix_native)
static func ground(original:float,x:float,z:float,source:OPW,tributary:bool)->float:
	if x<=M.RIVER_START+25. or x>=M.river_render_end(true):return original
	var center:=M.river_center(x,true);var side:=signf(z-center)
	var width:=M.river_water_width(x,side,true,true,true)
	if width<.8:return original
	var dry_gap:=absf(z-center)-width
	if dry_gap<BANK_START or dry_gap>BANK_END:return original
	var weight:=guard(x,z,tributary)
	if weight<=0. or core_protected(x,z):return original
	var water_level:=M.river_level(x)
	if original<=water_level+.04:return original
	# Bank source measured local contour plus actual curvature class:
	# outside cut/scarp and inside broad low shelf and depositional bar.
	var field:=source_field(Vector2(x,z),source)
	var bend:=clampf(-side*M.river_curvature(x,true)/.016,-1.,1.)
	var outer:=maxf(0.,bend);var inner:=maxf(0.,-bend)
	var rough:=.22*tanh(field.x*2.7/.22)
	var cross:=clampf(side*field.y/.10,-1.,1.)
	var inner_shelf:float=-inner*(.30+.055*cross)*exp(-pow((dry_gap-3.3)/2.8,2.))
	var point_bar:float=inner*(.25-.07*cross)*exp(-pow((dry_gap-6.0)/2.9,2.))
	var cut:float=-outer*(.26+.04*cross)*exp(-pow((dry_gap-3.7)/2.2,2.))
	var scarp:float=outer*(.30+.07*cross)*exp(-pow((dry_gap-6.2)/2.25,2.))
	var texture:float=rough*exp(-pow((dry_gap-4.9)/3.9,2.))
	var envelope:=smoothstep(BANK_START,2.5,dry_gap)*(1.-smoothstep(8.5,BANK_END,dry_gap))
	var correction:=clampf(inner_shelf+point_bar+cut+scarp+texture,-LIMIT,LIMIT)*weight*envelope
	# Dry bank geometry only, no newly submerged source post.
	return maxf(water_level+.04,original+correction)
