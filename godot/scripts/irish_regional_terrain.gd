class_name IrishRegionalTerrain
extends RegionalTerrainScale
## Gentle kilometre-scale Wicklow-inspired first hillside. Source field is
## an adapted existing Copernicus GLO-30 reference, not a 1:1 real location.
## 1 m world units; open fan and naturally varied rolling grass shoulders.
const WICKLOW=preload("res://assets/elevation/wicklow_reference.tres")
const STARTER_REVIEW=preload("res://scripts/irish_starter_terrain_review.gd")
const MEADOWS=preload("res://scripts/irish_rolling_meadows.gd")
const OPW_FIELDS=preload("res://scripts/irish_opw_field_relief.gd")
const FAR_GEOM=preload("res://scripts/irish_far_geomorphology.gd")
const DINGLE=preload("res://scripts/irish_dingle_apron.gd")
const DINGLE_LAYERED=preload("res://scripts/irish_dingle_layered_uplands.gd")
var dingle_layered_apron_active:=false
var dingle_layered_apron_field:=DINGLE_LAYERED.new()
const GLACIAL=preload("res://scripts/irish_glacial_meadow_relief.gd")
const BROAD_LANDFORMS=preload("res://scripts/irish_broad_meadow_landforms.gd")
var broad_landforms_active:=false
var broad_saddles_active:=false
var broad_landforms_field:=BROAD_LANDFORMS.new()
const NEAR_LANDFORMS=preload("res://scripts/irish_near_meadow_landforms.gd")
var near_landforms_active:=false
const EARLY_DISTRICT=preload("res://scripts/irish_early_meadow_district.gd")
var early_district_active:=false
var early_energy_active:=false
const TRIBUTARY=preload("res://scripts/irish_meadow_tributary.gd")
const BANK_LANDFORMS=preload("res://scripts/irish_meadow_bank_landforms.gd")
var bank_landforms_active:=false
var tributary_active:=false
var glacial_meadow_active:=false
var dingle_apron_active:=false
var dingle_apron_field:=DINGLE.new()
var far_geomorph_active:=false
var far_geomorph_field:=FAR_GEOM.new()
var opw_field_relief=OPW_FIELDS.new()
var opw_field_relief_active:=false
var rolling_meadows_active:=false
var natural_banks_active:=false
var pool_riffle_active:=false
var lower_brook_active:=false
var meadow_pond_sites:Array[Dictionary]=[]
var starter_relief_active:=false
func configure(_index:int=0)->void:
	stage=0
	starter_relief_active=STARTER_REVIEW.allowed()
	rolling_meadows_active=MEADOWS.allowed()
	natural_banks_active=rolling_meadows_active and MEADOWS.natural_banks_allowed()
	pool_riffle_active=natural_banks_active and MEADOWS.pool_riffle_allowed()
	opw_field_relief=OPW_FIELDS.new()
	opw_field_relief_active=rolling_meadows_active and ExperimentalFeatures.runtime_requested(&"irish_opw_field_relief") and ExperimentalFeatures.unavailable_reason(&"irish_opw_field_relief").is_empty() and opw_field_relief.configure()
	lower_brook_active=pool_riffle_active and opw_field_relief_active and MEADOWS.lower_brook_allowed()
	glacial_meadow_active=opw_field_relief_active and GLACIAL.allowed()
	early_district_active=starter_relief_active and opw_field_relief_active and EARLY_DISTRICT.allowed()
	early_energy_active=early_district_active and EARLY_DISTRICT.energy_allowed()
	# Independent choices remain saved, but overlapping geography is never double-applied.
	near_landforms_active=starter_relief_active and opw_field_relief_active and not early_district_active and NEAR_LANDFORMS.allowed()
	tributary_active=lower_brook_active and TRIBUTARY.allowed()
	bank_landforms_active=lower_brook_active and BANK_LANDFORMS.allowed()
	broad_landforms_field=BROAD_LANDFORMS.new()
	var saddles_requested:=BROAD_LANDFORMS.saddles_allowed()
	broad_landforms_active=starter_relief_active and opw_field_relief_active and BROAD_LANDFORMS.allowed() and broad_landforms_field.prepare(saddles_requested)
	broad_saddles_active=broad_landforms_active and saddles_requested
	meadow_pond_sites.clear()
	minimum=Vector2(-160,-480)
	maximum=Vector2(1280,480)
	# Reconnect the previously qualified far source, whose v4 registry and
	# resource survived while the actual profile caller was lost. Its exact
	# mask is disjoint from the OPW central fields and all existing water.
	far_geomorph_active=rolling_meadows_active and FAR_GEOM.allowed()
	far_geomorph_field=FAR_GEOM.new()
	if far_geomorph_active:far_geomorph_field.prepare(minimum,maximum)
	dingle_apron_field=DINGLE.new()
	dingle_apron_active=rolling_meadows_active and DINGLE.allowed() and dingle_apron_field.configure()
	dingle_layered_apron_field=DINGLE_LAYERED.new()
	dingle_layered_apron_active=dingle_apron_active and DINGLE_LAYERED.allowed() and dingle_layered_apron_field.configure()
	finish_x=900.0
	drop=135.0
	valley_y=9.0
	branch_span=185.0
	coarse_noise.seed=13628
	coarse_noise.frequency=.007
	coarse_noise.fractal_octaves=3
	fine_noise.seed=19328
	fine_noise.frequency=.085
	fine_noise.fractal_octaves=2
	if rolling_meadows_active:
		for plan in MEADOWS.POND_PLANS:
			var p:Vector2=plan.center
			meadow_pond_sites.append({"center":p,"radii":plan.radii,"level":_dry_height(p.x,p.y)-.12})
