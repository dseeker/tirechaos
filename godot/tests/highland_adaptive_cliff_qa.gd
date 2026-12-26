extends SceneTree
## Genuine original source post/mesh/edge proof; no world movement or collision changes.
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func run()->void:
	var p:=HighlandSurveyTerrain.new();p.configure(1)
	var plan:=HighlandSurveyCliffDetail.plan(p)
	check(p.loaded and not plan.is_empty() and p.fine_spacing_m==1 and p.coarse_spacing_m==8 and p.surveyed_apron_spacing()==8.,"real exact 1m original physical source and explicit measured visual plan")
	if plan.is_empty():quit(2);return
	check(plan.spacings.size()==196 and plan.tier_counts=={2:58,4:55,8:83} and plan.planned_triangles==984800 and plan.selected_worst_tile_p95_m<1.36,"all 196 playable tiles source-selected 2/4/8m, verified bounded plan and measured relief error")
	var stream:=RegionalTerrainStream.new();stream.profile=p;stream.survey_cliff_spacings=plan.spacings
	var max_err:=0.;var tris:Dictionary={};var build_ms:Dictionary={}
	for spacing in [2,4,8]:
		var chosen:=Vector2i(-1,-1);var error:=-1.
		for k:Vector2i in plan.rows:
			if int(plan.spacings[k])!=spacing:continue
			var e:=float(plan.rows[k].p95_height_error_m["8"])
			if e>error:chosen=k;error=e
		var start:=Time.get_ticks_usec()
		var mesh:=stream._survey_visual_mesh(chosen,spacing)
		build_ms[str(spacing)]=float(Time.get_ticks_usec()-start)/1000.
		var arr:Array=mesh.surface_get_arrays(0);var vertices:PackedVector3Array=arr[Mesh.ARRAY_VERTEX];var indices:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
		var origin:=p.minimum+Vector2(chosen)*160.
		for v in vertices:max_err=maxf(max_err,absf(v.y-p.height(origin.x+v.x,origin.y+v.z)))
		tris[str(spacing)]=indices.size()/3
		check(vertices.size()==int(pow(160/spacing+1,2)) and indices.size()/3==2*int(pow(160/spacing,2)),"actual source visual mesh authentic %dm tile grid and triangulation"%spacing)
	check(max_err<.001,"actual source visual mesh posts equal original source, no invented heights")
	# All differing static playable tile edges plus measured apron border;
	# verify actual two-sided connector area and each vertex on source-edge curves.
	var edges:Dictionary={}
	for k:Vector2i in plan.spacings:
		for edge in [Vector3i(k.x,k.y,0),Vector3i(k.x-1,k.y,0),Vector3i(k.x,k.y,1),Vector3i(k.x,k.y-1,1)]:edges[edge]=true
	var tested:=0;var crossings:=0;var max_raw_gap:=0.;var max_edge_error:=0.;var max_area_error:=0.;var seam_tris:=0
	var t0:=Time.get_ticks_usec()
	for edge:Vector3i in edges:
		var k:=Vector2i(edge.x,edge.y);var axis:=Vector2i.RIGHT if edge.z==0 else Vector2i.DOWN;var other:=k+axis
		var a:=int(plan.spacings.get(k,8));var b:=int(plan.spacings.get(other,8))
		if a==b:continue
		var origin:=p.minimum+Vector2(k+axis)*160.
		var along:=Vector2.DOWN if edge.z==0 else Vector2.RIGHT
		var geometry:=RegionalLodSeam.edge_geometry(p,origin,along,a,b)
		var verts:PackedVector3Array=geometry.vertices;var inds:PackedInt32Array=geometry.indices
		tested+=1;crossings+=int(geometry.crossings);max_raw_gap=maxf(max_raw_gap,float(geometry.max_gap_m));seam_tris+=inds.size()/3
		for v in verts:
			var distance:=clampf((Vector2(v.x,v.z)-origin).dot(along),0.,160.)
			var ha:=RegionalLodSeam.edge_height(p,origin,along,distance,a);var hb:=RegionalLodSeam.edge_height(p,origin,along,distance,b)
			max_edge_error=maxf(max_edge_error,minf(absf(v.y-ha),absf(v.y-hb)))
		var area:=0.
		for i in range(0,inds.size(),3):area+=(verts[inds[i+1]]-verts[inds[i]]).cross(verts[inds[i+2]]-verts[inds[i]]).length()*.25
		max_area_error=maxf(max_area_error,absf(area-float(geometry.area_m2)))
	check(tested>100 and seam_tris>0 and max_edge_error<.002 and max_area_error<.04,"all differing static source connectors cover actual two edge curves without arbitrary walls")
	print("HIGHLAND ADAPTIVE SOURCE ",JSON.stringify({"source_hash":plan.source_hash,"manifest_sha256":plan.manifest_sha256,"tier_counts":plan.tier_counts,"base_triangles":plan.baseline_triangles,"candidate_triangles":plan.planned_triangles,"baseline_worst_tile_p95_m":plan.baseline_worst_tile_p95_m,"candidate_worst_tile_p95_m":plan.selected_worst_tile_p95_m,"actual_mesh_max_post_error_m":max_err,"actual_sample_mesh_triangles":tris,"actual_sample_mesh_build_ms":build_ms,"static_seams_tested":tested,"actual_two_sided_seam_triangles":seam_tris,"source_edge_crossings":crossings,"raw_preclosure_gap_max_m":max_raw_gap,"actual_seam_vertex_error_m":max_edge_error,"actual_seam_area_error_m2":max_area_error,"actual_seam_audit_ms":float(Time.get_ticks_usec()-t0)/1000.}))
	stream.free()
	print("HIGHLAND ADAPTIVE SOURCE QA ",checks-bad,"/",checks)
	quit(bad)
