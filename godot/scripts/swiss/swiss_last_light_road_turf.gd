extends Node3D
## Native visual-only source-mask botanical streaming. Immutable worker
## placement, authoritative main-thread terrain seats, reusable cell buffers.
const ROAD=preload("res://scripts/swiss/swiss_last_light_road_layout.gd")
const MESH_PATH="res://assets/irish_surface/grass_medium_01.glb"
const COLOR_PATH="res://assets/models/upland_ground/grass_medium_01_padded_color.png"
const NORMAL_PATH="res://assets/irish_surface/grass_medium_01_normal.jpg"
const ARM_PATH="res://assets/irish_surface/grass_medium_01_orm.jpg"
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
var info:Array[Dictionary]=[]
var world:SwissTerrain
var source_mask:Image
var mask_rgb:PackedByteArray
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

func configure(w:SwissTerrain)->bool:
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
	source_mask.convert(Image.FORMAT_RGB8);mask_rgb=source_mask.get_data();source_revision=_revision()
	var packed:=load(MESH_PATH) as PackedScene
	if packed==null:return false
	var source:=packed.instantiate()
	var mat:=ShaderMaterial.new();mat.shader=preload("res://shaders/swiss_last_light_road_turf.gdshader")
	mat.set_shader_parameter("plant_color",load(COLOR_PATH));mat.set_shader_parameter("plant_normal",load(NORMAL_PATH));mat.set_shader_parameter("plant_arm",load(ARM_PATH))
	for name in ["tiny_a","tiny_b","tiny_c","tiny_d","tiny_e","tiny_f","tall_a","tall_b","tall_c"]:
		for mi:MeshInstance3D in source.find_children("*","MeshInstance3D",true,false):
			if str(mi.name)!=name or mi.mesh==null:continue
			var m:=mi.mesh.duplicate() as Mesh
			for i in m.get_surface_count():m.surface_set_material(i,mat)
			var box:=m.get_aabb()
			if box.size.y<.03 or box.size.y>.34:continue
			variants.append(m)
			var face_count:=0
			for i in m.get_surface_count():
				var a:=m.surface_get_arrays(i);face_count+=(a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX]!=null else a[Mesh.ARRAY_VERTEX].size())/3
			info.append({"anchor":Vector3(box.get_center().x,box.position.y,box.get_center().z),"height":box.size.y,"width":maxf(box.size.x,box.size.z),"tris":face_count,"name":name})
	source.free();source_ready=variants.size()==9;set_process(source_ready);return source_ready

func _revision()->String:
	return ROAD.MASK_RAW_SHA+":"+str(world.last_light_surface.data_sha) if world.last_light_surface!=null else ROAD.MASK_RAW_SHA+":base"
func role(p:Vector2)->Color:
	var pixel:=Vector2i(floori((p.x-ROAD.ORIGIN.x)*10.),floori((p.y-ROAD.ORIGIN.y)*10.))
	if not ROAD.contains(p):return Color(1.,0.,0.)
	return source_mask.get_pixel(pixel.x,pixel.y)
static func _jitter(x:int,z:int,salt:int)->float:
	var h:=posmod(x*73856093+z*19349663+salt*83492791,2147483647)
	h=((h^(h>>16))*0x45d9f3b)&0x7fffffff;h=((h^(h>>16))*0x45d9f3b)&0x7fffffff;h=(h^(h>>16))&0x7fffffff
	return float(h)/2147483647.
