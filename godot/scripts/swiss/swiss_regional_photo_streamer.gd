extends RefCounted
## Desktop-only four-layer source color guidance. No geometry/collider access.
## One worker validates compressed AND decoded original-derived data and builds
## mipmaps; one main-thread layer upload per service. No runtime network.
const SHA:="b03a9db2e15bc297b8a6f448fa99ee5af6a9e352c2dc13cea3c39742c6743b3c"
const SOURCE_SHA:="14a888caecfbfc504745fd5e600006b7f7bc1f6b16ada35d1a32108b87e9dd6f"
const REGION_SHA:="329d4c2fa14aa0b7a3aa603e4ad47f3d047795ae5560c67be0d44608cbee9f6a"
const ORIGIN:=Vector2(-4960,-5280)
const SIZE:=160.0
const TEX_SIZE:=320
const INVALID:=Vector2i(-999,-999)
const PROTECTED:=[Vector2i(58,35),Vector2i(58,36)]
const BASE:="res://shaders/swiss_geospatial.gdshader"
const DETAIL:="res://shaders/swiss_geospatial_detail.gdshader"
var texture_array:Texture2DArray
var material:ShaderMaterial
var directory:=""
var rows:Dictionary={}
var slots:Array[Vector2i]=[INVALID,INVALID,INVALID,INVALID]
var wanted:Array[Vector2i]=[]
var pending:Array=[]
var rejected:Dictionary={}
var worker:=Thread.new()
var enabled:=false
var upload_count:=0
var peak_layers:=0
var peak_pending:=0
var max_upload_ms:=0.
var max_worker_ms:=0.
var gpu_bytes:=0
var verified_tiles:Dictionary={}

func configure(mat:ShaderMaterial,dir:String)->bool:
 if OS.has_feature("web") or mat==null:return false
 var path:=dir.path_join("regional_photo_macro_manifest.json")
 if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=SHA:return false
 var m:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
 if not m is Dictionary or str(m.source_photo_archive_sha256)!=SOURCE_SHA or str(m.source_region_manifest_sha256)!=REGION_SHA:return false
 if m.region_world_bounds!=[3360.,320.,4480.,1440.] or m.derived_texture_size!=[320.,320.,4.] or int(m.max_resident_layers)!=4:return false
 for row in m.rows:
  var k:=Vector2i(int(row.micro[0]),int(row.micro[1]))
  var p:=ORIGIN+Vector2(k)*SIZE
  if k.x<52 or k.x>58 or k.y<35 or k.y>41 or rows.has(k) or row.world_origin_m!=[p.x,p.y] or row.shape!=[320.,320.,4.]:return false
  if str(row.file)!="micro_%02d_%02d_chroma_50cm.png"%[k.x,k.y]:return false
  rows[k]=row
 if rows.size()!=49:return false
 var shader_path:=""
 match mat.shader.resource_path:
  BASE:shader_path="res://shaders/swiss_geospatial_regional_photo.gdshader"
  DETAIL:shader_path="res://shaders/swiss_geospatial_detail_regional_photo.gdshader"
  _:return false
 var replacement:Shader=load(shader_path)
 if replacement==null:return false
 var neutral:=Image.create_empty(TEX_SIZE,TEX_SIZE,false,Image.FORMAT_RGBA8)
 neutral.fill(Color(114./255.,114./255.,114./255.,0.))
 neutral.generate_mipmaps()
 var layers:Array[Image]=[neutral,neutral,neutral,neutral]
 texture_array=Texture2DArray.new()
 if texture_array.create_from_images(layers)!=OK:return false
 gpu_bytes=neutral.get_data().size()*4
 if gpu_bytes>int(m.gpu_rgba8_mipmap_budget_bytes_upper):return false
 var params:Dictionary={}
 for row in mat.shader.get_shader_uniform_list():
  var name:String=row.name
  var val:Variant=mat.get_shader_parameter(name)
  if val!=null:params[name]=val
 mat.shader=replacement
 for name in params:mat.set_shader_parameter(name,params[name])
 # Existing coarse-photo brightness input is not mixed with this measured
 # chroma-only review, including when both optional flags are present.
 mat.set_shader_parameter("swiss_photo_macro_enabled",false)
 material=mat;directory=dir
 mat.set_shader_parameter("regional_photo_chroma",texture_array)
 enabled=true;_publish()
 return true

func eligible(k:Vector2i)->bool:return rows.has(k) and k not in PROTECTED and not rejected.has(k)

