extends "res://scripts/swiss/swiss_stage_source_neighborhood_streamer.gd"
## Moving bounded source-only ownership. Existing SwissTerrain owns the
## exact legacy 2m/10m fallback; no 49-tile collision expansion or duplication.
## No runtime network, and optional source absent leaves existing stage.
const REGION_SHA="329d4c2fa14aa0b7a3aa603e4ad47f3d047795ae5560c67be0d44608cbee9f6a"
const REGION_MIN:=Vector2(3360,320)
const REGION_MAX:=Vector2(4480,1440)
const PROTECTED:=[Vector2i(58,35),Vector2i(58,36)] # preserve authored tarn
const MAX_REGION_SOURCE:=2
var rows_by_key:Dictionary={}
var pending_retire:Array[Vector4i]=[]
var region_world:Variant
var peak_live_source:=0
var peak_pending_blocks:=0

func configure(base_res:Resource,dir:String,m:Dictionary,mat:ShaderMaterial)->bool:
	base=base_res;directory=dir;manifest=m;visual_material=mat
	if FileAccess.get_sha256(dir.path_join("regional_source_manifest.json"))!=REGION_SHA:return false
	if str(m.get("source_catalog_sha256",""))!=CATALOG_SHA:return false
	if m.get("region_world_bounds",[])!=[3360.,320.,4480.,1440.]:return false
	for row in m.get("microtile_results",[]):
		var k:=Vector2i(int(row.micro[0]),int(row.micro[1]))
		if k.x<52 or k.x>58 or k.y<35 or k.y>41 or rows_by_key.has(k):return false
		if row.grid_shape!=[321.,321.] or float(row.native_dtm_gsd_m)!=.5:return false
		if str(row.dtm_file)!="micro_%02d_%02d_dtm_50cm.bin"%[k.x,k.y]:return false
		# Verify every small terrain payload (20.2 MB total) before enabling
		# this optional region. Photo package remains separate on disk.
		if FileAccess.get_sha256(dir.path_join(str(row.dtm_file)))!=str(row.dtm_sha256):return false
		rows_by_key[k]=row
	if rows_by_key.size()!=49:return false
	memory_start=int(Performance.get_monitor(Performance.MEMORY_STATIC));max_memory_static=memory_start
	return true

func eligible(k:Vector2i)->bool:return rows_by_key.has(k) and k not in PROTECTED
func owns(p:Vector2)->bool:return active!=null and active.source.has(key_at(p))
func owns_key(k:Vector2i)->bool:return active!=null and active.source.has(k)
func current_keys()->Array[Vector2i]:
	var result:Array[Vector2i]=[]
	if active!=null:
		for k in active.source:result.append(k)
	result.sort();return result
func distance_to_tile(p:Vector2,k:Vector2i)->float:
	var o:=PATCH.MAP_ORIGIN+Vector2(k)*PATCH.SIZE
	return p.distance_to(p.clamp(o,o+Vector2.ONE*PATCH.SIZE))

func _prepare_worker(keys:Array[Vector2i],prior:Dictionary)->Dictionary:
	# Immutable CPU source verification and arrays; no engine scene access.
	var start:=Time.get_ticks_usec()
	var rows:Array=[]
	for k in keys:
		if not eligible(k):return {"ok":false}
		rows.append(rows_by_key[k])
	var m:=manifest.duplicate();m["microtile_results"]=rows
	var n:=PATCH.new()
	if not n.configure(base,directory,m,CATALOG_SHA):return {"ok":false}
	var descriptors:Array[Dictionary]=[];var faces:=0
	for k in keys:
		for z in 8:
			for x in 8:
				var id:=Vector4i(k.x,k.y,x,z)
				var desc:=_block_data(id,n)
				if prior.has(id) and desc.hash==prior[id].hash and desc.mode==prior[id].mode:continue
				descriptors.append({"id":id,"data":_build_arrays(id,desc)});faces+=desc.faces
	return {"ok":true,"source":n,"descriptors":descriptors,"faces":faces,"worker_ms":float(Time.get_ticks_usec()-start)/1000.}

func prewarm(keys:Array[Vector2i])->bool:
	if keys.size()>MAX_REGION_SOURCE or keys.is_empty() or keys==current_keys():return false
	if keys.size()==2 and absi(keys[0].x-keys[1].x)+absi(keys[0].y-keys[1].y)!=1:return false
	for k in keys:
		if not eligible(k):return false
	if not super.prewarm(keys):return false
	pending_retire.clear()
	for id in blocks:
		if _key(id) not in keys:pending_retire.append(id)
	return true

func discard_prepared()->void:
	super.discard_prepared();pending_retire.clear()

func is_prepared()->bool:
	return not worker.is_started() and pending_source!=null and pending_work.is_empty() and (not pending.is_empty() or not pending_retire.is_empty())

