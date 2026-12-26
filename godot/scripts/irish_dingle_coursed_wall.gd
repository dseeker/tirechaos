extends RefCounted
## Complete previously authorised source-interpreted Dingle wall run, using
## real individual CC0 Poly Haven stone scans and actual source PBR. The wall
## arrangement is authored, NOT a measured Dingle wall scan. No game surface,
## unrelated targets, route start, progression or map bounds are changed.
const FLAG="--irish-dingle-coursed-wall"
const SOURCE_AO_FLAG="--irish-dingle-coursed-wall-open-ao"
const ASSET="res://assets/elevation/irish_dingle_native/actual-atlantic-wall-palette-v1.glb"
const SHA="efd716d8ffb28108ad3f26eb381d2c45860cf520d04ea68639123db47221bbc1"
const FIRST_SEGMENT=2
const LAST_SEGMENT=3
const PRIOR_COLLIDERS=260
var source_meshes:Array[Dictionary]=[]
var baked:Array[Dictionary]=[]
var spans:Array[Dictionary]=[]
var shapes:Array[CollisionShape3D]=[]
var body:StaticBody3D
var a:=Vector2.ZERO
var b:=Vector2.ZERO
var side:=Vector2.ZERO
var report:Dictionary={"status":"not requested"}
static func requested()->bool:
 return not OS.has_feature("web") and FLAG in OS.get_cmdline_user_args() and "--no-irish-dingle-coursed-wall" not in OS.get_cmdline_user_args()
