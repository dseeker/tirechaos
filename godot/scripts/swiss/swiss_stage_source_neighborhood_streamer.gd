extends Node3D
## Optional actual Swiss stage source owner. No source download at runtime.
## 40m collision blocks let a neighboring microtile change edge blend
## without replacing a collider currently supporting the moving body.
const PATCH=preload("res://scripts/swiss/swiss_source_neighborhood_patch.gd")
const CATALOG_SHA="7202939827508211bd3bfc5b89b091a091e559706471c4c89ea359f7a2b4c96d"
const ARCHIVE_SHA="0a1f98ebecd64607df762fb0d5e6d3ea6640f229a47f53ff86df13d4e33c702f"
const FALLBACK_MANIFEST_SHA="2b6fef5f1e800f2f99a6f614b16b9b5abb383387e2cd3c74b930f82c965e36e3"
const FALLBACK_STEP:=2.
const FALLBACK_CELLS:=80
const FALLBACK_STRIDE:=81
const RESIDUAL_STRIDE:=321
const BLOCK:=20.
const SAFE_CLEARANCE:=18.
const KEYS:=[Vector2i(55,38),Vector2i(56,38),Vector2i(57,38)]
var base:Resource
var directory:=""
var manifest:Dictionary={}
var fallback:Dictionary={}
var active:Variant=null
var blocks:Dictionary={}
var pending_source:Variant=null
var pending:Dictionary={}
var pending_keys:Array[Vector2i]=[]
var prepared_ms:=0.
var prepare_start_usec:=0
var worker_ms:=0.
var max_build_slice_ms:=0.
var worker:=Thread.new()
var pending_work:Array[Dictionary]=[]
var pending_error:=false
var commit_history:Array[Dictionary]=[]
var memory_start:=0
var max_memory_static:=0
var max_prepared_triangles:=0
var source_read_count:=0
var visual_material:ShaderMaterial
var owner_enabled:=false
# Immutable data only; worker reads same pinned mask as visual material.
var mapped_road_roles:=PackedByteArray()

