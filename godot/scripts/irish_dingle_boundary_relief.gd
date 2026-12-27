extends RefCounted
## Exact measured remote source boundary candidate. Existing fine 12-cell
## DSM and physical DTM/collision domain are untouched. No object species inferred.
const FLAG="--irish-dingle-measured-boundary-complete"
const PACK="scenic_complete_boundaries.bin"
const MANIFEST="scenic-complete-boundaries-manifest.json"
const PACK_SHA="dfade729f111c5aea2ada5735f3c33f0c6e883e18c0344a16ed606be9a80cf5b"
const MANIFEST_SHA="c9218f2e3bd6f4ba61cbc4d7844b57d9e8710400ebb5d49b79af73af4c857d4b"
const APPEARANCE="observed_surface_detail_complete_1m.png"
const APPEARANCE_MANIFEST="observed-complete-appearance-manifest.json"
const APPEARANCE_SHA="92479b27e44416cd80aa54b3c2988c0054c0e7ddee68f0a0c7aff9ef474023e8"
const APPEARANCE_MANIFEST_SHA="bd336164d07eef7ab7637ce48b2a4e2427311fd1826f709ed9564c9a2a95393b"
const COUNT=56
const POSTS=81
const RAW=3674628
const TRIANGLES=716800
var cells:Dictionary={}
var meshes:Array[ArrayMesh]=[]
var report:Dictionary={"requested":false,"actual_ready":false}
static func requested()->bool:
 return IrishDingleSourcePilot.requested() and FLAG in OS.get_cmdline_user_args()
