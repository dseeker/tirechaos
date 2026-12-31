class_name IrishActualRiparianMargin
extends RefCounted
## Optional actual generic dry shore source. Works with every real current
## pond, brook and tributary through the MountainWorld water authority.
## Flexible low source foliage only; no geometry, collision or score writes.
const ID:=&"irish_actual_riparian_margin_review"
const DENSE_ID:=&"irish_riparian_dense_margin_review"
const DENSE_STEP:=.85
const DENSE_EXTRA_CAP:=1800
const DENSE_EXTRA_TRIANGLES:=420000
const NEAR_POND_ID:=&"irish_riparian_near_pond_review"
const CELL:=96.0
const STEP:=1.6
var world:Node3D
var mosaic:Node3D
var source_ok:=false
var near_pond_active:=false
var dense_active:=false
var dense_candidates:=0
var dense_accepted:=0
var dense_selected:=0
var dense_selected_by_water_site:Dictionary={}
var source_occupied_bank_bins:Dictionary={}
var moisture:=FastNoiseLite.new()
var candidates:=0
var accepted:=0
var selected:=0
var selected_by_water_site:Dictionary={}
var selected_by_role:Dictionary={}
var actual_max_source_root_height:=0.0
var source_tiles:=0

func configure(land:Node3D,owner:Node3D)->bool:
	world=land;mosaic=owner
	if not ExperimentalFeatures.runtime_requested(ID) or not ExperimentalFeatures.unavailable_reason(ID).is_empty():return false
	if not world.has_method("has_irish_meadow_water") or not world.has_irish_meadow_water():return false
	near_pond_active=ExperimentalFeatures.runtime_requested(NEAR_POND_ID) and ExperimentalFeatures.unavailable_reason(NEAR_POND_ID).is_empty()
	dense_active=ExperimentalFeatures.runtime_requested(DENSE_ID) and ExperimentalFeatures.unavailable_reason(DENSE_ID).is_empty()
	moisture.seed=280311;moisture.frequency=.08;moisture.fractal_octaves=3
	source_ok=true;return true
func _near_any_water(origin:Vector2)->bool:
	# Source generic normalized distance, conservative coarse screen before
	# dense root sampling. No assumptions about named water sites or width.
	for z in 24:
		for x in 24:
			var p:=origin+Vector2(x+.5,z+.5)*4.0
			if world.lake_distance(p.x,p.y)<4.0:return true
	return false
func _wet_neighbor(p:Vector2)->Dictionary:
	var height:float=world.surface_fx_height(p.x,p.y)
	## 0.5mm interior margin avoids native float32 root transform drift exceeding the precise 3.5m validity limit.
	for radius:float in [.8,1.4,2.2,3.0,3.4995]:
		var best:Dictionary={}
		for i in 12:
			var q:=p+Vector2.from_angle(float(i)*TAU/12.0)*radius
			var site:int=world.water_site_at(q.x,q.y)
			if site<0:continue
			var surface:float=world.water_surface_at(q.x,q.y)
			var rise:=height-surface
			if not is_finite(surface) or not is_finite(rise) or rise<-.015 or rise>1.55:continue
			best={"site":site,"distance":radius,"wet":q,"surface":surface,"height":rise};break
		if not best.is_empty():return best
	return {}
func append(key:Vector2i,rows:Array[Dictionary])->void:
	if not source_ok:return
	var origin:=Vector2(key)*CELL
	if not _near_any_water(origin):return
	source_tiles+=1
	var rng:=RandomNumberGenerator.new();rng.seed=712983+key.x*73856093+key.y*19349663
	for z in 60:
		for x in 60:
			var p:=origin+Vector2(float(x)+rng.randf_range(.15,.85),float(z)+rng.randf_range(.15,.85))*STEP
			var chance:=rng.randf();var selector:=rng.randf();var scale_value:=rng.randf();var yaw:=rng.randf()*TAU
			if p.x<48.0 or world.in_lake(p.x,p.y):continue
			var d:float=world.lake_distance(p.x,p.y)
			if d<.94 or d>1.55:continue
			if not mosaic.field._dry(p):continue
			var protected_flank:=p.x<160.0 and absf(p.y)<62.0
			if protected_flank and not near_pond_active:continue
			var wet:=_wet_neighbor(p)
			if wet.is_empty():continue
			# The broad launch fan exclusion accidentally swallowed true pond0.
			# Only the genuine pond site may bypass the visual broad flank rule.
			# x<48 remains protected; _append still checks actual dry footprint,
			# terrain slope and existing physical target/animal/tree clearance.
			if protected_flank and int(wet.site)!=0:continue
			var vigor:=.5+.5*moisture.get_noise_2d(p.x,p.y)
			var probability:=clampf(.42+.51*vigor-(.12 if d>1.38 else 0.0),.24,.92)
			if chance>probability:continue
			candidates+=1
			# True low sedge and meadow grasses dominate; sparse short reed
			# patches only beside actual close wet surface, never a tall wall.
			var role:=1 if selector<.65 else 3
			if selector>.94 and d<1.17 and float(wet.height)<.65:role=2
			var scale:=lerpf(.88,1.28,scale_value) if role==1 else (lerpf(.56,.91,scale_value) if role==3 else lerpf(.36,.54,scale_value))
			var before:=rows.size();mosaic._append(rows,p,role,scale,yaw,true)
			if rows.size()==before:continue
			rows[-1]["riparian_companion"]=true;rows[-1]["riparian_water_site"]=int(wet.site);rows[-1]["riparian_wet_point"]=wet.wet;rows[-1]["riparian_wet_distance_m"]=float(wet.distance);rows[-1]["riparian_ground_above_water_m"]=float(wet.height);rows[-1]["riparian_role"]=role
			accepted+=1
	if dense_active:_append_dense(key,origin,rows)

