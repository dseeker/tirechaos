class_name OpenGrassTreadAtlas
extends RefCounted
## Adapted from OpenGrassTrails (MIT Copyright 2026 javimosch, see
## addons/open_grass_tirechaos/LICENSE). Sparse metric pages, directional
## solver footprint, bounded recovery. No collision or force mutation.
const CELLS:=256
const PAGE_M:=8.0
const CELL_M:=PAGE_M/CELLS
const MAX_PAGES:=32
const SPAN:=32.0
const RECOVERY:=16.0
var columns:=8
var slots:=32
var image:Image
var texture:ImageTexture
var pages:Dictionary={}
var page_index:Image
var page_index_texture:ImageTexture
var page_index_min:=Vector2i.ZERO
var page_index_changed:=false
var records:Array[Dictionary]=[]
var metadata:=PackedVector4Array()
var uploaded_metadata:=PackedVector4Array()
var now:=1.0
var changed:=false
var upload_wait:=0.0
var focus:=Vector2.ZERO
var subject:=Vector2.ZERO
var last_point:=Vector2.INF
var last_observation_tick:=-99
var active_observation_tick:=0
var last_id:=0
var stats:Dictionary={"contacts":0,"stamps":0,"pixels":0,"uploads":0,"peak_pages":0,"evictions":0,"page_denials":0,"no_contact_frames":0,"unsupported_frames":0,"airborne_frames":0,"airborne_writes":0,"peak_strength":0.0,"last":{},"cell_m":CELL_M}
func _init(low:bool=false)->void:
 columns=4 if low else 8;slots=16 if low else 32
 image=Image.create_empty(columns*CELLS,4*CELLS,false,Image.FORMAT_RGBA8)
 image.fill(Color(0,0,0,0))
 texture=ImageTexture.create_from_image(image)
 metadata.resize(MAX_PAGES)
 for i in MAX_PAGES:metadata[i]=Vector4.ZERO
 uploaded_metadata=metadata.duplicate()
 for i in slots:records.append({})
func configure_index(bounds:Rect2)->void:
 # Exact regional 8m page key → uploaded slot. No 32-slot vertex scan.
 page_index_min=Vector2i((bounds.position/PAGE_M).floor())-Vector2i.ONE
 var right:=Vector2i((bounds.end/PAGE_M).ceil())+Vector2i.ONE
 var size:=right-page_index_min+Vector2i.ONE
 assert(size.x>0 and size.y>0 and size.x<=2048 and size.y<=2048)
 page_index=Image.create_empty(size.x,size.y,false,Image.FORMAT_R8)
 page_index.fill(Color.BLACK);page_index_texture=ImageTexture.create_from_image(page_index)
func _index_write(key:Vector2i,slot:int)->void:
 if page_index==null:return
 var q:=key-page_index_min
 assert(Rect2i(Vector2i.ZERO,page_index.get_size()).has_point(q))
 page_index.set_pixelv(q,Color(float(slot+1)/255.0,0.,0.,1.));page_index_changed=true
func _rect(slot:int)->Rect2i:
 return Rect2i((slot%columns)*CELLS,floori(float(slot)/columns)*CELLS,CELLS,CELLS)
func _key(point:Vector2)->Vector2i:return Vector2i((point/PAGE_M).floor())
func _epoch()->float:return maxf(0.,now-RECOVERY)
func _age(v:Color,epoch:float)->float:return maxf(0.,now-(epoch+v.a*SPAN))
func _amount(v:Color,epoch:float)->float:
 return 0.0 if v.b<=0.0 else v.b*(1.0-smoothstep(RECOVERY*.4,RECOVERY,_age(v,epoch)))
func amount_at(p:Vector2)->float:
 var key:=_key(p)
 if not pages.has(key):return 0.
 var slot:int=pages[key];var row:Dictionary=records[slot]
 var cell:=Vector2i(((p-Vector2(key)*PAGE_M)/CELL_M).floor()).clamp(Vector2i.ZERO,Vector2i(CELLS-1,CELLS-1))
 return _amount(image.get_pixelv(_rect(slot).position+cell),row.epoch)
func _allocate(key:Vector2i)->int:
 if pages.has(key):return int(pages[key])
 var slot:=-1
 for i in slots:
  if records[i].is_empty():slot=i;break
 if slot<0:
  var oldest:=INF
  for i in slots:
   var row:Dictionary=records[i];var center:Vector2=(Vector2(row.key)+Vector2.ONE*.5)*PAGE_M
   # Only recovered pages or fully distant pages can be reclaimed. Never
   # evict a still-visible near track to accommodate another tread pixel.
   if now-float(row.touched)>=RECOVERY or (center.distance_to(focus)>84. and center.distance_to(subject)>84.):
    if float(row.touched)<oldest:slot=i;oldest=row.touched
  if slot<0:stats.page_denials+=1;return -1
  _index_write(records[slot].key,-1);pages.erase(records[slot].key);stats.evictions+=1
 var epoch:=_epoch()
 image.fill_rect(_rect(slot),Color(0,0,0,0))
 records[slot]={"key":key,"epoch":epoch,"touched":now};pages[key]=slot
 metadata[slot]=Vector4(key.x,key.y,epoch,1.0);_index_write(key,slot);changed=true
 stats.peak_pages=maxi(stats.peak_pages,pages.size());return slot
