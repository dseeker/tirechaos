extends RefCounted
## Optional camera-only clearance against actual representative spruce art
## and the physical world. Actual mesh BVHs and source alpha-mask tests, not new colliders.
const GRID:=16.
const BINS:=20
var world:SwissTerrain
var landmarks:SwissLandmarks
var index:Dictionary={}
var profile:=PackedFloat32Array()
var profile_max:=0.
var near_surfaces:Array[Dictionary]=[]
var mid_surfaces:Array[Dictionary]=[]
var tested_mesh_surfaces:=0
var alpha_rejects:=0
var previous_offset:=Vector3.ZERO
var last_clear:=false
var last_blocked:=false
var corrections:=0
var checked_candidates:=0
var last_reason:=""
var last_position:=Vector3.ZERO
var last_score:=0.
func configure(owner:SwissLandmarks)->bool:
 landmarks=owner;world=owner.world
 if not is_instance_valid(owner.fir_mesh) or owner.regional_canopy_count<=0:return false
 var mesh:Mesh=owner.fir_mesh
 var height:=mesh.get_aabb().size.y
 if height<=0.:return false
 profile.resize(BINS);profile.fill(0.)
 # Source mesh vertices in the actual normalized wood-root coordinates.
 # Use maximum cross-section radius in each height bin; this includes
 # opaque branch/wood even when its foliage card has transparent pixels.
 for surface in mesh.get_surface_count():
  var arr:=mesh.surface_get_arrays(surface)
  if arr.is_empty():continue
  var vertices:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
  for v in vertices:
   var p:Vector3=(v-owner.fir_root)/height
   var y:=clampi(floori(p.y*BINS),0,BINS-1);var r:=Vector2(p.x,p.z).length()
   profile[y]=maxf(profile[y],r);profile_max=maxf(profile_max,r)
 # Dilation by one adjacent slice covers mesh triangles crossing bins.
 var old:=profile.duplicate()
 for i in BINS:profile[i]=maxf(old[i],maxf(old[maxi(0,i-1)],old[mini(BINS-1,i+1)]))
 for sites in [owner.tree_sites,owner.forest_fill_sites,owner.regional_canopy_sites]:
  for key in sites:
   for row in sites[key]:
    var p:Vector3=row.p;var q:=Vector2i(floori(p.x/GRID),floori(p.z/GRID))
    if not index.has(q):index[q]=[]
    index[q].append(row)
 near_surfaces=_mesh_surfaces(owner.fir_mesh,owner.fir_root)
 mid_surfaces=_mesh_surfaces(owner.mid_fir_mesh,owner.fir_root)
 return profile_max>0. and not near_surfaces.is_empty() and not mid_surfaces.is_empty()
func _nearby(p:Vector3,reach:float)->Array:
 var extra:=profile_max*42.*1.1+2.;var c:=reach+extra
 var lo:=Vector2i(floori((p.x-c)/GRID),floori((p.z-c)/GRID));var hi:=Vector2i(floori((p.x+c)/GRID),floori((p.z+c)/GRID))
 var rows:Array=[]
 for z in range(lo.y,hi.y+1):
  for x in range(lo.x,hi.x+1):
   for row in index.get(Vector2i(x,z),[]):
    var at:Vector3=row.p
    if Vector2(at.x-p.x,at.z-p.z).length()>reach+float(row.height)*profile_max*1.1+2.:continue
    at.y=world.height(at.x,at.z)
    rows.append({"p":at,"height":row.height,"radius":row.radius,"id":row.id,"yaw":row.yaw})
 return rows
# Actual indexed, dequantized tree surfaces with an independent C++ BVH.
# Alpha-scissor texture is read from the same material used by the renderer.
func _mesh_surfaces(mesh:Mesh,anchor:Vector3)->Array[Dictionary]:
 var result:Array[Dictionary]=[]
 if not is_instance_valid(mesh):return result
 var height:=mesh.get_aabb().size.y
 for i in mesh.get_surface_count():
  var arr:=mesh.surface_get_arrays(i)
  if arr.is_empty():continue
  var verts:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
  var indices:PackedInt32Array=arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
  var uv:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV]!=null else PackedVector2Array()
  var faces:=PackedVector3Array();var tex:=PackedVector2Array()
  if indices.is_empty():
   for j in verts.size():
    faces.append((verts[j]-anchor)/height);tex.append(uv[j] if j<uv.size() else Vector2.ZERO)
  else:
   for j in indices:
    faces.append((verts[j]-anchor)/height);tex.append(uv[j] if j<uv.size() else Vector2.ZERO)
  var bvh:=TriangleMesh.new()
  if not bvh.create_from_faces(faces):continue
  var image:Image=null;var cutoff:=0.
  var material:=mesh.surface_get_material(i) as StandardMaterial3D
  if material!=null and material.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR and material.albedo_texture!=null:
   image=material.albedo_texture.get_image()
   if image!=null and image.is_compressed() and image.decompress()!=OK:image=null
   cutoff=material.alpha_scissor_threshold
  result.append({"bvh":bvh,"faces":faces,"uv":tex,"alpha":image,"cutoff":cutoff})
 return result
