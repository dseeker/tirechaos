extends SceneTree
## Pure visual selection/mesh audit, no complete second game/world spawned.
var tests:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	tests+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func work(p:DolomiteSurveyTerrain,k:Vector2i,spacing:int)->Dictionary:
	return DolomiteCliffFacetPilot.new().build_arrays(p,k,spacing)
func run()->void:
	var p:=DolomiteSurveyTerrain.new();p.configure(2)
	if not p.loaded:quit(2);return
	var candidates:=DolomiteCliffFacetPilot.keys(true);var centers:Dictionary={};var tiers:Dictionary={};var sectors:Dictionary={};var low_slope:=0;var source60:=0
	for k in candidates:
		var pos:=p.minimum+Vector2(k)*160.0+Vector2.ONE*80.0
		centers[k]=Vector3(pos.x,p.height(pos.x,pos.y),pos.y)
		var row:Dictionary=candidates[k];var spacing:=int(row.spacing_m);tiers[spacing]=int(tiers.get(spacing,0))+1
		if float(row.fraction_60deg)>0:source60+=1
		else:low_slope+=1
		var bearing:=fposmod(atan2(pos.x+12.0,-pos.y),TAU);var sec:=int(floorf(bearing/TAU*8.0))
		sectors[sec]=int(sectors.get(sec,0))+1
	check(candidates.size()==882 and source60==660 and low_slope==222 and sectors.size()==8,"all measured 45-degree source tiles (including 660 with >=60 and 222 intermediate only), all eight compass sectors")
	check(tiers=={2:57,4:496,8:307,16:22},"all 4 pre-existing adaptive LOD edge spacings included: "+str(tiers))
	# Check that any candidate actually becomes selectable when observed at
	# ordinary scene distance; 882 independent local poses + eight bearings.
	var covered:=0;var max_active:=0;var observed:Dictionary={}
	for k in centers:
		var target:Vector3=centers[k];var eye:=target+Vector3(0,40,130)
		var selected:=DolomiteCliffFacetPilot.select(candidates,centers,eye,(target-eye).normalized(),63,540,{})
		if k in selected:covered+=1
		max_active=maxi(max_active,selected.size())
		for q in selected:observed[q]=true
	check(covered==882 and observed.size()==882 and max_active<=24,"every eligible map tile selected from its actual locality, strict max24 resident: "+str([covered,observed.size(),max_active]))
	# Exact documented comparison camera, external Seiser Alm viewpoint.
	var far_eye:=Vector3(3039.0,p.height(3039.0,-3422.0)+5.0,-3422.0);var far_look:=Vector3(-110,1340,-720)
	var far_selected:=DolomiteCliffFacetPilot.select(candidates,centers,far_eye,(far_look-far_eye).normalized(),20.0,540.0,{})
	var main_count:=0;var santner_count:=0
	for k in far_selected:
		if k.x>=12 and k.x<=17 and k.y>=5 and k.y<=13:main_count+=1
		if k.x>=12 and k.x<=15 and k.y>=5 and k.y<=7:santner_count+=1
	check(far_selected.size()==24 and main_count>=8 and santner_count>=2,"exact external 20-degree panorama prioritizes measured main cliff and Santner: "+str([main_count,santner_count,far_selected]))
	var bearing_examples:Dictionary={};var sample_keys:Dictionary={};var example_tiers:Dictionary={}
	for sector in 8:
		var ang:=float(sector)*TAU/8.0;var e2:=Vector2(sin(ang),-cos(ang))*2160.0;var eye:=Vector3(e2.x,p.height(e2.x,e2.y)+80,e2.y);var target:=Vector3(-12,p.height(-12,0)-180,0)
		var selected:=DolomiteCliffFacetPilot.select(candidates,centers,eye,(target-eye).normalized(),55.0,540.0,{})
		bearing_examples[sector]=selected.size()
		if not selected.is_empty():sample_keys[selected[0]]=true
		var excluded:Dictionary={}
		if not selected.is_empty():excluded[selected[0]]=true
		var next:=DolomiteCliffFacetPilot.select(candidates,centers,eye,(target-eye).normalized(),55.0,540.0,excluded)
		for q in next:
			if excluded.has(q):bad+=1
	check(bearing_examples.size()==8 and sample_keys.size()>=4,"representative camera selections across all 8 geographic sectors, exclusions respected: "+str(bearing_examples))
	for k in candidates:
		var spacing:=int(candidates[k].spacing_m)
		if not example_tiers.has(spacing):example_tiers[spacing]=k;sample_keys[k]=true
	# Actual async pure-data tile build on independent worker, followed by main
	# thread ArrayMesh upload, validate exact shared edge at all spacing tiers.
	var max_tri:=0;var max_vertex:=0;var emitted:=0;var max_error:=0.0;var min_area:=INF;var max_aerr:=0.0;var max_time:=0;var max_boundary_normal_error:=0.0;var marker_error:=0.0;var found_tiers:Dictionary={}
	var base_builder:=RegionalTerrainStream.new();base_builder.profile=p
	for k in sample_keys:
		var spacing:=int(candidates[k].spacing_m);var started:=Time.get_ticks_msec();var t:=Thread.new();t.start(work.bind(p,k,spacing));var res:Dictionary=t.wait_to_finish();max_time=maxi(max_time,Time.get_ticks_msec()-started)
		var baseline:=base_builder._survey_visual_mesh(k,spacing);var baseline_arr:=baseline.surface_get_arrays(0);var bv:PackedVector3Array=baseline_arr[Mesh.ARRAY_VERTEX];var bn:PackedVector3Array=baseline_arr[Mesh.ARRAY_NORMAL];var baseline_normals:Dictionary={}
		for j in bv.size():
			if is_zero_approx(bv[j].x) or is_zero_approx(bv[j].z) or is_equal_approx(bv[j].x,160) or is_equal_approx(bv[j].z,160):baseline_normals[Vector2i(roundi(bv[j].x),roundi(bv[j].z))]=bn[j]
		var mesh:=DolomiteCliffFacetPilot.make_mesh(res.arrays);var arr:Array=mesh.surface_get_arrays(0);var vv:PackedVector3Array=arr[Mesh.ARRAY_VERTEX];var cc:PackedColorArray=arr[Mesh.ARRAY_COLOR];var normals:PackedVector3Array=arr[Mesh.ARRAY_NORMAL];var o:=p.minimum+Vector2(k)*160.0;var boundary:Dictionary={};var area:=0.0;var color_min:=1.0
		for i in vv.size():
			var v:=vv[i];color_min=minf(color_min,cc[i].r)
			if is_zero_approx(v.x) or is_zero_approx(v.z) or is_equal_approx(v.x,160) or is_equal_approx(v.z,160):
				boundary[Vector2i(roundi(v.x),roundi(v.z))]=true;max_error=maxf(max_error,absf(v.y-p.height(o.x+v.x,o.y+v.z)))
				var base_n:Vector3=baseline_normals[Vector2i(roundi(v.x),roundi(v.z))]
				max_boundary_normal_error=maxf(max_boundary_normal_error,base_n.distance_to(normals[i]));marker_error=maxf(marker_error,absf(cc[i].r-1.0))
		for i in range(0,vv.size(),3):
			var a:=Vector2(vv[i+1].x-vv[i].x,vv[i+1].z-vv[i].z).cross(Vector2(vv[i+2].x-vv[i].x,vv[i+2].z-vv[i].z))*.5
			area+=a;min_area=minf(min_area,a)
		max_aerr=maxf(max_aerr,absf(area-25600.0));max_tri=maxi(max_tri,vv.size()/3);max_vertex=maxi(max_vertex,vv.size());emitted+=vv.size()/3
		check(boundary.size()==4*160/spacing and res.metrics.max_source_post_error<.001 and color_min<1.0,"actual asynchronously built tile "+str(k)+" native core and "+str(spacing)+"m original boundary")
		found_tiers[spacing]=true
	base_builder.free()
	check(found_tiers.size()==4 and max_error<.001 and min_area>0.00001 and max_aerr<.08,"actual all four adaptive edge grids preserve measured boundaries and noncrossing XZ coverage")
	check(max_boundary_normal_error<.00001 and marker_error<.00001,"actual exact same boundary normal and white marker as baseline, no abrupt source-normal blend edge: "+str([max_boundary_normal_error,marker_error]))
	# Conservative worst-case budget, based on fixed native core and 3-way
	# triangle fan. Current 24 cap +1 worker, 3 vertices each, 64B/vertex GPU
	# conservative attribute estimate before driver overhead; not GPU timing.
	var max_possible:=2*60*60*3+4*(80+60);var upper_bytes:=24*max_possible*3*64
	check(max_tri<=max_possible and upper_bytes<105000000,"bounded visual triangle and conservative resident mesh attribute budget: "+str([max_tri,max_possible,upper_bytes]))
	# Exercise the exact runtime selection/worker/upload/retire path without
	# constructing another full game's asset/world. Only lightweight mesh
	# holders; real worker outputs are the same ArrayMesh as native renderer.
	var stream:=RegionalTerrainStream.new();stream.profile=p;stream.survey_facet_mapwide=true;stream.survey_facet_keys=candidates;stream.survey_facet_centers=centers
	root.add_child(stream);stream.set_process(false)
	for k in candidates:
		var holder:=MeshInstance3D.new();holder.mesh=null;stream.add_child(holder);stream.coarse[k]=holder;stream.base_meshes[k]=null;stream.survey_cliff_spacings[k]=int(candidates[k].spacing_m)
	var camera:=Camera3D.new();root.add_child(camera);camera.make_current();camera.fov=55
	var first:Vector3=centers[Vector2i(5,11)];camera.position=first+Vector3(0,40,130);camera.look_at(first)
	var deadline:=Time.get_ticks_msec()+9000
	while stream.survey_facet_uploads<3 and Time.get_ticks_msec()<deadline:
		stream._update_facet_lod(.05);await process_frame;OS.delay_msec(10)
	var original_active:=stream.survey_facet_active.keys();var first_uploads:=stream.survey_facet_uploads
	var fine_key:Vector2i=original_active[0] if not original_active.is_empty() else Vector2i.ZERO
	# Same physical fine exclusion behavior as actual stream, not fabricated collision.
	stream.fine[fine_key]={};stream.survey_facet_tick=1.0;stream._update_facet_lod(.05)
	check(first_uploads>=3 and not stream.survey_facet_active.has(fine_key) and stream.coarse[fine_key].mesh==null,"actual worker uploaded real geometry and restored old base upon fine-tile exclusion")
	stream.fine.clear()
	var last:Vector3=centers[Vector2i(25,25)];camera.position=last+Vector3(0,40,130);camera.look_at(last);stream.survey_facet_tick=1.0
	deadline=Time.get_ticks_msec()+9000
	while stream.survey_facet_uploads<first_uploads+3 and Time.get_ticks_msec()<deadline:
		stream._update_facet_lod(.05);await process_frame;OS.delay_msec(10)
	var moved:=true
	for q in original_active:
		if stream.survey_facet_active.has(q):moved=false
	check(moved and stream.survey_facet_uploads>=first_uploads+3 and stream.survey_facet_peak<=24 and stream.survey_facet_retires>=3,"actual camera-local stream retires old tiles and uploads new distant region, max24 cap")
	print("FACET_RUNTIME_STREAM ",JSON.stringify({"uploads":stream.survey_facet_uploads,"retires":stream.survey_facet_retires,"discards":stream.survey_facet_discards,"peak_resident":stream.survey_facet_peak,"peak_main_thread_mesh_upload_ms":stream.survey_facet_peak_upload_ms}))
	stream.queue_free();camera.queue_free();await process_frame
	print("FACET_MAPWIDE_QA ",tests-bad,"/",tests," ",JSON.stringify({"eligible_tiles":candidates.size(),"at_least_60deg":source60,"intermediate_45deg_only":low_slope,"tier_counts":tiers,"sector_counts":sectors,"every_local_pose_reachable":covered,"bearing_selections":bearing_examples,"seiser_alm_exact_external_selection":far_selected,"main_cliff_tiles":main_count,"santner_tiles":santner_count,"max_active":max_active,"actual_async_meshes":sample_keys.size(),"actual_emitted_triangles":emitted,"max_actual_tile_triangles":max_tri,"max_tile_vertices":max_vertex,"max_actual_worker_ms":max_time,"max_shared_edge_error_m":max_error,"max_boundary_normal_vector_error":max_boundary_normal_error,"max_boundary_marker_error":marker_error,"max_projected_area_error_m2":max_aerr,"theoretical_resident_vertex_attribute_bytes_upper":upper_bytes}));quit(bad)
