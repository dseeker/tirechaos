extends SceneTree
## Small actual source mesh proof; no full gameplay scene or native GPU.
var tests:=0;var bad:=0
func _initialize()->void:call_deferred("run")
func ck(ok:bool,msg:String)->void:
	tests+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func work(p:DolomiteSurveyTerrain,k:Vector2i,spacing:int)->Dictionary:return DolomiteCliffLedgePilot.new().build_arrays(p,k,spacing)
func run()->void:
	var p:=DolomiteSurveyTerrain.new();p.configure(2)
	if not p.loaded:quit(2);return
	var candidates:=DolomiteCliffFacetPilot.keys(true)
	ck(candidates.size()==882 and absf(p.absolute_elevation(-12,0)-2564.3701171875)<.00001,"unchanged exact source height field and mapwide prior candidate selection")
	var total_base:=0;var total_overlay:=0;var total_posts:=0;var max_source_error:=0.0;var max_edge:=0.0;var max_depth:=0.0;var min_mesh_edge:=INF;var max_tile_tri:=0;var max_cpu:=0;var max_normal_error:=0.0;var min_marker:=1.0;var max_bound_cont:=0.0;var overlay_area:=0.0;var visible_area:=0.0;var passes:=0;var folds:=0;var budget_fallback:=0
	var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256)
	var sample_keys:Array[Vector2i]=[Vector2i(14,6),Vector2i(16,10),Vector2i(19,30),Vector2i(5,11),Vector2i(25,6),Vector2i(8,16)]
	# One extra 8m tile from existing coarse candidate source, all4 tiers.
	sample_keys.append(Vector2i(19,11))
	for k in sample_keys:
		var step:=int(candidates[k].spacing_m);var started:=Time.get_ticks_msec();var thread:=Thread.new();thread.start(work.bind(p,k,step));var result:Dictionary=thread.wait_to_finish();max_cpu=maxi(max_cpu,Time.get_ticks_msec()-started)
		var m:=DolomiteCliffLedgePilot.make_ledge_mesh(result.arrays,result.block_arrays);var orig:=m.surface_get_arrays(0);var vv:PackedVector3Array=orig[Mesh.ARRAY_VERTEX];var nn:PackedVector3Array=orig[Mesh.ARRAY_NORMAL];var cc:PackedColorArray=orig[Mesh.ARRAY_COLOR]
		var o:=p.minimum+Vector2(k)*160.0;var native:Dictionary={};var edges:Dictionary={}
		for i in vv.size():
			var v:=vv[i];var wx:=o.x+v.x;var wz:=o.y+v.z
			var q:=(Vector2(wx,wz)-p.field.origin)/2.5
			if absf(q.x-roundf(q.x))<.0001 and absf(q.y-roundf(q.y))<.0001 and v.x>=6 and v.x<=154 and v.z>=6 and v.z<=154:
				var key:=Vector2i(roundi(q.x),roundi(q.y));native[key]=true;max_source_error=maxf(max_source_error,absf(v.y-float(p.field.values[key.y*p.field.width+key.x])+p.datum_m))
			if is_zero_approx(v.x) or is_zero_approx(v.z) or is_equal_approx(v.x,160) or is_equal_approx(v.z,160):
				edges[Vector2i(roundi(v.x),roundi(v.z))]=true;max_edge=maxf(max_edge,absf(v.y-p.height(wx,wz)));max_normal_error=maxf(max_normal_error,absf(nn[i].length()-1.0));min_marker=minf(min_marker,cc[i].r)
		var metric:Dictionary=result.metrics
		ck(native.size()==int(metric.source_posts) and edges.size()==4*160/step and int(metric.authored_centers)==0,"tile "+str(k)+" native core exact original source posts; old scratch fan removed; exact "+str(step)+"m border")
		if m.get_surface_count()==2:
			passes+=1;var overlay:=m.surface_get_arrays(1);var ov:PackedVector3Array=overlay[Mesh.ARRAY_VERTEX];var on:PackedVector3Array=overlay[Mesh.ARRAY_NORMAL];var oc:PackedColorArray=overlay[Mesh.ARRAY_COLOR]
			for i in ov.size():
				var v:=ov[i];min_mesh_edge=minf(min_mesh_edge,minf(minf(v.x,v.z),minf(160.0-v.x,160.0-v.z)));max_normal_error=maxf(max_normal_error,absf(on[i].length()-1.0))
				if not v.is_finite() or not on[i].is_finite() or oc[i].g>.01:bad+=1
			ck(ov.size()/3==int(metric.overlay_triangles) and ov.size()/3<=DolomiteCliffLedgePilot.MAX_OVERLAY_TRIANGLES,"actual coherent second surface, bounded triangles "+str(k));hash.update(ov.to_byte_array())
			max_depth=maxf(max_depth,float(metric.max_depth_m));overlay_area+=float(metric.overlay_area_m2);visible_area+=float(metric.visible_relief_area_m2);total_overlay+=int(metric.overlay_triangles)
		else:ck(k==Vector2i(8,16) or bool(metric.budget_base_only),"low slope remains base-only, no gratuitous jagged meadow")
		max_tile_tri=maxi(max_tile_tri,int(metric.triangles)+int(metric.overlay_triangles));total_base+=int(metric.triangles);total_posts+=native.size();folds+=int(metric.rejected_fold_triangles);budget_fallback+=int(metric.budget_base_only)
		print("LEDGE_TILE ",k," ",JSON.stringify(metric))
	# Sample actual bed boundaries inside independent steep face; both
	# adjacent interval definitions share the same source position and mass.
	var pilot:=DolomiteCliffLedgePilot.new();pilot.build_arrays(p,Vector2i(14,6),2)
	for z in range(-1580,-1450,10):
		for x in range(-300,-180,10):
			var pos:=Vector3(x,p.height(x,z),z);var n:=pilot._normal(pos);var q:=pilot._q(pos);var i:=floori(q/DolomiteCliffLedgePilot.BED_SPACING);var border:=pilot._bed(i)
			var item:Dictionary={"p":pos,"n":n,"q":border}
			var a:=pilot._depth(item,i-1,pilot._bed(i-1),border,0.8,0.0);var b:=pilot._depth(item,i,border,pilot._bed(i+1),0.0,1.0);max_bound_cont=maxf(max_bound_cont,absf(a-b))
	ck(max_bound_cont<.00001,"authored strata depth continuous across adjacent nonperiodic bands, not independently offset triangle fans")
	ck(max_source_error<.001 and max_edge<.001 and absf(min_marker-1.0)<.00001 and max_normal_error<.0002,"exact underlying source, original tile edge and marker unchanged; normals normalized")
	ck(min_mesh_edge>3.9 and max_depth<=DolomiteCliffLedgePilot.MAX_DEPTH and max_tile_tri<=7500+DolomiteCliffLedgePilot.MAX_OVERLAY_TRIANGLES,"overlay never touches original tile boundary, hard resident geometry cap and authored depth bound")
	ck(passes>=5 and total_overlay>30000 and visible_area>30000,"coherent relief actual substantial surface coverage on independent steep bearings")
	var r1:=pilot.build_arrays(p,Vector2i(14,6),2);var first_bytes:PackedByteArray=r1.block_arrays[Mesh.ARRAY_VERTEX].to_byte_array()
	var r2:=DolomiteCliffLedgePilot.new().build_arrays(p,Vector2i(14,6),2)
	ck(first_bytes==r2.block_arrays[Mesh.ARRAY_VERTEX].to_byte_array(),"identical repeated coherent geometry bytes from same source")
	print("LEDGE_QA ",tests-bad,"/",tests," ",JSON.stringify({"sample_tiles":sample_keys.size(),"overlay_tiles":passes,"source_posts":total_posts,"base_triangles":total_base,"overlay_triangles":total_overlay,"overlay_surface_area_m2":overlay_area,"relief_area_over1m_m2":visible_area,"max_behind_boundary_m":min_mesh_edge,"max_authored_depth_m":max_depth,"max_source_post_error_m":max_source_error,"max_border_error_m":max_edge,"max_normal_length_error":max_normal_error,"max_band_depth_continuity_error_m":max_bound_cont,"max_tile_triangles":max_tile_tri,"max_worker_ms":max_cpu,"fold_rejections":folds,"budget_base_only_tiles":budget_fallback,"overlay_geometry_sha256":hash.finish().hex_encode(),"max_resident_vertex_attribute_bytes_upper":24*(7500+DolomiteCliffLedgePilot.MAX_OVERLAY_TRIANGLES)*3*64}));quit(bad)
