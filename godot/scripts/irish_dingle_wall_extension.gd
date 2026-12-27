extends "res://scripts/irish_dingle_coursed_wall.gd"
## Remaining two source-photo-interpreted georeferenced wall spans. Reuse the
## already verified original source palette/materials and exact course helper.
## Existing accepted spans 2/3 are never rebuilt or modified by this lane.
const EXTENSION_FLAG="--irish-dingle-full-source-wall"
const CHUNK_M=16.
const EXTENSION_FACE_BUDGET=2250000
const MIN_ACTIVATION_M=8.0
var visual_root:Node3D
var active_chunks:Dictionary={}
var failed_chunks:Dictionary={}
static func extension_requested()->bool:
 return IrishDingleSourcePilot.requested() and EXTENSION_FLAG in OS.get_cmdline_user_args()
func empty_chunk()->Array[Dictionary]:
 var out:Array[Dictionary]=[]
 for m in source_meshes:out.append({"verts":PackedVector3Array(),"normal":PackedVector3Array(),"tangent":PackedFloat32Array(),"uv":PackedVector2Array(),"indices":PackedInt32Array()})
 return out
func prepare_extension(profile:IrishDingleSourcePilot,line:Array,palette:Array[Dictionary])->bool:
 report={"status":"extension unverified; accepted old spans remain alone","requested":true}
 if line.size()!=5 or palette.size()!=10 or IrishDingleSourcePilot.asset_hash(ASSET)!=SHA:return false
 source_meshes=palette
 var length_total:=0.;var triangle_count:=0;var instance_count:=0;var max_top:=0.;var max_width:=0.;var min_base:=0.;var max_batch_faces:=0;var chunks_total:=0;var cap_shifts:=0;var cap_replacements:=0;var cap_max_shift:=0.;var infill_count:=0
 var uses:Dictionary={};var cap_bottom:Dictionary={};var cap_reports:Array=[];var infill_reports:Array=[]
 for m in source_meshes:
  if m.mesh==null or m.material==null or m.pos.size()<500:return false
  cap_bottom[str(m.name)]=actual_source_center_bottom(m)
 var rng:=RandomNumberGenerator.new();rng.seed=25314112
 for segment in [0,1]:
  var start:=Vector2(line[segment][0],line[segment][1]);var end:=Vector2(line[segment+1][0],line[segment+1][1]);var length:=start.distance_to(end)
  if length<=0. or not profile.valid(start) or not profile.valid(end):return false
  spans.append({"segment":segment,"start":start,"end":end,"length":length})
  length_total+=length
  var path_dir:Vector2=(end-start).normalized();var cross:=Vector2(-path_dir.y,path_dir.x)
  var chunks:Array=[];var chunk_count:=ceili(length/CHUNK_M);chunks_total+=chunk_count
  for i in chunk_count:chunks.append(empty_chunk())
  var cap_support:=PackedByteArray();var cap_heights:=PackedFloat32Array();var cap_step:=0.;var cap_report:Array=[]
  for row in 3:
   if row==2:
    var cols:=ceili(length/INFILL_STEP);cap_step=length/float(cols);cap_heights.resize(cols);cap_support.resize(cols*INFILL_LEVELS.size())
    for col in cols:
     var q:=start+path_dir*((float(col)+.5)*cap_step);cap_heights[col]=profile.height(q.x,q.y)
    for chunk in chunks:
     for batch in chunk:raster_wall_faces(batch,start,path_dir,cap_heights,cap_support,cap_step)
   var cursor:=0.;var last:=false
   while not last:
    var mi:=rng.randi_range(0,source_meshes.size()-1);var m:Dictionary=source_meshes[mi];var variant:=str(m.name)
    if row==2 and rng.randf()<.64:mi=rng.randi_range(0,2);m=source_meshes[mi];variant=str(m.name)
    var width_m:=rng.randf_range(.37,.43) if row==0 else (rng.randf_range(.33,.38) if row==1 else rng.randf_range(.27,.34))
    var height_m:=rng.randf_range(.19,.22) if row==0 else (rng.randf_range(.15,.19) if row==1 else rng.randf_range(.10,.145))
    var length_m:=rng.randf_range(.35,.52) if row==0 else (rng.randf_range(.30,.46) if row==1 else rng.randf_range(.28,.43))
    if cursor==0. and row>0:length_m*=.73 if row==1 else .84
    if cursor+length_m>=length:cursor=maxf(0.,length-length_m);last=true
    var middle:=cursor+length_m*.5;var lateral:=rng.randf_range(-.013,.013);var base_y:=(-.04 if row==0 else (.116 if row==1 else .251))+rng.randf_range(-.010,.010)
    var angle:=rng.randf_range(-.064,.064)+(PI if rng.randf()<.50 else 0.);var axis_x:=path_dir.rotated(angle);var axis_z:=Vector2(-axis_x.y,axis_x.x)
    var q:=start+path_dir*middle+cross*lateral
    if not profile.valid(q):return false
    if row==2:
     if variant=="namaqualand_boulder_05":mi=1+(floori(middle*100.)%2);m=source_meshes[mi];variant=str(m.name);cap_replacements+=1
     var supported:Array[float]=[]
     for sample in [-.20,0.,.20]:
      var col:=clampi(floori((middle+float(sample)*length_m)/cap_step),0,cap_heights.size()-1)
      for level in range(INFILL_LEVELS.size()-1,-1,-1):
       if cap_support[level*cap_heights.size()+col]:supported.append(float(INFILL_LEVELS[level]));break
     if supported.size()>=2:
      supported.sort();var seat:float=supported[supported.size()/2];var old_base:=base_y;var bottom_frac:float=cap_bottom[variant]
      base_y=maxf(old_base-.075,minf(old_base,seat-height_m*bottom_frac-.022))
      var shift:=old_base-base_y;cap_shifts+=int(shift>.0001);cap_max_shift=maxf(cap_max_shift,shift)
      cap_report.append({"actual_longitudinal_m":middle,"actual_source":variant,"actual_projected_lower_course_support_m":seat,"actual_downward_shift_m":shift})
    var bucket:=mini(floori(middle/CHUNK_M),chunk_count-1)
    var batch:Array=chunks[bucket]
    var result:Dictionary=append_stone(profile,batch[mi],m,q,axis_x,axis_z,Vector3(length_m,height_m,width_m),base_y,cross,start)
    batch[mi]=result.batch;chunks[bucket]=batch
    max_top=maxf(max_top,float(result.top));max_width=maxf(max_width,float(result.half_width));min_base=minf(min_base,float(result.base));instance_count+=1;triangle_count+=int(result.tris);uses[variant]=int(uses.get(variant,0))+1
    if not last:cursor+=length_m*rng.randf_range(.75,.82)
  cap_reports.append({"segment":segment,"actual_cap_seats":cap_report})
  var result:=fill_extension_apertures(profile,chunks,start,end,path_dir,cross)
  if result.is_empty():return false
  instance_count+=int(result.count);infill_count+=int(result.count);triangle_count+=int(result.tris);max_top=maxf(max_top,float(result.max_top));max_width=maxf(max_width,float(result.max_width));min_base=minf(min_base,float(result.min_base))
  for key in result.uses:uses[key]=int(uses.get(key,0))+int(result.uses[key])
  infill_reports.append({"segment":segment,"before":result.before,"after":result.after,"actual_added_stones":result.count,"actual_added_triangles":result.tris,"placements":result.placements})
  for bucket in chunks.size():
   var batch:Array=chunks[bucket]
   for v in batch.size():
    var d:Dictionary=batch[v];var verts:PackedVector3Array=d.verts;var indices:PackedInt32Array=d.indices
    if indices.is_empty():continue
    var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX);arrays[Mesh.ARRAY_VERTEX]=verts;arrays[Mesh.ARRAY_NORMAL]=d.normal;arrays[Mesh.ARRAY_TANGENT]=d.tangent;arrays[Mesh.ARRAY_TEX_UV]=d.uv;arrays[Mesh.ARRAY_INDEX]=indices
    var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);mesh.surface_set_material(0,source_meshes[v].material)
    if mesh.get_surface_count()!=1:return false
    var faces:=mesh.surface_get_array_index_len(0)/3;max_batch_faces=maxi(max_batch_faces,faces)
    baked.append({"segment":segment,"name":"chunk%02d_%s"%[bucket,source_meshes[v].name],"mesh":mesh,"actual_spatial_chunk":bucket})
 if instance_count<1100 or triangle_count>EXTENSION_FACE_BUDGET or max_top>.44 or max_width>.255 or min_base>-.02 or uses.size()!=source_meshes.size() or chunks_total!=11:return false
 report={"requested":true,"status":"actual source extension course ready","actual_extension_segments":[0,1],"actual_prior_accepted_segments_unchanged":[2,3],"actual_source_palette_sha256":SHA,"actual_source_variants":source_meshes.size(),"actual_source_variant_usage":uses,"actual_stone_instances":instance_count,"actual_total_length_m":length_total,"actual_existing_old_colliders_removed":0,"actual_render_triangles_expected":triangle_count,"actual_max_height_from_surveyed_ground_m":max_top,"actual_max_half_width_m":max_width,"actual_min_foundation_seating_m":min_base,"actual_spatial_chunks":chunks_total,"actual_spatial_chunk_length_m":CHUNK_M,"actual_max_batch_faces":max_batch_faces,"actual_face_budget":EXTENSION_FACE_BUDGET,"actual_cap_seating":{"actual_lowered_caps":cap_shifts,"actual_angular_cap_replacements":cap_replacements,"actual_max_lowered_m":cap_max_shift,"actual_spans":cap_reports},"actual_measured_infill":{"actual_added_stones":infill_count,"actual_spans":infill_reports},"scope":"remaining original source-photo interpreted georeferenced field boundary line, exact same immutable verified individual CC0 stone source palette/PBR, authored interlocking placement, not local object scan; exact render/collision triangles in spatial chunks, old accepted body unmodified"}
 return true
