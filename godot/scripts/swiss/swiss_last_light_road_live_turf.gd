extends Node3D
## Native visual-only source-mask botanical streaming. Immutable worker
## placement, authoritative main-thread terrain seats, reusable cell buffers.
const ROAD=preload("res://scripts/swiss/swiss_last_light_road_layout.gd")
const COVER=preload("res://scripts/swiss/swiss_last_light_measured_cover.gd")
const BLADES=preload("res://scripts/swiss/swiss_last_light_live_blades.gd")
const SHADOW_ENTER:=5.5
const SHADOW_EXIT:=8.5
const UPLOAD_POINTS:=256
const STEP:=.14
const CELL_STEPS:=60
const CELL:=STEP*CELL_STEPS
const NEAR:=12.5
const FAR:=30.0
const TOTAL_LIMIT:=18500
const RESIDENT_MAX:=84
const SLICE_USEC:=2500
const SLICE_POINTS:=160
var variants:Array[Mesh]=[]
var far_variants:Array[Mesh]=[]
var blade_source:Variant
var active_batches:=0
var near_shadow_batches:=0
var far_shadow_batches:=0
var info:Array[Dictionary]=[]
var world:SwissTerrain
var source_mask:Image
var mask_rgb:PackedByteArray
var reference_mask_rgb:=PackedByteArray()
var measured_cover:=false
var dense_low_cover:=false
var density_review_visible:=true
var visual_mask_sha:=ROAD.MASK_RAW_SHA
var source_revision:=""
var anchor:=Vector2.INF
var subject:=Vector2.INF
var desired:Dictionary={}
var resident:Dictionary={}
var waiting:Array[Dictionary]=[]
var worker:=Thread.new()
var requested_keys:Array[Vector2i]=[]
var pending:Dictionary={}
var active_count:=0
var triangles:=0
var near_count:=0
var grass_count:=0
var woodland_count:=0
var road_count:=0
var medium_count:=0
var min_height:=INF
var max_height:=0.
var max_width:=0.
var coverage_bounds:=Rect2()
var positions:PackedVector3Array=[]
var source_ready:=false
var up_to_date:=false
var max_build_slice_ms:=0.
var max_worker_ms:=0.
var cells_built:=0
var cells_reused:=0
var cell_activations:=0
var cell_retirements:=0
var cached_rows_reused:=0
var active_cells:=0
var snapshot_dirty:=false
var max_snapshot_slice_ms:=0.

func configure(w:SwissTerrain,force_reference:bool=false)->bool:
	world=w
	if not ROAD.mask_verified():return false
	if FileAccess.file_exists(ROAD.MASK):
		source_mask=Image.new()
		if source_mask.load(ProjectSettings.globalize_path(ROAD.MASK))!=OK:return false
	else:
		var tex:=load(ROAD.MASK) as Texture2D
		if tex==null:return false
		source_mask=tex.get_image()
		if source_mask.is_compressed() and source_mask.decompress()!=OK:return false
	if source_mask.get_size()!=Vector2i(1600,1600):return false
	source_mask.convert(Image.FORMAT_RGB8);mask_rgb=source_mask.get_data()
	if COVER.enabled() and not force_reference:
		reference_mask_rgb=mask_rgb
		var measured:=COVER.verified_image()
		if measured==null:return false
		source_mask=measured;mask_rgb=source_mask.get_data();measured_cover=true;visual_mask_sha=COVER.RAW_SHA
	dense_low_cover=measured_cover and "--swiss-last-light-source-dense-low-cover" in OS.get_cmdline_user_args()
	source_revision=_revision()
	blade_source=BLADES.new()
	if not blade_source.configure():return false
	variants=blade_source.near;far_variants=blade_source.far
	for i in variants.size():
		var box:AABB=blade_source.reference_boxes[i];var actual_box:=variants[i].get_aabb();var far_box:=far_variants[i].get_aabb()
		# Preserve exact former source tuft pivot/height, bound actual geometry
		# width including conservative opacity envelope padding.
		info.append({"anchor":Vector3(box.get_center().x,box.position.y,box.get_center().z),"height":box.size.y,"width":maxf(maxf(box.size.x,box.size.z),maxf(actual_box.size.x,actual_box.size.z)),"far_height":far_box.size.y,"far_width":maxf(far_box.size.x,far_box.size.z),"tris":variants[i].get_faces().size()/3,"far_tris":far_variants[i].get_faces().size()/3})
	source_ready=variants.size()==BLADES.VARIANTS and far_variants.size()==BLADES.VARIANTS
	set_process(source_ready);return source_ready

