class_name IrishMappedFieldPattern
extends RefCounted
## Actual CC BY 4.0 classified Wicklow field geometry, translated 1:1 into
## the fictional OPW meadow. Source classes only guide art. No terrain or score writes.
const ID:=&"irish_mapped_field_pattern_review"
const ROOT:="res://assets/irish_field_patchwork/"
const MINIMUM:=Vector2(-160,-480)
const MAXIMUM:=Vector2(1280,480)
const WIDTH:=720
const HEIGHT:=480
const CELL:=96.0
const RAW_CLASS_SHA:="75982de1d07662b43898741adf34f34e400dde45f135969ea7ac619cfd9d73bc"
const RAW_ROOT_SHA:="9c86d2e08124859a768fedb16c0522ca0f6bd5dda88abb818121f769c789a48c"
var world:Node3D
var field:RefCounted
var source_ok:=false
var classes:=PackedByteArray()
var roots:=PackedByteArray()
var rows_by_tile:Dictionary={}
var eligible_cells:Dictionary={}
var planned_roots:=0
var dry_eligible_roots:=0
var selected_roots:=0
var actual_source_neighbor_roots:=0
var actual_root_coverage:=0.0
var selected_crown_coverage:=0.0
var selected_field_types:Dictionary={}
var selected_component_cells:=0
var source_canopy_review:=false
var source_core_pixels:Dictionary={}
var support_rows_by_tile:Dictionary={}
var dry_support_candidates:=0
var actual_support_roots:=0
var actual_source_footprint_eligible:=0
var actual_source_footprint_covered:=0
var actual_source_footprint_coverage:=0.0

func _sha(data:PackedByteArray)->String:
	var ctx:=HashingContext.new();ctx.start(HashingContext.HASH_SHA256);ctx.update(data);return ctx.finish().hex_encode()
func _read(name:String,length:int,compressed_sha:String,raw_sha:String)->PackedByteArray:
	var data:=FileAccess.get_file_as_bytes(ROOT+name)
	if data.is_empty() or _sha(data)!=compressed_sha:return PackedByteArray()
	var result:=data.decompress(length,FileAccess.COMPRESSION_DEFLATE)
	return result if result.size()==length and _sha(result)==raw_sha else PackedByteArray()
func configure(land:Node3D,actual_field:RefCounted,build_geometry:bool=true)->bool:
	world=land;field=actual_field
	source_canopy_review=ExperimentalFeatures.runtime_requested(&"irish_mapped_hedge_canopy_review") and ExperimentalFeatures.unavailable_reason(&"irish_mapped_hedge_canopy_review").is_empty()
	if not ExperimentalFeatures.runtime_requested(ID) or not ExperimentalFeatures.unavailable_reason(ID).is_empty():return false
	classes=_read("classes.bin",345600,"686dee0dd1688e40e8f82e554213e40095133925969e0a9f33f3d7f614f81e87",RAW_CLASS_SHA)
	roots=_read("hedge_roots.bin",34755,"b62f06df9fd4a4674da9f674b8e6b003cbf10387d78dfed3d563586a821190bb",RAW_ROOT_SHA)
	if classes.size()!=345600 or roots.size()!=34755:return false
	if Vector2(field.minimum)!=MINIMUM or Vector2(field.maximum)!=MAXIMUM:return false
	for offset in range(0,roots.size(),5):
		var cell:=Vector2i(roots.decode_u16(offset),roots.decode_u16(offset+2))
		if _class_cell(cell)!=5:return false
		if build_geometry and source_canopy_review:source_core_pixels[cell]=int(roots[offset+4])
	if build_geometry:
		for offset in range(0,roots.size(),5):
			var cell:=Vector2i(roots.decode_u16(offset),roots.decode_u16(offset+2));var p:=_point(cell)
			planned_roots+=1
			if not _dry(p):continue
			var key:=_key(p);var rng:=RandomNumberGenerator.new();rng.seed=726134+cell.x*73856093+cell.y*19349663
			if not rows_by_tile.has(key):rows_by_tile[key]=[]
			rows_by_tile[key].append({"cell":cell,"p":p,"scale":rng.randf_range(.43,.58),"yaw":float(roots[offset+4])*PI/255.0+rng.randf_range(-.25,.25)})
			eligible_cells[cell]=p;dry_eligible_roots+=1
		if source_canopy_review:_prepare_source_canopy()
	source_ok=true
	return true
