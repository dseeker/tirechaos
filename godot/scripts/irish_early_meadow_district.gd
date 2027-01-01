class_name IrishEarlyMeadowDistrict
extends RefCounted
## Independently chosen whole initial field district, using actual complete
## OPW 2m native source contours at 1:1 horizontal metres. Fictional
## geographically inspired composite; source patches have measured native
## crest/hollow motifs, not route-conditioned target heights. Preserve the
## launch crown, x160 seam and entire existing physical water geography.
const OPW=preload("res://scripts/irish_opw_field_relief.gd")
const M=preload("res://scripts/irish_rolling_meadows.gd")
const SECTORS:=[
	{"id":"west_crest","world":Vector2(104.,-108.),"source":"suir_a","source_center":Vector2(134.,148.),"radii":Vector2(68.,86.),"angle_deg":-15.,"vertical_gain":1.25},
	{"id":"east_meadow_hollow","world":Vector2(96.,165.),"source":"west_e","source_center":Vector2(108.,108.),"radii":Vector2(62.,76.),"angle_deg":12.,"vertical_gain":1.5},
	{"id":"east_upper_shoulder","world":Vector2(126.,225.),"source":"suir_b","source_center":Vector2(408.,278.),"radii":Vector2(58.,72.),"angle_deg":0.,"vertical_gain":1.3},
	{"id":"central_field_hollow","world":Vector2(116.,-4.),"source":"donegal_f","source_center":Vector2(308.,52.),"radii":Vector2(44.,40.),"angle_deg":0.,"vertical_gain":1.6}
]
const LIMIT:=7.8
static func energy_allowed()->bool:
	return ExperimentalFeatures.runtime_requested(&"irish_early_meadow_energy_review") and ExperimentalFeatures.unavailable_reason(&"irish_early_meadow_energy_review").is_empty()
static func allowed()->bool:
	return ExperimentalFeatures.runtime_requested(&"irish_early_meadow_district") and ExperimentalFeatures.unavailable_reason(&"irish_early_meadow_district").is_empty()
static func guard(x:float,z:float,lower:bool)->float:
	if x<=44. or x>=160. or absf(z)>=260.:return 0.
	var weight:=smoothstep(44.,68.,x)*(1.-smoothstep(129.,160.,x))*(1.-smoothstep(235.,260.,absf(z)))
	var bank:=M.river_bank_extent(x,lower)+9.
	# Smooth upstream dry shoulder before the existing canonical origin.
	weight*=lerpf(1.,smoothstep(bank,bank+30.,absf(z-M.river_center(x,lower))),smoothstep(44.,M.RIVER_START,x))
	var q:=Vector2(x,z)
	for plan in M.POND_PLANS:
		var r:Vector2=plan.radii
		var d:=((q-Vector2(plan.center))/r).length()
		weight*=smoothstep(0.,36.,(d-4.6)*minf(r.x,r.y))
		if weight<=0.:return 0.
	return weight
static func correction(x:float,z:float,source:OPW,lower:bool,authored_rolling:float,energy_review:bool=false)->float:
	var protect:=guard(x,z,lower)
	if protect<=0.:return 0.
	var q:=Vector2(x,z);var total:=0.;var sum:=0.;var uncovered:=1.
	for s:Dictionary in SECTORS:
		var offset:=q-Vector2(s.world)
		var radii:Vector2=s.radii
		if absf(offset.x)>maxf(radii.x,radii.y) or absf(offset.y)>maxf(radii.x,radii.y):continue
		var local:=offset.rotated(-deg_to_rad(float(s.angle_deg)))
		var w:=1.-smoothstep(.15,1.,(local/radii).length())
		if w<=0.:continue
		var v:float=source.local_source_contour(String(s.source),Vector2(s.source_center)+local)
		if not is_finite(v):continue
		sum+=w*v*float(s.vertical_gain);total+=w;uncovered*=1.-w
	if total<=0.:return 0.
	# Replace the locally covered procedural undulation, not the existing
	# launch-grade envelope or the existing actual OPW high-detail layer.
	var correction:float=(sum/total-(authored_rolling-M.opening_landforms(x,z)))*(1.-uncovered)
	var result:=protect*clampf(correction,-LIMIT,LIMIT)
	# Geographic working pasture envelope, across the entire inner field,
	# not selected trajectories, targets, rays or launch angles. Preserve the
	# complete original source at the high outer flanks; continuous transition.
	if energy_review:result*=lerpf(.65,1.,smoothstep(120.,195.,absf(z)))
	return result