func _revision()->String:
	var physical:=ROAD.MASK_RAW_SHA+":"+str(world.last_light_surface.data_sha) if world.last_light_surface!=null else ROAD.MASK_RAW_SHA+":base"
	return (physical+":"+visual_mask_sha+(":low-cover" if dense_low_cover else "")) if measured_cover else physical
func role(p:Vector2)->Color:
	var pixel:=Vector2i(floori((p.x-ROAD.ORIGIN.x)*10.),floori((p.y-ROAD.ORIGIN.y)*10.))
	if not ROAD.contains(p):return Color(1.,0.,0.)
	return source_mask.get_pixel(pixel.x,pixel.y)
static func _jitter(x:int,z:int,salt:int)->float:
	var h:=posmod(x*73856093+z*19349663+salt*83492791,2147483647)
	h=((h^(h>>16))*0x45d9f3b)&0x7fffffff;h=((h^(h>>16))*0x45d9f3b)&0x7fffffff;h=(h^(h>>16))&0x7fffffff
	return float(h)/2147483647.
static func _worker_cells(keys:Array[Vector2i],rgb:PackedByteArray,revision:String,reference:PackedByteArray=PackedByteArray(),dense_low:bool=false)->Dictionary:
	# Pure immutable byte/grid work; no scene, world or server dependencies.
	var started:=Time.get_ticks_usec();var output:Array[Dictionary]=[]
	var measured:=not reference.is_empty()
	for key in keys:
		var near:Array[Array]=[];var far:Array[Array]=[];var extras:Array[Array]=[]
		var ranked_near:Array[Array]=[];var ranked_far:Array[Array]=[]
		var near_keys:=PackedInt64Array();var far_keys:=PackedInt64Array()
		var quota_near:=0;var quota_far:=0
		for z in range(key.y*CELL_STEPS,(key.y+1)*CELL_STEPS):
			for x in range(key.x*CELL_STEPS,(key.x+1)*CELL_STEPS):
				var p:=Vector2(float(x)+.13+.74*_jitter(x,z,1),float(z)+.13+.74*_jitter(x,z,2))*STEP
				if not ROAD.contains(p):continue
				var ix:=floori((p.x-ROAD.ORIGIN.x)*10.);var iz:=floori((p.y-ROAD.ORIGIN.y)*10.);var offset:=(iz*1600+ix)*3
				if offset<0 or offset+2>=rgb.size():continue
				var red:=float(rgb[offset])/255.;var green:=float(rgb[offset+1])/255.;var blue:=float(rgb[offset+2])/255.
				if red>.07:continue
				var draw:=_jitter(x,z,3);var probability:=clampf(green*.91+blue*.105,0.,.94)
				var far_row:=posmod(x,3)==0 and posmod(z,3)==0
				if measured:
					# Retain the former exact per-cell, per-LOD seat budget. Only
					# the within-cell source-evidence ranking changes; no new
					# road seats, geometry, objects or physical surface.
					var old_probability:=clampf(float(reference[offset+1])/255.*.91+float(reference[offset+2])/255.*.105,0.,.94)
					if draw<=old_probability:
						if far_row:quota_far+=1
						else:quota_near+=1
				else:
					if draw>probability:continue
				if measured:
					# Rank pure source placement only; expensive shape/height row
					# construction occurs only for selected budgeted winners.
					# Native packed integer sort instead of GDScript callbacks per
					# comparison. 12-bit stable within-cell tie index (3600 seats).
					var score:=floori(draw/maxf(.000001,probability)*1000000000.)*4096
					var ranked:Array=[x,z,p,green,green-float(reference[offset+1])/255.,float(reference[offset])/255.]
					if far_row:
						far_keys.append(score+ranked_far.size());ranked_far.append(ranked)
					else:
						near_keys.append(score+ranked_near.size());ranked_near.append(ranked)
				else:
					var row:=_placement_row(x,z,p,green)
					if far_row:far.append(row)
					else:near.append(row)
		if measured:
			far_keys.sort();near_keys.sort()
			for i in mini(quota_far,far_keys.size()):
				var winner:Array=ranked_far[far_keys[i]&4095];far.append(_placement_row(winner[0],winner[1],winner[2],winner[3]))
			for i in mini(quota_near,near_keys.size()):
				var winner:Array=ranked_near[near_keys[i]&4095];near.append(_placement_row(winner[0],winner[1],winner[2],winner[3]))
			if dense_low:
				# Additional short source blades only where the measured low
				# cover channel adds actual evidence beyond the former role mask.
				# Keep every original ranked seat, preserve far budget, bound
				# +25 percent per near cell / global existing 18,500 plants.
				var allowance:=mini(160,maxi(0,quota_near/4))
				for i in range(mini(quota_near,near_keys.size()),near_keys.size()):
					if extras.size()>=allowance:break
					var winner:Array=ranked_near[near_keys[i]&4095]
					if float(winner[4])<.18 or float(winner[5])!=0. or float(winner[3])<.23:continue
					var extra:=_placement_row(winner[0],winner[1],winner[2],winner[3])
					extra[2]=clampf(float(extra[2]),.055,.16)
					extras.append(extra)
		var far_count:=far.size();far.append_array(near);var base_count:=far.size();far.append_array(extras);output.append({"key":key,"rows":far,"far_count":far_count,"base_count":base_count,"revision":revision})
	return {"rows":output,"revision":revision,"worker_ms":float(Time.get_ticks_usec()-started)/1000.}