static func _worker_cells(keys:Array[Vector2i],rgb:PackedByteArray,revision:String)->Dictionary:
	# Pure immutable byte/grid work; no scene, world or server dependencies.
	var started:=Time.get_ticks_usec();var output:Array[Dictionary]=[]
	for key in keys:
		var near:Array[Array]=[];var far:Array[Array]=[]
		for z in range(key.y*CELL_STEPS,(key.y+1)*CELL_STEPS):
			for x in range(key.x*CELL_STEPS,(key.x+1)*CELL_STEPS):
				var p:=Vector2(float(x)+.13+.74*_jitter(x,z,1),float(z)+.13+.74*_jitter(x,z,2))*STEP
				if not ROAD.contains(p):continue
				var ix:=floori((p.x-ROAD.ORIGIN.x)*10.);var iz:=floori((p.y-ROAD.ORIGIN.y)*10.);var offset:=(iz*1600+ix)*3
				if offset<0 or offset+2>=rgb.size():continue
				var red:=float(rgb[offset])/255.;var green:=float(rgb[offset+1])/255.;var blue:=float(rgb[offset+2])/255.
				if red>.07 or _jitter(x,z,3)>clampf(green*.91+blue*.105,0.,.94):continue
				var grass:=green>.35;var medium:=_jitter(x,z,7)<(.28 if grass else .055)
				var species:=6+mini(2,floori(_jitter(x,z,4)*3.)) if medium else mini(5,floori(_jitter(x,z,4)*6.))
				var h:=lerpf(.16,.29,_jitter(x,z,5)) if medium else (lerpf(.075,.16,_jitter(x,z,5)) if grass else lerpf(.045,.11,_jitter(x,z,5)))
				var row:Array=[p,species,h,_jitter(x,z,6)*TAU,grass]
				if posmod(x,3)==0 and posmod(z,3)==0:far.append(row)
				else:near.append(row)
		far.append_array(near);output.append({"key":key,"rows":far,"far_count":far.size()-near.size(),"revision":revision})
	return {"rows":output,"revision":revision,"worker_ms":float(Time.get_ticks_usec()-started)/1000.}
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
	var err:=worker.start(_worker_cells.bind(missing,mask_rgb,source_revision))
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
		var groups:Array=[];var far_counts:Array[int]=[]
		for m in variants:groups.append([]);far_counts.append(0)
		pending={"key":row.key,"rows":row.rows,"far_count":row.far_count,"revision":row.revision,"index":0,"groups":groups,"far_counts":far_counts,"near_summary":_new_summary(),"far_summary":_new_summary(),"node":Node3D.new(),"batches":[],"upload_index":0}
		pending.node.name="SourceTurfCell_%s"%str(row.key);pending.node.visible=false;add_child(pending.node);return
func _seat_slice(started:int)->void:
	if pending.is_empty():return
	if pending.revision!=source_revision or not desired.has(pending.key):pending.node.queue_free();pending.clear();return
	var rows:Array=pending.rows;var n:=0
	while int(pending.index)<rows.size() and n<SLICE_POINTS and Time.get_ticks_usec()-started<SLICE_USEC:
		var i:int=pending.index;pending.index+=1;n+=1
		var row:Array=rows[i];var p:Vector2=row[0];var idx:int=row[1];var h:float=row[2]
		var scale:=h/float(info[idx].height);var basis:=Basis(Vector3.UP,float(row[3])).scaled(Vector3.ONE*scale)
		var y:=world.height(p.x,p.y)
		if not is_finite(y):continue
		var rootp:=Vector3(p.x,y,p.y);pending.groups[idx].append(Transform3D(basis,rootp-basis*info[idx].anchor))
		var is_far:=i<int(pending.far_count)
		if is_far:pending.far_counts[idx]+=1
		var road:=role(p).r>.07
		_add_summary(pending.near_summary,rootp,h,float(info[idx].width)*scale,bool(row[4]),idx>=6,int(info[idx].tris),road)
		if is_far:_add_summary(pending.far_summary,rootp,h,float(info[idx].width)*scale,bool(row[4]),idx>=6,int(info[idx].tris),road)
	if int(pending.index)<rows.size():return
	while int(pending.upload_index)<variants.size() and Time.get_ticks_usec()-started<SLICE_USEC:
		var idx:int=pending.upload_index;pending.upload_index+=1
		var transforms:Array=pending.groups[idx]
		if transforms.is_empty():continue
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=variants[idx];mm.instance_count=transforms.size()
		for j in transforms.size():mm.set_instance_transform(j,transforms[j])
		var node:=MultiMeshInstance3D.new();node.name="NativeSourceTurf_"+str(info[idx].name);node.multimesh=mm;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON;pending.node.add_child(node)
		pending.batches.append({"node":node,"far":int(pending.far_counts[idx]),"near":transforms.size()})
	if int(pending.upload_index)<variants.size():return
	var key:Vector2i=pending.key
	pending.near_summary.points=PackedVector3Array(pending.near_summary.points);pending.far_summary.points=PackedVector3Array(pending.far_summary.points)
	resident[key]={"node":pending.node,"batches":pending.batches,"near_summary":pending.near_summary,"far_summary":pending.far_summary,"revision":source_revision,"tier":-1,"activated":false,"last_touch":Time.get_ticks_msec()}
	pending.clear();cells_built+=1;_refresh_visibility()
