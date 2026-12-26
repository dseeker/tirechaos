extends SceneTree
const Refinement=preload("res://scripts/swiss/swiss_scenic_refinement.gd")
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
		if result.is_empty():hits.append(Vector3.INF)
		else:hits.append(result.position)
	return hits
func run()->void:
	var world:=SwissTerrain.new();world.survey_detail_enabled=true;world.release_m=SwissTerrain.TRUE_SUMMIT_M;root.add_child(world);world.build()
	var sites:Array[Vector2]=[SwissTerrain.TRUE_SUMMIT_M+Vector2(12,14),SwissTerrain.TRUE_SUMMIT_M+Vector2(54,22),SwissTerrain.TRUE_SUMMIT_M+Vector2(-32,-42),SwissTerrain.TRUE_SUMMIT_M+Vector2(84,84)]
	for tick in 3:await physics_frame
	var heights:Array[float]=[];var normals:Array[Vector3]=[]
	for p in sites:heights.append(world.height(p.x,p.y));normals.append(world.normal_at(p.x,p.y))
	var before_rays:=rays(world,sites);var source_before:Dictionary=world.survey_detail.snapshot();var fine_before:=world.fine.keys();var active_before:=world.survey_detail.active.duplicate()
	require(world.survey_detail.full_coverage_enabled,"actual full 256-chunk Swiss national 2m survey opt-in active")
	var ring:=SwissScenic.new();world.add_child(ring);ring.configure(world,true,true)
	require(is_instance_valid(ring.refined_ring) and ring.refined_ring.data_ready,"actual 40m exterior source opt-in loaded into real scenic world")
	if not is_instance_valid(ring.refined_ring):quit(2);return
	var refined:Node3D=ring.refined_ring;var info:Dictionary=refined.snapshot()
	require(info.source_posts==769*769 and info.source_spacing_m==40 and info.exact_source_posts>450000 and info.max_core_source_error_m==0.,"genuine 769x769 projected 40m data, exterior exact source outside seam transitions")
	require(info.visual_triangles>900000 and info.visual_triangles<1100000 and info.cullable_tiles>100 and info.cullable_tiles<=128,"bounded indexed 40m exterior mesh budget and cullable spatial sections")
	require(info.fan_cells>800 and info.max_inner_seam_error_m<.001 and info.max_exterior_seam_error_m<.002,"all refined fan edges join true 10m playable border and existing national exterior apron")
	var mesh_triangles:=0;var seam_vertices:Dictionary={};var shared:=0;var max_seam:=0.;var collision_count:=0;var inner_vertices:=0;var patch_vertices:=0;var max_inner:=0.;var max_patch:=0.
	for child in refined.get_children():
		if child is CollisionObject3D or child is CollisionShape3D:collision_count+=1
		if not child is MeshInstance3D:continue
		var arrays:Array=child.mesh.surface_get_arrays(0);var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX];mesh_triangles+=indices.size()/3
		# Every indexed actual rendered edge vertex; ignore unused regular
		# grid vertices behind the external national patch replacement.
		var used:Dictionary={}
		for k in indices:used[k]=true
		for k in used:
			var v:Vector3=vertices[k];var p:=Vector2(v.x,v.z)
			if refined._inner_boundary(p):inner_vertices+=1;max_inner=maxf(max_inner,absf(v.y-world.height(p.x,p.y)))
			if refined._patch_boundary(p):patch_vertices+=1;max_patch=maxf(max_patch,absf(v.y-ring.exterior_patch.height_at(p)))
			var q:=p-Refinement.ORIGIN
			if not is_equal_approx(fposmod(q.x,Refinement.STEP*Refinement.TILE),0.) and not is_equal_approx(fposmod(q.y,Refinement.STEP*Refinement.TILE),0.):continue
			if seam_vertices.has(p):shared+=1;max_seam=maxf(max_seam,absf(float(seam_vertices[p])-v.y))
			else:seam_vertices[p]=v.y
	require(mesh_triangles==info.visual_triangles and collision_count==0,"actual emitted meshes contain exact triangle count and no collision objects")
	require(shared>10000 and max_seam<.001,"actual independently emitted neighboring tile vertices share exact seam heights")
	require(inner_vertices>=4096 and patch_vertices>=1856 and max_inner<.002 and max_patch<.002,"actual indexed seam vertices agree with preserved physical border and national exterior mesh")
	for tick in 3:await physics_frame
	var after_rays:=rays(world,sites);var unchanged:=true;var ray_error:=0.;var before_hits:=0;var after_hits:=0;var terrain_ray_error:=0.
	for i in sites.size():
		var p:=sites[i]
		before_hits+=int(before_rays[i].is_finite());after_hits+=int(after_rays[i].is_finite())
		if before_rays[i].is_finite():terrain_ray_error=maxf(terrain_ray_error,absf(before_rays[i].y-heights[i]))
		unchanged=unchanged and world.height(p.x,p.y)==heights[i] and world.normal_at(p.x,p.y)==normals[i] and before_rays[i].is_finite() and after_rays[i].is_finite()
		if before_rays[i].is_finite() and after_rays[i].is_finite():ray_error=maxf(ray_error,before_rays[i].distance_to(after_rays[i]))
	var source_after:Dictionary=world.survey_detail.snapshot()
	print("ACTUAL NATIONAL RAYS before=",before_hits," after=",after_hits," query_hit_error_m=",terrain_ray_error," before_after_error_m=",ray_error)
	require(unchanged and before_hits==4 and after_hits==4 and ray_error<.001 and terrain_ray_error<.01,"actual national2m height/normal queries and four Jolt ray results unchanged by exterior detail")
	require(fine_before==world.fine.keys() and active_before==world.survey_detail.active and source_before.total_source_loads==source_after.total_source_loads,"no physical collision tile, microtile, or source-cache activation by visual ring")
	var actual_skyline:=SwissSurveyedSkyline.new();root.add_child(actual_skyline);actual_skyline.configure(ring,false)
	require(actual_skyline.exact_national_seating and actual_skyline.seated_count==501 and actual_skyline.max_seat_offset_m==0.,"original surveyed national exterior skyline remains exactly seated, never shifted")
	print("SWISS_SCENIC_40M_QA ",JSON.stringify({"checks":checks,"failures":failures,"ring":info,"actual_mesh_triangles":mesh_triangles,"shared_vertices":shared,"shared_height_error_m":max_seam,"inner_seam_vertices":inner_vertices,"outer_patch_seam_vertices":patch_vertices,"inner_seam_error_m":max_inner,"outer_patch_seam_error_m":max_patch,"collision_ray_error_m":ray_error,"real_jolt_rays_before":before_hits,"real_jolt_rays_after":after_hits,"ray_to_query_error_m":terrain_ray_error,"exact_surveyed_buildings":actual_skyline.seated_count}))
	quit(failures)