static func _placement_row(x:int,z:int,p:Vector2,green:float)->Array:
	var grass:=green>.35;var medium:=_jitter(x,z,7)<(.28 if grass else .055)
	var species:=6+mini(2,floori(_jitter(x,z,4)*3.)) if medium else mini(5,floori(_jitter(x,z,4)*6.))
	var h:=lerpf(.16,.29,_jitter(x,z,5)) if medium else (lerpf(.075,.16,_jitter(x,z,5)) if grass else lerpf(.045,.11,_jitter(x,z,5)))
	return [p,species,h,_jitter(x,z,6)*TAU,grass]
func _cell_distance(p:Vector2,key:Vector2i)->float:
	var origin:=Vector2(key)*CELL;return p.distance_to(p.clamp(origin,origin+Vector2.ONE*CELL))
func _cell_center(key:Vector2i)->Vector2:return (Vector2(key)+Vector2.ONE*.5)*CELL
func _desired_at(p:Vector2)->Dictionary:
	var result:Dictionary={}
	if not ROAD.contains(p):return result
	for z in range(floori((p.y-FAR)/CELL),ceili((p.y+FAR)/CELL)):
		for x in range(floori((p.x-FAR)/CELL),ceili((p.x+FAR)/CELL)):
			var k:=Vector2i(x,z);var origin:=Vector2(k)*CELL
			if origin.x>=ROAD.END.x or origin.y>=ROAD.END.y or origin.x+CELL<=ROAD.ORIGIN.x or origin.y+CELL<=ROAD.ORIGIN.y:continue
			if _cell_distance(p,k)>FAR:continue
			result[k]=0 if _cell_center(k).distance_to(p)<=NEAR+CELL*.3 else 1
	return result
