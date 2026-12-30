extends SceneTree
# Isolated actual source typed-vertex witness. Only existing SwissTerrain
# methods and the exact original authored pond setup; no full world or render.
const KEYS:=[Vector2i(5,7),Vector2i(6,7),Vector2i(10,7),Vector2i(14,8),Vector2i(14,9),Vector2i(11,15)]
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func run()->void:
 var w:=SwissTerrain.new()
 check(DisplayServer.get_name()=="headless" and RenderingServer.get_rendering_device()==null,"actual headless source only")
 for i in SwissTerrain.POND_LOCS.size():
  var p:Vector2=SwissTerrain.POND_LOCS[i]
  w.ponds.append({"center":p,"radius":22.0 if i==3 else 24.0,"depth":.38,"level":SwissTerrain.DEM.height(p.x,p.y)-.30})
 check(w.ponds.size()==4,"exact original four authored pond source setup")
 var rows:Array=[]
 for stride in [4,2]:
  for key in KEYS:
   var mesh:=w._coarse_mesh_at_stride(key,stride)
   var a:=mesh.surface_get_arrays(0);var vs:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var ix:PackedInt32Array=a[Mesh.ARRAY_INDEX]
   var mismatches:=0;var raw_mismatches:=0;var nonpond_mismatches:=0;var max_delta:=0.0
   for v in vs:
    var px:=roundi(v.x/10.);var pz:=roundi(v.z/10.)
    var raw_y:float=w._sample_vertex(key.x*64+px,key.y*64+pz)
    var expected:Vector3=w._vertex(key,px,pz)
    mismatches+=int(v!=expected)
    if v.y!=raw_y:
     raw_mismatches+=1;max_delta=maxf(max_delta,absf(v.y-raw_y))
     var world_point:Vector2=SwissTerrain.DEM.origin_m+Vector2(key.x*64+px,key.y*64+pz)*SwissTerrain.DEM.spacing_m
     var in_pond:=false
     for pond in w.ponds:
      if world_point.distance_to(pond.center)<float(pond.radius):in_pond=true;break
     nonpond_mismatches+=int(not in_pond)
   check(mismatches==0 and raw_mismatches>0 and nonpond_mismatches==0 and vs.size()==(5248 if stride==2 else 1472) and ix.size()==(12672 if stride==2 else 3648),"exact actual original typed mesh with separately measured pond analytic delta "+str(key)+" stride "+str(stride))
   rows.append({"tile":[key.x,key.y],"stride":stride,"vertices":vs.size(),"indices":ix.size(),"actual_typed_mismatches":mismatches,"raw_analytic_mismatches":raw_mismatches,"raw_analytic_nonpond_mismatches":nonpond_mismatches,"raw_analytic_max_y_m":max_delta})
 print("SWISS_COMPLETE20_NATIVE_POND_TYPED_SOURCE "+JSON.stringify({"rows":rows,"failures":failures,"actual_headless_only":true,"physical_route_claim":false}))
 w.free();quit(failures)