func _refresh_visibility()->void:
	var keys:Array[Vector2i]=[]
	for k:Vector2i in desired:keys.append(k)
	keys.sort_custom(func(a,b):return _cell_center(a).distance_squared_to(subject)<_cell_center(b).distance_squared_to(subject))
	var count:=0;var allowed:Dictionary={}
	for k in keys:
		if not resident.has(k):continue
		var row:Dictionary=resident[k];var tier:int=desired[k];var total:=0
		for batch in row.batches:total+=int(batch.near) if tier==0 else int(batch.far)
		if count+total>TOTAL_LIMIT:
			tier=1;total=0
			for batch in row.batches:total+=int(batch.far)
		if count+total>TOTAL_LIMIT:continue
		allowed[k]=tier;count+=total
	for k in resident:
		var row:Dictionary=resident[k];var tier:int=allowed.get(k,-1)
		if int(row.tier)==tier:continue
		if int(row.tier)<0 and tier>=0:cell_activations+=1
		if int(row.tier)>=0 and tier<0:cell_retirements+=1
		if tier>=0 and bool(row.activated):cells_reused+=1;cached_rows_reused+=int(row.near_summary.count)
		if tier>=0:row.activated=true
		row.tier=tier;row.node.visible=tier>=0;row.last_touch=Time.get_ticks_msec()
		if tier>=0:
			for batch in row.batches:
				batch.node.multimesh.visible_instance_count=int(batch.near) if tier==0 else int(batch.far)
				batch.node.visible=batch.node.multimesh.visible_instance_count>0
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
	active_count=0;triangles=0;near_count=0;grass_count=0;woodland_count=0;road_count=0;medium_count=0;min_height=INF;max_height=0.;max_width=0.;coverage_bounds=Rect2();positions.clear();active_cells=0
	var keys:Array=resident.keys();keys.sort_custom(func(a,b):return a.x<b.x or (a.x==b.x and a.y<b.y))
	for k in keys:
		var row:Dictionary=resident[k];var tier:int=row.tier
		if tier<0:continue
		active_cells+=1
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
func settled()->bool:return source_ready and up_to_date
func snapshot()->Dictionary:
	if snapshot_dirty:_snapshot_active()
	return {"ready":source_ready,"source_variants":variants.size(),"instances":active_count,"triangles":triangles,"near_instances":near_count,"grass_role_instances":grass_count,"woodland_role_instances":woodland_count,"road_role_instances":road_count,"medium_source_instances":medium_count,"min_height_m":min_height if is_finite(min_height) else 0.,"max_height_m":max_height,"max_width_m":max_width,"bounds_m":[coverage_bounds.position.x,coverage_bounds.position.y,coverage_bounds.size.x,coverage_bounds.size.y],"grid_m":STEP,"cell_m":CELL,"source_mask_sha":ROAD.MASK_RAW_SHA,"source_revision":source_revision,"physical_colliders":0,"up_to_date":up_to_date,"resident_cells":resident.size(),"active_cells":active_cells,"desired_cells":desired.size(),"cells_built":cells_built,"cells_reused":cells_reused,"cached_rows_reused":cached_rows_reused,"cell_activations":cell_activations,"cell_retirements":cell_retirements,"worker_peak_ms":max_worker_ms,"main_build_slice_peak_ms":max_build_slice_ms,"main_snapshot_slice_peak_ms":max_snapshot_slice_ms}
func _exit_tree()->void:
	if worker.is_started():worker.wait_to_finish()