func configure(base_res:Resource,dir:String,m:Dictionary,mat:ShaderMaterial)->bool:
	visual_material=mat
	base=base_res;directory=dir;manifest=m
	if str(m.get("source_catalog_sha256",""))!=CATALOG_SHA:return false
	var pinned:={"55,38":"4792d767ad74ba9f7d6aee3da67c80ca3527b33466557617dbca8298a1965f6a","56,38":"4a76e9d92e21423905602c598fb080f5eac5994aa4761a48a8a6f15b0db00849","57,38":"954ef06b9f80b9b335335f327706a3a47f658d33974523c3e37cdc20763041ee"}
	var seen:Dictionary={}
	for row in m.get("microtile_results",[]):
		var key:="%d,%d"%[int(row.micro[0]),int(row.micro[1])]
		if not pinned.has(key) or seen.has(key) or row.dtm_sha256!=pinned[key]:return false
		seen[key]=true
	if seen.size()!=3:return false
	memory_start=int(Performance.get_monitor(Performance.MEMORY_STATIC));max_memory_static=memory_start
	var file:=directory.path_join("fallback/fallback_manifest.json")
	var d:Variant=JSON.parse_string(FileAccess.get_file_as_string(file))
	if not d is Dictionary or d.archive_sha256!=ARCHIVE_SHA or d.archive_full_manifest_sha256!=FALLBACK_MANIFEST_SHA:return false
	var raw:Dictionary={}
	for row in d.fallback_rows:
		var chunk:=Vector2i(int(row.key[0]),int(row.key[1]))
		if chunk not in [Vector2i(13,9),Vector2i(14,9)]:return false
		var expected:="3efb7d34a4d9b488759c952a03fed544990a5b7be5091b85f150cc312db3dd6b" if chunk.x==13 else "1eae5dcb867410639d6b894eeb7cc927510adcf8f9144b19ada9cc305624a453"
		var path:=directory.path_join("fallback").path_join(str(row.file))
		if FileAccess.get_sha256(path)!=expected or str(row.packed_sha256)!=expected:return false
		var bytes:=FileAccess.get_file_as_bytes(path).decompress(RESIDUAL_STRIDE*RESIDUAL_STRIDE*2,FileAccess.COMPRESSION_DEFLATE)
		if bytes.size()!=RESIDUAL_STRIDE*RESIDUAL_STRIDE*2:return false
		var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(bytes)
		if h.finish().hex_encode()!=str(row.raw_sha256):return false
		raw[chunk]=bytes
	if raw.size()!=2:return false
	for k:Vector2i in KEYS:
		var chunk:=Vector2i(floori(k.x/4.),floori(k.y/4.))
		var residual:PackedByteArray=raw[chunk]
		var offset:=k-chunk*4;var origin:=PATCH.MAP_ORIGIN+Vector2(k)*PATCH.SIZE
		var grid:=PackedFloat32Array();grid.resize(FALLBACK_STRIDE*FALLBACK_STRIDE)
		# Same source residual/8m boundary feather as established 2m game
		# microtile policy. This fixture region has no authored tarns.
		for z in FALLBACK_STRIDE:
			for x in FALLBACK_STRIDE:
				var p:=origin+Vector2(x,z)*FALLBACK_STEP
				var index:=((offset.y*80+z)*RESIDUAL_STRIDE+offset.x*80+x)*2
				var edge:=minf(minf(float(x),float(80-x)),minf(float(z),float(80-z)))*FALLBACK_STEP
				grid[z*FALLBACK_STRIDE+x]=base.height(p.x,p.y)+residual.decode_s16(index)*.01*smoothstep(0.,8.,edge)
		fallback[k]=grid
	# Hidden source owner until the existing game ring is safely retired.
	for k:Vector2i in KEYS:
		for z in 8:
			for x in 8:
				var id:=Vector4i(k.x,k.y,x,z)
				var desc:=_block_data(id,null)
				var b:=_make_block(id,_build_arrays(id,desc))
				add_child(b.body);blocks[id]=b
				_enable_block(b,false)
	return true

func _key(id:Vector4i)->Vector2i:return Vector2i(id.x,id.y)
func _block_origin(id:Vector4i)->Vector2:
	return PATCH.MAP_ORIGIN+Vector2(id.x,id.y)*PATCH.SIZE+Vector2(id.z,id.w)*BLOCK
func _fallback_post(k:Vector2i,x:int,z:int)->float:
	if x>=0 and x<=80 and z>=0 and z<=80:return fallback[k][z*FALLBACK_STRIDE+x]
	var p:=PATCH.MAP_ORIGIN+Vector2(k)*PATCH.SIZE+Vector2(x,z)*FALLBACK_STEP
	var q:=Vector2i(floori((p.x-PATCH.MAP_ORIGIN.x)/PATCH.SIZE),floori((p.y-PATCH.MAP_ORIGIN.y)/PATCH.SIZE))
	if fallback.has(q):
		var uv:Vector2=(p-PATCH.MAP_ORIGIN-Vector2(q)*PATCH.SIZE)/FALLBACK_STEP
		return fallback[q][roundi(uv.y)*FALLBACK_STRIDE+roundi(uv.x)]
	return base.height(p.x,p.y)

