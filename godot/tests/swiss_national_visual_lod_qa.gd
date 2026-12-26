extends SceneTree
const LOD=preload("res://scripts/swiss/swiss_national_visual_lod.gd")
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func require(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func rays(world:SwissTerrain,sites:Array[Vector2])->Array[Vector3]:
	var hits:Array[Vector3]=[]
	for p in sites:
		var h:=world.height(p.x,p.y);var point:=Vector3(p.x,h,p.y)
		var query:=PhysicsRayQueryParameters3D.create(point+Vector3.UP*100.,point-Vector3.UP*100.,1)
		var result:=world.get_world_3d().direct_space_state.intersect_ray(query)
		hits.append(Vector3.INF if result.is_empty() else result.position)
	return hits
func run()->void:
	var world:=SwissTerrain.new();world.survey_detail_enabled=true;world.release_m=SwissTerrain.TRUE_SUMMIT_M;root.add_child(world);world.build()
	var manager:=LOD.new();world.add_child(manager)
	require(manager.configure(world),"exact full national survey archive available to separate visual LOD")
	if failures>0:quit(failures);return
	manager.set_process(false) # deterministic explicit visual updates in test
	var cam:=Camera3D.new();root.add_child(cam);cam.fov=65.;cam.make_current()
	var sites:Array[Vector2]=[SwissTerrain.TRUE_SUMMIT_M+Vector2(12,14),SwissTerrain.TRUE_SUMMIT_M+Vector2(54,22),SwissTerrain.TRUE_SUMMIT_M+Vector2(-32,-42),SwissTerrain.TRUE_SUMMIT_M+Vector2(84,84)]
	for i in 3:await physics_frame
	var h:Array[float]=[];var normals:Array[Vector3]=[]
	for p in sites:h.append(world.height(p.x,p.y));normals.append(world.normal_at(p.x,p.y))
	var before:=rays(world,sites);var source_before:Dictionary=world.survey_detail.snapshot();var active_before:=world.survey_detail.active.duplicate();var fine_before:=world.fine.keys()
	var summit:=SwissTerrain.TRUE_SUMMIT_M;cam.global_position=Vector3(summit.x-270.,world.height(summit.x-270.,summit.y-170.)+160.,summit.y-170.)
	cam.look_at(Vector3(summit.x+1300.,world.height(summit.x+1300.,summit.y+500.),summit.y+500.))
	await process_frame
	manager.sync_view(cam,true);var first:Dictionary=manager.snapshot()
	require(first.render_meshes>0 and first.triangles<=LOD.BUDGET and first.cached_source_chunks<=LOD.MAX_CACHE and first.pending==0,"actual camera-ranked native visual refinement bounded by triangle/cache limits")
	var exact_count:=0;var max_error:=0.;var max_delta:=0.;var seam_count:=0;var seam_error:=0.;var active_replacements:=0;var fine_replacements:=0;var medium_replacements:=0;var saved:Dictionary={}
	for a:Dictionary in manager.applied.values():
		var node:MeshInstance3D=a.node;saved[node.get_instance_id()]={"node":node,"mesh":a.original}
		if a.size==LOD.MICRO:
			fine_replacements+=1;active_replacements+=int(world.survey_detail.active.has(a.micro))
		else:medium_replacements+=1
		var origin:Vector2=LOD.ORIGIN+Vector2(a.micro)*LOD.MICRO if a.size==LOD.MICRO else LOD.ORIGIN+Vector2(a.chunk)*LOD.CHUNK
		var raw:=FileAccess.get_file_as_bytes(world.survey_detail._path(a.chunk)).decompress(LOD.RAW_BYTES,FileAccess.COMPRESSION_DEFLATE)
		var arrays:Array=node.mesh.surface_get_arrays(0);var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var ind:PackedInt32Array=arrays[Mesh.ARRAY_INDEX];var used:Dictionary={}
		for k in ind:used[k]=true
		for k in used:
			var v:Vector3=vertices[k];var p:=origin+Vector2(v.x,v.z);var base:float=world._base_height(p.x,p.y)
			if is_equal_approx(v.x,0.) or is_equal_approx(v.z,0.) or is_equal_approx(v.x,float(a.size)) or is_equal_approx(v.z,float(a.size)):
				seam_count+=1;seam_error=maxf(seam_error,absf(v.y-base));continue
			if not is_equal_approx(manager._weight(p,origin,a.size),1.):continue
			# Ignore fan centers not on the native source grid; all ordinary
			# actual indexed 2/4/8m source vertices are independently compared.
			var grid:Vector2=(p-LOD.ORIGIN-Vector2(a.chunk)*LOD.CHUNK)/2.
			if absf(grid.x-roundf(grid.x))>.0001 or absf(grid.y-roundf(grid.y))>.0001:continue
			if v.x<float(a.step) or v.z<float(a.step) or v.x>float(a.size-a.step) or v.z>float(a.size-a.step):continue
			var expected:=base+float(raw.decode_s16((roundi(grid.y)*321+roundi(grid.x))*2))*.01
			exact_count+=1;max_error=maxf(max_error,absf(v.y-expected));max_delta=maxf(max_delta,absf(v.y-base))
	require(exact_count>10000 and max_error<.002 and max_delta>1.,"actual indexed visual vertices match independently decoded measured 2m source and add real relief")
	require(seam_count>1000 and seam_error<.002,"all actual indexed replacement mesh edge vertices preserve existing physical base seam")
	require(active_replacements==0 and fine_replacements>0 and medium_replacements>0,"active collision visuals untouched; actual refinement spans inactive fine patches and medium coarse chunks")
	for i in 3:await physics_frame
	var after:=rays(world,sites);var hits_before:=0;var hits_after:=0;var maxray:=0.;var ray_to_height:=0.;var same:=true
	for i in sites.size():
		var q:=sites[i];same=same and world.height(q.x,q.y)==h[i] and world.normal_at(q.x,q.y)==normals[i]
		hits_before+=int(before[i].is_finite());hits_after+=int(after[i].is_finite())
		if before[i].is_finite() and after[i].is_finite():maxray=maxf(maxray,before[i].distance_to(after[i]));ray_to_height=maxf(ray_to_height,absf(before[i].y-h[i]))
	require(same and hits_before==4 and hits_after==4 and maxray<.001 and ray_to_height<.01,"real Jolt collision and terrain height/normal queries unchanged by visual-only replacement")
	require(fine_before==world.fine.keys() and active_before==world.survey_detail.active and source_before.total_source_loads==world.survey_detail.snapshot().total_source_loads,"physical chunk/microtile residency and source-cache loads unchanged")
	# Turn the view away, proving deterministic restoration of old mesh
	# resources rather than retaining stale modified visual nodes.
	cam.global_position=Vector3(-4300.,world.height(-4300.,-4300.)+150.,-4300.);cam.look_at(Vector3(-5200.,world.height(-4960.,-4500.),-4800.))
	await process_frame
	manager.sync_view(cam,true)
	var restored:=0;var restoration_failures:=0
	for id in saved:
		if manager.applied.has(id):continue
		if is_instance_valid(saved[id].node):
			if saved[id].node.mesh==saved[id].mesh:restored+=1
			else:restoration_failures+=1
	require(restored>0 and restoration_failures==0 and manager.snapshot().triangles<=LOD.BUDGET,"camera change restores old visual resources and keeps budget bounded")
	print("SWISS_NATIONAL_VISUAL_LOD_QA ",JSON.stringify({"checks":checks,"failures":failures,"first":first,"second":manager.snapshot(),"independent_source_vertices":exact_count,"max_actual_source_error_m":max_error,"max_added_source_relief_m":max_delta,"seam_vertices":seam_count,"actual_seam_error_m":seam_error,"inactive_fine_replacements":fine_replacements,"medium_coarse_replacements":medium_replacements,"active_collision_replacements":active_replacements,"actual_rays_before":hits_before,"actual_rays_after":hits_after,"ray_error_m":maxray,"ray_to_height_error_m":ray_to_height,"restored_original_meshes":restored}))
	quit(failures)