func _prepare_source_canopy()->void:
	# True classified footprint adjacent to the source skeleton; no off-class
	# generated hedge rows, no separate physical trees. Choose irregular
	# habitat clumps based on actual local source width and deterministic seed.
	var vigor:=FastNoiseLite.new();vigor.seed=416723;vigor.frequency=.026;vigor.fractal_octaves=3
	for z in HEIGHT:
		for x in WIDTH:
			var cell:=Vector2i(x,z)
			if _class_cell(cell)!=5 or source_core_pixels.has(cell):continue
			var neighbor_count:=0;var axis:=-1
			for i in range(-1,2):
				for j in range(-1,2):
					var q:=cell+Vector2i(i,j)
					if _class_cell(q)==5:neighbor_count+=1
					if axis<0 and source_core_pixels.has(q):axis=int(source_core_pixels[q])
			if neighbor_count<4 or axis<0:continue
			var p:=_point(cell)
			if not _dry(p):continue
			var rng:=RandomNumberGenerator.new();rng.seed=612731+cell.x*73856093+cell.y*19349663
			var probability:=clampf(.55+vigor.get_noise_2d(p.x,p.y)*.27,0.28,.78)
			if rng.randf()>probability:continue
			var key:=_key(p)
			if not support_rows_by_tile.has(key):support_rows_by_tile[key]=[]
			support_rows_by_tile[key].append({"cell":cell,"p":p,"scale":rng.randf_range(.35,.52),"yaw":float(axis)*PI/255.0+rng.randf_range(-.42,.42)})
			dry_support_candidates+=1

func _key(p:Vector2)->Vector2i:return Vector2i(floori(p.x/CELL),floori(p.y/CELL))
func _point(cell:Vector2i)->Vector2:return MINIMUM+(Vector2(cell)+Vector2(.5,.5))*2.0
func _cell(p:Vector2)->Vector2i:return Vector2i(floori((p.x-MINIMUM.x)*.5),floori((p.y-MINIMUM.y)*.5))
func _class_cell(c:Vector2i)->int:
	if c.x<0 or c.x>=WIDTH or c.y<0 or c.y>=HEIGHT:return 0
	return int(classes[c.y*WIDTH+c.x])
func class_at(p:Vector2)->int:return _class_cell(_cell(p)) if source_ok else 0
func _dry(p:Vector2)->bool:
	return field._dry(p) and not field._protected(p) and world.normal_at(p.x,p.y).y>=.78 and world.lake_distance(p.x,p.y)>1.30 and is_finite(world.surface_fx_height(p.x,p.y))
func _class_type(value:int)->int:
	if value in [1,4]:return 0
	if value==2:return 1
	if value==3:return 2
	return -1
func sample_field_type(p:Vector2)->Vector3:
	if not source_ok or not p.is_finite() or not Rect2(MINIMUM,MAXIMUM-MINIMUM).has_point(p) or world.in_lake(p.x,p.y):return Vector3.ZERO
	# Smooth actual class grass neighbourhood. Classified hedge, roads,
	# buildings, woodland and other classes cannot become painted dark lines.
	var weights:=Vector3.ZERO
	for z in range(-3,4):
		for x in range(-3,4):
			var q:=p+Vector2(x,z)*5.0;var kind:=_class_type(class_at(q))
			if kind<0:continue
			weights[kind]+=exp(-float(x*x+z*z)*.24)
	var total:=weights.x+weights.y+weights.z
	return weights/total if total>.00001 else Vector3.ZERO
func append(key:Vector2i,rows:Array[Dictionary],mosaic:Node3D)->void:
	for row in rows_by_tile.get(key,[]):
		var before:=rows.size();mosaic._append(rows,row.p,0,row.scale,row.yaw,false,true)
		if rows.size()>before:
			rows[-1]["corridor"]=true;rows[-1]["mapped_hedge_cell"]=row.cell
	# Source mapped rough and wet grass get varied flexible low herbs only;
	# actual current physical land and water decide all root seating.
	var rng:=RandomNumberGenerator.new();rng.seed=127283+key.x*73856093+key.y*19349663
	for i in 12:
		var p:=Vector2(key)*CELL+Vector2(rng.randf_range(3.0,CELL-3.0),rng.randf_range(3.0,CELL-3.0));var kind:=_class_type(class_at(p))
		if kind<1 or not _dry(p) or world.surface_kind(p.x,p.y)!="GRASS":continue
		var before:=rows.size();mosaic._append(rows,p,3,rng.randf_range(.55,1.08),rng.randf()*TAU,false,false)
		if rows.size()>before:rows[-1]["mapped_field_type"]=kind