func _block_data(id:Vector4i,n:Variant)->Dictionary:
	var k:=_key(id)
	var use_source:bool=n!=null and n.display.has(k)
	var step:=PATCH.STEP if use_source else FALLBACK_STEP
	var cells:=roundi(BLOCK/step)
	var stride:=cells+1
	var offset:=Vector2i(id.z*cells,id.w*cells)
	# Include a 1-post halo in hash for exact render vertex normals as well as
	# geometry. Unchanged support blocks retain original physical node identity.
	var values:=PackedFloat32Array();values.resize((stride+2)*(stride+2))
	for z in range(-1,stride+1):
		for x in range(-1,stride+1):
			var q:=offset+Vector2i(x,z)
			values[(z+1)*(stride+2)+x+1]=n._post(k,q.x,q.y) if use_source else _fallback_post(k,q.x,q.y)
	var ctx:=HashingContext.new();ctx.start(HashingContext.HASH_SHA256);ctx.update(values.to_byte_array())
	return {"mode":"native_05" if use_source else "native_2m","step":step,"cells":cells,"stride":stride,"values":values,"hash":ctx.finish().hex_encode(),"faces":cells*cells*2}

func _kind(p:Vector3,ny:float)->String:
	var road:=SwissRegionalRoadMask.kind_at(mapped_road_roles,Vector2(p.x,p.z))
	if not road.is_empty():return road
	var altitude:=p.y+1000.
	var snowline:=2100.+90.*sin(p.x*.004+p.z*.003)+70.*cos(p.z*.006-p.x*.003)
	if altitude>snowline-45 and ny>.74 and (sin(p.x*.013+p.z*.011)*cos(p.z*.018-p.x*.007)>.46 or ny>.96):return "ICE"
	if altitude>snowline and ny>.66:return "POWDER"
	return "ROCK" if ny<.76 else "GRASS"

func _build_arrays(id:Vector4i,desc:Dictionary)->Dictionary:
	# CPU only; no renderer, scene or physics-server access in worker.
	var stride:int=desc.stride;var cells:int=desc.cells;var step:float=desc.step
	var grid:PackedFloat32Array=desc.values;var halo:=stride+2
	var v:=PackedVector3Array();var n:=PackedVector3Array();var ix:=PackedInt32Array()
	v.resize(stride*stride);n.resize(v.size());ix.resize(cells*cells*6)
	for z in stride:
		for x in stride:
			var a:=(z+1)*halo+x+1;var i:=z*stride+x
			v[i]=Vector3(x*step,grid[a],z*step)
			n[i]=Vector3(grid[a-1]-grid[a+1],step*2.,grid[a-halo]-grid[a+halo]).normalized()
	for z in cells:
		for x in cells:
			var i:=z*stride+x;var j:=(z*cells+x)*6
			ix[j]=i;ix[j+1]=i+1;ix[j+2]=i+stride;ix[j+3]=i+1;ix[j+4]=i+stride+1;ix[j+5]=i+stride
	var groups:Dictionary={}
	var o:=_block_origin(id);var origin:=Vector3(o.x,0,o.y)
	for i in range(0,ix.size(),3):
		var a:=v[ix[i]];var b:=v[ix[i+1]];var c:=v[ix[i+2]]
		var kind:=_kind(origin+(a+b+c)/3.,(c-a).cross(b-a).normalized().y)
		if not groups.has(kind):groups[kind]=[]
		groups[kind].append_array([a,b,c])
	for kind in groups.keys():groups[kind]=PackedVector3Array(groups[kind])
	var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=v;arrays[Mesh.ARRAY_NORMAL]=n;arrays[Mesh.ARRAY_INDEX]=ix
	desc["arrays"]=arrays;desc["groups"]=groups;desc.erase("values")
	return desc