func catchment(x:float,branch:int)->float:
	var t:=clampf((x+12.0)/(finish_x+12.0),0.0,1.3)
	var fan:=smoothstep(.055,.81,t)
	if branch==0:return -branch_span*fan+17.0*sin(t*PI*2.7)*fan
	if branch==1:return 22.0*sin(t*PI*2.3)*fan
	return branch_span*fan+24.0*sin(t*PI*1.9+1.4)*fan
func _dry_height(x:float,z:float)->float:
	var f:float=(x+12.0)/(finish_x+12.0)
	var t:=clampf(f,-.20,1.4)
	var main:=valley_y+drop*(1.0-.82*t-.18*smoothstep(.03,.94,t))
	var basin:=valley_y+pow((x-finish_x)/(maximum.x-finish_x),2.0)*23.0
	if x<finish_x:basin=valley_y+(finish_x-x)*.095
	var base:=lerpf(main,basin,smoothstep(.85,1.05,f))
	var fan:=smoothstep(.015,.22,f)
	var side_ratio:=absf(z)/maximum.y
	var broad:=coarse_noise.get_noise_2d(x,z)
	var channels:=0.0
	var ridge:=0.0
	for i in 3:
		channels+=exp(-pow((z-catchment(x,i))/53.0,2.0))
		if i<2:ridge+=exp(-pow((z-(catchment(x,i)+catchment(x,i+1))*.5)/47.0,2.0))
	var core:=smoothstep(.36,1.0,channels)
	# Existing real relief informs rolling lateral landforms but is scaled
	# to the gentle game hill rather than importing a steep survey ridge.
	var sx:=clampf(x*.86-180.0,-930.0,950.0)
	var source_delta:float=WICKLOW.sample(sx,z*.94)-WICKLOW.sample(sx,0.0)
	var source_relief:=12.0*tanh(source_delta*.034/12.0)
	var flank:float=(13.0*pow(side_ratio,1.5)+ridge*4.6-channels*2.1+source_relief*lerpf(1.0,.38,core)+broad*3.1)*fan
	# Much smaller near-field irregularities relative to the 360g
	# child's bicycle; no fake rail or speed boost down the easy lines.
	var fine:=fine_noise.get_noise_2d(x,z)*.105*lerpf(1.0,.24,core)*(.42+.58*fan)
	var original:float=base+flank+fine+authored_micro_relief(x,z,.024)
	if starter_relief_active:
		var extra:=STARTER_REVIEW.relief(x,z)
		if extra!=0.0:original+=extra
	if rolling_meadows_active:
		var authored_rolling:=MEADOWS.rolling(x,z,lower_brook_active)
		var rolling:=authored_rolling
		var periodic_weight:=1.
		if far_geomorph_active:
			var blend:=FAR_GEOM.weight(x,z)
			if blend>0.:
				rolling=lerpf(rolling,far_geomorph_field.sample(x,z),blend)
				periodic_weight=1.-blend
		original+=rolling
		if opw_field_relief_active:original+=opw_field_relief.correction(x,z,authored_rolling,lower_brook_active)
		if glacial_meadow_active:original+=GLACIAL.correction(x,z,opw_field_relief,lower_brook_active)
		if near_landforms_active:original+=NEAR_LANDFORMS.correction(x,z,opw_field_relief,lower_brook_active)
		if early_district_active:original+=EARLY_DISTRICT.correction(x,z,opw_field_relief,lower_brook_active,authored_rolling,early_energy_active)
		if broad_landforms_active:
			if broad_saddles_active and x>160. and x<420.:
				var native_weight:=opw_field_relief.replacement_weight(x,z,lower_brook_active) if opw_field_relief_active else 0.
				var remaining_periodic:=authored_rolling*maxf(0.,periodic_weight-native_weight)
				original+=broad_landforms_field.correction_saddles(x,z,lower_brook_active,tributary_active,remaining_periodic)
			else:original+=broad_landforms_field.correction(x,z,lower_brook_active,tributary_active)
	return original
