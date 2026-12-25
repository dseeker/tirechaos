extends SceneTree
## Actual source and geometry-only validation. No full game scene or native
## renderer; complete finite exterior ring arrays under real DTM profile.
var tests:=0;var bad:=0
var min_area:=INF;var max_mesh_error:=0.0;var max_normal_error:=0.0;var total_area:=0.0
func _initialize()->void:call_deferred("run")
func ck(ok:bool,msg:String)->void:
	tests+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func measure(mesh:ArrayMesh,h:DolomiteGeographicHorizon)->float:
	var a:Array=mesh.surface_get_arrays(0);var vv:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var nn:PackedVector3Array=a[Mesh.ARRAY_NORMAL];var ix:PackedInt32Array=a[Mesh.ARRAY_INDEX];var area:=0.0
	for q in range(0,vv.size(),17):
		var p:=vv[q];max_mesh_error=maxf(max_mesh_error,absf(p.y-h.height(Vector2(p.x,p.z))));max_normal_error=maxf(max_normal_error,absf(nn[q].length()-1.0))
	for i in range(0,ix.size(),3):
		var x:=vv[ix[i]];var y:=vv[ix[i+1]];var z:=vv[ix[i+2]];var t:=Vector2(y.x-x.x,y.z-x.z).cross(Vector2(z.x-x.x,z.z-x.z))*.5
		min_area=minf(min_area,t);area+=t
	total_area+=area;return area
func run()->void:
	var p:=DolomiteSurveyTerrain.new();p.configure(2);var h:=DolomiteGeographicHorizon.new()
	ck(p.loaded and h.configure(p),"actual original source plus both checksummed official geographic exterior rasters loaded")
	if not h.loaded:quit(2);return
	ck(DolomiteGeographicHorizon.cached_far.size()==1002001 and DolomiteGeographicHorizon.cached_near.size()==410881,"all exact registered 80m and 20m source posts decoded")
	ck(DolomiteGeographicHorizon.cached_manifest.horizon_summary.all_360_coverage and int(DolomiteGeographicHorizon.cached_manifest.horizon_summary.far_exceeds_near_count)==359,"true geographic source coverage for every bearing; 359/360 potential farther horizon angles, not visibility guarantee")
	var old_axis:PackedFloat32Array=ScenicTerrainApron.axis(-2560,2560,16.0,20.0).full;var max_seam_y:=0.0;var max_seam_n:=0.0;var max_seam_resid:=0.0;var max_cont:=0.0;var unique_points:=0
	for side in 4:
		var pts:=DolomiteGeographicHorizon.side_pos(4160,old_axis,side)
		for q in pts:
			max_seam_y=maxf(max_seam_y,absf(h.height(q)-ScenicTerrainApron.height(q,p)));max_seam_n=maxf(max_seam_n,h.normal(q).distance_to(ScenicTerrainApron.normal(q,p)));max_seam_resid=maxf(max_seam_resid,absf(p.surveyed_apron_height(q)-(h.source_absolute(q)-p.datum_m)))
			var out:=Vector2(0,-1) if side==0 else (Vector2.RIGHT if side==1 else (Vector2.DOWN if side==2 else Vector2.LEFT));max_cont=maxf(max_cont,absf(h.height(q+out*.005)-h.height(q)));unique_points+=1
	ck(max_seam_y==0.0 and max_seam_n==0.0,"old exact mixed-resolution apron perimeter unchanged at all "+str(unique_points)+" emitted edge posts")
	ck(max_cont<.08,"actual local seam height continuous over 5mm probe: "+str(max_cont)+", unresolved national-vs-regional edge residual max "+str(max_seam_resid)+"m locally blended")
	var outside_error:=0.0
	for angle in range(0,360,10):
		var a:=deg_to_rad(angle);var v:=Vector2(sin(a),-cos(a));var q:=v*5000.0/maxf(absf(v.x),absf(v.y))
		outside_error=maxf(outside_error,absf(h.height(q)-(h.source_absolute(q)-p.datum_m)))
	ck(outside_error==0.0,"no global or arbitrary vertical shift: exactly independent national/EGM2008 terrain beyond480m seam")
	var mesh_time:=Time.get_ticks_msec();var a1:=DolomiteGeographicHorizon.axis(-4200,4200,40)
	for side in 4:
		var m:=h.build_bridge(4160,4200,old_axis,a1,side);measure(m,h)
		var vv:PackedVector3Array=m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in old_axis.size():
			var q:=DolomiteGeographicHorizon.side_pos(4160,old_axis,side)[i];var v:=vv[i]
			if absf(v.x-q.x)>.001 or absf(v.z-q.y)>.001 or absf(v.y-p.surveyed_apron_height(q))>.001:bad+=1
	var phases:=[[4200.0,6400.0,40.0],[6480.0,12800.0,80.0],[12960.0,25600.0,160.0],[25920.0,40000.0,320.0]]
	for j in phases.size():
		var phase:Array=phases[j];var ms:=h.build_ring(phase[0],phase[1],phase[2]);var area:=0.0
		for m in ms:area+=measure(m,h)
		ck(absf(area-4.0*(pow(float(phase[1]),2)-pow(float(phase[0]),2)))<1.0,"actual geographic ring "+str(j)+" exact projected area / finite "+str(phase[2])+"m LOD")
		if j<phases.size()-1:
			var next:Array=phases[j+1];var aa:=DolomiteGeographicHorizon.axis(-float(phase[1]),float(phase[1]),float(phase[2]));var bb:=DolomiteGeographicHorizon.axis(-float(next[0]),float(next[0]),float(next[2]));var seam_area:=0.0
			for side in 4:seam_area+=measure(h.build_bridge(phase[1],next[0],aa,bb,side),h)
			ck(absf(seam_area-4.0*(pow(float(next[0]),2)-pow(float(phase[1]),2)))<1.0,"actual unequal-spacing seam ring "+str(j)+" exact area, no wall/skirt")
	ck(min_area>0.0 and absf(total_area-4.0*(40000.0*40000.0-4160.0*4160.0))<1.0,"all emitted triangles positive and complete 80km exterior projected coverage without overlaps: "+str(min_area))
	ck(max_mesh_error<.001 and max_normal_error<.0002,"actual mesh heights match geographic renderer function <1mm and normalized actual vertex normals")
	ck(int(h.metrics.mesh_count)==32 and int(h.metrics.triangles)<620000,"bounded 32 render meshes / actual finite exterior triangle budget: "+str(h.metrics.triangles))
	# No collider nodes built by horizon helper, only rendering arrays; no
	# original gameplay terrain changed. Further check original exact summit.
	ck(absf(p.absolute_elevation(-12,0)-2564.3701171875)<.00001 and p.minimum==Vector2(-2560,-2560) and p.maximum==Vector2(2560,2560) and p.fine_spacing_m==1,"original gameplay bounds / measured summit / collision spacing unchanged")
	print("GEOGRAPHIC_HORIZON_QA ",tests-bad,"/",tests," ",JSON.stringify({"mesh":h.metrics,"original_perimeter_posts":unique_points,"max_edge_error_m":max_seam_y,"max_edge_normal_difference":max_seam_n,"max_regional_vs_national_edge_residual_m":max_seam_resid,"max_5mm_continuity_m":max_cont,"max_mesh_source_error_m":max_mesh_error,"max_normal_length_error":max_normal_error,"projected_area_m2":total_area,"minimum_triangle_area_m2":min_area,"mesh_cpu_ms":Time.get_ticks_msec()-mesh_time}));quit(bad)