func _make_block(id:Vector4i,desc:Dictionary)->Dictionary:
	var m:=ArrayMesh.new();m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,desc.arrays)
	var body:=Node3D.new();body.name="SurveyBlock"
	var p:=_block_origin(id);body.position=Vector3(p.x,0,p.y)
	var model:=MeshInstance3D.new();model.mesh=m;model.material_override=visual_material;model.visible=false;body.add_child(model)
	var colliders:Array[StaticBody3D]=[];var faces:=0
	for kind in desc.groups:
		var surface:=StaticBody3D.new();surface.collision_layer=0;surface.collision_mask=0
		surface.add_to_group("swiss_snow_surface");surface.add_to_group("terrain_surface")
		surface.set_meta("surface_kind",kind)
		var pm:=PhysicsMaterial.new();pm.friction={"ICE":.09,"POWDER":.28,"ROCK":.68,"GRASS":.72,"ROAD_HARD":.82,"ROAD_NATURAL":.60}[kind];pm.bounce=.025 if kind in ["ICE","POWDER"] else .04
		surface.physics_material_override=pm
		var c:=CollisionShape3D.new();var shape:=ConcavePolygonShape3D.new()
		shape.set_faces(desc.groups[kind]);c.shape=shape;surface.add_child(c);body.add_child(surface)
		faces+=shape.get_faces().size()/3;colliders.append(surface)
	return {"body":body,"model":model,"colliders":colliders,"hash":desc.hash,"mode":desc.mode,"faces":faces,"descriptor_faces":desc.faces}

func _enable_block(b:Dictionary,on:bool)->void:
	b.model.visible=on
	for c in b.colliders:c.collision_layer=1 if on else 0

func set_stream_owner(on:bool)->void:
	owner_enabled=on
	for b in blocks.values():_enable_block(b,on)

func owns(p:Vector2)->bool:
	return owner_enabled and key_at(p) in KEYS

func key_at(p:Vector2)->Vector2i:
	return Vector2i(floori((p.x-PATCH.MAP_ORIGIN.x)/PATCH.SIZE),floori((p.y-PATCH.MAP_ORIGIN.y)/PATCH.SIZE))

func normal(p:Vector2)->Vector3:
	var k:=key_at(p)
	if active!=null and active.display.has(k):return active.normal(p)
	var uv:Vector2=(p-PATCH.MAP_ORIGIN-Vector2(k)*PATCH.SIZE)/FALLBACK_STEP
	var x:=clampi(floori(uv.x),0,79);var z:=clampi(floori(uv.y),0,79);var u:=clampf(uv.x-x,0,1);var v:=clampf(uv.y-z,0,1)
	var grid:PackedFloat32Array=fallback[k];var i:=z*FALLBACK_STRIDE+x
	var a:=grid[i];var b:=grid[i+1];var c:=grid[i+FALLBACK_STRIDE];var e:=grid[i+FALLBACK_STRIDE+1]
	if u+v<=1.:return Vector3(a-b,FALLBACK_STEP,a-c).normalized()
	return Vector3(c-e,FALLBACK_STEP,b-e).normalized()

func _fallback_height(p:Vector2,k:Vector2i)->float:
	var uv:Vector2=(p-PATCH.MAP_ORIGIN-Vector2(k)*PATCH.SIZE)/FALLBACK_STEP
	var x:=clampi(floori(uv.x),0,79);var z:=clampi(floori(uv.y),0,79);var u:=clampf(uv.x-x,0,1);var v:=clampf(uv.y-z,0,1)
	var grid:PackedFloat32Array=fallback[k];var i:=z*FALLBACK_STRIDE+x
	var a:=grid[i];var b:=grid[i+1];var c:=grid[i+FALLBACK_STRIDE];var e:=grid[i+FALLBACK_STRIDE+1]
	if u+v<=1.:return a+(b-a)*u+(c-a)*v
	return e+(c-e)*(1.-u)+(b-e)*(1.-v)

func height(p:Vector2)->float:
	var k:=Vector2i(floori((p.x-PATCH.MAP_ORIGIN.x)/PATCH.SIZE),floori((p.y-PATCH.MAP_ORIGIN.y)/PATCH.SIZE))
	if active!=null and active.display.has(k):return active.height(p)
	if fallback.has(k):return _fallback_height(p,k)
	return base.height(p.x,p.y)

