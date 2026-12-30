extends SceneTree
# Actual source-derived mesh construction in headless QA only, not a
# native runtime activation or raster/physical proof.
const H=preload("res://scripts/dolomite_exterior_regional_detail.gd")
const TARGETS={"full_weight":[Vector2(4096.875,5471.875),2641.8295776367186],"positive_contrast":[Vector2(4128.125,4803.125),2569.9259399414063],"negative_contrast":[Vector2(5365.625,2553.125),2738.6839111328127]}
var failed:=0
var checks:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 checks+=1;failed+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func digest(v:Variant)->String:return H.digest(var_to_bytes(v))
func run()->void:
 check(H.policy(true,"forward_plus",false,false,true,true,900.),"qualified named native policy")
 check(not H.policy(false,"forward_plus",false,false,true,true,900.) and not H.policy(true,"forward_plus",true,false,true,true,900.) and not H.policy(true,"forward_plus",false,true,true,true,900.) and not H.policy(true,"forward_plus",false,false,false,true,900.) and not H.policy(true,"forward_plus",false,false,true,false,900.) and not H.policy(true,"forward_plus",false,false,true,true,1000.),"actual device/profile/datum/default fallback policy")
 check(ExperimentalFeatures.defaults().get("dolomite_exterior_regional_detail")==false and ExperimentalFeatures.cli_decision(&"dolomite_exterior_regional_detail",PackedStringArray(["--dolomite-exterior-regional-detail-review","--no-dolomite-exterior-regional-detail-review"]))==false,"default OFF and explicit negative wins")
 var detail=H.new()
 check(DisplayServer.get_name()=="headless" and RenderingServer.get_rendering_device()==null and not detail.configure(900.) and detail.patches.is_empty(),"actual headless runtime fails closed")
 check(detail.decode_source() and detail.patches.size()==3,"actual approved exact raw source manifest and all three source Float32 resources")
 var profile:=DolomiteSurveyTerrain.new();profile.configure(2)
 var horizon:=DolomiteGeographicHorizon.new()
 check(profile.loaded and horizon.configure(profile) and horizon.loaded and horizon.regional_detail==null and profile.datum_m==900.,"actual original provincial regional/national source loaded, candidate runtime not activated headless")
 if failed!=0:quit(failed);return
 # Explicit QA-only direct call; native runtime active policy remains off.
 horizon.regional_detail=detail
 check(horizon.regional_original_cell_plan()==675,"actual exact aligned original 40m cells across source ring rectangles")
 var stock_ring:=horizon.build_ring(4200.,6400.,40.,false)
 var review_ring:=horizon.build_ring(4200.,6400.,40.,true)
 var stock_tris:=0;var review_tris:=0
 var original_outer:Dictionary={}
 var original_duplicate_mismatch:=0
 for i in stock_ring.size():
  var x:=stock_ring[i].surface_get_arrays(0);var y:=review_ring[i].surface_get_arrays(0)
  check(x[Mesh.ARRAY_VERTEX]==y[Mesh.ARRAY_VERTEX] and x[Mesh.ARRAY_NORMAL]==y[Mesh.ARRAY_NORMAL] and x[Mesh.ARRAY_TEX_UV]==y[Mesh.ARRAY_TEX_UV],"actual original retained ring vertices/normals unchanged")
  var vs:PackedVector3Array=x[Mesh.ARRAY_VERTEX];var old_ix:PackedInt32Array=x[Mesh.ARRAY_INDEX];var new_ix:PackedInt32Array=y[Mesh.ARRAY_INDEX]
  var osn:PackedVector3Array=x[Mesh.ARRAY_NORMAL]
  for j in vs.size():
   var p:=Vector2(vs[j].x,vs[j].z)
   for patch in detail.patches:
    var rect:Rect2=patch.rect
    if p.x>=rect.position.x and p.x<=rect.end.x and p.y>=rect.position.y and p.y<=rect.end.y and absf(H.edge_distance(p,rect))<.0001:
     if original_outer.has(p) and original_outer[p]!=[vs[j],osn[j]]:original_duplicate_mismatch+=1
     original_outer[p]=[vs[j],osn[j]]
  var expected:=PackedInt32Array()
  for j in range(0,old_ix.size(),6):
   var q0:=vs[old_ix[j]];var q1:=vs[old_ix[j+4]]
   if not detail.covers_cell(Vector2(q0.x,q0.z),Vector2(q1.x,q1.z)):expected.append_array(old_ix.slice(j,j+6))
  check(expected==new_ix,"actual retained old cell index order exact, no overlay")
  stock_tris+=old_ix.size()/3;review_tris+=new_ix.size()/3
 check(stock_tris-review_tris==1350 and horizon.regional_cells_replaced==675,"actual 675 old40m cells removed exactly")
 check(original_outer.size()==180 and original_duplicate_mismatch==0,"actual exact original ArrayMesh on all three original perimeter sets")
 var rows:Array=[]
 for patch in detail.patches:
  var rect:Rect2=patch.rect;var inner:=rect.grow(-H.EDGE_STRIP);var origin:Vector2=patch.origin
  var meshes:=horizon.build_regional_patch(patch)
  check(meshes.size()==5,"actual one detailed source grid and four topology strips "+str(patch.name))
  var outer:Dictionary={};var inner_seam:Dictionary={};var area:=0.0;var exact_outer:=true;var exact_inner:=true;var exact_source:=true;var actual_source_posts:=0;var opposite_winding:=0;var mesh_rows:Array=[]
  var raw_position_max:=0.0;var raw_normal_max:=0.0;var actual_position_max:=0.0;var actual_normal_max:=0.0;var analytic_mismatch:=0;var actual_mismatch:=0;var missing_outer:=0
  for mesh in meshes:
   var a:=mesh.surface_get_arrays(0);var vs:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var ns:PackedVector3Array=a[Mesh.ARRAY_NORMAL];var ix:PackedInt32Array=a[Mesh.ARRAY_INDEX]
   mesh_rows.append({"actual_vertices":vs.size(),"actual_indices":ix.size(),"actual_arrays_sha256":digest(a)})
   for i in vs.size():
    var v:=vs[i];var point:=Vector2(v.x,v.z);var edge:=H.edge_distance(point,rect)
    if absf(edge)<.0001:
     outer[point]=[v,ns[i]]
     var raw_pos:=Vector3(point.x,horizon.height(point),point.y);var raw_norm:=horizon.normal(point)
     raw_position_max=maxf(raw_position_max,v.distance_to(raw_pos));raw_normal_max=maxf(raw_normal_max,ns[i].distance_to(raw_norm))
     analytic_mismatch+=int(v!=raw_pos or ns[i]!=raw_norm)
     if not original_outer.has(point):missing_outer+=1;exact_outer=false
     else:
      var original:Array=original_outer[point];var ov:Vector3=original[0];var on:Vector3=original[1]
      actual_position_max=maxf(actual_position_max,v.distance_to(ov));actual_normal_max=maxf(actual_normal_max,ns[i].distance_to(on))
      actual_mismatch+=int(v!=ov or ns[i]!=on)
      exact_outer=exact_outer and is_equal_approx(fposmod(point.x,40.),0.) and is_equal_approx(fposmod(point.y,40.),0.) and v==ov and ns[i]==on
    if absf(H.edge_distance(point,inner))<.0001:
     if inner_seam.has(point):
      exact_inner=exact_inner and inner_seam[point][0]==v and inner_seam[point][1]==ns[i];inner_seam[point][2]+=1
     else:inner_seam[point]=[v,ns[i],1]
    var uv:Vector2=(point-origin)/H.STEP
    if edge>=H.FADE and absf(uv.x-roundf(uv.x))<.0001 and absf(uv.y-roundf(uv.y))<.0001:
     actual_source_posts+=1
     var expected:float=patch.height_values[roundi(uv.y)*H.WIDTH+roundi(uv.x)]-profile.datum_m
     exact_source=exact_source and absf(v.y-expected)<.00025
   for i in range(0,ix.size(),3):
    var x:=vs[ix[i]];var y:=vs[ix[i+1]];var z:=vs[ix[i+2]]
    var signed:float=Vector2(y.x-x.x,y.z-x.z).cross(Vector2(z.x-x.x,z.z-x.z))
    if signed<=0.:opposite_winding+=1
    area+=absf(signed)*.5
  var expected_inner:=2*H.native_axis(inner.position.x,inner.end.x,origin.x).size()+2*H.native_axis(inner.position.y,inner.end.y,origin.y).size()-4
  for x in inner_seam.values():exact_inner=exact_inner and int(x[2])>=2
  check(exact_outer and outer.size()==60,"actual patch outer ArrayMesh vertex+normal exactly match original emitted stock ArrayMesh, no fine T-junction")
  check(exact_inner and inner_seam.size()==expected_inner,"actual shared detailed inner perimeter and strip corners exact")
  check(exact_source and actual_source_posts>25000,"actual native interior 2.5m source posts unchanged")
  check(opposite_winding==0 and absf(area-360000.)<.01,"actual all triangle winding and exactly covered 600m square")
  var target:Array=TARGETS[patch.name];var y:=horizon.regional_patch_height(target[0],patch)+profile.datum_m
  check(absf(y-float(target[1]))<.005,"actual prior matched source target raw extent")
  rows.append({"name":patch.name,"actual_outer_vertices":outer.size(),"original_actual_outer_missing":missing_outer,"original_actual_outer_mismatch":actual_mismatch,"original_actual_outer_position_max":actual_position_max,"original_actual_outer_normal_max":actual_normal_max,"analytic_outer_mismatches":analytic_mismatch,"analytic_outer_position_max":raw_position_max,"analytic_outer_normal_max":raw_normal_max,"actual_inner_seam_vertices":inner_seam.size(),"actual_source_posts":actual_source_posts,"actual_projected_area_m2":area,"actual_target_source_height_absolute_m":y,"actual_meshes":mesh_rows})
 print("DOLOMITE_EXTERIOR_2P5M_SOURCE "+JSON.stringify({"checks":checks,"failures":failed,"actual_source_patch_rows":rows,"actual_headless_runtime_fallback":true,"actual_raster_claim":false,"actual_source_cell_plan":horizon.regional_original_cell_plan(),"actual_stock_ring_triangles":stock_tris,"actual_retained_ring_triangles":review_tris}))
 quit(failed)
