class_name HighlandTerrain3DBridge
extends Node3D
## Opt-in actual pinned Terrain3D GPU clipmap. Original measured source and
## RegionalTerrainStream collision remain authoritative. No new shape, mass,
## target, tire state, source post, or save data. No Web binary dependency.
const FLAG:="--highland-terrain3d-review"
const OFF_FLAG:="--no-highland-terrain3d"
const SOURCE_HASH:="42af5e89998f09d538021396cadc52ff845115ad983128f13aae57e392a0c97c"
const ARCHIVE_HASH:="51b78bc758f5759cbc8eaaab14e5cf4e8661717e265fdd760f5abf945f15b243"
const SIZE:=640
const SPACING:=4.0
const MIN_POST:=Vector2(-1536,-1792)
const VIS_MIN:=Vector2(-1280,-1600)
const VIS_MAX:=Vector2(960,640)
const EXTENT:=Vector4(-1280,-1600,960,640)
const ROLE_SPAN:=[2.51,2.0,1.3,3.0]
const ROLE_NAME:=["grass","heath","wet","rock"]
const TILE:=160.0
var terrain:Object
var source:HighlandSurveyTerrain
var art:HighlandSurveyArt
var stream:RegionalTerrainStream
var surface_mat:ShaderMaterial
var enabled:=false
var status:="not requested"
var guard:=Rect2()
var roles:=PackedInt32Array([0,0,0,0])
var parity_max:=0.0
var build_ms:=0.0
var guard_updates:=0
var packed_hashes:Array[String]=[]
static func requested()->bool:
 var flags:=OS.get_cmdline_user_args()
 return FLAG in flags and not OFF_FLAG in flags