func key_at(p:Vector2)->Vector2i:
 var q:Vector2=(p-ORIGIN)/SIZE
 return Vector2i(floori(q.x),floori(q.y))

func desired(p:Vector2)->Array[Vector2i]:
 # Two by two centred around measured position. Changes only at cell
 # midpoints, putting the replaced coverage at least ~80m from the tire.
 var result:Array[Vector2i]=[]
 if p.distance_to(p.clamp(Vector2(3360,320),Vector2(4480,1440)))>120.:return result
 var k:=key_at(p-Vector2.ONE*SIZE*.5)
 for z in 2:
  for x in 2:
   var candidate:=k+Vector2i(x,z)
   if eligible(candidate):result.append(candidate)
 return result

func _publish()->void:
 var bounds:=PackedVector4Array()
 var live:=0
 for k in slots:
  var p:=ORIGIN+Vector2(k)*SIZE
  bounds.append(Vector4(p.x,p.y,0. if k==INVALID else 1.,0.))
  if k!=INVALID:live+=1
 peak_layers=maxi(peak_layers,live)
 material.set_shader_parameter("regional_photo_tiles",bounds)
 material.set_shader_parameter("regional_photo_chroma_enabled",enabled and live>0)

func set_visible(on:bool)->void:
 enabled=on
 _publish()

func _read_layer(k:Vector2i,row:Dictionary,dir:String)->Dictionary:
 var t:=Time.get_ticks_usec()
 var path:=dir.path_join(str(row.file))
 if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=str(row.packed_sha256):return {"ok":false,"key":k}
 var img:=Image.load_from_file(path)
 if img==null or img.get_width()!=TEX_SIZE or img.get_height()!=TEX_SIZE or img.get_format()!=Image.FORMAT_RGBA8:return {"ok":false,"key":k}
 var ctx:=HashingContext.new();ctx.start(HashingContext.HASH_SHA256);ctx.update(img.get_data())
 if ctx.finish().hex_encode()!=str(row.decoded_rgba_sha256):return {"ok":false,"key":k}
 if img.generate_mipmaps()!=OK:return {"ok":false,"key":k}
 return {"ok":true,"key":k,"image":img,"sha":row.decoded_rgba_sha256,"ms":float(Time.get_ticks_usec()-t)/1000.}

func service(p:Vector2)->void:
 wanted=desired(p)
 var removed:=false
 for i in slots.size():
  if slots[i]!=INVALID and slots[i] not in wanted:slots[i]=INVALID;removed=true
 if removed:_publish()
 if worker.is_started() and not worker.is_alive():
  var result:Dictionary=worker.wait_to_finish()
  if not result.ok:
   rejected[result.key]=true
   push_warning("Swiss regional photo tile unavailable; exact chroma fallback retained "+str(result.key))
  elif result.key in wanted:
   pending.append(result);peak_pending=maxi(peak_pending,pending.size())
   max_worker_ms=maxf(max_worker_ms,float(result.ms))
 # Main-thread changes at most one layer per update. Evict old metadata
 # before reassignment; no second GPU array or transient fifth layer.
 if not pending.is_empty():
  var item:Dictionary=pending.pop_front()
  if item.key in wanted and item.key not in slots:
   var slot:=slots.find(INVALID)
   if slot<0:
    for i in slots.size():
     if slots[i] not in wanted:slot=i;break
   if slot>=0:
    var start:=Time.get_ticks_usec()
    slots[slot]=INVALID;_publish()
    texture_array.update_layer(item.image,slot)
    slots[slot]=item.key;verified_tiles[item.key]=item.sha;upload_count+=1
    _publish();max_upload_ms=maxf(max_upload_ms,float(Time.get_ticks_usec()-start)/1000.)
 if not worker.is_started() and pending.is_empty():
  for k in wanted:
   if k not in slots and not rejected.has(k):
    worker.start(_read_layer.bind(k,rows[k],directory));break

func snapshot()->Dictionary:
 var active:Array[Vector2i]=[]
 for k in slots:
  if k!=INVALID:active.append(k)
 return {"source_count":rows.size(),"active":active,"wanted":wanted.duplicate(),"verified_count":verified_tiles.size(),"rejected":rejected.size(),"uploads":upload_count,"peak_layers":peak_layers,"peak_pending":peak_pending,"gpu_bytes":gpu_bytes,"max_upload_ms":max_upload_ms,"max_worker_ms":max_worker_ms,"visible":enabled,"array_layers":texture_array.get_layers(),"mipped":texture_array.has_mipmaps()}

func shutdown()->void:
 if worker.is_started():worker.wait_to_finish()
 pending.clear()
