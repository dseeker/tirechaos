extends SceneTree
# Real production source/profile and exterior geometry, no stage/physics allocation.
const Terrain=preload("res://scripts/highland_survey_terrain.gd")
const Exterior=preload("res://scripts/highland_survey_exterior.gd")
func _initialize()->void:
 var p=Terrain.new();p.configure(1)
 if not p.loaded:push_error(p.field.status);quit(1);return
 var ex=Exterior.new()
 if not ex.setup(p,null):push_error("exterior "+ex.field.status+" "+str(ex.snapshot()));ex.free();quit(2);return
 var seam_expected:Dictionary={}
 for row in ex._source_edges():
  for q:Vector2 in row:seam_expected[q]=p.height(q.x,q.y)
 var seen:Dictionary={};var os_seen:Dictionary={};var max_seam:=0.;var max_os:=0.;var max_grid:=0.
 var triangles:=0;var degenerate:=0;var wrong_winding:=0;var checked_vertices:=0;var collider_count:=0
 for child in ex.get_children():
  if child is CollisionObject3D:collider_count+=1
  if not child is MeshInstance3D:continue
  var arr:Array=child.mesh.surface_get_arrays(0)
  var vertices:PackedVector3Array=arr[Mesh.ARRAY_VERTEX];var ix:PackedInt32Array=arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
  for v in vertices:
   var q:=Vector2(v.x,v.z)
   if seam_expected.has(q):
    seen[q]=true;max_seam=maxf(max_seam,absf(v.y-float(seam_expected[q])))
   else:
    var g:Vector2=(q-ex.field.origin)/50.
    var x:=roundi(g.x);var z:=roundi(g.y)
    max_grid=maxf(max_grid,g.distance_to(Vector2(x,z)))
    max_os=maxf(max_os,absf(v.y-(ex.field.post(x,z)-ex.field.datum)))
    os_seen[Vector2i(x,z)]=true
   checked_vertices+=1
  var count:=vertices.size() if ix.is_empty() else ix.size()
  for k in range(0,count,3):
   var a:=vertices[k if ix.is_empty() else ix[k]]
   var b:=vertices[k+1 if ix.is_empty() else ix[k+1]]
   var c:=vertices[k+2 if ix.is_empty() else ix[k+2]]
   var signed:float=(Vector2(b.x,b.z)-Vector2(a.x,a.z)).cross(Vector2(c.x,c.z)-Vector2(a.x,a.z))
   if absf(signed)<.00001:degenerate+=1
   elif signed<0.:wrong_winding+=1
   triangles+=1
 var info:=ex.snapshot()
 info.merge({"unique_exact_edge_expected":seam_expected.size(),"unique_exact_edge_seen":seen.size(),"max_actual_mesh_lidar_edge_error_m":max_seam,"max_os_original_post_error_m":max_os,"max_os_grid_coordinate_error_m":max_grid*50.,"checked_mesh_vertices":checked_vertices,"unique_os_points":os_seen.size(),"actual_triangles":triangles,"degenerate_planar_triangles":degenerate,"wrong_winding_triangles":wrong_winding,"actual_collision_nodes":collider_count})
 print("ACTUAL EXTERIOR MESH ",JSON.stringify(info))
 var result:=0 if seen.size()==seam_expected.size() and max_seam<.001 and max_os<.003 and max_grid<.00005 and triangles==ex.triangles and degenerate==0 and wrong_winding==0 and collider_count==0 else 3
 print(("PASS " if result==0 else "FAIL ")+"actual measured exterior mesh preserves source posts/seams, nondegenerate winding and no collision")
 ex.free();quit(result)