func _sample_probe(p:Vector3)->Array[float]:
	var result:Array[float]=[]
	for off in [Vector2.ZERO,Vector2(.6,0),Vector2(-.6,0),Vector2(0,.6),Vector2(0,-.6)]:
		result.append(height(Vector2(p.x,p.z)+off))
	return result
func distance_to_block(p:Vector2,id:Vector4i)->float:
	var o:=_block_origin(id);var nearest:=p.clamp(o,o+Vector2.ONE*BLOCK)
	return p.distance_to(nearest)
func _memory()->void:max_memory_static=maxi(max_memory_static,int(Performance.get_monitor(Performance.MEMORY_STATIC)))

func _prepare_worker(keys:Array[Vector2i],prior:Dictionary)->Dictionary:
	# CPU source bytes/verification/grid and block descriptor work only.
	# Never access scene nodes or PhysicsServer in this worker.
	var start:=Time.get_ticks_usec()
	var rows:Array=[]
	for row in manifest.microtile_results:
		var k:=Vector2i(int(row.micro[0]),int(row.micro[1]))
		if k in keys:rows.append(row)
	if rows.size()!=keys.size():return {"ok":false}
	var m:=manifest.duplicate();m["microtile_results"]=rows
	var n:=PATCH.new()
	if not n.configure(base,directory,m,CATALOG_SHA):return {"ok":false}
	var descriptors:Array[Dictionary]=[];var faces:=0
	for id in prior:
		var desc:=_block_data(id,n)
		if desc.hash==prior[id].hash and desc.mode==prior[id].mode:continue
		descriptors.append({"id":id,"data":_build_arrays(id,desc)});faces+=desc.faces
	return {"ok":true,"source":n,"descriptors":descriptors,"faces":faces,"worker_ms":float(Time.get_ticks_usec()-start)/1000.}

func prewarm(keys:Array[Vector2i])->bool:
	if worker.is_started() or not pending.is_empty() or not pending_work.is_empty() or pending_source!=null or keys.is_empty() or keys.size()>PATCH.MAX_RESIDENT:return false
	var prior:Dictionary={}
	for id in blocks:prior[id]={"hash":blocks[id].hash,"mode":blocks[id].mode}
	pending_keys=keys.duplicate();prepare_start_usec=Time.get_ticks_usec()
	pending_error=false;max_build_slice_ms=0.;worker_ms=0.
	if worker.start(_prepare_worker.bind(keys.duplicate(),prior))!=OK:
		pending_keys.clear();return false
	return true

func is_prepared()->bool:
	return not worker.is_started() and pending_source!=null and pending_work.is_empty() and not pending.is_empty()

func advance_prewarm(max_blocks:int=1)->bool:
	# Let worker verify/read/blend actual native source grids concurrently.
	# Instantiate bounded hidden/disabled mesh+Jolt shape blocks on MAIN
	# thread in small slices; don't add physics nodes during commit.
	if worker.is_started():
		if worker.is_alive():return false
		var result:Variant=worker.wait_to_finish()
		if not result is Dictionary or not bool(result.get("ok",false)):
			pending_error=true;pending_keys.clear();printerr("SOURCE PREWARM WORKER rejected source input");return false
		pending_source=result.source;pending_work=result.descriptors
		worker_ms=float(result.worker_ms);source_read_count+=pending_keys.size()
		print("SOURCE PREWARM DATA READY blocks=",pending_work.size()," worker_ms=",worker_ms)
		max_prepared_triangles=maxi(max_prepared_triangles,int(result.faces))
	if pending_source==null:return false
	var start:=Time.get_ticks_usec()
	for i in mini(maxi(1,max_blocks),pending_work.size()):
		var job:Dictionary=pending_work.pop_front()
		var id:Vector4i=job.id;var new_block:=_make_block(id,job.data)
		new_block.model.visible=false
		add_child(new_block.body) # collision_layer already zero
		pending[id]=new_block
	max_build_slice_ms=maxf(max_build_slice_ms,float(Time.get_ticks_usec()-start)/1000.)
	_memory()
	if is_prepared():prepared_ms=float(Time.get_ticks_usec()-prepare_start_usec)/1000.;return true
	return false

