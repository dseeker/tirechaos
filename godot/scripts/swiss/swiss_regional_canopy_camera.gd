extends RefCounted
## Optional camera-only clearance against actual representative spruce art
## and the physical world. Conservative mesh envelopes, not new colliders.
const GRID:=16.
const BINS:=20
var world:SwissTerrain
var landmarks:SwissLandmarks
var index:Dictionary={}
var profile:=PackedFloat32Array()
var profile_max:=0.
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
 return profile_max>0.
func _nearby(p:Vector3,reach:float)->Array:
 var extra:=profile_max*42.+2.;var c:=reach+extra
 var lo:=Vector2i(floori((p.x-c)/GRID),floori((p.z-c)/GRID));var hi:=Vector2i(floori((p.x+c)/GRID),floori((p.z+c)/GRID))
 var rows:Array=[]
 for z in range(lo.y,hi.y+1):
  for x in range(lo.x,hi.x+1):
   for row in index.get(Vector2i(x,z),[]):
    var at:Vector3=row.p
    if Vector2(at.x-p.x,at.z-p.z).length()>reach+float(row.height)*profile_max+2.:continue
    at.y=world.height(at.x,at.z)
    rows.append({"p":at,"height":row.height,"radius":row.radius,"id":row.id})
 return rows
# Conservative geometric witness from the actual source crown profile.
# A negative minimum distance means visual line or camera enters wood/crown.
func _clearance(target:Vector3,eye:Vector3,rows:Array)->Dictionary:
 var worst:=INF;var reason:=""
 var d:=target.distance_to(eye)
 if d<.5:return {"clear":false,"margin":-1.,"reason":"camera too close"}
 var steps:=clampi(ceili(d/.25),12,72)
 for i in range(1,steps+1):
  var t:=float(i)/steps;var q:=target.lerp(eye,t);var skin:=.20 if i==steps else .035
  var ground_margin:=q.y-world.height(q.x,q.z)-skin
  if ground_margin<worst:worst=ground_margin;reason="terrain"
  for row in rows:
   var p:Vector3=row.p;var h:float=row.height;var y:=q.y-p.y
   if y<0. or y>h:continue
   var rr:=Vector2(q.x-p.x,q.z-p.z).length()
   var crown:=profile[clampi(floori(y/h*BINS),0,BINS-1)]*h
   var trunk:float=row.radius if y<h*.65 else 0.
   # The mesh includes wood and crown. The separate exact matching
   # physical trunk proxy remains the minimum exclusion radius.
   var margin:=rr-maxf(crown,trunk)-skin
   if margin<worst:worst=margin;reason=str(row.id)
  if worst<-.3 and i<steps:break
 return {"clear":worst>=0.,"margin":worst,"reason":reason}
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
 if not has_source:
  previous_offset=Vector3.ZERO;last_clear=true;last_blocked=false;return
 var original:=_candidate(target,desired,rows,tire)
 var viewport:=camera.get_viewport().get_visible_rect();var uv:=camera.unproject_position(target)/viewport.size
 var bad_framing:=ready and (uv.y>.70 or uv.y<.22 or uv.x<.18 or uv.x>.82)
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
   for range_m in [minf(distance,4.0),2.6,1.65,minf(distance,6.0)]:
    if chosen.clear:break
    for rise in [1.05,1.55,2.1,3.0]:
     if chosen.clear:break
     for degrees in [0.,45.,-45.,90.,-90.,135.,-135.,180.]:
      if attempts>=32:break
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
 return {"last_clear":last_clear,"last_original_blocked":last_blocked,"corrections":corrections,"checked_candidates":checked_candidates,"last_reason":last_reason,"last_margin_m":last_score,"last_position":str(last_position),"profile_bins":profile.size(),"source_mesh_radius_ratio":profile_max}