func _append_dense(key:Vector2i,origin:Vector2,rows:Array[Dictionary])->void:
	# Additional finer independent roots, never replace original source rows.
	# A softly varied moist micro-habitat patches low sedges more densely at
	# real shore; extensive reeds remain uncommon and leave clear banks.
	var rng:=RandomNumberGenerator.new();rng.seed=302579+key.x*73856093+key.y*19349663
	var across:=floori(CELL/DENSE_STEP)
	for z in across:
		for x in across:
			var p:=origin+Vector2(float(x)+rng.randf_range(.12,.88),float(z)+rng.randf_range(.12,.88))*DENSE_STEP
			var chance:=rng.randf();var selector:=rng.randf();var scale_value:=rng.randf();var yaw:=rng.randf()*TAU
			if p.x<48.0 or world.in_lake(p.x,p.y):continue
			var d:float=world.lake_distance(p.x,p.y)
			if d<.94 or d>1.55:continue
			if not mosaic.field._dry(p):continue
			var protected_flank:=p.x<160.0 and absf(p.y)<62.0
			if protected_flank and not near_pond_active:continue
			var wet:=_wet_neighbor(p)
			if wet.is_empty() or (protected_flank and int(wet.site)!=0):continue
			var patch:=.5+.5*moisture.get_noise_2d(p.x*1.6+79.,p.y*1.6-31.)
			var inner:=1.0-smoothstep(1.05,1.52,d)
			var probability:=clampf(.27+.67*patch+.15*inner,.20,.88)
			if chance>probability:continue
			dense_candidates+=1
			var role:=1 if selector<.65 else 3
			if selector>.94 and patch>.58 and d<1.17 and float(wet.height)<.65:role=2
			var scale:=lerpf(.72,1.30,scale_value) if role==1 else (lerpf(.52,.92,scale_value) if role==3 else lerpf(.35,.52,scale_value))
			var before:=rows.size();mosaic._append(rows,p,role,scale,yaw,true)
			if rows.size()==before:continue
			rows[-1]["riparian_companion"]=true;rows[-1]["riparian_dense_companion"]=true;rows[-1]["riparian_water_site"]=int(wet.site);rows[-1]["riparian_wet_point"]=wet.wet;rows[-1]["riparian_wet_distance_m"]=float(wet.distance);rows[-1]["riparian_ground_above_water_m"]=float(wet.height);rows[-1]["riparian_role"]=role
			dense_accepted+=1

func measure_selected(selections:Dictionary)->void:
	for rows in selections.values():
		for row in rows:
			if not bool(row.get("riparian_companion",false)):continue
			selected+=1
			var role:=str(row.riparian_role);var water:=str(row.riparian_water_site)
			selected_by_role[role]=int(selected_by_role.get(role,0))+1;selected_by_water_site[water]=int(selected_by_water_site.get(water,0))+1
			var wet:Vector2=row.riparian_wet_point
			var bin:=str(water)+":"+str(Vector2i(floori(wet.x),floori(wet.y)))
			source_occupied_bank_bins[bin]=true
			if bool(row.get("riparian_dense_companion",false)):
				dense_selected+=1;dense_selected_by_water_site[water]=int(dense_selected_by_water_site.get(water,0))+1
			actual_max_source_root_height=maxf(actual_max_source_root_height,float(row.riparian_ground_above_water_m))
func snapshot()->Dictionary:
	return {"source_ok":source_ok,"near_pond_active":near_pond_active,"dense_active":dense_active,"dense_candidates":dense_candidates,"dense_accepted":dense_accepted,"dense_selected":dense_selected,"dense_selected_water_sites":dense_selected_by_water_site,"actual_occupied_wet_neighbor_1m_bins":source_occupied_bank_bins.size(),"dense_extra_cap":DENSE_EXTRA_CAP,"dense_extra_triangle_cap":DENSE_EXTRA_TRIANGLES,"actual_source_tiles":source_tiles,"actual_dry_shore_candidates":candidates,"actual_accepted_source_rows":accepted,"actual_selected_roots":selected,"actual_selected_water_sites":selected_by_water_site,"actual_selected_roles":selected_by_role,"actual_max_dry_ground_above_water_m":actual_max_source_root_height,"physics_or_score_writes":0,"new_solid_bodies":0}