func fill_extension_apertures(profile:IrishDingleSourcePilot,chunks:Array,wall_start:Vector2,wall_end:Vector2,along:Vector2,cross:Vector2)->Dictionary:
 var length:=wall_start.distance_to(wall_end);var cols:=ceili(length/INFILL_STEP);var step:=length/float(cols);var heights:=PackedFloat32Array();heights.resize(cols)
 for col in cols:
  var q:=wall_start+along*((float(col)+.5)*step);heights[col]=profile.height(q.x,q.y)
 var occupied:=PackedByteArray();occupied.resize(cols*INFILL_LEVELS.size())
 for chunk in chunks:
  for batch in chunk:raster_wall_faces(batch,wall_start,along,heights,occupied,step)
 var before:=occupancy_stats(occupied,cols,step);var placements:Array=[];var uses:Dictionary={};var tris:=0;var max_top:=0.;var max_width:=0.;var min_base:=0.
 for row in range(1,12):
  var col:=2
  while col<cols-2:
   if occupied[row*cols+col]:col+=1;continue
   var left:=col
   while col<cols-2 and not occupied[row*cols+col]:col+=1
   var right:=col-1
   if right-left+1<3:continue
   var middle:int=(left+right)/2;var below:=row-1;var above:=row+1
   while below>=0 and not occupied[below*cols+middle]:below-=1
   while above<INFILL_LEVELS.size() and not occupied[above*cols+middle]:above+=1
   if below<0 or above>=INFILL_LEVELS.size() or float(INFILL_LEVELS[above])-float(INFILL_LEVELS[below])>.18:continue
   if placements.size()>=100:return {}
   var mi:=3+(middle+row*7)%7;var m:Dictionary=source_meshes[mi];var center:float=(float(middle)+.5)*step;var q:=wall_start+along*center
   var base_y:=maxf(.015,float(INFILL_LEVELS[below])-.025);var height_m:=clampf(float(INFILL_LEVELS[above])-base_y+.015,.075,.185);var length_m:=clampf(float(right-left+1)*step*1.35,.15,.28)
   var angle:float=(float((middle+row)%5)-2.)*.065;var axis_x:=along.rotated(angle);var axis_z:=Vector2(-axis_x.y,axis_x.x)
   var bucket:=mini(floori(center/CHUNK_M),chunks.size()-1);var batch:Array=chunks[bucket];var old_tri_start:int=batch[mi].indices.size()
   var res:Dictionary=append_stone(profile,batch[mi],m,q,axis_x,axis_z,Vector3(length_m,height_m,.29),base_y,cross,wall_start);batch[mi]=res.batch;chunks[bucket]=batch
   raster_wall_faces(batch[mi],wall_start,along,heights,occupied,step,old_tri_start)
   tris+=int(res.tris);max_top=maxf(max_top,float(res.top));max_width=maxf(max_width,float(res.half_width));min_base=minf(min_base,float(res.base));var name:=str(m.name);uses[name]=int(uses.get(name,0))+1
   placements.append({"actual_aperture_longitudinal_m":center,"actual_aperture_width_m":float(right-left+1)*step,"actual_lower_support_m":INFILL_LEVELS[below],"actual_upper_support_m":INFILL_LEVELS[above],"actual_source_variant":name})
 return {"before":before,"after":occupancy_stats(occupied,cols,step),"count":placements.size(),"tris":tris,"max_top":max_top,"max_width":max_width,"min_base":min_base,"uses":uses,"placements":placements}