func _alpha_sample(im:Image,uv:Vector2)->float:
 var x:=fposmod(uv.x,1.)*float(im.get_width())-.5
 var y:=fposmod(uv.y,1.)*float(im.get_height())-.5
 var ix:=floori(x);var iy:=floori(y)
 var a:=im.get_pixel(posmod(ix,im.get_width()),posmod(iy,im.get_height())).a
 var b:=im.get_pixel(posmod(ix+1,im.get_width()),posmod(iy,im.get_height())).a
 var c:=im.get_pixel(posmod(ix,im.get_width()),posmod(iy+1,im.get_height())).a
 var d:=im.get_pixel(posmod(ix+1,im.get_width()),posmod(iy+1,im.get_height())).a
 return lerpf(lerpf(a,b,x-floorf(x)),lerpf(c,d,x-floorf(x)),y-floorf(y))
func _mesh_ray_occluded(row:Dictionary,a:Vector3,b:Vector3)->bool:
 var site:Vector3=row.p;var h:float=row.height
 # Cheap horizontal broad-phase before actual surface BVH intersection.
 var pa:=Vector2(a.x,a.z);var pb:=Vector2(b.x,b.z);var center:=Vector2(site.x,site.z)
 if Geometry2D.get_closest_point_to_segment(center,pa,pb).distance_to(center)>h*profile_max*1.1+.3:return false
 if maxf(a.y,b.y)<site.y or minf(a.y,b.y)>site.y+h:return false
 var inverse:=Basis(Vector3.UP,float(row.yaw)).inverse()
 var from:=inverse*(a-site)/h;var to:=inverse*(b-site)/h
 var direction:=(to-from).normalized()
 var surfaces:Array[Dictionary]=near_surfaces if landmarks.near_lookup.has(row.id) or not landmarks.near_ids.has(row.id) else mid_surfaces
 for surface in surfaces:
  tested_mesh_surfaces+=1
  var mesh:TriangleMesh=surface.bvh;var cursor:=from
  # The same alpha-scissor mask rejects transparent needle-card hits,
  # revealing the next real triangle instead of treating a crown as solid.
  for i in 32:
   var hit:=mesh.intersect_segment(cursor,to)
   if hit.is_empty():break
   var image:Image=surface.alpha
   if image==null or image.is_empty():return true
   var face:=int(hit.face_index)*3
   var faces:PackedVector3Array=surface.faces;var uv:PackedVector2Array=surface.uv
   if face<0 or face+2>=faces.size():return true
   var position:Vector3=hit.position
   var weights:=Geometry3D.get_triangle_barycentric_coords(position,faces[face],faces[face+1],faces[face+2])
   var sample:=uv[face]*weights.x+uv[face+1]*weights.y+uv[face+2]*weights.z
   if _alpha_sample(image,sample)>=float(surface.cutoff):return true
   alpha_rejects+=1;cursor=position+direction*.00004
   if (to-cursor).dot(direction)<=0.:break
   if i==31:return true # never claim a truncated alpha search is clear
 return false
func _clearance(target:Vector3,eye:Vector3,rows:Array)->Dictionary:
 var worst:=INF;var reason:=""
 var d:=target.distance_to(eye)
 if d<.5:return {"clear":false,"margin":-1.,"reason":"camera too close","visible_rays":0}
 var steps:=clampi(ceili(d/.5),8,36)
 for i in range(1,steps+1):
  var t:=float(i)/steps;var q:=target.lerp(eye,t);var skin:=.20 if i==steps else .035
  var ground_margin:=q.y-world.height(q.x,q.z)-skin
  if ground_margin<worst:worst=ground_margin;reason="terrain"
 if worst<0.:return {"clear":false,"margin":worst,"reason":reason,"visible_rays":0}
 var lateral:=Vector3(eye.x-target.x,0.,eye.z-target.z).normalized().cross(Vector3.UP)*.20
 var rays:=[target,target+lateral,target-lateral,target+Vector3.UP*.20]
 var visible:=0
 var center_clear:=false
 for i in rays.size():
  var blocked:=false
  for row in rows:
   if _mesh_ray_occluded(row,eye,rays[i]):
    blocked=true;reason=str(row.id);break
  if not blocked:
   visible+=1
   if i==0:center_clear=true
 return {"clear":center_clear and visible>=3,"margin":worst if center_clear and visible>=3 else -1.+visible*.2,"reason":reason,"visible_rays":visible}