func _rebase(slot:int)->void:
 var row:Dictionary=records[slot]
 if now-float(row.epoch)<SPAN-.3:return
 var old:float=row.epoch;var epoch:=_epoch();var rect:=_rect(slot)
 for y in range(rect.position.y,rect.end.y):
  for x in range(rect.position.x,rect.end.x):
   var v:=image.get_pixel(x,y)
   if v.b<=0.0:continue
   if _age(v,old)>=RECOVERY:image.set_pixel(x,y,Color(0,0,0,0))
   else:v.a=clampf((old+v.a*SPAN-epoch)/SPAN,0.,1.);image.set_pixel(x,y,v)
 row.epoch=epoch;metadata[slot]=Vector4(row.key.x,row.key.y,epoch,1.);changed=true
func _stamp(a:Vector2,b:Vector2,dir:Vector2,half_width:float,half_length:float,strength:float)->int:
 # This is the actual swept positive-contact segment, not a circle around
 # the rigid body. Each cell represents an oriented tread ellipse.
 var reach:=maxf(half_width,half_length)+CELL_M
 var lo:Vector2=a.min(b)-Vector2.ONE*reach;var hi:Vector2=a.max(b)+Vector2.ONE*reach
 var low:=Vector2i((lo/CELL_M).floor());var high:=Vector2i((hi/CELL_M).floor())
 var delta:=b-a;var length2:=delta.length_squared();var side:=Vector2(-dir.y,dir.x)
 var touched:=0;var allocated:Dictionary={}
 for y in range(low.y,high.y+1):
  for x in range(low.x,high.x+1):
   var q:=(Vector2(x,y)+Vector2.ONE*.5)*CELL_M
   var u:=clampf((q-a).dot(delta)/maxf(length2,.000001),0.,1.)
   var off:=q-(a+delta*u)
   var dist:=Vector2(off.dot(dir)/maxf(half_length,CELL_M*.4),off.dot(side)/maxf(half_width,CELL_M*.4)).length()
   var k:=strength*(1.0-smoothstep(.64,1.0+CELL_M*.18/maxf(half_width,CELL_M),dist))
   if k<.015:continue
   var key:=Vector2i(floori(float(x)/CELLS),floori(float(y)/CELLS))
   var slot:int=allocated.get(key,-2)
   if slot==-2:
    slot=_allocate(key);allocated[key]=slot
    if slot>=0:_rebase(slot)
   if slot<0:continue
   var pixel:=_rect(slot).position+Vector2i(posmod(x,CELLS),posmod(y,CELLS));var row:Dictionary=records[slot]
   var previous:=image.get_pixelv(pixel)
   # Upstream recovery-aware overwrite: a weaker edge cannot erase the
   # stronger loaded center. Keep the actual direction and timestamp.
   if k<_amount(previous,row.epoch)-.05:continue
   var lay:Vector2=(dir+side*clampf(off.dot(side)/maxf(half_width,.001),-1.,1.)*.22).normalized()
   image.set_pixelv(pixel,Color(lay.x*.5+.5,lay.y*.5+.5,k,clampf((now-float(row.epoch))/SPAN,0.,1.)))
   row.touched=now;touched+=1
 if touched>0:changed=true;stats.pixels+=touched;stats.stamps+=1;stats.peak_strength=maxf(stats.peak_strength,strength)
 return touched