func prepare(root:String,parent:Dictionary,existing_fine:Dictionary,origin:Vector2,mat:ShaderMaterial)->bool:
 report={"requested":true,"actual_ready":false,"scope":"retain accepted existing source 2m/old fine geometry when candidate validation fails"}
 if IrishDingleSourcePilot.asset_hash(root+PACK)!=PACK_SHA or IrishDingleSourcePilot.asset_hash(root+MANIFEST)!=MANIFEST_SHA:return false
 if IrishDingleSourcePilot.asset_hash(root+APPEARANCE)!=APPEARANCE_SHA or IrishDingleSourcePilot.asset_hash(root+APPEARANCE_MANIFEST)!=APPEARANCE_MANIFEST_SHA:return false
 var source_image:=IrishDingleSourcePilot.source_image(root+APPEARANCE)
 if source_image==null or source_image.get_size()!=Vector2i(2000,3000):return false
 var manifest:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(root+MANIFEST))
 if int(manifest.actual_total_cells)!=COUNT or int(manifest.raw_bytes)!=RAW or int(manifest.actual_true_half_m_triangles)!=TRIANGLES:return false
 var raw:=FileAccess.get_file_as_bytes(root+PACK).decompress(RAW,FileAccess.COMPRESSION_DEFLATE)
 if raw.size()!=RAW or raw.slice(0,4).get_string_from_ascii()!="IDBE" or raw.decode_u32(4)!=COUNT or raw.decode_u32(8)!=POSTS*POSTS or raw.decode_u32(12)!=TRIANGLES or raw.decode_u32(16)!=1:return false
 var offset:=20;var clearance:=INF
 for k in COUNT:
  var key:=Vector2i(raw.decode_s32(offset),raw.decode_s32(offset+4));offset+=8
  if cells.has(key) or not parent.has(key) or existing_fine.has(key):return false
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
 var boundary:=0;var shared:=0;var old_fine_shared:=0;var height_error:=0.;var normal_error:=0.;var old_fine_height_error:=0.;var old_fine_normal_error:=0.
 var canonical_boundary_normals:Dictionary={}
 # Exact same-owner parent 2m boundary; actual old fine cells have the same
 # original parent edge. Confirm both without editing existing fine arrays.
 for key in cells:
  var data:Dictionary=cells[key];var h:PackedFloat32Array=data.h;var n:PackedVector3Array=data.n;var old:Dictionary=parent[key]
  for side in 4:
   var delta:=Vector2i.LEFT if side==0 else (Vector2i.RIGHT if side==1 else (Vector2i.UP if side==2 else Vector2i.DOWN))
   if cells.has(key+delta):continue
   for t in POSTS:
    var f:int=t*POSTS if side==0 else (t*POSTS+80 if side==1 else (t if side==2 else 80*POSTS+t))
    var i:=mini(t/4,19);var u:=float(t-i*4)/4.
    var a:int=i*21 if side==0 else (i*21+20 if side==1 else (i if side==2 else 20*21+i));var b:=a+(21 if side in [0,1] else 1)
    height_error=maxf(height_error,absf(float(h[f])-lerpf(old.h[a],old.h[b],u)));boundary+=1
    n[f]=old.n[a].lerp(old.n[b],u).normalized()
    # At concave boundary corners, all adjacent new cells must inherit the
    # same exact parent-edge normal, even if a particular cell sees only
    # a shared edge at that global corner.
    var post:Vector2i=key*80+Vector2i(f%POSTS,int(f/POSTS))
    if canonical_boundary_normals.has(post) and n[f].distance_to(canonical_boundary_normals[post])>.00003:return false
    canonical_boundary_normals[post]=n[f]
    if existing_fine.has(key+delta):
     var fine:Dictionary=existing_fine[key+delta];var ff:int=t*POSTS+80 if side==0 else (t*POSTS if side==1 else (80*POSTS+t if side==2 else t))
     old_fine_height_error=maxf(old_fine_height_error,absf(float(h[f])-float(fine.h[ff])));old_fine_normal_error=maxf(old_fine_normal_error,n[f].distance_to(fine.n[ff]));old_fine_shared+=1
  cells[key]={"h":h,"n":n}
 for key in cells:
  var data:Dictionary=cells[key];var n:PackedVector3Array=data.n
  for i in POSTS*POSTS:
   var post:Vector2i=key*80+Vector2i(i%POSTS,int(i/POSTS))
   if canonical_boundary_normals.has(post):n[i]=canonical_boundary_normals[post]
  data.n=n;cells[key]=data
 for key in cells:
  var data:Dictionary=cells[key]
  for side in [1,3]:
   var delta:=Vector2i.RIGHT if side==1 else Vector2i.DOWN
   if not cells.has(key+delta):continue
   var other:Dictionary=cells[key+delta]
   for t in POSTS:
    var a:int=t*POSTS+80 if side==1 else 80*POSTS+t;var b:int=t*POSTS if side==1 else t
    height_error=maxf(height_error,absf(float(data.h[a])-float(other.h[b])));normal_error=maxf(normal_error,data.n[a].distance_to(other.n[b]));shared+=1
 if height_error>.00003 or normal_error>.00003 or old_fine_height_error>.00003 or old_fine_normal_error>.00003:return false
 # Spatial batches keep ordinary native view culling rather than one giant
 # mesh forcing all 56 selected cells into every actual camera.
 var groups:Dictionary={}
 for key in cells:
  var data:Dictionary=cells[key];var q:=origin+Vector2(key)*40.;var group:=Vector2i(floori(float(key.x)/4.),floori(float(key.y)/4.))
  if not groups.has(group):groups[group]={"v":PackedVector3Array(),"n":PackedVector3Array(),"idx":PackedInt32Array()}
  var box:Dictionary=groups[group];var v:PackedVector3Array=box.v;var n:PackedVector3Array=box.n;var idx:PackedInt32Array=box.idx;var first:=v.size()
  for z in POSTS:
   for x in POSTS:
    var i:=z*POSTS+x;v.append(Vector3(q.x+float(x)*.5,data.h[i],q.y+float(z)*.5));n.append(data.n[i])
  for z in POSTS-1:
   for x in POSTS-1:
    var a:=first+z*POSTS+x;var b:=a+1;var c:=a+POSTS;var d:=c+1;idx.append_array(PackedInt32Array([a,b,c,b,d,c]))
  groups[group]={"v":v,"n":n,"idx":idx}
 var tris:=0;var vertices:=0
 for key in groups:
  var d:Dictionary=groups[key];var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX);arrays[Mesh.ARRAY_VERTEX]=d.v;arrays[Mesh.ARRAY_NORMAL]=d.n;arrays[Mesh.ARRAY_INDEX]=d.idx
  var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);mesh.surface_set_material(0,mat)
  if mesh.get_surface_count()!=1:return false
  tris+=mesh.surface_get_array_index_len(0)/3;vertices+=mesh.surface_get_array_len(0);meshes.append(mesh)
 if tris!=TRIANGLES or vertices!=COUNT*POSTS*POSTS:return false
 report={"requested":true,"actual_ready":true,"actual_cells":cells.size(),"actual_true_half_m_triangles":tris,"actual_retired_parent_2m_triangles":COUNT*800,"actual_net_new_triangles":tris-COUNT*800,"actual_source_manifest_sha256":MANIFEST_SHA,"actual_source_pack_sha256":PACK_SHA,"actual_shared_fine_posts":shared,"actual_parent_2m_boundary_posts":boundary,"actual_canonical_boundary_normal_posts":canonical_boundary_normals.size(),"actual_existing_old_fine_edge_posts":old_fine_shared,"actual_height_edge_error_m":height_error,"actual_shared_normal_error":normal_error,"actual_existing_old_fine_height_error_m":old_fine_height_error,"actual_existing_old_fine_normal_error":old_fine_normal_error,"actual_min_physical_clearance_m":clearance,"actual_collision_bodies":0,"actual_spatial_batches":meshes.size(),"actual_pure_source_posts":manifest.actual_pure_source_posts,"actual_pure_DSM_core_posts":manifest.actual_pure_DSM_core_posts,"actual_pure_DTM_posts":manifest.actual_pure_DTM_posts,"actual_bounded_feature_shoulder_posts":manifest.actual_bounded_feature_shoulder_posts,"actual_unclassified_elevated_posts_excluded":manifest.actual_unclassified_elevated_posts_excluded,"actual_complete_source_classification":manifest.actual_source_inputs.complete_four_tile_classification,"actual_real_raised_posts_ge_0_4m":manifest.actual_raised_over_dtm_posts_ge_0_4m,"scope":"Actual complete source-connected narrow measured DSM core, tall-neighbor exclusion, bounded shoulder over genuine .5m DTM. No clipped unclassified elevated masses; beyond reachable domain; previous fine 12 unchanged."}
 return true
func attach(scene:Node3D)->void:
 for i in meshes.size():
  var mi:=MeshInstance3D.new();mi.name="ActualDingleMeasuredBoundaryHalfM_%03d"%i;mi.mesh=meshes[i];mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;mi.extra_cull_margin=80.;scene.add_child(mi)
