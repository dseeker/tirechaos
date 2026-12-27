extends RefCounted
## Verified actual 2m scenic terrain from Irish OPW .5m DTM support.
## Entire selected domain sits >=40m beyond the unchanged physical pilot.
## No collision bodies, score, force or overlay on an uncut old mesh.
const FLAG="--irish-dingle-scenic-relief"
const MANIFEST="scenic-relief-manifest.json"
const MANIFEST_SHA="28167cc9bfe68b654dcd4f15863780ae694c2e527f56c9a0708d33ad34372072"
const PACK="scenic_source_relief.bin"
const PACK_SHA="1caad05fab7e9abcbc316a6c50b1e90bdb20e2cf411b7991b8d133a62bde2be2"
const RAW_BYTES=2178094
const COUNT=493
const POST=21
const PER_CELL=441
const NEW_TRIS=394400
var cells:Dictionary={}
var meshes:Array[ArrayMesh]=[]
var report:Dictionary={"requested":false,"actual_source_ready":false}
var min_physical_clearance:=INF
var surface_dsm=preload("res://scripts/irish_dingle_scenic_dsm.gd").new()
var fine_ready:=false
var boundary_relief=preload("res://scripts/irish_dingle_boundary_relief.gd").new()
var boundary_ready:=false
static func requested()->bool:
 return IrishDingleSourcePilot.requested()
func prepare(root:String,old:PackedFloat32Array,nx:int,nz:int,origin:Vector2,mask:Image,mat:ShaderMaterial)->bool:
 report={"requested":true,"actual_source_ready":false,"status":"source validation failed; original coarse visual geometry retained"}
 if nx!=926 or nz!=806 or old.size()!=nx*nz or origin!=Vector2(-30230.,-20070.) or mask==null:return false
 if not FileAccess.file_exists(root+PACK) or not FileAccess.file_exists(root+MANIFEST) or FileAccess.get_sha256(root+PACK)!=PACK_SHA or FileAccess.get_sha256(root+MANIFEST)!=MANIFEST_SHA:return false
 var manifest:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(root+MANIFEST))
 if int(manifest.actual_selected_40m_cells)!=COUNT or int(manifest.actual_new_2m_triangles)!=NEW_TRIS or int(manifest.raw_bytes)!=RAW_BYTES:return false
 var raw:=FileAccess.get_file_as_bytes(root+PACK).decompress(RAW_BYTES,FileAccess.COMPRESSION_DEFLATE)
 if raw.size()!=RAW_BYTES or raw.slice(0,4).get_string_from_ascii()!="IDF2" or raw.decode_u32(4)!=COUNT or raw.decode_u32(8)!=PER_CELL or raw.decode_u32(12)!=NEW_TRIS or raw.decode_u32(16)!=1:return false
 var offset:=20
 for cell_index in COUNT:
  var key:=Vector2i(raw.decode_s32(offset),raw.decode_s32(offset+4));offset+=8
  if cells.has(key) or key.x<=0 or key.y<=0 or key.x>=nx-1 or key.y>=nz-1:return false
  var q:Vector2=origin+Vector2(key)*40.
  if q.x< -1230. or q.y< -1470. or q.x+40.>770. or q.y+40.>1530.:return false
  if q.x<130. and q.x+40.> -270. and q.y<290. and q.y+40.> -110.:return false
  var clearance:=Vector2(maxf(maxf(-230.-(q.x+40.),q.x-90.),0.),maxf(maxf(-70.-(q.y+40.),q.y-250.),0.)).length()
  min_physical_clearance=minf(min_physical_clearance,clearance)
  if clearance<40.:return false
  for d in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.DOWN,Vector2i(1,1)]:
   var c:=mask.get_pixel(key.x+d.x,key.y+d.y)
   if c.g<.5 or c.r>.5 or c.b>.5:return false
  var h:=PackedFloat32Array();h.resize(PER_CELL)
  var n:=PackedVector3Array();n.resize(PER_CELL)
  for i in PER_CELL:
   var y:=raw.decode_float(offset)
   var nn:=Vector3(float(raw.decode_s16(offset+4)),float(raw.decode_s16(offset+6)),float(raw.decode_s16(offset+8)))/32767.
   offset+=10
   if not is_finite(y) or y< -100. or y>1000. or not nn.is_finite() or absf(nn.length()-1.)>.0001:return false
   h[i]=y;n[i]=nn.normalized()
  cells[key]={"h":h,"n":n}
 if offset!=raw.size() or cells.size()!=COUNT:return false
 # Independent actual decoded mesh boundary and shared source edge checks.
 # Exact shared normals are decoded from the same packed source lattice.
 var e:=edge_witness(old,nx)
 if not e.get("valid",false):return false
 fine_ready=surface_dsm.requested() and surface_dsm.prepare(root,cells,origin,mat)
 if not fine_ready:return false
 boundary_ready=boundary_relief.requested() and boundary_relief.prepare(root,cells,surface_dsm.cells,origin,mat)
 var groups:Dictionary={}
 for key in cells:
  if fine_ready and surface_dsm.cells.has(key):continue
  if boundary_ready and boundary_relief.cells.has(key):continue
  var group:=Vector2i(floori(float(key.x)/8.),floori(float(key.y)/8.))
  if not groups.has(group):groups[group]={"v":PackedVector3Array(),"n":PackedVector3Array(),"idx":PackedInt32Array()}
  var b:Dictionary=groups[group];var data:Dictionary=cells[key]
  var v:PackedVector3Array=b.v;var normals:PackedVector3Array=b.n;var idx:PackedInt32Array=b.idx
  var first:=v.size()
  var q:Vector2=origin+Vector2(key)*40.
  for z in POST:
   for x in POST:
    var j:=z*POST+x
    v.append(Vector3(q.x+float(x)*2.,data.h[j],q.y+float(z)*2.));normals.append(data.n[j])
  for z in POST-1:
   for x in POST-1:
    var aa:=first+z*POST+x;var bb:=aa+1;var cc:=aa+POST;var dd:=cc+1
    idx.append_array(PackedInt32Array([aa,bb,cc,bb,dd,cc]))
  groups[group]={"v":v,"n":normals,"idx":idx}
 var tris:=0;var verts:=0
 for key in groups:
  var d:Dictionary=groups[key];var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX)
  arrays[Mesh.ARRAY_VERTEX]=d.v;arrays[Mesh.ARRAY_NORMAL]=d.n;arrays[Mesh.ARRAY_INDEX]=d.idx
  var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);mesh.surface_set_material(0,mat)
  if mesh.get_surface_count()!=1:return false
  tris+=mesh.surface_get_array_index_len(0)/3;verts+=mesh.surface_get_array_len(0)
  meshes.append(mesh)
 var expected_tris:=NEW_TRIS-(9600 if fine_ready else 0)-(44800 if boundary_ready else 0)
 var expected_verts:=COUNT*PER_CELL-(12*PER_CELL if fine_ready else 0)-(56*PER_CELL if boundary_ready else 0)
 if tris!=expected_tris or verts!=expected_verts:return false
 report={"requested":true,"actual_source_ready":true,"status":"decoded true surveyed distant visual surfaces and exact old-cell seam checks passed","actual_manifest_sha256":MANIFEST_SHA,"actual_pack_sha256":PACK_SHA,"actual_selected_old_cells":cells.size(),"actual_new_2m_triangles":tris,"actual_vertices":verts,"actual_batched_meshes":meshes.size(),"actual_pure_source_unique_nodes":manifest.actual_pure_source_nodes,"actual_authored_6m_transition_nodes":manifest.actual_authored_edge_blend_nodes,"actual_unsafe_old_edge_rejected_cells":manifest.rejected_coarse_cells.unsafe_old_edge_relief_transition,"actual_max_source_old_authored_seam_residual_m":manifest.actual_max_source_old_residual_in_authored_blend_m,"actual_min_distance_to_physical_bound_m":min_physical_clearance,"actual_source_replacement_area_m2":manifest.actual_replaced_area_m2,"actual_shared_edge_posts":e.shared,"actual_old_outer_edge_posts":e.old_posts,"actual_old_outer_height_error_m":e.old_error,"actual_shared_height_error_m":e.shared_error,"actual_shared_normal_error":e.shared_normal_error,"actual_collision_bodies":0,"scope":"explicit distant visual source replacement, no physical terrain or collar overlap, only exact selected old coarse cells are cut"}
 report["actual_fine_dsm"]=surface_dsm.report
 report["actual_boundary_relief"]=boundary_relief.report
 report["actual_all_source_triangles"]=tris+(153600 if fine_ready else 0)+(716800 if boundary_ready else 0)
 return true