# Spatial batch rejection before exact ray/triangle comparison. These are
# actual visual vertices, never an approximate collider or fake ray result.
func nearest_visible(from:Vector3,to:Vector3,segment:int)->Variant:
 var best:Variant=null;var best_d:=INF
 for row in baked:
  if int(row.segment)!=segment:continue
  var box:AABB=row.mesh.get_aabb()
  if box.end.x<minf(from.x,to.x) or box.position.x>maxf(from.x,to.x) or box.end.z<minf(from.z,to.z) or box.position.z>maxf(from.z,to.z):continue
  var faces:PackedVector3Array=row.faces
  for i in range(0,faces.size(),3):
   if maxf(faces[i].x,maxf(faces[i+1].x,faces[i+2].x))<minf(from.x,to.x) or minf(faces[i].x,minf(faces[i+1].x,faces[i+2].x))>maxf(from.x,to.x) or maxf(faces[i].z,maxf(faces[i+1].z,faces[i+2].z))<minf(from.z,to.z) or minf(faces[i].z,minf(faces[i+1].z,faces[i+2].z))>maxf(from.z,to.z):continue
   var hit:Variant=Geometry3D.segment_intersects_triangle(from,to,faces[i],faces[i+1],faces[i+2])
   if hit is Vector3:
    var d:=from.distance_squared_to(hit)
    if d<best_d:best=hit;best_d=d
 return best