func configure(p:HighlandSurveyTerrain,a:HighlandSurveyArt,r:RegionalTerrainStream,mat:ShaderMaterial)->bool:
 var started:=Time.get_ticks_usec()
 source=p;art=a;stream=r;surface_mat=mat
 if not requested() or OS.has_feature("web") or WebProfile.compatibility():return _fail("disabled or Web deterministic original renderer")
 if not ClassDB.class_exists("Terrain3D") or not FileAccess.file_exists("res://addons/terrain_3d/TIRE_CHAOS_PIN.txt"):return _fail("official pinned addon unavailable; original renderer retained")
 if FileAccess.get_file_as_string("res://addons/terrain_3d/TIRE_CHAOS_PIN.txt").strip_edges()!=ARCHIVE_HASH:return _fail("pinned official addon identity mismatch")
 if a==null or a.regional_scan==null or mat==null or mat.shader.resource_path!="res://shaders/highland_regional_scan.gdshader":return _fail("verified original photographic Highland source required")
 if p.field.snapshot().original_float32_hash!=SOURCE_HASH:return _fail("exact measured source hash mismatch")
 var source_bounds:=p.field.bounds()
 if not source_bounds.has_point(MIN_POST) or not source_bounds.has_point(MIN_POST+Vector2.ONE*(SIZE-1)*SPACING):return _fail("clipmap posts outside measured raster")
 # Do not read ImageTexture/Texture2DArray back from GPU or the headless
 # dummy RenderingServer. Reuse checksum-verified original CPU source data.
 var role_img:Image
 if a.source_ecotones!=null:
  role_img=Image.load_from_file(HighlandSourceEcotones.ROOT+"habitat_weights.png")
  if role_img==null or role_img.is_empty():return _fail("verified ecotone CPU role raster unavailable")
  role_img.clear_mipmaps();role_img.convert(Image.FORMAT_RGBA8)
  var role_hash:=HashingContext.new();role_hash.start(HashingContext.HASH_SHA256);role_hash.update(role_img.get_data())
  if role_hash.finish().hex_encode()!=str(a.source_ecotones.manifest.maps[0].pixel_sha256):return _fail("verified ecotone CPU role pixel mismatch")
 else:
  role_img=a.images.get("habitat_weights")
 if role_img==null or role_img.is_empty():return _fail("source role CPU raster unavailable")

 var heights:=PackedFloat32Array();heights.resize(SIZE*SIZE)
 var controls:=PackedInt32Array();controls.resize(SIZE*SIZE)
 for z in SIZE:
  for x in SIZE:
   var q:=MIN_POST+Vector2(x,z)*SPACING
   var i:=z*SIZE+x
   heights[i]=p.height(q.x,q.y)
   var uv:=((q-a.lower)/a.span).clamp(Vector2.ZERO,Vector2.ONE)*Vector2(role_img.get_size()-Vector2i.ONE)
   var rx:=mini(floori(uv.x),role_img.get_width()-2);var rz:=mini(floori(uv.y),role_img.get_height()-2)
   var color:=role_img.get_pixel(rx,rz).lerp(role_img.get_pixel(rx+1,rz),uv.x-rx).lerp(role_img.get_pixel(rx,rz+1).lerp(role_img.get_pixel(rx+1,rz+1),uv.x-rx),uv.y-rz)
   var w:=Vector4(color.r,color.g,color.b,color.a)
   var first:=0;var second:=1
   for k in 4:
    if w[k]>w[first]:first=k
   if second==first:second=0
   for k in 4:
    if k!=first and w[k]>w[second]:second=k
   if second==first:second=(first+1)%4
   roles[first]+=1
   var blend:=clampi(roundi(255.0*w[second]/maxf(w[first]+w[second],.001)),0,255)
   controls[i]=(first<<27)|(second<<22)|(blend<<14)
 var h:=Image.create_from_data(SIZE,SIZE,false,Image.FORMAT_RF,heights.to_byte_array())
 var c:=Image.create_from_data(SIZE,SIZE,false,Image.FORMAT_RF,controls.to_byte_array())
 var color:=Image.create_empty(SIZE,SIZE,false,Image.FORMAT_RGBA8);color.fill(Color(1.,1.,1.,.5))
 terrain=ClassDB.instantiate("Terrain3D")
 if terrain==null:return _fail("official extension instantiate failed")
 terrain.name="Terrain3D_Highland_VISUAL_ONLY";terrain.free_editor_textures=false;add_child(terrain)
 terrain.vertex_spacing=SPACING;terrain.region_size=64;terrain.collision.mode=0
 terrain.mesh_size=64;terrain.mesh_lods=7;terrain.tessellation_level=0
 var m=terrain.material
 m.world_background=0;m.projection_enabled=true;m.macro_variation_enabled=false;m.dual_scaling_enabled=true;m.auto_shader_enabled=false;m.max_regions=128
 for k in 4:
  var asset=ClassDB.instantiate("Terrain3DTextureAsset")
  asset.name=ROLE_NAME[k];asset.uv_scale=1.0/ROLE_SPAN[k]
  var pair:=_pack_source_pair(k)
  if pair.size()!=2:return _fail("verified source texture packing failed")
  asset.albedo_texture=pair[0];asset.normal_texture=pair[1];terrain.assets.set_texture_asset(k,asset)
 var images:Array[Image]=[h,c,color]
 terrain.data.import_images(images,Vector3(MIN_POST.x,0.,MIN_POST.y),0.,1.0)
 if terrain.data.get_regions_active().size()!=100:return _fail("official clipmap region import count mismatch")
 for z in [-1536,-1024,-512,0,512]:
  for x in [-1024,-512,0,512,768]:
   var delta:=absf(float(terrain.data.get_height(Vector3(x,0,z)))-p.height(x,z))
   parity_max=maxf(parity_max,delta)
 if parity_max>.025:return _fail("source clipmap post alignment failed")
 m.shader_override_enabled=true
 var shader:Shader=m.shader_override
 var entry:="void fragment() {"
 var end:="AO_LIGHT_AFFECT = mat.ao_affect;"
 if shader==null or not shader.code.contains("varying vec3 v_vertex;") or shader.code.count(entry)!=1 or shader.code.count(end)!=1:return _fail("unexpected pinned generated shader signature")
 var insert:="""uniform vec4 highland_contact_bounds;
 uniform vec4 highland_visual_extent;
 #include \"res://shaders/highland_regional_scan_common.gdshaderinc\"
 void fragment() {
  if(all(greaterThanEqual(v_vertex.xz,highland_contact_bounds.xy))&&all(lessThan(v_vertex.xz,highland_contact_bounds.zw)))discard;
  if(any(lessThan(v_vertex.xz,highland_visual_extent.xy))||any(greaterThanEqual(v_vertex.xz,highland_visual_extent.zw)))discard;
 """
 var suffix:="""
  vec2 outer_margin=min(v_vertex.xz-highland_visual_extent.xy,highland_visual_extent.zw-v_vertex.xz);
  float inner_margin=length(v_vertex.xz-clamp(v_vertex.xz,highland_contact_bounds.xy,highland_contact_bounds.zw));
  float fade=smoothstep(0.0,140.0,min(min(outer_margin.x,outer_margin.y),inner_margin));
  // Shared original source PBR on the complementary edge. Native plugin
  // assets and controls become fully visible only beyond transition band.
  if(fade<.99999){
   vec3 hn=source_legacy_normal(v_vertex,w_normal,length(VERTEX));
   vec3 col,arm,delta;float footprint=max(length(dFdx(v_vertex)),length(dFdy(v_vertex)));
   scan_palette(v_vertex,hn,source_weights(v_vertex),texture(geom_exposure,source_uv(v_vertex.xz)),texture(plant_likelihood,source_uv(v_vertex.xz)),footprint,col,arm,delta);
   ALBEDO=mix(col,ALBEDO,fade);ROUGHNESS=mix(clamp(arm.g,.35,1.),ROUGHNESS,fade);SPECULAR=mix(.5,SPECULAR,fade);AO=mix(arm.r,AO,fade);
   NORMAL=normalize(mix(mat3(VIEW_MATRIX)*normalize(hn+delta),NORMAL,fade));NORMAL_MAP_DEPTH*=fade;
  }
 """
 shader.code=shader.code.replace(entry,insert).replace(end,end+suffix)
 var uniform_names:Array[String]=[]
 for uniform in shader.get_shader_uniform_list():uniform_names.append(str(uniform.name))
 if not "highland_contact_bounds" in uniform_names or not "scan_diff" in uniform_names:return _fail("generated source shader failed validation")
 m.shader_override=shader
 for key in ["habitat_weights","plant_likelihood","geom_exposure","survey_light_normals","scan_diff","scan_normal","scan_arm","source_min","source_span","source_size","source_ecotones","source_leaf_linear_rgb"]:
  var value:Variant=surface_mat.get_shader_parameter(key)
  if value!=null:m.set_shader_param(key,value)
 enabled=true;status="official pinned Highland visual-only source clipmap"
 _set_original("highland_clip_enabled",true);_set_original("highland_visual_extent",EXTENT)
 m.set_shader_param("highland_visual_extent",EXTENT)
 sync(Vector3(HighlandSurveyTerrain.ORIGIN.x,0.,HighlandSurveyTerrain.ORIGIN.y),Vector3.ZERO)
 build_ms=float(Time.get_ticks_usec()-started)/1000.0
 print("HIGHLAND TERRAIN3D ",JSON.stringify(snapshot()))
 return true
