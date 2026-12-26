extends SceneTree
const ROAD=preload("res://scripts/swiss/swiss_last_light_road_layout.gd")
const OLD=preload("res://scripts/swiss/swiss_last_light_road_turf.gd")
const LIVE=preload("res://scripts/swiss/swiss_last_light_road_live_turf.gd")
var passes:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	print(("PASS " if ok else "FAIL ")+label)
	if ok:passes+=1
	else:failures+=1
func wait_ready(turf:Variant)->bool:
	for k in 3000:
		if turf.settled():return true
		await process_frame
	return turf.settled()
func run()->void:
	check("--swiss-last-light-live-blades" in OS.get_cmdline_user_args() and ROAD.art(),"explicit native source R3 only")
	var world:=SwissTerrain.new();root.add_child(world);world.build()
	check(world.last_light_surface!=null and world.last_light_surface.data_sha==ROAD.DTM_SHA and world.visual_material.shader.resource_path=="res://shaders/swiss_last_light_road_ground_pbr.gdshader","unchanged R2 real surveyed road source and shader")
	var old:Variant=OLD.new();var live:Variant=LIVE.new();root.add_child(old);root.add_child(live)
	if not old.configure(world) or not live.configure(world):check(false,"both actual source ecology assets loaded");quit(1);return
	check(true,"both actual source vegetation variants loaded")
	check(int(live.blade_source.lod_manifest.original_covered_opaque_pixels)==121224 and int(live.blade_source.lod_manifest.lost_original_opaque_pixels)==0 and int(live.blade_source.lod_manifest.foreign_opaque_pixels)==0,"actual original opacity silhouette coverage audit pinned, 8 triangles per leaf")
	for param in ["blade_color","blade_normal","blade_roughness","blade_scattering"]:
		var tex:Texture2D=live.blade_source.source_material.get_shader_parameter(param)
		check(tex!=null and tex.get_width()==1024 and tex.get_height()==1024 and tex.get_image().has_mipmaps(),"actual original source texture mip chain: "+param)
	for i in live.variants.size():
		var near_faces:PackedVector3Array=live.variants[i].get_faces();var far_faces:PackedVector3Array=live.far_variants[i].get_faces()
		check(near_faces.size()==240 and far_faces.size()==120 and near_faces.slice(0,far_faces.size())==far_faces,"actual far authored leaf subset use same original scanned blade shapes and source UV: "+str(i))
	var witnesses:Array[Dictionary]=[];var first_hash:=""
	for q in [Vector2(3547.,811.),Vector2(3570.4,850.),Vector2(3618.6,893.),Vector2(3621.5,895.),Vector2(3655.6,920.),Vector2(3668.,875.),Vector2(3618.6,893.)]:
		var p:=Vector3(q.x,world.height(q.x,q.y),q.y)
		old.sync(p);check(await wait_ready(old),"R2 reference worker settled actual source seat field: "+str(q))
		live.sync(p);check(await wait_ready(live),"R3 live source worker settled actual source seat field: "+str(q))
		var a:Dictionary=old.snapshot();var b:Dictionary=live.snapshot()
		var baseline_batches:=0
		for cell in old.resident.values():
			if int(cell.tier)<0:continue
			for batch in cell.batches:
				if batch.node.visible:baseline_batches+=1
		var before:String=old.positions.to_byte_array().hex_encode().sha256_text();var after:String=live.positions.to_byte_array().hex_encode().sha256_text()
		check(before==after and int(a.instances)==int(b.instances) and int(a.grass_role_instances)==int(b.grass_role_instances) and int(a.woodland_role_instances)==int(b.woodland_role_instances),"exact actual source seat positions and role density unchanged: "+str(q))
		check(int(b.active_batches)<=int(b.active_cells) and int(b.active_batches)*3<baseline_batches and int(b.far_shadow_batches)==0 and int(b.near_shadow_batches)>0,"actual one visible source batch per cell, near-only source blade shadows: "+str(q))
		check(int(b.road_role_instances)==0 and int(b.physical_colliders)==0 and float(b.max_width_m)<=.300001 and float(b.max_height_m)<=.290001 and live.find_children("*","CollisionObject3D",true,false).is_empty(),"actual short/medium leaf footprint and source road/physics intact: "+str(q))
		var seat_error:=0.
		for point:Vector3 in live.positions:seat_error=maxf(seat_error,absf(point.y-world.height(point.x,point.z)))
		check(seat_error<.0001,"actual authoritative source seat height: "+str(q))
		if absf(q.x-3618.6)<.01 and first_hash.is_empty():first_hash=after
		elif absf(q.x-3618.6)<.01:check(first_hash==after,"exact previously visited source live blade positions")
		b["r2_batches"]=baseline_batches;b["r2_triangles"]=a.triangles;b["position_sha"]=after;b["same_positions"]=before==after;b["seat_error_m"]=seat_error;b["center"]=[q.x,q.y];witnesses.append(b)
	var end:Dictionary=live.snapshot()
	check(int(end.cached_rows_reused)>0 and int(end.resident_cells)<=84 and float(end.main_build_slice_peak_ms)<20. and float(end.main_snapshot_slice_peak_ms)<4.,"actual bounded cached native source work, not synchronous full rebuild")
	print("SWISS SOURCE R3 LIVE BLADE WITNESS ",JSON.stringify(witnesses))
	print("SWISS SOURCE R3 LIVE BLADE QA ",passes,"/",passes+failures);quit(failures)
