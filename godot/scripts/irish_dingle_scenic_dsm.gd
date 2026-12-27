extends RefCounted
## Direct actual .5m DSM in measured remote cells, no object classifications.
const FLAG="--irish-dingle-scenic-dsm"
const PACK="scenic_surface_dsm.bin"
const MANIFEST="scenic-surface-dsm-manifest.json"
const PACK_SHA="c2af79c91a200a1422de3b9e80be947206958e9f8723ea99f88ed1a8e4ebb779"
const MANIFEST_SHA="ec9d86286dc313c8bc010cfb0f71eec318fa47e112dc43c7eb4f647800c4aa0b"
const COUNT=12
const RAW=787436
const POSTS=81
var cells:Dictionary={}
var mesh:ArrayMesh
var report:Dictionary={"requested":false,"actual_ready":false}
static func requested()->bool:
 return FLAG in OS.get_cmdline_user_args() and not OS.has_feature("web")
func prepare(root:String,parent:Dictionary,origin:Vector2,mat:ShaderMaterial)->bool:
 report={"requested":true,"actual_ready":false,"scope":"retain actual 2m source if any finer source validation fails"}
 if not FileAccess.file_exists(root+PACK) or not FileAccess.file_exists(root+MANIFEST) or FileAccess.get_sha256(root+PACK)!=PACK_SHA or FileAccess.get_sha256(root+MANIFEST)!=MANIFEST_SHA:return false
 var raw:=FileAccess.get_file_as_bytes(root+PACK).decompress(RAW,FileAccess.COMPRESSION_DEFLATE)
 if raw.size()!=RAW or raw.slice(0,4).get_string_from_ascii()!="IDF5" or raw.decode_u32(4)!=COUNT or raw.decode_u32(8)!=POSTS*POSTS or raw.decode_u32(12)!=153600:return false
 var offset:=20;var clearance:=INF
 for k in COUNT:
  var key:=Vector2i(raw.decode_s32(offset),raw.decode_s32(offset+4));offset+=8
  if cells.has(key) or not parent.has(key):return false
  var q:=origin+Vector2(key)*40.
  if q.x<130. and q.x+40.> -270. and q.y<290. and q.y+40.> -110.:return false
  clearance=minf(clearance,Vector2(maxf(maxf(-230.-q.x-40.,q.x-90.),0.),maxf(maxf(-70.-q.y-40.,q.y-250.),0.)).length())
  if clearance<40.:return false
  var h:=PackedFloat32Array();h.resize(POSTS*POSTS);var n:=PackedVector3Array();n.resize(POSTS*POSTS)
  for i in POSTS*POSTS:
   var y:=raw.decode_float(offset);var nn:=Vector3(float(raw.decode_s16(offset+4)),float(raw.decode_s16(offset+6)),float(raw.decode_s16(offset+8)))/32767.;offset+=10
   if not is_finite(y) or y< -100. or y>1000. or not nn.is_finite() or absf(nn.length()-1.)>.0001:return false
   h[i]=y;n[i]=nn.normalized()
  cells[key]={"h":h,"n":n}
 if offset!=raw.size() or cells.size()!=COUNT:return false
 var boundary:=0;var shared:=0;var height_error:=0.;var normal_error:=0.
 # Fine-to-existing 2m boundary is the actual old triangle edge. Match its
 # interpolated normals, not a second unrelated smooth mesh or z-fighting.
 for key in cells:
  var data:Dictionary=cells[key];var h:PackedFloat32Array=data.h;var n:PackedVector3Array=data.n
  var old:Dictionary=parent[key]
  for side in 4:
   var delta:=Vector2i.LEFT if side==0 else (Vector2i.RIGHT if side==1 else (Vector2i.UP if side==2 else Vector2i.DOWN))
   if cells.has(key+delta):continue
   for t in POSTS:
    var f:int=t*POSTS if side==0 else (t*POSTS+80 if side==1 else (t if side==2 else 80*POSTS+t))
    var i:=mini(t/4,19);var u:=float(t-i*4)/4.
    var a:int=i*21 if side==0 else (i*21+20 if side==1 else (i if side==2 else 20*21+i))
    var b:=a+(21 if side in [0,1] else 1)
    var expected:=lerpf(old.h[a],old.h[b],u)
    height_error=maxf(height_error,absf(float(h[f])-expected));boundary+=1
    n[f]=old.n[a].lerp(old.n[b],u).normalized()
  cells[key]={"h":h,"n":n}
 for key in cells:
  var data:Dictionary=cells[key]
  for side in [1,3]:
   var delta:=Vector2i.RIGHT if side==1 else Vector2i.DOWN
   if not cells.has(key+delta):continue
   var other:Dictionary=cells[key+delta]
   for t in POSTS:
    var a:int=t*POSTS+80 if side==1 else 80*POSTS+t
    var b:int=t*POSTS if side==1 else t
    height_error=maxf(height_error,absf(float(data.h[a])-float(other.h[b])))
    normal_error=maxf(normal_error,data.n[a].distance_to(other.n[b]));shared+=1
 if height_error>.00003 or normal_error>.00003:return false
 var v:=PackedVector3Array();var n:=PackedVector3Array();var idx:=PackedInt32Array()
 for key in cells:
  var data:Dictionary=cells[key];var q:=origin+Vector2(key)*40.;var first:=v.size()
  for z in POSTS:
   for x in POSTS:
    var i:=z*POSTS+x;v.append(Vector3(q.x+float(x)*.5,data.h[i],q.y+float(z)*.5));n.append(data.n[i])
  for z in POSTS-1:
   for x in POSTS-1:
    var a:=first+z*POSTS+x;var b:=a+1;var c:=a+POSTS;var d:=c+1;idx.append_array(PackedInt32Array([a,b,c,b,d,c]))
 var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX);arrays[Mesh.ARRAY_VERTEX]=v;arrays[Mesh.ARRAY_NORMAL]=n;arrays[Mesh.ARRAY_INDEX]=idx
 mesh=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);mesh.surface_set_material(0,mat)
 if mesh.surface_get_array_index_len(0)/3!=153600:return false
 report={"requested":true,"actual_ready":true,"actual_cells":cells.size(),"actual_true_half_m_triangles":153600,"actual_retired_2m_triangles":9600,"actual_shared_fine_posts":shared,"actual_existing_2m_boundary_posts":boundary,"actual_height_edge_error_m":height_error,"actual_shared_normal_error":normal_error,"actual_min_physical_clearance_m":clearance,"actual_collision_bodies":0,"scope":"actual .5m DSM elevated surface; no material/species/object class inferred; same-owner existing 2m source cells replaced, distant visual-only"}
 return true
