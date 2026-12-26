extends SceneTree
# Original measured source + additional valid source priority + actual OS NoData fallback.
const Terrain=preload("res://scripts/highland_survey_terrain.gd")
const Exterior=preload("res://scripts/highland_survey_exterior.gd")
func _initialize()->void:
 var p=Terrain.new();p.configure(1)
 if not p.loaded:push_error(p.field.status);quit(1);return
 var ex=Exterior.new()
 if not ex.setup(p,null,true) or ex.halo==null:push_error("halo exterior unavailable "+ex.field.status+" "+str(ex.snapshot()));ex.free();quit(2);return
 var seams:Dictionary={}
 for row in ex._source_edges():
  for q:Vector2 in row:seams[q]=p.height(q.x,q.y)
 var seen:Dictionary={};var measured:Dictionary={};var fallback:Dictionary={}
 var max_seam:=0.;var max_halo:=0.;var max_os:=0.;var max_grid:=0.
 var triangles:=0;var degenerate:=0;var wrong:=0;var collision_nodes:=0
 for child in ex.get_children():
  if child is CollisionObject3D:collision_nodes+=1
  if not child is MeshInstance3D:continue
  var arr:Array=child.mesh.surface_get_arrays(0);var vertices:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
  var ix:PackedInt32Array=arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
  for v in vertices:
   var q:=Vector2(v.x,v.z)
   if seams.has(q):
    seen[q]=true;max_seam=maxf(max_seam,absf(v.y-float(seams[q])))
   elif ex._halo_grid_point(q):
    var actual:float=ex.halo.exact_value(q)
    if is_finite(actual):
     measured[q]=true;max_halo=maxf(max_halo,absf(v.y-(actual-ex.field.datum)))
    else:
     fallback[q]=true;max_os=maxf(max_os,absf(v.y-(ex.field.absolute_height(q)-ex.field.datum)))
   else:
    var g:Vector2=(q-ex.field.origin)/50.
    max_grid=maxf(max_grid,g.distance_to(Vector2(roundi(g.x),roundi(g.y))))
    max_os=maxf(max_os,absf(v.y-(ex.field.post(roundi(g.x),roundi(g.y))-ex.field.datum)))
  var count:=vertices.size() if ix.is_empty() else ix.size()
  for k in range(0,count,3):
   var a:=vertices[k if ix.is_empty() else ix[k]]
   var b:=vertices[k+1 if ix.is_empty() else ix[k+1]]
   var c:=vertices[k+2 if ix.is_empty() else ix[k+2]]
   var signed:float=(Vector2(b.x,b.z)-Vector2(a.x,a.z)).cross(Vector2(c.x,c.z)-Vector2(a.x,a.z))
   if absf(signed)<.00001:degenerate+=1
   elif signed<0.:wrong+=1
   triangles+=1
 var info:=ex.snapshot();info.merge({"halo_source":ex.halo.snapshot(),"original_edges_expected":seams.size(),"original_edges_seen":seen.size(),"actual_unique_halo_measured_vertices":measured.size(),"actual_unique_halo_nodata_os_vertices":fallback.size(),"max_original_edge_error_m":max_seam,"max_original_halo_vertex_error_m":max_halo,"max_os_height_error_m":max_os,"max_os_grid_coordinate_error_m":max_grid*50.,"actual_mesh_triangles":triangles,"degenerate_planar":degenerate,"wrong_winding":wrong,"collision_nodes":collision_nodes})
 print("ACTUAL HIGHLAND HALO MESH ",JSON.stringify(info))
 var result:=0 if seen.size()==seams.size() and measured.size()>40000 and fallback.size()>10000 and max_seam<.001 and max_halo<.001 and max_os<.003 and max_grid<.00005 and triangles==ex.triangles and degenerate==0 and wrong==0 and collision_nodes==0 else 3
 print(("PASS " if result==0 else "FAIL ")+"actual measured halo mesh and OS fallback preserve source posts/seams, winding and no collision")
 ex.free();quit(result)