func source_segment_for_shape(shape_index:int)->int:
 if not is_source_shape(shape_index):return -1
 var owner:Object=body.shape_owner_get_owner(body.shape_find_owner(shape_index))
 for row in baked:
  if row.get("shape",null)==owner:return int(row.segment)
 return -1

# Render the entire real source course from the start, but allocate no
# PhysicsServer body/shape before the real tire approaches its spatial chunk.
# This preserves the accepted original court's broadphase/solver ordering.
func attach_visual(scene:Node3D)->bool:
 if baked.is_empty():return false
 visual_root=Node3D.new();visual_root.name="MeasuredRemainingSourceCourseVisual";scene.add_child(visual_root)
 var faces_total:=0
 for row in baked:
  var mesh:ArrayMesh=row.mesh
  var view:=MeshInstance3D.new();view.name="ActualContinuation_%s_%s"%[row.segment,row.name];view.mesh=mesh;visual_root.add_child(view)
  var faces:=mesh.get_faces();faces_total+=faces.size()/3;row["faces"]=faces;row["view"]=view
 report["status"]="actual complete visual source course; matching Jolt chunks stream before reachable contact"
 report["actual_render_faces"]=faces_total;report["actual_collision_faces"]=0;report["actual_new_colliders"]=0
 report["actual_potential_collision_shapes"]=baked.size();report["actual_potential_collision_faces"]=faces_total
 report["exact_render_collision_vertex_array"]=false;report["actual_streamed_matching_collision"]=true;report["actual_active_spatial_chunks"]=0
 return faces_total==int(report.actual_render_triangles_expected)