func discard_prepared()->void:
	if worker.is_started():worker.wait_to_finish()
	for row in pending.values():
		var body:Node3D=row.body
		if is_instance_valid(body):body.queue_free()
	pending.clear();pending_work.clear();pending_source=null;pending_keys.clear()

func _exit_tree()->void:
	if worker.is_started():worker.wait_to_finish()

func commit(probe:RigidBody3D=null)->Dictionary:
	if not is_prepared():return {"ok":false,"reason":"not fully prepared"}
	var old_support:Array[int]=[];var before:Array[float]=[]
	var near:=INF
	if is_instance_valid(probe):
		before=_sample_probe(probe.position)
		for collider in probe.get_colliding_bodies():old_support.append(collider.get_instance_id())
		for id in pending:
			near=minf(near,distance_to_block(Vector2(probe.position.x,probe.position.z),id))
			var supported:=false
			for c in blocks[id].colliders:
				if c.get_instance_id() in old_support:supported=true
			if near<SAFE_CLEARANCE or supported:return {"ok":false,"reason":"support clearance guard","clearance_m":near,"old_support":old_support.size()}
	var start:=Time.get_ticks_usec();var old:Array[Node3D]=[]
	# Prepared nodes already exist hidden and collision-disabled before
	# this transaction. No physics step between old disable and new enable.
	for id in pending:
		var previous:Node3D=blocks[id].body
		_enable_block(blocks[id],false);old.append(previous)
		blocks[id]=pending[id]
	for id in pending:
		_enable_block(blocks[id],owner_enabled)
	active=pending_source
	var changed:=pending.size()
	for b in old:b.queue_free()
	pending.clear();pending_source=null
	var jump:=0.
	if is_instance_valid(probe):
		var after:=_sample_probe(probe.position)
		for i in before.size():jump=maxf(jump,absf(before[i]-after[i]))
	_memory()
	var s:=snapshot()
	var report:Dictionary={"ok":true,"active_microtiles":pending_keys.duplicate(),"changed_blocks":changed,"old_support_colliders":old_support,"safe_clearance_m":near if is_finite(near) else -1.,"probe_query_jump_m":jump,"prepared_ms":prepared_ms,"worker_cpu_ms":worker_ms,"max_main_build_slice_ms":max_build_slice_ms,"commit_ms":float(Time.get_ticks_usec()-start)/1000.,"live_source_triangles":s.live_source_triangles,"live_fallback_triangles":s.live_fallback_triangles,"cpu_static_bytes":s.cpu_static_bytes}
	commit_history.append(report);pending_keys.clear()
	print("SOURCE_NEIGHBORHOOD_HANDOFF ",JSON.stringify(report))
	return report

func snapshot()->Dictionary:
	var source_faces:=0;var fallback_faces:=0;var bad:=0
	for id in blocks:
		var b:Dictionary=blocks[id]
		if b.mode=="native_05":source_faces+=int(b.faces)
		else:fallback_faces+=int(b.faces)
		if b.model.visible!=owner_enabled or b.faces!=b.descriptor_faces:bad+=1
		for c in b.colliders:
			if c.collision_layer!=(1 if owner_enabled else 0):bad+=1
	return {"live_blocks":blocks.size(),"bad_enabled_blocks":bad,"live_source_microtiles":active.source.size() if active!=null else 0,"live_source_triangles":source_faces,"live_fallback_triangles":fallback_faces,"cpu_static_bytes":int(Performance.get_monitor(Performance.MEMORY_STATIC)),"peak_cpu_static_bytes":max_memory_static,"initial_cpu_static_bytes":memory_start,"peak_prepared_triangles":max_prepared_triangles,"native_source_reads":source_read_count,"commits":commit_history.size()}