func sync(pos:Vector3)->void:
	if not source_ready:return
	var center:=Vector2(pos.x,pos.z);subject=center
	if _revision()!=source_revision:
		_reset_cells();source_revision=_revision();anchor=Vector2.INF
	if anchor.is_finite() and center.distance_squared_to(anchor)<4.0:return
	anchor=center;desired=_desired_at(center);up_to_date=false;_refresh_visibility();_request_missing()
func _reset_cells()->void:
	for row in resident.values():row.node.queue_free()
	resident.clear();waiting.clear()
	if not pending.is_empty():pending.node.queue_free()
	pending.clear();snapshot_dirty=true
func _request_missing()->void:
	if worker.is_started() or not source_ready:return
	var missing:Array[Vector2i]=[]
	for k:Vector2i in desired:
		if resident.has(k) or requested_keys.has(k) or (not pending.is_empty() and pending.key==k):continue
		var queued:=false
		for row in waiting:
			if row.key==k:queued=true;break
		if not queued:missing.append(k)
	missing.sort_custom(func(a,b):return _cell_center(a).distance_squared_to(subject)<_cell_center(b).distance_squared_to(subject))
	if missing.is_empty():return
	requested_keys=missing.duplicate()
	var err:=worker.start(_worker_cells.bind(missing,mask_rgb,source_revision,reference_mask_rgb,dense_low_cover))
	if err!=OK:requested_keys.clear();push_error("Source turf placement worker could not start")
func _take_worker()->void:
	if not worker.is_started() or worker.is_alive():return
	var result:Variant=worker.wait_to_finish();requested_keys.clear()
	if not result is Dictionary or result.revision!=source_revision:return
	max_worker_ms=maxf(max_worker_ms,float(result.worker_ms))
	for row in result.rows:
		if not resident.has(row.key):waiting.append(row)
	_request_missing()
func _new_summary()->Dictionary:
	return {"points":[],"count":0,"triangles":0,"grass":0,"woodland":0,"road":0,"medium":0,"min_height":INF,"max_height":0.,"max_width":0.,"bounds":Rect2()}
func _add_summary(summary:Dictionary,point:Vector3,h:float,width:float,grass:bool,medium:bool,tris:int,road:bool)->void:
	var p:=Vector2(point.x,point.z)
	if int(summary.count)==0:summary.bounds=Rect2(p,Vector2.ZERO)
	else:summary.bounds=summary.bounds.expand(p)
	summary.points.append(point);summary.count+=1;summary.triangles+=tris
	if grass:summary.grass+=1
	else:summary.woodland+=1
	if medium:summary.medium+=1
	if road:summary.road+=1
	summary.min_height=minf(float(summary.min_height),h);summary.max_height=maxf(float(summary.max_height),h);summary.max_width=maxf(float(summary.max_width),width)
func _next_cell()->void:
	if not pending.is_empty() or waiting.is_empty():return
	waiting.sort_custom(func(a,b):return _cell_center(a.key).distance_squared_to(subject)<_cell_center(b.key).distance_squared_to(subject))
	while not waiting.is_empty():
		var row:Dictionary=waiting.pop_front()
		if resident.has(row.key) or row.revision!=source_revision or not desired.has(row.key):continue
		var key:Vector2i=row.key
		# One deterministic photographed tuft variant per spatial cell. All
		# individual source placement seeds / heights / yaws remain unchanged.
		var variant:=posmod(key.x*73856093+key.y*19349663,variants.size())
		pending={"key":key,"rows":row.rows,"far_count":row.far_count,"base_count":row.base_count,"base_uploaded":0,"revision":row.revision,"index":0,"variant":variant,"near_transforms":[],"far_transforms":[],"near_summary":_new_summary(),"far_summary":_new_summary(),"node":Node3D.new(),"near_node":null,"far_node":null,"upload_index":0,"upload_progress":0,"upload_node":null}
		pending.node.name="LiveBladeCell_%s"%str(key);pending.node.visible=false;add_child(pending.node);return