func append_support(key:Vector2i,rows:Array[Dictionary],mosaic:Node3D)->void:
	if not source_canopy_review:return
	# The broad owner invokes this after original source, field-interior,
	# bank and existing-tree understorey rows, preserving every old root.
	for row in support_rows_by_tile.get(key,[]):
		var before:=rows.size();mosaic._append(rows,row.p,0,row.scale,row.yaw,false,true)
		if rows.size()>before:rows[-1]["corridor"]=true;rows[-1]["mapped_hedge_support_cell"]=row.cell

func measure_selected(selections:Dictionary)->void:
	var chosen:Dictionary={};var selected:Dictionary={};var companion:Dictionary={}
	for rows in selections.values():
		for row in rows:
			if row.has("mapped_field_type"):
				var kind:=str(row.mapped_field_type);selected_field_types[kind]=int(selected_field_types.get(kind,0))+1
			if row.has("mapped_hedge_support_cell"):
				companion[row.mapped_hedge_support_cell]={"p":row.p,"radius":float(row.radius)}
			if not row.has("mapped_hedge_cell"):continue
			var cell:Vector2i=row.mapped_hedge_cell;chosen[cell]=float(row.radius);selected[cell]=row.p
	selected_roots=chosen.size();actual_root_coverage=float(selected_roots)/maxf(1.0,dry_eligible_roots)
	var covered:=0
	for cell:Vector2i in eligible_cells:
		var p:Vector2=eligible_cells[cell];var has_cover:=false
		for x in range(-2,3):
			for z in range(-2,3):
				var q:=cell+Vector2i(x,z)
				if chosen.has(q) and p.distance_to(selected[q])<=float(chosen[q]):has_cover=true
		if has_cover:covered+=1
		if not chosen.has(cell):continue
		var has_neighbor:=false
		for x in range(-1,2):
			for z in range(-1,2):
				if x==0 and z==0:continue
				var q:=cell+Vector2i(x,z)
				if chosen.has(q) and p.distance_to(selected[q])<=float(chosen[cell])+float(chosen[q]):has_neighbor=true
		if has_neighbor:actual_source_neighbor_roots+=1
	selected_crown_coverage=float(covered)/maxf(1.0,dry_eligible_roots)
	selected_component_cells=selections.size()
	if source_canopy_review:
		actual_support_roots=companion.size()
		# Geometric footprint occupancy of exact classified source pixels.
		# Reflects source root canopy bounds, not a pixel/shadow claim.
		for z in HEIGHT:
			for x in WIDTH:
				var cell:=Vector2i(x,z)
				if _class_cell(cell)!=5:continue
				var p:=_point(cell)
				if not _dry(p):continue
				actual_source_footprint_eligible+=1
				var has_cover:=false
				for i in range(-2,3):
					for j in range(-2,3):
						var q:=cell+Vector2i(i,j)
						if chosen.has(q) and p.distance_to(selected[q])<=float(chosen[q]):has_cover=true
						if companion.has(q) and p.distance_to(companion[q].p)<=float(companion[q].radius):has_cover=true
				if has_cover:actual_source_footprint_covered+=1
		actual_source_footprint_coverage=float(actual_source_footprint_covered)/maxf(1.0,actual_source_footprint_eligible)
func snapshot()->Dictionary:
	return {"source_ok":source_ok,"source":"Tailte Éireann / EPA National Land Cover 2018 CC BY4.0, Wicklow crop E722040-723480 N709640-710600","class_raw_sha256":RAW_CLASS_SHA,"root_raw_sha256":RAW_ROOT_SHA,"source_cells":345600,"source_hedge_pixels":14880,"source_hedge_centers":6951,"source_hedge_components":74,"planned_roots":planned_roots,"actual_dry_eligible_roots":dry_eligible_roots,"actual_selected_roots":selected_roots,"actual_source_neighbor_roots":actual_source_neighbor_roots,"retained_eligible_root_fraction":actual_root_coverage,"retained_eligible_geometric_crown_fraction":selected_crown_coverage,"actual_selected_field_types":selected_field_types,"allocated_tiles":selected_component_cells,"physics_or_score_writes":0,"terrain_source_switch":false,"source_canopy_review":source_canopy_review,"dry_source_support_candidates":dry_support_candidates,"actual_selected_source_support_roots":actual_support_roots,"actual_class5_footprint_eligible_pixels":actual_source_footprint_eligible,"actual_class5_footprint_covered_pixels":actual_source_footprint_covered,"actual_class5_geometric_footprint_coverage":actual_source_footprint_coverage}
