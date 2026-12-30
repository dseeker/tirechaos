extends SceneTree
## Actual source mesh arrays only. No renderer or gameplay claim.
const H=preload("res://scripts/dolomite_geographic_horizon.gd")
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func arrays(mesh:ArrayMesh)->Array:
	return mesh.surface_get_arrays(0)
func report_mesh(mesh:ArrayMesh,h:DolomiteGeographicHorizon)->Dictionary:
	var a:=arrays(mesh)
	var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var n:PackedVector3Array=a[Mesh.ARRAY_NORMAL];var ix:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	var area:=0.0;var min_area:=INF;var max_err:=0.0;var max_normal:=0.0;var valid:=true
	for j in v.size():
		var p:=v[j];valid=valid and p.is_finite() and n[j].is_finite()
		max_err=maxf(max_err,absf(p.y-h.height(Vector2(p.x,p.z))));max_normal=maxf(max_normal,absf(n[j].length()-1.0))
	for j in range(0,ix.size(),3):
		var p:=v[ix[j]];var q:=v[ix[j+1]];var r:=v[ix[j+2]]
		var a2:=Vector2(q.x-p.x,q.z-p.z).cross(Vector2(r.x-p.x,r.z-p.z))*.5
		min_area=minf(min_area,a2);area+=a2
	return {"area":area,"min_area":min_area,"max_error":max_err,"max_normal_error":max_normal,"finite":valid,"triangles":int(ix.size()/3)}
func posts(meshes:Array[ArrayMesh])->Dictionary:
	var result:Dictionary={}
	for mesh in meshes:
		var a:=arrays(mesh);var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var n:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
		for j in v.size():
			var p:=v[j];var key:=Vector2i(roundi(p.x),roundi(p.z))
			assert(absf(p.x-key.x)<.001 and absf(p.z-key.y)<.001)
			if result.has(key):assert(result[key]==[p.y,n[j]])
			else:result[key]=[p.y,n[j]]
	return result
func edge_points(mesh:ArrayMesh,r:float)->Dictionary:
	var d:Dictionary={};var a:=arrays(mesh);var vv:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var nn:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
	for i in vv.size():
		var p:=vv[i]
		if maxf(absf(p.x),absf(p.z))==r:d[Vector2i(roundi(p.x),roundi(p.z))]=[p.y,nn[i]]
	return d
func sha(a:Variant)->String:
	var ctx:=HashingContext.new();ctx.start(HashingContext.HASH_SHA256);ctx.update(var_to_bytes(a));return ctx.finish().hex_encode()