func _seat_slice(started:int)->void:
	if pending.is_empty():return
	if pending.revision!=source_revision or not desired.has(pending.key):pending.node.queue_free();pending.clear();return
	var rows:Array=pending.rows;var n:=0
	while int(pending.index)<rows.size() and n<SLICE_POINTS and Time.get_ticks_usec()-started<SLICE_USEC:
		var i:int=pending.index;pending.index+=1;n+=1
		var row:Array=rows[i];var p:Vector2=row[0];var medium:bool=int(row[1])>=6;var h:float=row[2];var idx:int=pending.variant
		var scale:=h/float(info[idx].height)
		# Keep the measured source-derived tuft footprint plausible as the
		# longer role reaches .29m: no oversized radial grass bundles and
		# no reintroducing giant verge obstacles. Same source seat and height.
		var width_limit:=lerpf(.20,.30,clampf((h-.06)/.23,0.,1.))
		var horizontal:=minf(scale,width_limit/maxf(.001,float(info[idx].width)))
		var basis:=Basis(Vector3.UP,float(row[3])).scaled(Vector3(horizontal,scale,horizontal))
		var y:=world.height(p.x,p.y)
		if not is_finite(y):continue
		var rootp:=Vector3(p.x,y,p.y);var transform:=Transform3D(basis,rootp-basis*info[idx].anchor)
		pending.near_transforms.append(transform)
		if i<int(pending.base_count):pending.base_uploaded+=1
		var is_far:=i<int(pending.far_count)
		if is_far:pending.far_transforms.append(transform)
		var road:=role(p).r>.07
		_add_summary(pending.near_summary,rootp,h,float(info[idx].width)*horizontal,bool(row[4]),medium,int(info[idx].tris),road)
		if is_far:_add_summary(pending.far_summary,rootp,float(info[idx].far_height)*scale,float(info[idx].far_width)*horizontal,bool(row[4]),medium,int(info[idx].far_tris),road)
	if int(pending.index)<rows.size():return
	# Only two cached buffers per whole spatial cell (near or far visible).
	# Upload bounded chunks, never sync-write thousands of transforms in one frame.
	while int(pending.upload_index)<2 and Time.get_ticks_usec()-started<SLICE_USEC:
		var tier:int=pending.upload_index;var idx:int=pending.variant
		var transforms:Array=pending.near_transforms if tier==0 else pending.far_transforms
		if transforms.is_empty():pending.upload_index+=1;continue
		if pending.upload_node==null:
			var node:=MultiMeshInstance3D.new();node.name="PhotometricLiveBladeNear" if tier==0 else "PhotometricLiveBladeFar"
			var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=variants[idx] if tier==0 else far_variants[idx];mm.instance_count=transforms.size()
			node.multimesh=mm;node.visible=false;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;pending.node.add_child(node);pending.upload_node=node
		var uploaded:=0
		while int(pending.upload_progress)<transforms.size() and uploaded<UPLOAD_POINTS and Time.get_ticks_usec()-started<SLICE_USEC:
			var j:int=pending.upload_progress;pending.upload_node.multimesh.set_instance_transform(j,transforms[j]);pending.upload_progress+=1;uploaded+=1
		if int(pending.upload_progress)<transforms.size():return
		pending["near_node" if tier==0 else "far_node"]=pending.upload_node;pending.upload_node=null;pending.upload_progress=0;pending.upload_index+=1
	if int(pending.upload_index)<2:return
	var key:Vector2i=pending.key
	pending.near_summary.points=PackedVector3Array(pending.near_summary.points);pending.far_summary.points=PackedVector3Array(pending.far_summary.points)
	resident[key]={"node":pending.node,"near_node":pending.near_node,"far_node":pending.far_node,"near_summary":pending.near_summary,"far_summary":pending.far_summary,"base_count":pending.base_uploaded,"revision":source_revision,"tier":-1,"shadow":false,"activated":false,"last_touch":Time.get_ticks_msec()}
	pending.clear();cells_built+=1;_refresh_visibility()

