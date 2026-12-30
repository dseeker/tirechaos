extends SceneTree
# Original actual measured DEM resource, representative real emitted source
# ArrayMeshes and fail-closed native policy. No actual 3D raster claim here.
const H=preload("res://scripts/swiss/swiss_complete_coarse20_review.gd")
const RAW_SHA:="25db3d3b378398beb2842ce84d2d422135db7d5030c640b4943791522449e96b"
var failed:=0
var tests:=0
var out:=""
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 tests+=1;failed+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func digest(b:PackedByteArray)->String:
 var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(b);return h.finish().hex_encode()
func run()->void:
 for a in OS.get_cmdline_user_args():
  if a.begins_with("--coarse20-source-out="):out=a.trim_prefix("--coarse20-source-out=")
 check(not out.is_empty() and DirAccess.dir_exists_absolute(out),"actual evidence path")
 check(H.policy(true,"forward_plus",false,false,true,true,4,false),"qualified declared native source policy")
 check(not H.policy(false,"forward_plus",false,false,true,true,4,false),"default OFF policy")
 check(not H.policy(true,"forward_plus",true,false,true,true,4,false) and not H.policy(true,"forward_plus",false,true,true,true,4,false),"Web/mobile fallback")
 check(not H.policy(true,"forward_plus",false,false,false,true,4,false) and not H.policy(true,"forward_plus",false,false,true,false,4,false),"actual device/full source requirement")
 check(not H.policy(true,"forward_plus",false,false,true,true,8,false) and not H.policy(true,"forward_plus",false,false,true,true,4,true),"baseline crag and Terrain3D fallback")
 check(ExperimentalFeatures.defaults().get("swiss_complete_coarse20_review")==false and ExperimentalFeatures.cli_decision(&"swiss_complete_coarse20_review",PackedStringArray(["--swiss-complete-coarse20-review","--no-swiss-complete-coarse20-review"]))==false,"default OFF and explicit negative wins")
 check(DisplayServer.get_name()=="headless" and RenderingServer.get_rendering_device()==null and not H.live_policy(true,4),"actual headless device fallback")
 var raw:PackedByteArray=SwissTerrain.DEM.elevation_m.to_byte_array()
 check(raw.size()==1025*1025*4 and digest(raw)==RAW_SHA,"actual original imported source DEM Float32 bytes")
 var f:=FileAccess.open(out.path_join("actual-dem-posts.f32"),FileAccess.WRITE)
 check(f!=null,"write actual source raw evidence")
 if f!=null:f.store_buffer(raw);f.close()
 var world:=SwissTerrain.new()
 var rows:Array=[]
 for k in [Vector2i(0,0),Vector2i(7,4),Vector2i(12,12),Vector2i(15,15)]:
  var edges:Array=[]
  for step in [4,2]:
   var mesh:=world._coarse_mesh_at_stride(k,step)
   var a:=mesh.surface_get_arrays(0);var vs:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var ns:PackedVector3Array=a[Mesh.ARRAY_NORMAL];var indices:PackedInt32Array=a[Mesh.ARRAY_INDEX]
   check(vs.size()==(1472 if step==4 else 5248) and ns.size()==vs.size() and indices.size()==(3648 if step==4 else 12672),"actual emitted source mesh original count")
   var exact:=true;var edge:Dictionary={}
   for v in vs:
    var ix:=roundi(v.x/10.);var iz:=roundi(v.z/10.)
    exact=exact and absf(v.x-float(ix)*10.)<.001 and absf(v.z-float(iz)*10.)<.001 and v.y==SwissTerrain.DEM.sample_vertex(k.x*64+ix,k.y*64+iz)
    if ix==0 or iz==0 or ix==64 or iz==64:edge[Vector2i(ix,iz)]=v.y
   check(exact and edge.size()==256,"actual every emitted vertex measured, all full perimeter source posts")
   edges.append(edge)
   rows.append({"tile":[k.x,k.y],"step":step,"actual_vertices":vs.size(),"actual_indices":indices.size(),"actual_mesh_sha256":digest(var_to_bytes(a))})
  check(edges[0]==edges[1],"actual unchanged source seam posts")
 world.free()
 print("SWISS_COMPLETE20_SOURCE "+JSON.stringify({"tests":tests,"failures":failed,"actual_source_sha256":digest(raw),"actual_mesh_rows":rows,"actual_headless_fallback":true,"actual_raster_claim":false}))
 quit(failed)
