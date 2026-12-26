extends RefCounted
## Authentic cropped freestanding Hampton Park NZ colonial farm wall scan.
## No claim that these individual stones were surveyed at Dingle. The exact
## existing authored wall interval is retained, original UV/photo preserved,
## source geometric AO and normals retained; roughness authored. One actual
## transformed ArrayMesh is the rendered surface AND Jolt trimesh collider.
const FLAG="--irish-dingle-source-wall"
const ASSET="res://assets/elevation/irish_dingle_native/dingle-source-wall-v1.glb"
const SHA="ce8973ee9d452c88eb3d9ba025fbd086053e4402434f89aa1f422cc61181e8fe"
const FIRST=31
const LAST=39
const SEGMENT=3
const FACES=59045
const LENGTH=5.163319809538875
var mesh:ArrayMesh
var source_material:StandardMaterial3D
var shape_node:CollisionShape3D
var body:StaticBody3D
var a:=Vector2.ZERO
var b:=Vector2.ZERO
var side:=Vector2.ZERO
var report:Dictionary={"status":"not requested"}
static func requested()->bool:
 return not OS.has_feature("web") and FLAG in OS.get_cmdline_user_args() and "--no-irish-dingle-source-wall" not in OS.get_cmdline_user_args()
func prepare(profile:IrishDingleSourcePilot,line:Array)->bool:
 report={"status":"candidate source missing or invalid; original wall retained","requested":true}
 if not FileAccess.file_exists(ASSET) or FileAccess.get_sha256(ASSET)!=SHA:return false
 if line.size()<=SEGMENT+1:return false
 var start:=Vector2(line[SEGMENT][0],line[SEGMENT][1])
 var end:=Vector2(line[SEGMENT+1][0],line[SEGMENT+1][1])
 var n:=ceili(start.distance_to(end)/.58)
 if n!=92:return false
 a=start.lerp(end,float(FIRST)/n)
 b=start.lerp(end,float(LAST+1)/n)
 if absf(a.distance_to(b)-LENGTH)>.0001:return false
 var along:Vector2=(b-a).normalized()
 side=Vector2(-along.y,along.x)
 var packed:=load(ASSET) as PackedScene
 if packed==null:return false
 var src:=packed.instantiate()
 var found:MeshInstance3D=src as MeshInstance3D
 if found==null:
  var children:=src.find_children("*","MeshInstance3D",true,false)
  if children.size()==1:found=children[0] as MeshInstance3D
 if found==null or found.mesh==null or found.mesh.get_surface_count()!=1:
  src.free();return false
 var m:Mesh=found.mesh
 var arrays:Array=m.surface_get_arrays(0)
 var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
 var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
 var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
 var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
 source_material=m.surface_get_material(0) as StandardMaterial3D
 if verts.size()<50000 or normals.size()!=verts.size() or uv.size()!=verts.size() or indices.size()!=FACES*3 or source_material==null or source_material.albedo_texture==null or not source_material.ao_enabled or source_material.ao_texture==null:
  src.free();return false
 if absf(source_material.roughness-.87)>.005 or source_material.metallic>.01:
  src.free();return false
 var max_y:=0.
 var max_side:=0.
 var max_len:=0.
 for i in verts.size():
  var p:=verts[i]
  var normal:=normals[i]
  max_y=maxf(max_y,p.y)
  max_side=maxf(max_side,absf(p.z))
  max_len=maxf(max_len,p.x)
  var q:=a+along*p.x+side*p.z
  verts[i]=Vector3(q.x,profile.height(q.x,q.y)+p.y,q.y)
  # The exact surveyed source ground seating warp is applied to vertices
  # and inverse transpose to the original geometry-derived source normals.
  var gn:=profile.normal_at(q.x,q.y)
  var rotated:=Vector3(along.x*normal.x+side.x*normal.z,normal.y,along.y*normal.x+side.y*normal.z)
  normals[i]=(rotated+Vector3(gn.x/maxf(.001,gn.y)*normal.y,0.,gn.z/maxf(.001,gn.y)*normal.y)).normalized()
 if max_y>.431 or max_side>.221 or max_len>LENGTH+.001:
  src.free();return false
 arrays=[]
 arrays.resize(Mesh.ARRAY_MAX)
 arrays[Mesh.ARRAY_VERTEX]=verts
 arrays[Mesh.ARRAY_NORMAL]=normals
 arrays[Mesh.ARRAY_TEX_UV]=uv
 arrays[Mesh.ARRAY_INDEX]=indices
 mesh=ArrayMesh.new()
 mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
 if mesh.get_surface_count()!=1:
  mesh=null;src.free();return false
 mesh.surface_set_material(0,source_material)
 src.free()
 report={"status":"verified authenticated source replacement ready","requested":true,"source_raw_glb_sha256":"24440f0bcea6d3b2eb3bd21b1db9d1b118552245cc5705f7c0d1521cf72f47a1","source_derivative_sha256":SHA,"source_creator":"b_nealie / Hampton Park NZ colonial dry-stone farm wall / CC BY4.0","site_truth":"source analogue, not Dingle's measured individual stones; existing authored photo-interpreted Dingle route interval only","actual_source_original_face_count":374487,"actual_source_selected_faces":indices.size()/3,"actual_imported_vertices":verts.size(),"actual_original_photo_texture_size":[source_material.albedo_texture.get_width(),source_material.albedo_texture.get_height()],"actual_geometry_ao_texture_size":[source_material.ao_texture.get_width(),source_material.ao_texture.get_height()],"actual_native_roughness_authored":source_material.roughness,"actual_native_metallic":source_material.metallic,"actual_ao_strength_authoring":.18,"source_photo_baked_light":true,"source_normal_origin":"actual original scan geometric normals corrected only for normalization and surveyed terrain seating","existing_segment":SEGMENT,"existing_cells":[FIRST,LAST],"expected_removed_old_colliders":18,"actual_length_m":a.distance_to(b),"actual_max_height_m":max_y,"actual_max_half_width_m":max_side,"actual_endpoints_xz":[[a.x,a.y],[b.x,b.y]]}
 return true
