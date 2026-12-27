extends RefCounted
## An actual measured 3D source cliff ledge, not a heightmap extrusion.
## Only one connected original class-2 ground component wholly in old
## classified ocean visual ownership; never changes terrain, seal or physics.
const FLAG="--irish-dingle-copc-cliff-ledge"
const FILE="actual_measured_coast_cliff.bin"
const MANIFEST="actual-measured-cliff-manifest.json"
const PACK_SHA="0fa6e200b35dda8cf47f03b24e3af2a89fb1ce76a05b4766cd23fa12d756d62e"
const META_SHA="50ef3ccca735720b1a38970559c6e3bd0a2a06a1259ec7bd89901f21c58e8d7e"
const RAW_BYTES=39406
const VERTICES=1039
const FACES=1724
const MARGIN=.025
var mesh:ArrayMesh
var report:Dictionary={"requested":false,"actual_ready":false}
static func requested()->bool:
 return IrishDingleSourcePilot.requested() and FLAG in OS.get_cmdline_user_args()
func prepare(root:String,old_mask:Image,sea:float)->bool:
 report={"requested":true,"actual_ready":false,"status":"actual source ledge validation failed; original coast untouched"}
 if old_mask==null or old_mask.get_width()!=926 or old_mask.get_height()!=806:return false
 if not FileAccess.file_exists(root+FILE) or not FileAccess.file_exists(root+MANIFEST) or FileAccess.get_sha256(root+FILE)!=PACK_SHA or FileAccess.get_sha256(root+MANIFEST)!=META_SHA:return false
 var meta:Variant=JSON.parse_string(FileAccess.get_file_as_string(root+MANIFEST))
 if not meta is Dictionary or int(meta.actual_strict_original_vertex_membership_count)!=VERTICES or int(meta.actual_no_overlap_candidate_triangles)!=FACES or int(meta.actual_strict_candidate_connected_components)!=1:return false
 var raw:=FileAccess.get_file_as_bytes(root+FILE).decompress(RAW_BYTES,FileAccess.COMPRESSION_DEFLATE)
 if raw.size()!=RAW_BYTES or raw.slice(0,4).get_string_from_ascii()!="IDC3" or raw.decode_u32(4)!=VERTICES or raw.decode_u32(8)!=FACES or raw.decode_u32(12)!=1:return false
 var points:=PackedVector3Array();var normals:=PackedVector3Array();var idx:=PackedInt32Array();points.resize(VERTICES);normals.resize(VERTICES);idx.resize(FACES*3)
 var off:=16;var min_clearance:=INF;var min_sea:=INF;var max_sea:=0.
 for i in VERTICES:
  var q:=Vector3(raw.decode_float(off),raw.decode_float(off+4),raw.decode_float(off+8));off+=12
  if not q.is_finite() or q.x<119. or q.x>137. or q.z<509. or q.z>521. or q.y-sea<=MARGIN:return false
  min_sea=minf(min_sea,q.y-sea);max_sea=maxf(max_sea,q.y-sea)
  min_clearance=minf(min_clearance,Vector2(maxf(maxf(-230.-q.x,q.x-90.),0.),maxf(maxf(-70.-q.z,q.z-250.),0.)).length())
  points[i]=q
 if min_clearance<260. or max_sea>11.34:return false
 for i in VERTICES:
  var n:=Vector3(float(raw.decode_s16(off)),float(raw.decode_s16(off+2)),float(raw.decode_s16(off+4)))/32767.;off+=6
  if not n.is_finite() or absf(n.length()-1.)>.0001:return false
  normals[i]=n.normalized()
 var max_edge:=0.;var area:=0.;var edges:Dictionary={};var connected:Dictionary={}
 for i in FACES:
  var a:=raw.decode_s32(off);var b:=raw.decode_s32(off+4);var c:=raw.decode_s32(off+8);off+=12
  if a<0 or b<0 or c<0 or a>=VERTICES or b>=VERTICES or c>=VERTICES or a==b or a==c or b==c:return false
  idx[i*3]=a;idx[i*3+1]=b;idx[i*3+2]=c
  var va:=points[a];var vb:=points[b];var vc:=points[c];var cross:Vector3=(vb-va).cross(vc-va)
  if cross.length()<.023:return false
  area+=cross.length()*.5
  max_edge=maxf(max_edge,maxf(va.distance_to(vb),maxf(va.distance_to(vc),vb.distance_to(vc))))
  if max_edge>1.02001:return false
  # Independently validate the full projected triangle bounding rectangle
  # and a positive 2.5cm margin. Existing old ocean shader discards every
  # such cell; this can never overlay any old land surface or the seal.
  var low:=Vector2(minf(va.x,minf(vb.x,vc.x)),minf(va.z,minf(vb.z,vc.z)))
  var high:=Vector2(maxf(va.x,maxf(vb.x,vc.x)),maxf(va.z,maxf(vb.z,vc.z)))
  var lo:=Vector2i(((low-Vector2.ONE*MARGIN+Vector2(30230.,20070.))/40.+Vector2.ONE*.5).floor())
  var hi:=Vector2i(((high+Vector2.ONE*MARGIN+Vector2(30230.,20070.))/40.+Vector2.ONE*.5).floor())
  for y in range(lo.y,hi.y+1):
   for x in range(lo.x,hi.x+1):
    if x<0 or y<0 or x>=926 or y>=806:return false
    var px:=old_mask.get_pixel(x,y)
    if px.g<.5 or px.r<.5:return false
  for pair in [[a,b],[a,c],[b,c]]:
   var key:=Vector2i(mini(pair[0],pair[1]),maxi(pair[0],pair[1]));edges[key]=int(edges.get(key,0))+1
   if int(edges[key])>2:return false
   for j in [0,1]:
    if not connected.has(pair[j]):connected[pair[j]]=[]
    connected[pair[j]].append(pair[1-j])
 if off!=raw.size() or connected.size()!=VERTICES:return false
 var visits:Dictionary={0:true};var queue:Array[int]=[0];var cursor:=0
 while cursor<queue.size():
  var current:=queue[cursor];cursor+=1
  for n in connected[current]:
   if visits.has(n):continue
   visits[n]=true;queue.append(n)
 if visits.size()!=VERTICES or absf(area-135.750091)>.003:return false
 var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX);arrays[Mesh.ARRAY_VERTEX]=points;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_INDEX]=idx
 mesh=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
 var mat:=ShaderMaterial.new();mat.shader=preload("res://shaders/irish_dingle_copc_cliff.gdshader")
 for tex in [["rock_color","albedo"],["rock_roughness","roughness"],["rock_normal","normal"]]:
  var asset:=load("res://assets/terrain/rock_ground_02_%s.jpg"%tex[1]) as Texture2D
  if asset==null:return false
  mat.set_shader_parameter(tex[0],asset)
 mesh.surface_set_material(0,mat)
 if mesh.get_surface_count()!=1 or mesh.surface_get_array_index_len(0)!=FACES*3 or mesh.surface_get_array_len(0)!=VERTICES:return false
 report={"requested":true,"actual_ready":true,"status":"actual connected measured source cliff ledge with exact no-overlap ownership", "actual_source_copc_sha256":str(meta.actual_source_sha256),"actual_manifest_sha256":META_SHA,"actual_pack_sha256":PACK_SHA,"actual_original_class2_vertex_membership":VERTICES,"actual_bound_native_vertices":mesh.surface_get_array_len(0),"actual_bound_native_triangles":mesh.surface_get_array_index_len(0)/3,"actual_strict_connected_components":1,"actual_max_supported_face_edge_m":max_edge,"actual_area_m2":area,"actual_old_ocean_bbox_margin_m":MARGIN,"actual_above_game_water_min_max_m":[min_sea,max_sea],"actual_nearest_physical_bound_m":min_clearance,"actual_old_land_or_seal_removed":0,"actual_collision_bodies":0,"actual_other_source_cliff_groups_not_overlaid":2,"source_scope":str(meta.scope)}
 return true
func attach(scene:Node3D)->void:
 var mi:=MeshInstance3D.new();mi.name="MeasuredDingleCOPCCliffLedge";mi.mesh=mesh;mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;mi.extra_cull_margin=180.;scene.add_child(mi)