func run()->void:
	var pos:=PackedStringArray([H.NEAR_POSTS_FLAG]);var neg:=PackedStringArray([H.NEAR_POSTS_FLAG,H.NEAR_POSTS_NEGATIVE])
	ck(H.exterior_near_spacing(PackedStringArray(),true,false,false,"forward_plus",true)==40. and H.exterior_near_spacing(neg,true,false,false,"forward_plus",true)==40.,"default/explicit negative keep exact40m")
	ck(H.exterior_near_spacing(pos,true,false,false,"forward_plus",true)==20.,"explicit true desktop source geometry uses registered20m")
	ck(H.exterior_near_spacing(pos,false,false,false,"forward_plus",true)==40. and H.exterior_near_spacing(pos,true,true,false,"forward_plus",true)==40. and H.exterior_near_spacing(pos,true,false,true,"forward_plus",true)==40. and H.exterior_near_spacing(pos,true,false,false,"mobile",true)==40. and H.exterior_near_spacing(pos,true,false,false,"gl_compatibility",true)==40. and H.exterior_near_spacing(pos,true,false,false,"forward_plus",false)==40.,"no named geographic route/Web/mobile/Compatibility/no actual device fallback unchanged")
	ck(RenderingServer.get_rendering_device()==null and H.native_near_spacing()==40.,"actual headless cannot enable runtime render-only review")
	var p:=DolomiteSurveyTerrain.new();p.configure(2)
	var h:=DolomiteGeographicHorizon.new()
	ck(p.loaded and h.configure(p) and H.cached_near.size()==410881 and H.cached_far.size()==1002001,"exact source rasters and actual old geographic profile")
	if not h.loaded:quit(2);return
	var stock:=h.build_ring(4200.,6400.,40.);var dense:=h.build_ring(4200.,6400.,20.)
	var sp:=posts(stock);var dp:=posts(dense)
	var parity:=true
	for k in sp:parity=parity and dp.has(k) and sp[k]==dp[k]
	ck(parity,"all actual old ring source vertex heights and normals preserved at shared coordinates")
	var count:=0;var n5:=0;var n10:=0;var n20:=0;var max_error:=0.0;var sum_sq:=0.0;var max_point:=Vector2i.ZERO;var stock_y:=0.0;var new_y:=0.0
	for k:Vector2i in dp:
		if sp.has(k) or maxi(abs(k.x),abs(k.y))<4640:continue
		var ix:=mini(floori(float(k.x)/40.)*40,6360);var iz:=mini(floori(float(k.y)/40.)*40,6360)
		var a:=Vector2i(ix,iz);var b:=a+Vector2i(40,0);var c:=a+Vector2i(0,40);var d:=a+Vector2i(40,40)
		assert(sp.has(a) and sp.has(b) and sp.has(c) and sp.has(d))
		var fx:=float(k.x-ix)/40.;var fz:=float(k.y-iz)/40.
		var old:=float(sp[a][0])*(1.-fx-fz)+float(sp[b][0])*fx+float(sp[c][0])*fz if fx+fz<=1. else float(sp[d][0])*(fx+fz-1.)+float(sp[b][0])*(1.-fz)+float(sp[c][0])*(1.-fx)
		var actual:=float(dp[k][0]);var e:=absf(actual-old);count+=1;sum_sq+=e*e;n5+=int(e>=5.);n10+=int(e>=10.);n20+=int(e>=20.)
		if e>max_error:max_error=e;max_point=k;stock_y=old;new_y=actual
	ck(count==146832 and absf(max_error-68.25)<.002 and max_point==Vector2i(4100,5500),"actual emitted source posts recover measured independent omitted source relief maximum")
	# Predeclared exact independent source float32 model threshold intervals:
	# count outside ±1mm representation zone; actual count reported separately.
	# Exact count, max coordinate and angular source scope are not relaxed.
	ck(n5>=4368 and n5<=4440 and n10>=1141 and n10<=1152 and n20>=210 and n20<=211 and absf(sqrt(sum_sq/count)-2.150059555946496)<.001,"actual emitted source omitted relief distribution matches independent exact registered source metric")
	var total_stock:=0;var total_dense:=0;var ring_area:=0.0;var source_ok:=true
	for mesh in stock:
		var q:=report_mesh(mesh,h);total_stock+=int(q.triangles)
		source_ok=source_ok and q.finite and q.min_area>0. and q.max_error<.001 and q.max_normal_error<.0002
	for mesh in dense:
		var q:=report_mesh(mesh,h);total_dense+=int(q.triangles);ring_area+=q.area
		source_ok=source_ok and q.finite and q.min_area>0. and q.max_error<.001 and q.max_normal_error<.0002
	ck(source_ok and total_stock==116600 and total_dense==466400 and absf(ring_area-93280000.)<1.,"all measured exterior ring mesh triangles positive, finite, exact registered heights and area")
	var old_axis:PackedFloat32Array=ScenicTerrainApron.axis(-2560,2560,16.0,20.0).full
	var inner20:=H.axis(-4200,4200,20.);var outer20:=H.axis(-6400,6400,20.);var far80:=H.axis(-6480,6480,80.)
	var near_edges:=0;var far_edges:=0;var seam_area0:=0.;var seam_area1:=0.;var seam_ok:=true;var seam_tris:=0
	for side in 4:
		var m:=h.build_bridge(4160.,4200.,old_axis,inner20,side);var q:=report_mesh(m,h);seam_area0+=q.area;seam_tris+=int(q.triangles)
		seam_ok=seam_ok and q.finite and q.min_area>0. and q.max_error<.001 and q.max_normal_error<.0002
		var ea:=edge_points(m,4160.);var eb:=edge_points(m,4200.)
		for v in H.side_pos(4160.,old_axis,side):
			var k:=Vector2i(v);seam_ok=seam_ok and ea.has(k) and absf(float(ea[k][0])-p.surveyed_apron_height(v))<.001 and Vector3(ea[k][1]).distance_to(p.surveyed_apron_normal(v))<.0002;near_edges+=1
		for k in eb:seam_ok=seam_ok and dp.has(k) and eb[k]==dp[k]
		m=h.build_bridge(6400.,6480.,outer20,far80,side);q=report_mesh(m,h);seam_area1+=q.area;seam_tris+=int(q.triangles)
		seam_ok=seam_ok and q.finite and q.min_area>0. and q.max_error<.001 and q.max_normal_error<.0002
		ea=edge_points(m,6400.);eb=edge_points(m,6480.)
		for k in ea:seam_ok=seam_ok and dp.has(k) and ea[k]==dp[k];far_edges+=1
		for k in eb:
			var v:=Vector2(k);seam_ok=seam_ok and absf(float(eb[k][0])-h.height(v))<.001 and Vector3(eb[k][1]).distance_to(h.normal(v))<.0002
	ck(seam_ok and near_edges==1924 and far_edges>=2560 and absf(seam_area0-4.*(4200.*4200.-4160.*4160.))<1. and absf(seam_area1-4.*(6480.*6480.-6400.*6400.))<1.,"actual unchanged apron boundary and both unequal-spacing exterior bridge seams match source and full area")
	ck(seam_tris==6808 and p.minimum==Vector2(-2560,-2560) and p.maximum==Vector2(2560,2560) and p.fine_spacing_m==1 and absf(p.absolute_elevation(-12,0)-2564.3701171875)<.00001,"actual playable field bounds/summit/grid unchanged; render-only near meshes")
	print("DOLOMITE ACTUAL SOURCE POST GEOMETRY ",JSON.stringify({"stock_ring_triangles":total_stock,"dense_ring_triangles":total_dense,"dense_first_two_bridges_triangles":seam_tris,"predicted_full_exterior_stock_triangles":502280,"predicted_full_exterior_dense_triangles":854200,"old_source_posts":sp.size(),"new_source_posts":dp.size(),"actual_new_posts_outside_datum_seam":count,"actual_max_error_m":max_error,"actual_max_error_xz":[max_point.x,max_point.y],"stock_world_y":stock_y,"actual_source_world_y":new_y,"actual_rms_m":sqrt(sum_sq/count),"actual_ge5":n5,"actual_ge10":n10,"actual_ge20":n20,"old_apron_perimeter_samples":near_edges,"outer_seam_samples":far_edges,"actual_native_renderer_claim":false,"actual_physical_gameplay_claim":false,"checks":checks,"failures":bad}))
	quit(bad)
