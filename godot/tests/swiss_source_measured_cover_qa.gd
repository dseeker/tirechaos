extends SceneTree
const ROAD=preload("res://scripts/swiss/swiss_last_light_road_layout.gd")
const COVER=preload("res://scripts/swiss/swiss_last_light_measured_cover.gd")
const LIVE=preload("res://scripts/swiss/swiss_last_light_road_live_turf.gd")
var passes:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	print(("PASS " if ok else "FAIL ")+label)
	if ok:passes+=1
	else:failures+=1
func wait_ready(turf:Variant)->bool:
	for k in 6000:
		if turf.settled():return true
		await process_frame
	return turf.settled()
func run()->void:
	check(COVER.enabled() and ROAD.mask_verified(),"native explicit measured art role, canonical physical source mask verified")
	var world:=SwissTerrain.new();root.add_child(world);world.build()
	check(world.last_light_surface!=null and world.last_light_surface.data_sha==ROAD.DTM_SHA and FileAccess.get_sha256(ROAD.FILE)==ROAD.SHA,"same actual physical terrain and road-layout bytes")
	var baseline:Variant=LIVE.new();var candidate:Variant=LIVE.new();root.add_child(baseline);root.add_child(candidate)
	if not baseline.configure(world,true) or not candidate.configure(world):check(false,"both exact native visual source fields configured");quit(1);return
	check(baseline.visual_mask_sha==ROAD.MASK_RAW_SHA and candidate.visual_mask_sha==COVER.RAW_SHA and candidate.measured_cover and not baseline.measured_cover,"separate actual verified mask identities, default reference unchanged")
	var material:ShaderMaterial=world.visual_material
	var tex:Texture2D=material.get_shader_parameter("source_road_mask")
	if tex==null:check(false,"native measured ground material texture exists");quit(1);return
	var image:=tex.get_image();check(image.has_mipmaps() and image.get_size()==Vector2i(1600,1600),"actual native measured ground role texture has full mip chain")
	image.clear_mipmaps();image.convert(Image.FORMAT_RGB8)
	var ctx:=HashingContext.new();ctx.start(HashingContext.HASH_SHA256);ctx.update(image.get_data());check(ctx.finish().hex_encode()==COVER.RAW_SHA,"actual material samples exact measured visual source bytes")
	var records:Array[Dictionary]=[];var first_hash:=""
	for q in [Vector2(3547.,811.),Vector2(3570.4,850.),Vector2(3618.6,893.),Vector2(3621.5,895.),Vector2(3655.6,920.),Vector2(3668.,875.),Vector2(3618.6,893.)]:
		var p:=Vector3(q.x,world.height(q.x,q.y),q.y)
		baseline.sync(p);check(await wait_ready(baseline),"actual old source field settled "+str(q))
		candidate.sync(p);check(await wait_ready(candidate),"actual measured source field settled "+str(q))
		var a:Dictionary=baseline.snapshot();var b:Dictionary=candidate.snapshot()
		check(int(a.instances)==int(b.instances) and int(a.near_instances)==int(b.near_instances) and int(a.triangles)==int(b.triangles) and int(a.active_cells)==int(b.active_cells),"exact per-LOD total seats and source leaf geometry budget "+str(q))
		var quota_ok:=true
		for key in baseline.resident:
			var old_cell:Dictionary=baseline.resident[key]
			if int(old_cell.tier)<0:continue
			if not candidate.resident.has(key):quota_ok=false;continue
			var new_cell:Dictionary=candidate.resident[key]
			for kind in ["near_summary","far_summary"]:
				if int(old_cell[kind].count)!=int(new_cell[kind].count) or int(old_cell[kind].triangles)!=int(new_cell[kind].triangles):quota_ok=false
		check(quota_ok,"exact each native cell's independent near/far seat and triangle quotas "+str(q))
		check(int(b.road_role_instances)==0 and int(b.physical_colliders)==0 and candidate.find_children("*","CollisionObject3D",true,false).is_empty() and int(b.active_batches)<=int(a.active_batches) and int(b.far_shadow_batches)==0 and float(b.max_width_m)<=.300001 and float(b.max_height_m)<=.290001,"unchanged collision, root footprint, batch and shadow limits "+str(q))
		var err:=0.;var role_ok:=true
		for point:Vector3 in candidate.positions:
			err=maxf(err,absf(point.y-world.height(point.x,point.z)))
			if candidate.role(Vector2(point.x,point.z)).r>.07 or baseline.role(Vector2(point.x,point.z)).r>.07 or not ROAD.contains(Vector2(point.x,point.z)):role_ok=false
		check(err<.0001 and role_ok,"actual native plants sit on unchanged authoritative terrain, no road seats "+str(q))
		var before:String=baseline.positions.to_byte_array().hex_encode().sha256_text();var after:String=candidate.positions.to_byte_array().hex_encode().sha256_text()
		check(before!=after and int(a.grass_role_instances)!=int(b.grass_role_instances),"actual source-evidence redistribution, not merely a label "+str(q))
		if absf(q.x-3618.6)<.01 and first_hash.is_empty():first_hash=after
		elif absf(q.x-3618.6)<.01:check(first_hash==after,"exact deterministic previously visited measured seat digest")
		b["reference_position_sha"]=before;b["measured_position_sha"]=after;b["reference_grass"]=a.grass_role_instances;b["reference_instances"]=a.instances;b["reference_triangles"]=a.triangles;b["seat_error_m"]=err;b["center"]=[q.x,q.y];records.append(b)
	var final:Dictionary=candidate.snapshot()
	check(int(final.cached_rows_reused)>0 and int(final.resident_cells)<=84 and float(final.main_build_slice_peak_ms)<20. and float(final.main_snapshot_slice_peak_ms)<4.,"actual measured worker cache and main build remain bounded")
	print("SWISS SOURCE R4 MEASURED COVER WITNESS ",JSON.stringify(records))
	print("SWISS SOURCE R4 MEASURED COVER QA ",passes,"/",passes+failures);quit(failures)