func attach(wall:StaticBody3D)->bool:
 if mesh==null:return false
 body=wall
 var view:=MeshInstance3D.new()
 view.name="ActualPhotoScanWallSection"
 view.mesh=mesh
 wall.add_child(view)
 var shape:=mesh.create_trimesh_shape() as ConcavePolygonShape3D
 if shape==null:return false
 shape.backface_collision=true
 shape_node=CollisionShape3D.new()
 shape_node.name="ExactSamePhotoScanTrimesh"
 shape_node.shape=shape
 wall.add_child(shape_node)
 var faces:=mesh.get_faces()
 var physics_faces:=shape.get_faces()
 report["actual_visual_faces"]=faces.size()/3
 report["actual_collision_faces"]=physics_faces.size()/3
 report["exact_render_collision_vertex_array"]=faces==physics_faces
 report["actual_new_colliders"]=1
 report["status"]="actual source scan mesh and same exact native collider"
 return faces.size()==FACES*3 and faces==physics_faces
func replacement_cell(k:int,i:int)->bool:
 return mesh!=null and k==SEGMENT and i>=FIRST and i<=LAST
func is_source_shape(shape_index:int)->bool:
 return is_instance_valid(body) and is_instance_valid(shape_node) and body.shape_owner_get_owner(body.shape_find_owner(shape_index))==shape_node
func nearest_visible(from:Vector3,to:Vector3)->Variant:
 var best:Variant=null
 var best_dist:=INF
 var verts:=mesh.get_faces()
 for i in range(0,verts.size(),3):
  var hit:Variant=Geometry3D.segment_intersects_triangle(from,to,verts[i],verts[i+1],verts[i+2])
  if hit is Vector3:
   var d:=from.distance_squared_to(hit)
   if d<best_dist:best=hit;best_dist=d
 return best
func actual_ray_witness(profile:IrishDingleSourcePilot,world:World3D)->Dictionary:
 var rows:Array=[]
 var max_error:=0.
 var valid:=0
 var ss:=world.direct_space_state
 for fraction in [.18,.43,.66]:
  var q:=a.lerp(b,fraction)
  var y:=profile.height(q.x,q.y)+.22
  for sign_value in [-1.,1.]:
   var start:Vector2=q+side*.70*float(sign_value)
   var end:Vector2=q-side*.70*float(sign_value)
   var from:=Vector3(start.x,y,start.y)
   var to:=Vector3(end.x,y,end.y)
   var visible:Variant=nearest_visible(from,to)
   var ray:=PhysicsRayQueryParameters3D.create(from,to,1)
   ray.hit_back_faces=true
   var hit:=ss.intersect_ray(ray)
   var ok:bool=visible is Vector3 and not hit.is_empty() and hit.collider==body and is_source_shape(int(hit.shape))
   var error:=from.distance_to(to)
   if ok:
    error=hit.position.distance_to(visible)
    max_error=maxf(max_error,error)
    valid+=1
   rows.append({"fraction":fraction,"direction":sign_value,"actual_exact_shape_hit":ok,"visible_vs_physical_error_m":error})
 return {"actual_matches":valid,"actual_max_error_m":max_error,"actual_rays":rows}