func _pack_source_pair(k:int)->Array[Texture2D]:
 # Actual previously verified source maps, 1024px distant-only copies.
 # No invented displacement: albedo alpha neutral .5, texture height 0.
 var albedo:=_verified_scan_cpu(ROLE_NAME[k]+"_diff.jpg")
 var normal:=_verified_scan_cpu(ROLE_NAME[k]+"_normal.jpg")
 var arm:=_verified_scan_cpu(ROLE_NAME[k]+"_arm.jpg")
 if albedo==null or normal==null or arm==null:return []
 for img in [albedo,normal,arm]:
  if img.is_compressed():img.decompress()
  img.clear_mipmaps();img.convert(Image.FORMAT_RGBA8);img.resize(1024,1024,Image.INTERPOLATE_LANCZOS)
 var a:=albedo.get_data();var n:=normal.get_data();var r:=arm.get_data()
 for i in range(0,a.size(),4):
  a[i+3]=128
  n[i+3]=r[i+1]
 var ai:=Image.create_from_data(1024,1024,false,Image.FORMAT_RGBA8,a);ai.generate_mipmaps()
 var ni:=Image.create_from_data(1024,1024,false,Image.FORMAT_RGBA8,n);ni.generate_mipmaps(true)
 var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(a);hash.update(n);packed_hashes.append(hash.finish().hex_encode())
 return [ImageTexture.create_from_image(ai),ImageTexture.create_from_image(ni)]