func chunk_rows(segment:int,bucket:int)->Array[Dictionary]:
 var rows:Array[Dictionary]=[]
 for row in baked:
  if int(row.segment)==segment and int(row.actual_spatial_chunk)==bucket:rows.append(row)
 return rows
func activate_chunk(segment:int,bucket:int)->bool:
 var key:=Vector2i(segment,bucket)
 if active_chunks.has(key):return true
 if failed_chunks.has(key) or not is_instance_valid(visual_root):return false
 var rows:=chunk_rows(segment,bucket)
 if rows.is_empty():return false
 var ready:Array[Dictionary]=[];var faces_total:=0
 # Prepare and independently verify every exact real mesh in this spatial
 # chunk before attaching anything. If validation fails, hide those visuals
 # rather than permitting a visible but nonphysical nearby obstacle.
 for row in rows:
  var mesh:ArrayMesh=row.mesh;var sh:=mesh.create_trimesh_shape() as ConcavePolygonShape3D
  if sh==null or sh.get_faces()!=row.faces:
   for item in rows:item.view.hide()
   failed_chunks[key]=true;report["actual_failed_chunks"]=failed_chunks.size();return false
  sh.backface_collision=true;ready.append({"row":row,"shape":sh});faces_total+=sh.get_faces().size()/3
 if not is_instance_valid(body):
  body=StaticBody3D.new();body.name="MeasuredRemainingSourceCourseCollision";visual_root.get_parent().add_child(body)
 for item in ready:
  var row:Dictionary=item.row;var cs:=CollisionShape3D.new();cs.name="ExactContinuation_%s_%s"%[row.segment,row.name];cs.shape=item.shape;body.add_child(cs);shapes.append(cs);row["shape"]=cs
 active_chunks[key]=true
 report["actual_collision_faces"]=int(report.actual_collision_faces)+faces_total;report["actual_new_colliders"]=shapes.size();report["actual_active_spatial_chunks"]=active_chunks.size();report["exact_render_collision_vertex_array"]=true
 return true
func sync_matching_collision(p:Vector3,v:Vector3,radius:float)->Array[Dictionary]:
 var activated:Array[Dictionary]=[]
 if not p.is_finite() or not v.is_finite():return activated
 # Conservative actual solver reach envelope: at least 8m and >=0.60s
 # actual current speed plus doubled tire radius and safety margin. At 120Hz
 # this activates many physics steps before possible contact; the public
 # exploration placement guard calls this before validating its chosen seat.
 var reach:=maxf(MIN_ACTIVATION_M,4.+maxf(radius,.05)*2.+v.length()*.60)
 var q:=Vector2(p.x,p.z)
 for sp in spans:
  var segment:int=sp.segment;var a:Vector2=sp.start;var b:Vector2=sp.end;var direction:Vector2=(b-a).normalized();var length:float=sp.length
  for bucket in ceili(length/CHUNK_M):
   var key:=Vector2i(segment,bucket)
   if active_chunks.has(key) or failed_chunks.has(key):continue
   var start:=a+direction*(float(bucket)*CHUNK_M);var end:=a+direction*minf(length,float(bucket+1)*CHUNK_M);var d:=end-start
   var distance_m:=q.distance_to(start+d*clampf((q-start).dot(d)/d.length_squared(),0.,1.))
   if distance_m>reach+.35:continue
   if activate_chunk(segment,bucket):activated.append({"actual_segment":segment,"actual_chunk":bucket,"actual_tire_xz":[q.x,q.y],"actual_nearest_course_distance_m":distance_m,"actual_activation_radius_m":reach,"actual_speed_mps":v.length(),"actual_active_total_colliders":shapes.size(),"actual_active_total_collision_faces":report.actual_collision_faces})
 return activated
# Independent QA only: verify all exact faces/rays without affecting normal
# route proof. The actual public runtime never calls this diagnostic helper.
func activate_all_for_witness()->bool:
 for sp in spans:
  for bucket in ceili(float(sp.length)/CHUNK_M):
   if not activate_chunk(int(sp.segment),bucket):return false
 return int(report.actual_collision_faces)==int(report.actual_render_faces) and shapes.size()==int(report.actual_potential_collision_shapes)
