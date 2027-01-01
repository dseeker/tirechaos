class_name IrishBroadMeadowLandforms
extends RefCounted
## Long coherent Dingle source crests, low broad valleys and asymmetric
## saddles, adapted as a fictional Irish game geography. Existing true OPW
## 2m native source detail remains underneath; Dingle source is native 30m,
## never claimed as a 2m survey. No path/launch/force input, no visual-only
## surface. Shared authoritative terrain and 2m collision mesh.
const DINGLE=preload("res://scripts/irish_dingle_apron.gd")
const M=preload("res://scripts/irish_rolling_meadows.gd")
const T=preload("res://scripts/irish_meadow_tributary.gd")
# These five independently screened actual source crops and world locations
# were selected from native source planar residuals, broad height/water maps,
# and editorial meadow references before testing any gameplay trajectory.
# Source centers are native original pixel indices, not a rescaled tiling.
const SECTORS:=[
	{"id":"west_first_hill","world":Vector2(278.,-190.),"source_uv":Vector2i(34,98),"source_radius":7,"radii":Vector2(150.,160.),"angle_deg":-18.,"gain":.50},
	{"id":"east_first_hill","world":Vector2(320.,230.),"source_uv":Vector2i(116,90),"source_radius":7,"radii":Vector2(168.,155.),"angle_deg":23.,"gain":.45},
	{"id":"central_meadow_hollow","world":Vector2(448.,-78.),"source_uv":Vector2i(44,12),"source_radius":7,"radii":Vector2(155.,113.),"angle_deg":-7.,"gain":.60},
	{"id":"lower_west_shoulder","world":Vector2(650.,-210.),"source_uv":Vector2i(12,90),"source_radius":7,"radii":Vector2(145.,140.),"angle_deg":-20.,"gain":.46},
	{"id":"lower_east_basin","world":Vector2(750.,270.),"source_uv":Vector2i(138,40),"source_radius":6,"radii":Vector2(150.,135.),"angle_deg":20.,"gain":.40}
]
const LIMIT:=15.
const STEP:=8.
const MINIMUM:=Vector2(160.,-384.)
const MAXIMUM:=Vector2(920.,384.)
var source:=DINGLE.new()
var filtered:=PackedFloat32Array()
var recipes:Array[Dictionary]=[]
var field:=PackedFloat32Array()
var coverage_field:=PackedFloat32Array()
var dims:=Vector2i.ZERO
var build_ms:=0.
static func saddles_allowed()->bool:
	return ExperimentalFeatures.runtime_requested(&"irish_broad_meadow_saddles") and ExperimentalFeatures.unavailable_reason(&"irish_broad_meadow_saddles").is_empty()
static func allowed()->bool:
	return ExperimentalFeatures.runtime_requested(&"irish_broad_meadow_landforms") and ExperimentalFeatures.unavailable_reason(&"irish_broad_meadow_landforms").is_empty()
static func guard(x:float,z:float,lower:bool,tributary:bool)->float:
	# Entire original launch crown and immediate playable collision tiles,
	# including their x160 shared world seam, are exactly unchanged across
	# all lateral coordinates. Broad long-wave changes only begin beyond.
	if x<=160. or x>=920. or absf(z)>=380.:return 0.
	var m:=smoothstep(160.,230.,x)*(1.-smoothstep(850.,920.,x))*(1.-smoothstep(320.,380.,absf(z)))
	# Keep all main brook beds, terminal marsh, natural dry bank surfaces,
	# existing ford shoulders and any separately added tributary intact.
	var river_bank:=M.river_bank_extent(x,lower)+18.
	m*=smoothstep(river_bank,river_bank+62.,absf(z-M.river_center(x,lower)))
	if m<=0.:return 0.
	if tributary:
		var envelope:=smoothstep(T.START-30.,T.START,x)*(1.-smoothstep(T.GROUND_END,T.GROUND_END+30.,x))
		if envelope>0.:
			var center:=T.center(clampf(x,T.START,T.END))
			m*=lerpf(1.,smoothstep(T.BANK_MAX+12.,T.BANK_MAX+65.,absf(z-center)),envelope)
	var q:=Vector2(x,z)
	for plan in M.POND_PLANS:
		var radii:Vector2=plan.radii
		var d:=((q-Vector2(plan.center))/radii).length()
		# Wide source shoulders ease naturally toward existing pond basins,
		# avoiding a second steep skirt on top of existing native terrain.
		m*=smoothstep(0.,100.,(d-4.6)*minf(radii.x,radii.y))
		if m<=0.:return 0.
	return m