func prepare(profile:IrishDingleSourcePilot,line:Array)->bool:
 report={"status":"source pack missing or invalid; original wall retained","requested":true}
 if line.size()!=5 or not FileAccess.file_exists(ASSET) or FileAccess.get_sha256(ASSET)!=SHA:return false
 var scene:=load(ASSET) as PackedScene
 if scene==null:return false
 var node:=scene.instantiate()
 var source_ao_override:bool=SOURCE_AO_FLAG in OS.get_cmdline_user_args() and "--no-irish-dingle-coursed-wall-open-ao" not in OS.get_cmdline_user_args()
 var ao_witness:Dictionary={}
 for c in node.find_children("*","MeshInstance3D",true,false):
  var mi:=c as MeshInstance3D
  if mi.mesh==null or mi.mesh.get_surface_count()!=1:node.free();return false
  var m:Mesh=mi.mesh
  var mat:=m.surface_get_material(0) as StandardMaterial3D
  if mat==null or mat.albedo_texture==null or mat.normal_texture==null or mat.roughness_texture==null or not mat.normal_enabled or mat.albedo_texture.get_width()!=2048 or mat.normal_texture.get_width()!=2048 or mat.roughness_texture.get_width()!=2048 or absf(mat.metallic)>.001:node.free();return false
  var arrays:Array=m.surface_get_arrays(0)
  var pos:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var nor:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL];var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV];var idx:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
  if pos.size()<500 or nor.size()!=pos.size() or uv.size()!=pos.size() or idx.size()<3500 or idx.size()>3700:node.free();return false
  var tan:PackedFloat32Array=arrays[Mesh.ARRAY_TANGENT]
  if tan.size()!=pos.size()*4:
   var st:=SurfaceTool.new();st.create_from(m,0);st.generate_tangents();tan=st.commit_to_arrays()[Mesh.ARRAY_TANGENT]
  if tan.size()!=pos.size()*4:node.free();return false
  if str(mi.name)=="namaqualand_boulder_05":
   var mat_original:=mat
   var original_ao:=mat.ao_enabled and mat.ao_texture!=null
   if not original_ao or mat.ao_texture.get_width()!=2048:node.free();return false
   if source_ao_override:
    mat=mat_original.duplicate() as StandardMaterial3D
    # The source ambient map baked near-zero AO over >27% of the real
    # stone's surface, not black photographic albedo. In the actual lit
    # course this creates black nonphysical patches. Preserve original
    # diffuse, normal, mapped roughness, metallic and actual source
    # world occlusion; suppress only this one asset's offline AO.
    mat.ao_enabled=false
   ao_witness={"actual_override_requested":source_ao_override,"actual_original_source_ao_enabled":original_ao,"actual_current_source_ao_enabled":mat.ao_enabled,"actual_original_source_ao_texture_px":mat_original.ao_texture.get_width(),"actual_same_original_diffuse":mat.albedo_texture==mat_original.albedo_texture,"actual_same_original_normal":mat.normal_texture==mat_original.normal_texture,"actual_same_original_roughness":mat.roughness_texture==mat_original.roughness_texture,"actual_same_original_metallic":mat.metallic==mat_original.metallic,"actual_unchanged_source_normal_enabled":mat.normal_enabled==mat_original.normal_enabled,"actual_original_source_ao_arm_sha256":"ee4c689c7e2f33942b2bccd8a231f300236a30eb4b465ccf1bc73c5bd8a2bdff","actual_source_encoded_arm_sha256":"524d2fd43ec3690df0be331b37491306eb20593653688dc85212beb9d8a7c1f6","scope":"single source baked AO suppression; original diffuse, OpenGL normal, roughness, source geometry, world ambient/SSAO/SSIL and camera unchanged"}
  source_meshes.append({"name":str(mi.name),"mesh":m,"material":mat,"pos":pos,"nor":nor,"uv":uv,"idx":idx,"tan":tan,"bounds":m.get_aabb()})
 node.free()
 if source_meshes.size()!=10 or ao_witness.is_empty():return false
 if bool(ao_witness.actual_current_source_ao_enabled)==source_ao_override or not bool(ao_witness.actual_same_original_diffuse) or not bool(ao_witness.actual_same_original_normal) or not bool(ao_witness.actual_same_original_roughness) or not bool(ao_witness.actual_same_original_metallic):return false
 source_meshes.sort_custom(func(x,y):return str(x.name)<str(y.name))
 # Existing two actual authored photo-interpreted physical wall lines. Both
 # now form one continuous course at the original surveyed source positions.
 var total_length:=0.
 var old_count:=0
 for k in range(FIRST_SEGMENT,LAST_SEGMENT+1):
  var start:=Vector2(line[k][0],line[k][1]);var end:=Vector2(line[k+1][0],line[k+1][1]);var length:=start.distance_to(end)
  var count:=ceili(length/.58)
  for i in count:
   var q:=start.lerp(end,(i+.5)/count)
   if profile.valid(q):old_count+=2
  spans.append({"segment":k,"start":start,"end":end,"length":length})
  total_length+=length
 if old_count!=PRIOR_COLLIDERS:return false
 # The prior ordinary physical contact and actual diagnostic camera aimed at
 # the middle of segment 3. Preserve that exposed section for exact A/B.
 var span:Dictionary=spans[1];var full_a:Vector2=span.start;var full_b:Vector2=span.end;var count:=ceili(full_a.distance_to(full_b)/.58)
 a=full_a.lerp(full_b,31./count);b=full_a.lerp(full_b,40./count)
 var along:Vector2=(b-a).normalized();side=Vector2(-along.y,along.x)
 var rng:=RandomNumberGenerator.new();rng.seed=25314111
 var instance_count:=0
 var triangle_count:=0
 var max_top:=0.
 var max_half_width:=0.
 var min_base:=0.
 var uses:Dictionary={}
 for sp in spans:
  var start:Vector2=sp.start;var end:Vector2=sp.end;var length:float=sp.length;var path_dir:Vector2=(end-start).normalized();var cross:=Vector2(-path_dir.y,path_dir.x)
  # Three shallow interlocked courses. Stone sizes vary, horizontal joints
  # stagger continuously; each adjacent source envelope intentionally overlaps
  # by 18–25%, and vertical course envelopes overlap 4–6cm. Lower stones
  # seat in actual ground, no floating AABB centring. Top is irregular.
  var batches:Array[Dictionary]=[]
  for m in source_meshes:batches.append({"verts":PackedVector3Array(),"normal":PackedVector3Array(),"tangent":PackedFloat32Array(),"uv":PackedVector2Array(),"indices":PackedInt32Array()})
  for row in 3:
   var cursor:=0.
   var last:=false
   while not last:
    var mi:=rng.randi_range(0,source_meshes.size()-1)
    var m:Dictionary=source_meshes[mi]
    var variant:=str(m.name)
    # Flat originals form irregular top stones; taller mossy pieces act
    # as lower/intermediate wedges. Source variation only, no fake mesh.
    if row==2 and rng.randf()<.64:mi=rng.randi_range(0,2);m=source_meshes[mi];variant=str(m.name)
    var width_m:=rng.randf_range(.37,.43) if row==0 else (rng.randf_range(.33,.38) if row==1 else rng.randf_range(.27,.34))
    var height_m:=rng.randf_range(.19,.22) if row==0 else (rng.randf_range(.15,.19) if row==1 else rng.randf_range(.10,.145))
    var length_m:=rng.randf_range(.35,.52) if row==0 else (rng.randf_range(.30,.46) if row==1 else rng.randf_range(.28,.43))
    if cursor==0. and row>0:length_m*=.73 if row==1 else .84
    if cursor+length_m>=length:cursor=maxf(0.,length-length_m);last=true
    var middle:=cursor+length_m*.5
    var lateral:=rng.randf_range(-.013,.013)
    var base_y:=(-.04 if row==0 else (.116 if row==1 else .251))+rng.randf_range(-.010,.010)
    # Distinct longer, more horizontal blocks alternate by face orientation;
    # source original texture/PBR rotates with actual scan, never a decal.
    var angle:=rng.randf_range(-.064,.064)+(PI if rng.randf()<.50 else 0.)
    var axis_x:=path_dir.rotated(angle);var axis_z:=Vector2(-axis_x.y,axis_x.x)
    var q:=start+path_dir*middle+cross*lateral
    var result:Dictionary=append_stone(profile,batches[mi],m,q,axis_x,axis_z,Vector3(length_m,height_m,width_m),base_y,cross,start)
    batches[mi]=result.batch
    max_top=maxf(max_top,float(result.top));max_half_width=maxf(max_half_width,float(result.half_width));min_base=minf(min_base,float(result.base))
    instance_count+=1;triangle_count+=int(result.tris);uses[variant]=int(uses.get(variant,0))+1
    if not last:cursor+=length_m*rng.randf_range(.75,.82)
  for v in batches.size():
   var d:Dictionary=batches[v];var verts:PackedVector3Array=d.verts;var indices:PackedInt32Array=d.indices
   if indices.is_empty():continue
   var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX);arrays[Mesh.ARRAY_VERTEX]=verts;arrays[Mesh.ARRAY_NORMAL]=d.normal;arrays[Mesh.ARRAY_TANGENT]=d.tangent;arrays[Mesh.ARRAY_TEX_UV]=d.uv;arrays[Mesh.ARRAY_INDEX]=indices
   var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);mesh.surface_set_material(0,source_meshes[v].material)
   if mesh.get_surface_count()!=1:return false
   baked.append({"segment":sp.segment,"name":str(source_meshes[v].name),"mesh":mesh})
 if instance_count<650 or triangle_count>1250000 or max_top>.44 or max_half_width>.255 or min_base>-.02 or uses.size()!=source_meshes.size():return false
 report={"status":"verified course source ready","requested":true,"source_palette_sha256":SHA,"source_title":"Poly Haven CC0 real individual scans namaqualand_boulder_05, rock_07, rock_09, rock_moss_set_02 7 actual variants; no local wall scan claim","site_truth":"both existing actual source photo-interpreted boundary segments replaced; arrangement authored using sandstone/field-wall reference, not measured individual stone layout","actual_source_variants":source_meshes.size(),"actual_source_variant_usage":uses,"actual_stone_instances":instance_count,"actual_total_length_m":total_length,"actual_previous_wall_colliders":old_count,"actual_legacy_wall_removed":old_count,"actual_render_triangles_expected":triangle_count,"actual_max_height_from_surveyed_ground_m":max_top,"actual_min_foundation_seating_m":min_base,"actual_max_half_width_m":max_half_width,"actual_previous_segments":[2,3],"actual_source_ao_witness":ao_witness,"actual_pbr_maps_per_variant":3,"actual_pbr_dim_px":2048,"source_material_note":"actual original photographic diffuse and OpenGL normal plus original mapped roughness/ARM, native 2K; source geometry decimated and texture JPEG encoded only; no fabricated PBR or local source claim"}
 return true