func _physical_clear(target:Vector3,eye:Vector3,tire:RigidBody3D)->bool:
 var ray:=PhysicsRayQueryParameters3D.create(target,eye,1,[tire.get_rid()])
 return world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
func _candidate(target:Vector3,eye:Vector3,rows:Array,tire:RigidBody3D)->Dictionary:
 checked_candidates+=1
 eye.y=maxf(eye.y,world.height(eye.x,eye.z)+.75)
 var result:=_clearance(target,eye,rows)
 result["eye"]=eye
 if result.clear and not _physical_clear(target,eye,tire):result.clear=false;result.margin=-1.;result.reason="actual world collider"
 return result
func resolve(camera:Camera3D,tire:RigidBody3D,dt:float,ready:bool)->void:
 var target:=tire.global_position;var desired:=camera.global_position
 var offset:=desired-target;var planar:=Vector2(offset.x,offset.z)
 if planar.length()<.10:planar=Vector2(1.,0.)
 var distance:=planar.length();var rows:=_nearby(target,maxf(distance,8.)+2.)
 # Avoid affecting cameras outside the sourced region and actual source
 # geometry. Nearby original trees are included once a source tree exists.
 var has_source:=false
 for row in rows:
  if str(row.id).begins_with("SWISS-FOREST-SOURCE-"):has_source=true;break
 var viewport:=camera.get_viewport().get_visible_rect();var uv:=camera.unproject_position(target)/viewport.size
 var bad_framing:=ready and (uv.y>.70 or uv.y<.22 or uv.x<.18 or uv.x>.82)
 if not has_source:
  # Source regional clearing is a legitimate READY launch. The normal
  # preview look-ahead puts the stationary tire below the launcher.
  # Reframe the actual subject center without moving the real tire.
  previous_offset=Vector3.ZERO;last_clear=true;last_blocked=false
  if bad_framing:
   corrections+=1
   camera.look_at(target+Vector3.UP*.1)
  return
 var original:=_candidate(target,desired,rows,tire)
 last_blocked=not original.clear
 var chosen:Dictionary=original
 if not original.clear:
  # First maintain a prior valid relative shot; otherwise try low short
  # orientations under the real crown rather than telephoto through it.
  if previous_offset.length()>.5:
   var stable:=_candidate(target,target+previous_offset,rows,tire)
   if stable.clear:chosen=stable
  if not chosen.clear:
   var base_angle:=atan2(planar.y,planar.x)
   var attempts:=0
   # Interleave distance at every tested angle. Previously the 32-shot
   # bound exhausted all four heights at 4m before trying nearer views.
   # The actual solver-contact witness was still partially obstructed.
   for rise in [.75,1.15,1.65]:
    if chosen.clear or attempts>=64:break
    for degrees in [0.,45.,-45.,90.,-90.,135.,-135.,180.]:
     if chosen.clear or attempts>=64:break
     for range_m in [2.35,1.45,minf(distance,4.0)]:
      if attempts>=64:break
      attempts+=1
      var a:=base_angle+deg_to_rad(degrees)
      var r:=_candidate(target,target+Vector3(cos(a)*range_m,rise,sin(a)*range_m),rows,tire)
      if r.clear or float(r.margin)>float(chosen.margin):chosen=r
      if r.clear:break
 elif previous_offset.length()>.5 and previous_offset.distance_to(offset)>.05:
  var ease:=1.-exp(-clampf(dt,0.,.12)*5.)
  var moving:=_candidate(target,target+previous_offset.lerp(offset,ease),rows,tire)
  if moving.clear:chosen=moving
 last_clear=chosen.clear;last_reason=chosen.reason;last_score=chosen.margin;last_position=chosen.eye
 previous_offset=last_position-target
 if original.clear and last_position.distance_squared_to(desired)<.00001 and not bad_framing:return
 corrections+=1
 camera.global_position=last_position
 var focus:=target+Vector3.UP*.1
 var aim:=focus-camera.global_position
 if aim.length()>.1:camera.look_at(focus,Vector3.UP if absf(aim.normalized().dot(Vector3.UP))<.995 else Vector3.FORWARD)
 if camera.attributes is CameraAttributesPhysical:
  var a:=camera.attributes as CameraAttributesPhysical
  a.frustum_focus_distance=maxf(.25,-camera.to_local(target).z)
func snapshot()->Dictionary:
 return {"last_clear":last_clear,"last_original_blocked":last_blocked,"corrections":corrections,"checked_candidates":checked_candidates,"last_reason":last_reason,"last_margin_m":last_score,"last_position":str(last_position),"profile_bins":profile.size(),"source_mesh_radius_ratio":profile_max,"actual_mesh_surfaces":near_surfaces.size()+mid_surfaces.size(),"tested_mesh_surfaces":tested_mesh_surfaces,"transparent_hits_rejected":alpha_rejects}