static func metres_x()->float:return DINGLE.NATIVE_LAT_STEP*DINGLE.METRES_LAT
static func metres_z()->float:return DINGLE.NATIVE_LON_STEP*DINGLE.METRES_LON
func _fit_source(s:Dictionary)->Dictionary:
	var center:Vector2i=s.source_uv;var radius:int=s.source_radius
	var hsum:=0.;var xsum:=0.;var zsum:=0.;var xsq:=0.;var zsq:=0.;var count:=0
	for dy in range(-radius,radius+1):
		for dx in range(-radius,radius+1):
			var uv:=center+Vector2i(dx,dy)
			if uv.x<1 or uv.y<1 or uv.x>=DINGLE.WIDTH-1 or uv.y>=DINGLE.HEIGHT-1:return {}
			var h:=float(source.values[uv.y*DINGLE.WIDTH+uv.x]);var xx:=float(dy)*metres_x();var zz:=float(dx)*metres_z()
			hsum+=h;xsum+=h*xx;zsum+=h*zz;xsq+=xx*xx;zsq+=zz*zz;count+=1
	var r:=s.duplicate()
	r.plane=Vector3(hsum/float(count),xsum/xsq,zsum/zsq)
	r.native_posts=count
	return r
func _filter_source()->void:
	filtered.resize(source.values.size())
	for y in DINGLE.HEIGHT:
		for x in DINGLE.WIDTH:
			var sum:=0.
			for dy in range(-1,2):
				for dx in range(-1,2):
					var w:=float((2 if dx==0 else 1)*(2 if dy==0 else 1))
					sum+=w*source.values[clampi(y+dy,0,DINGLE.HEIGHT-1)*DINGLE.WIDTH+clampi(x+dx,0,DINGLE.WIDTH-1)]
			filtered[y*DINGLE.WIDTH+x]=sum/16.
func _filtered_at(uv:Vector2)->float:
	if uv.x<1. or uv.y<1. or uv.x>=DINGLE.WIDTH-2 or uv.y>=DINGLE.HEIGHT-2:return NAN
	var a:=Vector2i(uv.floor());var u:=uv.x-a.x;var v:=uv.y-a.y;var i:=a.y*DINGLE.WIDTH+a.x
	return lerpf(lerpf(filtered[i],filtered[i+1],u),lerpf(filtered[i+DINGLE.WIDTH],filtered[i+DINGLE.WIDTH+1],u),v)
func _sector_value(q:Vector2,s:Dictionary)->float:
	var radii:Vector2=s.radii;var offset:=q-Vector2(s.world)
	if absf(offset.x)>maxf(radii.x,radii.y) or absf(offset.y)>maxf(radii.x,radii.y):return 0.
	var local:=offset.rotated(-deg_to_rad(float(s.angle_deg)))
	var r:float=(local/radii).length()
	if r>=1.:return 0.
	var raw_uv:=Vector2(s.source_uv)+Vector2(local.y/metres_z(),local.x/metres_x())
	var h:=_filtered_at(raw_uv)
	if not is_finite(h):return 0.
	var plane:Vector3=s.plane
	var broad:=h-(plane.x+plane.y*local.x+plane.z*local.y)
	return (1.-smoothstep(.26,1.,r))*LIMIT*tanh(broad*float(s.gain)/LIMIT)
func shape(q:Vector2)->float:
	var sum:=0.
	for s in recipes:sum+=_sector_value(q,s)
	return clampf(sum,-LIMIT,LIMIT)