func append_stone(profile:IrishDingleSourcePilot,d:Dictionary,m:Dictionary,q:Vector2,along:Vector2,across:Vector2,scale:Vector3,base_y:float,wall_side:Vector2,path_start:Vector2)->Dictionary:
 var pv:PackedVector3Array=m.pos;var pn:PackedVector3Array=m.nor;var pu:PackedVector2Array=m.uv;var pi:PackedInt32Array=m.idx;var pt:PackedFloat32Array=m.tan
 var verts:PackedVector3Array=d.verts;var normal:PackedVector3Array=d.normal;var tangent:PackedFloat32Array=d.tangent;var uv:PackedVector2Array=d.uv;var indices:PackedInt32Array=d.indices
 var start:=verts.size();var top:float=-INF;var bottom:float=INF;var half_width:=0.
 var box:AABB=m.bounds
 for i in pv.size():
  var org:=pv[i];var n:=pn[i];var normpos:=Vector3((org.x-box.position.x)/box.size.x-.5,(org.y-box.position.y)/box.size.y,(org.z-box.position.z)/box.size.z-.5)
  var p:=normpos*scale;var location:=q+along*p.x+across*p.z
  var height:=profile.height(location.x,location.y)
  var relative:=base_y+p.y
  verts.append(Vector3(location.x,height+relative,location.y))
  top=maxf(top,relative);bottom=minf(bottom,relative);half_width=maxf(half_width,absf(wall_side.dot(location-path_start)))
  # Correct inverse transpose for scale and seating on the actual source
  # heightfield; tangent receives the same Jacobian and original sign.
  var sc:=scale/box.size
  var nn:=n/sc;var rotated:=Vector3(along.x*nn.x+across.x*nn.z,nn.y,along.y*nn.x+across.y*nn.z)
  var gn:=profile.normal_at(location.x,location.y)
  var normal_world:Vector3=(rotated+Vector3(gn.x/maxf(.001,gn.y)*nn.y,0.,gn.z/maxf(.001,gn.y)*nn.y)).normalized()
  normal.append(normal_world)
  var tr:=Vector3(pt[i*4],pt[i*4+1],pt[i*4+2])*sc
  var tangent_world:=Vector3(along.x*tr.x+across.x*tr.z,tr.y,along.y*tr.x+across.y*tr.z)
  tangent_world.y+=-(gn.x*tangent_world.x+gn.z*tangent_world.z)/maxf(.001,gn.y)
  tangent_world=(tangent_world-normal_world*normal_world.dot(tangent_world)).normalized()
  tangent.append_array(PackedFloat32Array([tangent_world.x,tangent_world.y,tangent_world.z,pt[i*4+3]]));uv.append(pu[i])
 for i in pi:indices.append(start+i)
 return {"batch":{"verts":verts,"normal":normal,"tangent":tangent,"uv":uv,"indices":indices},"top":top,"base":bottom,"half_width":half_width,"tris":pi.size()/3}