func _refresh_visibility()->void:
	var keys:Array[Vector2i]=[]
	for k:Vector2i in desired:keys.append(k)
	keys.sort_custom(func(a,b):return _cell_center(a).distance_squared_to(subject)<_cell_center(b).distance_squared_to(subject))
	var count:=0;var allowed:Dictionary={}
	for k in keys:
		if not resident.has(k):continue
		var row:Dictionary=resident[k];var tier:int=desired[k];var total:int=row.near_summary.count if tier==0 else row.far_summary.count
		if count+total>TOTAL_LIMIT:tier=1;total=int(row.far_summary.count)
		if count+total>TOTAL_LIMIT:continue
		allowed[k]=tier;count+=total
	for k in resident:
		var row:Dictionary=resident[k];var tier:int=allowed.get(k,-1)
		# Short blades cast near shadows only, with hysteresis so camera/tire
		# movement cannot toggle the same shadow cell every boundary frame.
		var shadow:bool=tier==0 and is_instance_valid(row.near_node) and _cell_distance(subject,k)<(SHADOW_EXIT if bool(row.shadow) else SHADOW_ENTER)
		if int(row.tier)==tier and bool(row.shadow)==shadow:continue
		if int(row.tier)!=tier:
			if int(row.tier)<0 and tier>=0:cell_activations+=1
			if int(row.tier)>=0 and tier<0:cell_retirements+=1
			if tier>=0 and bool(row.activated):cells_reused+=1;cached_rows_reused+=int(row.near_summary.count)
			if tier>=0:row.activated=true
		row.tier=tier;row.shadow=shadow;row.node.visible=tier>=0;row.last_touch=Time.get_ticks_msec()
		if is_instance_valid(row.near_node):
			row.near_node.visible=tier==0
			row.near_node.multimesh.visible_instance_count=-1 if density_review_visible else mini(int(row.base_count),row.near_node.multimesh.instance_count)
			row.near_node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if is_instance_valid(row.far_node):
			row.far_node.visible=tier==1
			row.far_node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		resident[k]=row;snapshot_dirty=true
	if resident.size()>RESIDENT_MAX:
		var old:Array[Vector2i]=[]
		for k:Vector2i in resident:
			if int(resident[k].tier)<0:old.append(k)
		old.sort_custom(func(a,b):return int(resident[a].last_touch)<int(resident[b].last_touch))
		for k in old:
			if resident.size()<=RESIDENT_MAX:break
			resident[k].node.queue_free();resident.erase(k)
func _snapshot_active()->void:
	var started:=Time.get_ticks_usec()
	active_count=0;triangles=0;near_count=0;grass_count=0;woodland_count=0;road_count=0;medium_count=0;min_height=INF;max_height=0.;max_width=0.;coverage_bounds=Rect2();positions.clear();active_cells=0;active_batches=0;near_shadow_batches=0;far_shadow_batches=0
	var keys:Array=resident.keys();keys.sort_custom(func(a,b):return a.x<b.x or (a.x==b.x and a.y<b.y))
	for k in keys:
		var row:Dictionary=resident[k];var tier:int=row.tier
		if tier<0:continue
		active_cells+=1
		var node:Variant=row.near_node if tier==0 else row.far_node
		if is_instance_valid(node) and node.visible and node.multimesh.instance_count>0:
			active_batches+=1
			if node.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				if tier==0:near_shadow_batches+=1
				else:far_shadow_batches+=1
		var summary:Dictionary=row.near_summary if tier==0 else row.far_summary
		positions.append_array(summary.points)
		if active_count==0:coverage_bounds=summary.bounds
		elif int(summary.count)>0:coverage_bounds=coverage_bounds.merge(summary.bounds)
		active_count+=int(summary.count);triangles+=int(summary.triangles)
		if tier==0:near_count+=int(summary.count)
		grass_count+=int(summary.grass);woodland_count+=int(summary.woodland);road_count+=int(summary.road);medium_count+=int(summary.medium)
		min_height=minf(min_height,float(summary.min_height));max_height=maxf(max_height,float(summary.max_height));max_width=maxf(max_width,float(summary.max_width))
	snapshot_dirty=false;max_snapshot_slice_ms=maxf(max_snapshot_slice_ms,float(Time.get_ticks_usec()-started)/1000.)