func _verified_scan_cpu(name:String)->Image:
 var root:=HighlandRegionalScanArt.ROOT
 var manifest_path:=root+"SOURCES.json"
 if not FileAccess.file_exists(manifest_path) or FileAccess.get_sha256(manifest_path)!=HighlandRegionalScanArt.MANIFEST_SHA:return null
 var m:Variant=JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
 if not m is Dictionary:return null
 for row in m.files:
  if row.file!=name:continue
  var path:=root+name
  if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=str(row.sha256):return null
  var img:=Image.load_from_file(path)
  if img==null or img.get_size()!=Vector2i(2048,2048):return null
  return img
 return null
func _set_original(key:String,value:Variant)->void:
 if surface_mat!=null:surface_mat.set_shader_parameter(key,value)
 if stream!=null and stream.highland_measured_normal_material!=null:stream.highland_measured_normal_material.set_shader_parameter(key,value)
func _fail(reason:String)->bool:
 status=reason;enabled=false;_set_original("highland_clip_enabled",false)
 print("HIGHLAND TERRAIN3D FALLBACK ",JSON.stringify({"reason":reason,"class_registered":ClassDB.class_exists("Terrain3D"),"pin_stamp_present":FileAccess.file_exists("res://addons/terrain_3d/TIRE_CHAOS_PIN.txt"),"display":DisplayServer.get_name(),"web":OS.has_feature("web")}))
 if is_instance_valid(terrain):terrain.queue_free();terrain=null
 return false
func sync(p:Vector3,v:Vector3)->void:
 if not enabled:return
 var k:=Vector2(floorf(p.x/TILE),floorf(p.z/TILE))
 var b:=Rect2((k-Vector2(2,2))*TILE,Vector2(800,800))
 # Original collision-bearing tiles and imminent travel stay on original
 # visual mesh, regardless of high-speed predicted physical residency.
 var q:=Vector2(p.x+v.x*2.0,p.z+v.z*2.0)
 b=b.expand(q-Vector2.ONE*TILE).expand(q+Vector2.ONE*TILE)
 for key:Vector2i in stream.fine:
  var origin:=source.minimum+Vector2(key)*TILE
  b=b.expand(origin-Vector2.ONE*TILE).expand(origin+Vector2.ONE*TILE*2.0)
 if b==guard:return
 guard=b;guard_updates+=1
 var rect:=Vector4(b.position.x,b.position.y,b.end.x,b.end.y)
 _set_original("highland_contact_bounds",rect);terrain.material.set_shader_param("highland_contact_bounds",rect)
func set_camera(camera:Camera3D)->void:
 if enabled and is_instance_valid(camera):terrain.call("set_camera",camera)
func plugin_height(q:Vector2)->float:return float(terrain.data.get_height(Vector3(q.x,0.,q.y))) if enabled else NAN
func uses_plugin_visual(q:Vector2)->bool:return enabled and Rect2(VIS_MIN,VIS_MAX-VIS_MIN).has_point(q) and not guard.has_point(q)
func snapshot()->Dictionary:
 return {"enabled":enabled,"status":status,"source_hash":SOURCE_HASH,"archive_sha256":ARCHIVE_HASH,"regions":terrain.data.get_regions_active().size() if enabled else 0,"collision_mode":int(terrain.collision.mode) if enabled else -1,"spacing_m":SPACING,"guard":str(guard),"guard_updates":guard_updates,"source_post_parity_max_m":parity_max,"role_base_counts":Array(roles),"source_packed_role_hashes":packed_hashes,"build_ms":build_ms,"original_physics_authority":true,"native_texture_height_displacement":false}