func height(x:float,z:float)->float:
	var result:=_dry_height(x,z)
	if not rolling_meadows_active:return result
	result=MEADOWS.river_ground(result,x,z,natural_banks_active,pool_riffle_active,lower_brook_active)
	var p:=Vector2(x,z)
	for site in meadow_pond_sites:result=MEADOWS.pond_ground(result,p,site,natural_banks_active)
	if tributary_active:result=TRIBUTARY.ground(result,x,z)
	if bank_landforms_active:result=BANK_LANDFORMS.ground(result,x,z,opw_field_relief,tributary_active)
	return result
func meadow_water_site_at(x:float,z:float)->int:
	if not rolling_meadows_active:return -1
	var p:=Vector2(x,z)
	for i in meadow_pond_sites.size():
		var site:Dictionary=meadow_pond_sites[i]
		var center:Vector2=site.center;var radii:Vector2=site.radii
		var cutoff:=1.36 if natural_banks_active else 1.2
		if absf(p.x-center.x)>radii.x*cutoff or absf(p.y-center.y)>radii.y*cutoff:continue
		if MEADOWS.pond_distance(p,site,natural_banks_active)<1.02 and collision_height(x,z)<float(site.level)-.025:return i
	if MEADOWS.river_distance(x,z,natural_banks_active,pool_riffle_active,lower_brook_active)<1.0 and collision_height(x,z)<MEADOWS.river_level(x)-.025:return meadow_pond_sites.size()
	if tributary_active and TRIBUTARY.distance(x,z)<1.0 and collision_height(x,z)<TRIBUTARY.level(x)-.025:return meadow_pond_sites.size()+1
	return -1
func meadow_water_level(x:float,z:float)->float:
	var site:=meadow_water_site_at(x,z)
	if site<0:return -999.
	if tributary_active and site==meadow_pond_sites.size()+1:return TRIBUTARY.level(x)
	return MEADOWS.river_level(x) if site==meadow_pond_sites.size() else float(meadow_pond_sites[site].level)
func meadow_water_distance(x:float,z:float)->float:
	if not rolling_meadows_active:return 999.
	var d:=MEADOWS.river_distance(x,z,natural_banks_active,pool_riffle_active,lower_brook_active)
	for site in meadow_pond_sites:d=minf(d,MEADOWS.pond_distance(Vector2(x,z),site,natural_banks_active))
	if tributary_active:d=minf(d,TRIBUTARY.distance(x,z))
	return d
func meadow_pond_canonical_depth(x:float,z:float,site:Dictionary)->float:
	# Baked texture owns the exact natural contour plus collision-height bathymetry.
	# Outside the contour no water is drawn even if distant terrain is lower.
	if MEADOWS.pond_distance(Vector2(x,z),site,natural_banks_active)>=1.02:return 0.
	return maxf(0.,float(site.level)-collision_height(x,z))
func destination(p:Vector3)->int:
	if p.x<finish_x-55.0 or p.x>finish_x+190.0 or p.y>height(p.x,p.z)+3.0:return -1
	for branch in 3:
		if absf(p.z-catchment(p.x,branch))<75.0:return branch
	return -1