func _coverage(q:Vector2)->float:
	var uncovered:=1.
	for s:Dictionary in recipes:
		var radii:Vector2=s.radii
		var offset:=q-Vector2(s.world)
		if absf(offset.x)>maxf(radii.x,radii.y) or absf(offset.y)>maxf(radii.x,radii.y):continue
		var local:=offset.rotated(-deg_to_rad(float(s.angle_deg)))
		var r:float=(local/radii).length()
		if r>=1.:continue
		var raw_uv:=Vector2(s.source_uv)+Vector2(local.y/metres_z(),local.x/metres_x())
		if not is_finite(_filtered_at(raw_uv)):continue
		uncovered*=smoothstep(.26,1.,r)
	return 1.-uncovered
func prepare(include_saddles:bool=false)->bool:
	var started:=Time.get_ticks_usec()
	if not source.configure():return false
	_filter_source();recipes.clear()
	for s in SECTORS:
		var recipe:=_fit_source(s)
		if recipe.is_empty():return false
		recipes.append(recipe)
	dims=Vector2i((MAXIMUM-MINIMUM)/STEP)+Vector2i.ONE
	field.resize(dims.x*dims.y)
	for iz in dims.y:
		for ix in dims.x:field[iz*dims.x+ix]=shape(MINIMUM+Vector2(ix,iz)*STEP)
	coverage_field.clear()
	if include_saddles:
		coverage_field.resize(dims.x*dims.y)
		for iz in dims.y:
			for ix in dims.x:coverage_field[iz*dims.x+ix]=_coverage(MINIMUM+Vector2(ix,iz)*STEP)
	build_ms=float(Time.get_ticks_usec()-started)*.001
	return true
func correction(x:float,z:float,lower:bool,tributary:bool)->float:
	if field.is_empty():return 0.
	var m:=guard(x,z,lower,tributary)
	if m<=0.:return 0.
	var q:=((Vector2(x,z)-MINIMUM)/STEP).clamp(Vector2.ZERO,Vector2(dims-Vector2i.ONE))
	var a:=Vector2i(q.floor());var b:=Vector2i(mini(dims.x-1,a.x+1),mini(dims.y-1,a.y+1))
	return m*lerpf(lerpf(field[a.y*dims.x+a.x],field[a.y*dims.x+b.x],q.x-float(a.x)),lerpf(field[b.y*dims.x+a.x],field[b.y*dims.x+b.x],q.x-float(a.x)),q.y-float(a.y))
func correction_saddles(x:float,z:float,lower:bool,tributary:bool,remaining_periodic:float)->float:
	var original:=correction(x,z,lower,tributary)
	if x<=160. or x>=420. or coverage_field.is_empty():return original
	var m:=guard(x,z,lower,tributary)
	if m<=0.:return original
	var q:=((Vector2(x,z)-MINIMUM)/STEP).clamp(Vector2.ZERO,Vector2(dims-Vector2i.ONE))
	var a:=Vector2i(q.floor());var b:=Vector2i(mini(dims.x-1,a.x+1),mini(dims.y-1,a.y+1))
	var w:=lerpf(lerpf(coverage_field[a.y*dims.x+a.x],coverage_field[a.y*dims.x+b.x],q.x-float(a.x)),lerpf(coverage_field[b.y*dims.x+a.x],coverage_field[b.y*dims.x+b.x],q.x-float(a.x)),q.y-float(a.y))
	var envelope:=1.-smoothstep(340.,420.,x)
	# Geographic vertical adaptation in the first two broad source sectors:
	# retain true 1:1 horizontal Dingle crest/hollow, soften the positive
	# residual and partially remove preexisting periodic relief only where
	# native source coverage is available. Natural lowlands and water exact.
	# No source fitting to any tire path, target or observation.
	var gain:=.48 if original>=0. else .70
	return original+envelope*(original*(gain-1.)-remaining_periodic*w*m)
func diagnostics()->Dictionary:
	var rows:Array=[]
	for s in recipes:
		rows.append({"id":s.id,"world":[s.world.x,s.world.y],"source_uv":[s.source_uv.x,s.source_uv.y],"native_posts":s.native_posts,"plane":[s.plane.x,s.plane.y,s.plane.z],"source_center_filtered":_filtered_at(Vector2(s.source_uv)),"unprotected_center":shape(s.world),"raw_source_sha256":source.source_sha})
	return {"source_sha256":source.source_sha,"source_spacing_m":[metres_x(),metres_z()],"field_posts":field.size(),"build_ms":build_ms,"sectors":rows}