func _process(_delta:float)->void:
	if not source_ready:return
	var t:=Time.get_ticks_usec();_take_worker();_next_cell();_seat_slice(t)
	max_build_slice_ms=maxf(max_build_slice_ms,float(Time.get_ticks_usec()-t)/1000.);_request_missing()
	var complete:=not worker.is_started() and pending.is_empty() and waiting.is_empty()
	for k in desired:
		if not resident.has(k):complete=false;break
	up_to_date=complete
	if snapshot_dirty and complete:_snapshot_active()
func set_density_review_visible(enabled:bool)->void:
	density_review_visible=enabled
	for row in resident.values():
		if is_instance_valid(row.near_node):row.near_node.multimesh.visible_instance_count=-1 if enabled else mini(int(row.base_count),row.near_node.multimesh.instance_count)

func density_root_witness()->Dictionary:
	var roots:Array=[]
	var total:=0
	var max_cell:=0
	for key in resident:
		var row:Dictionary=resident[key]
		if int(row.tier)!=0:continue
		var b:int=row.base_count
		var points:PackedVector3Array=row.near_summary.points
		var extras:=maxi(0,points.size()-b)
		total+=extras;max_cell=maxi(max_cell,extras)
		for j in range(b,points.size()):
			roots.append(LabTrace.vec(points[j]))
	return {"enabled":dense_low_cover,"actual_near_extra_roots":total,"max_extra_per_cell":max_cell,"root_samples":roots,"physical_colliders":0,"actual_global_root_cap":TOTAL_LIMIT}

func settled()->bool:return source_ready and up_to_date
func snapshot()->Dictionary:
	if snapshot_dirty:_snapshot_active()
	return {"ready":source_ready,"source_variants":variants.size()+far_variants.size(),"source_photo_blades":7,"source_alpha_lod":true,"triangles_per_leaf":8,"source_lost_opaque_pixels":int(blade_source.lod_manifest.lost_original_opaque_pixels) if blade_source!=null else -1,"source_foreign_opaque_pixels":int(blade_source.lod_manifest.foreign_opaque_pixels) if blade_source!=null else -1,"near_blades_per_tuft":BLADES.NEAR_BLADES,"far_blades_per_tuft":BLADES.FAR_BLADES,"authored_curved_source_blades":true,"source_3d_scan":false,"source_zip_sha":str(blade_source.manifest.source_zip_sha256) if blade_source!=null else "","active_batches":active_batches,"near_shadow_batches":near_shadow_batches,"far_shadow_batches":far_shadow_batches,"instances":active_count,"triangles":triangles,"near_instances":near_count,"grass_role_instances":grass_count,"woodland_role_instances":woodland_count,"road_role_instances":road_count,"medium_source_instances":medium_count,"min_height_m":min_height if is_finite(min_height) else 0.,"max_height_m":max_height,"max_width_m":max_width,"bounds_m":[coverage_bounds.position.x,coverage_bounds.position.y,coverage_bounds.size.x,coverage_bounds.size.y],"grid_m":STEP,"cell_m":CELL,"source_mask_sha":ROAD.MASK_RAW_SHA,"visual_mask_sha":visual_mask_sha,"measured_cover_enabled":measured_cover,"source_revision":source_revision,"physical_colliders":0,"up_to_date":up_to_date,"resident_cells":resident.size(),"active_cells":active_cells,"desired_cells":desired.size(),"cells_built":cells_built,"cells_reused":cells_reused,"cached_rows_reused":cached_rows_reused,"cell_activations":cell_activations,"cell_retirements":cell_retirements,"worker_peak_ms":max_worker_ms,"main_build_slice_peak_ms":max_build_slice_ms,"main_snapshot_slice_peak_ms":max_snapshot_slice_ms}
func _exit_tree()->void:
	if worker.is_started():worker.wait_to_finish()