func edge_witness(old:PackedFloat32Array,nx:int)->Dictionary:
 var shared:=0;var old_posts:=0;var old_error:=0.;var shared_error:=0.;var shared_n_error:=0.
 for key in cells:
  var d:Dictionary=cells[key]
  for side in 4:
   var delta:=Vector2i.LEFT if side==0 else (Vector2i.RIGHT if side==1 else (Vector2i.UP if side==2 else Vector2i.DOWN))
   var neighbor:Vector2i=key+delta
   var both:=cells.has(neighbor)
   # Count each actual shared edge only once.
   if both and side in [0,2]:continue
   for i in POST:
    var index:int=i*POST if side==0 else (i*POST+20 if side==1 else (i if side==2 else 20*POST+i))
    if both:
     var other:Dictionary=cells[neighbor]
     var j:int=i*POST if side==1 else i
     shared_error=maxf(shared_error,absf(float(d.h[index])-float(other.h[j])))
     shared_n_error=maxf(shared_n_error,d.n[index].distance_to(other.n[j]));shared+=1
    else:
     var a:Vector2i=key+Vector2i.RIGHT if side==1 else (key+Vector2i.DOWN if side==3 else key)
     var b:Vector2i=a+(Vector2i.DOWN if side in [0,1] else Vector2i.RIGHT)
     var expected:=lerpf(old[a.y*nx+a.x],old[b.y*nx+b.x],float(i)/20.)
     old_error=maxf(old_error,absf(float(d.h[index])-expected));old_posts+=1
 return {"valid":shared==17094 and shared_error==0. and shared_n_error==0. and old_error<.00003,"shared":shared,"old_posts":old_posts,"old_error":old_error,"shared_error":shared_error,"shared_normal_error":shared_n_error}
func attach(scene:Node3D)->void:
 if boundary_ready:boundary_relief.attach(scene)
 if fine_ready:
  var finer:=MeshInstance3D.new();finer.name="ActualDingleScenicSurveyHalfMDSM";finer.mesh=surface_dsm.mesh;finer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;finer.extra_cull_margin=180.;scene.add_child(finer)
 for i in meshes.size():
  var mi:=MeshInstance3D.new();mi.name="ActualDingleScenicSurvey2m_%03d"%i;mi.mesh=meshes[i];mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;mi.extra_cull_margin=180.;scene.add_child(mi)