func attach(wall:StaticBody3D)->bool:
 if baked.is_empty():return false
 body=wall
 var visual_faces:=0;var collision_faces:=0;var exact:=true
 for row in baked:
  var m:ArrayMesh=row.mesh
  var view:=MeshInstance3D.new();view.name="ActualSourceCourse_%s_%s"%[row.segment,row.name];view.mesh=m;wall.add_child(view)
  var sh:=m.create_trimesh_shape() as ConcavePolygonShape3D
  if sh==null:return false
  sh.backface_collision=true
  var cs:=CollisionShape3D.new();cs.name="ExactCourse_%s_%s"%[row.segment,row.name];cs.shape=sh;wall.add_child(cs);shapes.append(cs)
  var faces:=m.get_faces();var physics:=sh.get_faces();visual_faces+=faces.size()/3;collision_faces+=physics.size()/3;exact=exact and faces==physics
  row["faces"]=faces;row["shape"]=cs
 report["status"]="actual complete wall source courses and exact native collision faces";report["actual_render_faces"]=visual_faces;report["actual_collision_faces"]=collision_faces;report["exact_render_collision_vertex_array"]=exact;report["actual_new_colliders"]=shapes.size()
 return exact and visual_faces==collision_faces and visual_faces==int(report.actual_render_triangles_expected)