func advance_prewarm(max_blocks:int=1)->bool:
	var done:=super.advance_prewarm(max_blocks)
	peak_pending_blocks=maxi(peak_pending_blocks,pending.size())
	return done

func _guard(probe:RigidBody3D,ids:Array)->Dictionary:
	var support:Array[int]=[];var before:Array[float]=[];var near:=INF
	if is_instance_valid(probe):
		# Read authoritative original/current game query for the real tire
		# rather than trying to query absent source-only blocks.
		for collider in probe.get_colliding_bodies():support.append(collider.get_instance_id())
		for off in [Vector2.ZERO,Vector2(.6,0),Vector2(-.6,0),Vector2(0,.6),Vector2(0,-.6)]:
			before.append(region_world.height(probe.position.x+off.x,probe.position.z+off.y))
		for id in ids:
			near=minf(near,distance_to_block(Vector2(probe.position.x,probe.position.z),id))
			if near<SAFE_CLEARANCE:return {"ok":false,"reason":"source region clearance","clearance_m":near}
			if blocks.has(id):
				for c in blocks[id].colliders:
					if c.get_instance_id() in support:return {"ok":false,"reason":"source region live support"}
	return {"ok":true,"support":support,"before":before,"near":near}

func commit(probe:RigidBody3D=null)->Dictionary:
	if not is_prepared():return {"ok":false,"reason":"not prepared"}
	var old_keys:=current_keys();var new_keys:=pending_keys.duplicate()
	var incoming:Array[Vector2i]=[];var outgoing:Array[Vector2i]=[]
	for k in new_keys:
		if k not in old_keys:incoming.append(k)
	for k in old_keys:
		if k not in new_keys:outgoing.append(k)
	var ids:Array=pending.keys();ids.append_array(pending_retire)
	var guard:=_guard(probe,ids)
	if not guard.ok:return guard
	if not region_world._regional_legacy_ready(incoming):return {"ok":false,"reason":"legacy patch not resident"}
	var start:=Time.get_ticks_usec()
	# Build/enable exact legacy fallback for departed keys; retire legacy
	# incoming source patches in the same main-thread transaction.
	var fallback_ms:float=region_world._regional_prepare_legacy_transfer(incoming,outgoing)
	var old:Array[Node3D]=[]
	for id in ids:
		if blocks.has(id):
			_enable_block(blocks[id],false);old.append(blocks[id].body);blocks.erase(id)
	for id in pending:
		blocks[id]=pending[id];_enable_block(blocks[id],true)
	active=pending_source;owner_enabled=true
	for n in old:n.queue_free()
	pending.clear();pending_source=null;pending_retire.clear()
	pending_keys.clear()
	var jump:=0.
	if is_instance_valid(probe):
		var i:=0
		for off in [Vector2.ZERO,Vector2(.6,0),Vector2(-.6,0),Vector2(0,.6),Vector2(0,-.6)]:
			jump=maxf(jump,absf(float(guard.before[i])-region_world.height(probe.position.x+off.x,probe.position.z+off.y)));i+=1
	_memory()
	var snap:=snapshot()
	var report:Dictionary={"ok":true,"incoming":incoming,"outgoing":outgoing,"active_microtiles":current_keys(),"changed_blocks":ids.size(),"old_support_colliders":guard.support,"safe_clearance_m":guard.near if is_finite(guard.near) else -1.,"probe_query_jump_m":jump,"prepared_ms":prepared_ms,"worker_cpu_ms":worker_ms,"max_main_build_slice_ms":max_build_slice_ms,"fallback_restore_ms":fallback_ms,"commit_ms":float(Time.get_ticks_usec()-start)/1000.,"live_source_triangles":snap.live_source_triangles,"cpu_static_bytes":snap.cpu_static_bytes}
	commit_history.append(report);print("REGIONAL_SOURCE_HANDOFF ",JSON.stringify(report))
	return report

func retire_all(probe:RigidBody3D)->bool:
	if blocks.is_empty():return true
	var ids:Array=blocks.keys();var guard:=_guard(probe,ids)
	if not guard.ok:return false
	region_world._regional_prepare_legacy_transfer([],current_keys())
	for b in blocks.values():_enable_block(b,false);b.body.queue_free()
	blocks.clear();active=null;owner_enabled=false
	if worker.is_started() or not pending.is_empty() or pending_source!=null:discard_prepared()
	return true

func snapshot()->Dictionary:
	var s:=super.snapshot()
	peak_live_source=maxi(peak_live_source,int(s.live_source_microtiles))
	s["source_region_key_count"]=rows_by_key.size();s["eligible_source_count"]=rows_by_key.size()-PROTECTED.size();s["region_active_keys"]=current_keys();s["peak_live_source_microtiles"]=peak_live_source;s["peak_pending_blocks"]=peak_pending_blocks
	return s