func clear_contact()->void:last_point=Vector2.INF;last_observation_tick=-99
func observe(world:MountainWorld,tire:TireDeformableBody,spec:Dictionary,active:bool,habitat:Callable)->void:
 if not active or not is_instance_valid(tire):
  clear_contact();active_observation_tick=0;return
 var frame:=Engine.get_physics_frames();var id:=tire.get_instance_id()
 if id!=last_id:clear_contact();last_id=id;active_observation_tick=0
 # Only actual active solver observations drive continuity and the periodic
 # stationary-contact cadence. Engine's global physics counter can advance
 # while this game is paused (e.g. photo/cinematic review) without moving
 # the tire or advancing atlas time. Keep that global frame diagnostic only.
 active_observation_tick+=1

 var point:=Vector3.ZERO;var velocity:=Vector3.ZERO;var impulse:=0.;var slip:=0.;var dt:=0.;var count:=0;var raw_ground:=0
 for m in tire.surface_manifolds:
  if not is_instance_valid(m.collider) or m.collider!=world.surface or float(m.impulse)<=.00001:continue
  raw_ground+=1
  var p:Vector3=m.point
  if not p.is_finite() or world.outside_map(p) or world.in_lake(p.x,p.z) or not world.surface_kind(p.x,p.z) in ["GRASS","DIRT"] or not habitat.call(Vector2(p.x,p.z)):continue
  var j:float=m.impulse;var vv:Vector3=m.velocity;point+=p*j;velocity+=vv*j;slip+=float(m.slip)*j;dt=maxf(dt,float(m.dt));impulse+=j;count+=1
 if count==0 or impulse<=.00001:
  stats.no_contact_frames+=1
  if raw_ground==0:
   stats.unsupported_frames+=1
   var center:=tire.global_position
   if center.y-world.surface_fx_height(center.x,center.z)-float(spec.radius)>.025:stats.airborne_frames+=1
  clear_contact();return
 point/=impulse;velocity/=impulse;slip/=impulse
 var n:=world.normal_at(point.x,point.z);var tangent:=velocity.slide(n);var travel:=Vector2(tangent.x,tangent.z)
 var dir:=travel.normalized()
 if dir.length_squared()<.1:
  var axle:=tire.global_basis.z.slide(n);dir=Vector2(-axle.z,axle.x).normalized()
 if dir.length_squared()<.1:dir=Vector2.RIGHT
 var load:=impulse/maxf(.0001,tire.mass*9.82*dt)
 var nominal_width:float=spec.width;var radius:float=spec.radius
 var width:=nominal_width*clampf(.90+.08*sqrt(maxf(0.,load)),.88,1.15)
 var half_length:=maxf(CELL_M*.45,radius*sqrt(clampf(.025+.036*sqrt(maxf(0.,load)),.025,.16)))
 var pressure:=impulse/maxf(.0001,dt*width*half_length*2.)
 var strength:=clampf(.18+.41*smoothstep(150.,18000.,pressure)+.17*smoothstep(0.,3.5,slip)+.20*sqrt(clampf(load,0.,2.)),.08,.97)
 var b:=Vector2(point.x,point.z);subject=b
 var a:=b
 if last_point.is_finite() and active_observation_tick==last_observation_tick+1 and last_point.distance_to(b)<=travel.length()*maxf(dt,.001)*2.1+maxf(.10,radius*.22):a=last_point
 var moved:=a.distance_to(b)
 stats.contacts+=1
 var pixels:=0
 if moved>CELL_M*.35 or not last_point.is_finite() or active_observation_tick%4==0:
  pixels=_stamp(a,b,dir,width*.5,half_length,strength)
 stats.last={"frame":frame,"active_observation_tick":active_observation_tick,"point":LabTrace.vec(point),"direction":[dir.x,dir.y],"width_m":width,"nominal_width_m":nominal_width,"length_m":half_length*2.,"impulse_ns":impulse,"mass_kg":tire.mass,"load_ratio":load,"slip_mps":slip,"pressure_proxy_pa":pressure,"strength":strength,"pixels":pixels,"manifolds":count,"swept_m":moved,"stored":amount_at(b),"center_delta_m":point.distance_to(tire.global_position)}
 last_point=b;last_observation_tick=active_observation_tick
func step(delta:float,eye:Vector3,low:bool)->void:
 now+=delta;focus=Vector2(eye.x,eye.z);upload_wait-=delta
 if upload_wait<=0.0 and changed:
  upload_wait=1./(8. if low else 12.)
  texture.update(image);uploaded_metadata=metadata.duplicate();changed=false;stats.uploads+=1
  if page_index_changed:
   page_index_texture.update(page_index);page_index_changed=false
func uploaded_amount_at(p:Vector2)->float:
 var key:=_key(p);var slot:=-1
 for i in slots:
  var row:=uploaded_metadata[i]
  if row.w>.5 and Vector2i(int(row.x),int(row.y))==key:slot=i;break
 if slot<0:return 0.
 var index_gpu:=page_index_texture.get_image()
 if roundi(index_gpu.get_pixelv(key-page_index_min).r*255.0)-1!=slot:return -1.
 var gpu:=texture.get_image()
 if gpu==null or gpu.is_empty():return -1.
 var cell:=Vector2i(((p-Vector2(key)*PAGE_M)/CELL_M).floor()).clamp(Vector2i.ZERO,Vector2i(CELLS-1,CELLS-1))
 return _amount(gpu.get_pixelv(_rect(slot).position+cell),uploaded_metadata[slot].z)
func snapshot()->Dictionary:
 var result:=stats.duplicate(true);result["pages"]=pages.size();result["recovery_s"]=RECOVERY;result["now"]=now;result["atlas_columns"]=columns;result["active_observation_tick"]=active_observation_tick;result["page_index_size"]=Array([page_index.get_width(),page_index.get_height()]) if page_index else [];return result
