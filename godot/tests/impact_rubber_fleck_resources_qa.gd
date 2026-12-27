extends SceneTree
var failures:=0
var checks:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func run()->void:
 for row in [[.2075,1.9],[.4025,2.93519083958607],[2.0,3.8]]:
  var radius:float=row[0];var strength:float=row[1]
  var before:=TireTerrainFX.rubber_fleck_presentation(radius,strength,true)
  var after:=TireTerrainFX.rubber_fleck_presentation(radius,strength,false)
  var d:Array=after.base_dimensions_m;var mesh:=TireTerrainFX.rubber_fleck_mesh(Vector3(d[0],d[1],d[2]),false)
  var oldd:Array=before.base_dimensions_m;var oldmesh:=TireTerrainFX.rubber_fleck_mesh(Vector3(oldd[0],oldd[1],oldd[2]),true)
  var aabb:=mesh.get_aabb().size
  check(mesh is ArrayMesh and mesh.surface_get_array_len(0)==60 and oldmesh is BoxMesh,"actual twenty-triangle irregular closed chip, not prior rectangular box")
  check(is_equal_approx(aabb.x,float(d[0])) and is_equal_approx(aabb.z,float(d[2])) and aabb.y<.3*aabb.x,"actual native sliver AABB very thin, tapered dimensions")
  check(float(after.max_chip_length_m)<float(before.max_chip_length_m)*.5 and float(after.max_chip_length_m)<radius*.1,"actual fiz-sized chip <5% wheel diameter and under half previous rectangular extent")
  print("DINGLE RUBBER FLECK ACTUAL RESOURCE ",JSON.stringify({"radius":radius,"legacy":before,"candidate":after,"actual_mesh_aabb":[aabb.x,aabb.y,aabb.z],"actual_triangles":mesh.surface_get_array_len(0)/3}))
 for radius in [.2075,.4025]:
  for kind in 3:
   var before:=ImpactSpectacle.chip_presentation(kind,radius,2.93519083958607,true)
   var after:=ImpactSpectacle.chip_presentation(kind,radius,2.93519083958607,false)
   var d:Array=after.base_dimensions_m;var mesh:=TireTerrainFX.rubber_fleck_mesh(Vector3(d[0],d[1],d[2]),false)
   check(mesh is ArrayMesh and mesh.surface_get_array_len(0)==60 and float(after.max_chip_length_m)<float(before.max_chip_length_m)*.5,"actual material-specific decorative chip under half rectangular block length")
   print("DINGLE IMPACT MATERIAL CHIP ACTUAL RESOURCE ",JSON.stringify({"kind":kind,"legacy":before,"candidate":after,"actual_mesh_aabb":str(mesh.get_aabb().size)}))
 print("DINGLE IMPACT FLECK RESOURCE QA ",checks-failures,"/",checks);quit(0 if failures==0 else 3)