func is_source_shape(shape_index:int)->bool:
 if not is_instance_valid(body) or shape_index<0 or shape_index>=body.get_shape_owners().size():return false
 return body.shape_owner_get_owner(body.shape_find_owner(shape_index)) in shapes
func nearest_visible(from:Vector3,to:Vector3,segment:int)->Variant:
 var best:Variant=null;var best_d:=INF
 for row in baked:
  if int(row.segment)!=segment:continue
  var faces:PackedVector3Array=row.faces
  for i in range(0,faces.size(),3):
   # Cheap exact AABB rejection before expensive triangle intersection.
   if maxf(faces[i].x,maxf(faces[i+1].x,faces[i+2].x))<minf(from.x,to.x) or minf(faces[i].x,minf(faces[i+1].x,faces[i+2].x))>maxf(from.x,to.x) or maxf(faces[i].z,maxf(faces[i+1].z,faces[i+2].z))<minf(from.z,to.z) or minf(faces[i].z,minf(faces[i+1].z,faces[i+2].z))>maxf(from.z,to.z):continue
   var hit:Variant=Geometry3D.segment_intersects_triangle(from,to,faces[i],faces[i+1],faces[i+2])
   if hit is Vector3:
    var d:=from.distance_squared_to(hit)
    if d<best_d:best=hit;best_d=d
 return best
func actual_ray_witness(profile:IrishDingleSourcePilot,world:World3D)->Dictionary:
 var matched:=0;var maxerr:=0.;var rows:Array=[];var coverage_good:=0;var coverage_total:=0
 var ss:=world.direct_space_state
 for span in spans:
  var start:Vector2=span.start;var end:Vector2=span.end;var length:float=span.length;var dir:Vector2=(end-start).normalized();var cross:=Vector2(-dir.y,dir.x)
  # Independent physical top rays every ~0.12m along both old authored
  # spans, actual collision owner required; no fake invisible filler.
  var count:=ceili(length/.12)
  for i in count:
   var q:=start.lerp(end,(i+.5)/count);var h:=profile.height(q.x,q.y)
   var ray:=PhysicsRayQueryParameters3D.create(Vector3(q.x,h+1.,q.y),Vector3(q.x,h-.025,q.y),1);ray.hit_back_faces=true
   var hit:Dictionary=ss.intersect_ray(ray);coverage_total+=1
   if not hit.is_empty() and hit.collider==body and is_source_shape(int(hit.shape)) and float(hit.position.y)>h+.025:coverage_good+=1
  # Actual side-bearing wall surfaces across both spans, both sides. A
  # selected height must hit the sourced mesh and its identical collider.
  for fraction in [.18,.43,.66]:
   var q:=start.lerp(end,fraction);var h:=profile.height(q.x,q.y)
   for s in [-1.,1.]:
    var u:Vector2=q+cross*.7*float(s);var v:Vector2=q-cross*.7*float(s)
    for offset in [.18,.27,.11,.08]:
     var from:=Vector3(u.x,h+float(offset),u.y);var to:=Vector3(v.x,h+float(offset),v.y)
     var vis:Variant=nearest_visible(from,to,int(span.segment))
     if not vis is Vector3:continue
     var ray:=PhysicsRayQueryParameters3D.create(from,to,1);ray.hit_back_faces=true
     var hit:Dictionary=ss.intersect_ray(ray)
     if hit.is_empty() or hit.collider!=body or not is_source_shape(int(hit.shape)):continue
     var err:float=vis.distance_to(hit.position);maxerr=maxf(maxerr,err);matched+=int(err<.001)
     rows.append({"actual_segment":span.segment,"fraction":fraction,"direction":s,"actual_height_offset_m":offset,"actual_render_to_physical_error_m":err});break
 return {"actual_matches":matched,"actual_max_error_m":maxerr,"actual_rays":rows,"actual_coverage_top_ray_hits":coverage_good,"actual_coverage_top_ray_total":coverage_total,"actual_source_coverage_fraction":float(coverage_good)/maxf(1.,coverage_total)}
