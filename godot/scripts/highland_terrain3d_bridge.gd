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
var source_chroma_active:=false
var packed_hashes:Array[String]=[]
var tile_eligibility:Texture2D
var eligible_tiles:Dictionary={}
var retained_tiers:={2:0,4:0,8:0}
var source_max_eligible_p95:=0.0
var source_max_eligible_error:=0.0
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
 # Source plan explicitly keeps every original 2m and 4m high-detail
 # tile and rejects any coarse tile with excessive actual 4m interpolation
 # error. Only verified original 8m tiles with a measured improvement are
 # eligible; plugin 4m/8m GPU LODs can never coarsen their previous 8m mesh.
 var plan:=stream.highland_visual_plan
 if plan.is_empty() or plan.manifest_sha256!=HighlandSurveyCliffDetail.HASH:return _fail("verified adaptive source tile plan required")
 var mask:=Image.create_empty(14,14,false,Image.FORMAT_L8);mask.fill(Color.BLACK)
 for key:Vector2i in plan.rows:
  var row:Dictionary=plan.rows[key]
  var p95:=float(row.p95_height_error_m["4"])
  var maximum:=float(row.max_height_error_m["4"])
  var tier:=int(row.spacing_m)
  if tier==8 and p95<=.5 and maximum<=2.0 and p95<float(row.p95_height_error_m["8"]):
   eligible_tiles[key]=true;mask.set_pixelv(key,Color.WHITE)
   source_max_eligible_p95=maxf(source_max_eligible_p95,p95);source_max_eligible_error=maxf(source_max_eligible_error,maximum)
  else:retained_tiers[tier]+=1
 if eligible_tiles.size()!=69 or retained_tiers!={2:58,4:55,8:14}:return _fail("measured eligible tile cohort mismatch")
 tile_eligibility=ImageTexture.create_from_image(mask)
 var source_bounds:=p.field.bounds()
 if not source_bounds.has_point(MIN_POST) or not source_bounds.has_point(MIN_POST+Vector2.ONE*(SIZE-1)*SPACING):return _fail("clipmap posts outside measured raster")
 # Do not read ImageTexture/Texture2DArray back from GPU or the headless
 # dummy RenderingServer. Reuse checksum-verified original CPU source data.
 var role_img:Image
 if a.source_ecotones!=null:
  role_img=a.source_ecotones.cpu_images.get("habitat_weights")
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
 terrain.mesh_size=160;terrain.mesh_lods=2;terrain.tessellation_level=0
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
 var vertex_entry:="void vertex() {"
 var geometry_set:="v_vertex.y = h;"
 var entry:="void fragment() {"
 var end:="AO_LIGHT_AFFECT = mat.ao_affect;"
 if shader==null or not shader.code.contains("varying vec3 v_vertex;") or shader.code.count(entry)!=1 or shader.code.count(end)!=1 or shader.code.count(vertex_entry)!=1 or shader.code.count(geometry_set)!=1:return _fail("unexpected pinned generated shader signature")
 var geometry_header:="""uniform vec4 highland_contact_bounds;
 uniform vec4 highland_visual_extent;
 uniform sampler2D highland_tile_eligibility:filter_nearest,repeat_disable;
 bool highland_owned_tile(ivec2 k){
  if(any(lessThan(k,ivec2(0)))||any(greaterThanEqual(k,ivec2(14))))return false;
  vec2 center=highland_visual_extent.xy+(vec2(k)+.5)*160.;
  return texelFetch(highland_tile_eligibility,k,0).r>.5&&!(all(greaterThanEqual(center,highland_contact_bounds.xy))&&all(lessThan(center,highland_contact_bounds.zw)));
 }
 float highland_owner_edge(vec2 p){
  vec2 grid=(p-highland_visual_extent.xy)/160.;ivec2 k=ivec2(floor(grid));vec2 local=fract(grid)*160.;bool own=highland_owned_tile(k);
  float d=1000.;
  if(own!=highland_owned_tile(k+ivec2(-1,0)))d=min(d,local.x);
  if(own!=highland_owned_tile(k+ivec2(1,0)))d=min(d,160.-local.x);
  if(own!=highland_owned_tile(k+ivec2(0,-1)))d=min(d,local.y);
  if(own!=highland_owned_tile(k+ivec2(0,1)))d=min(d,160.-local.y);
  return d;
 }
 float highland_height_at(vec2 p){return tc_terrain_safe_height(get_index_coord(p*_vertex_density)).r;}
 float highland_original_coarse(vec2 p){
  // Original RegionalTerrainStream 8m triangle orientation, not a
  // new procedural height. Every coarse post exists in the exact
  // aligned 4m source clipmap. This matches the original visual edge.
  vec2 q=floor(p/8.)*8.;vec2 f=(p-q)/8.;
  float a=highland_height_at(q),b=highland_height_at(q+vec2(8.,0.)),c=highland_height_at(q+vec2(0.,8.)),d=highland_height_at(q+vec2(8.,8.));
  return f.x+f.y<=1.?a+(b-a)*f.x+(c-a)*f.y:d+(c-d)*(1.-f.x)+(b-d)*(1.-f.y);
 }
 void vertex() {
 """
 var vertex_fix:="""float owner_distance=highland_owner_edge(v_vertex.xz);
  if(owner_distance<32.)h=mix(highland_original_coarse(v_vertex.xz),h,smoothstep(12.,32.,owner_distance));
  v_vertex.y=h;"""
 var insert:="""#include \"res://shaders/highland_regional_scan_common.gdshaderinc\"
 void fragment() {
  vec2 tile_local=mod(v_vertex.xz-highland_visual_extent.xy,160.);
  float mesh_edge=min(min(tile_local.x,160.-tile_local.x),min(tile_local.y,160.-tile_local.y));
  // Keep the original exact source LOD connector at the common edge.
  if(mesh_edge<.05||!highland_owned_tile(ivec2(floor((v_vertex.xz-highland_visual_extent.xy)/160.))))discard;
 """
 var suffix:="""
  // The actual matched native views showed flat gray and pale patches
  // where the four-role native material took over. The original verified
  // eight-layer projected photographic palette remains the sole visible
  // material across all owned tiles, not merely their edge.
  // Terrain3D still owns the qualified visual geometry, exact source
  // heightmap, and source control/asset data. Collision remains original.
  vec3 hn=source_legacy_normal(v_vertex,w_normal,length(VERTEX));
  vec3 col,arm,delta;float footprint=max(length(dFdx(v_vertex)),length(dFdy(v_vertex)));
  scan_palette(v_vertex,hn,source_weights(v_vertex),texture(geom_exposure,source_uv(v_vertex.xz)),texture(plant_likelihood,source_uv(v_vertex.xz)),footprint,col,arm,delta);
  ALBEDO=col;ROUGHNESS=clamp(arm.g,.35,1.);METALLIC=0.;SPECULAR=.5;AO=arm.r;AO_LIGHT_AFFECT=0.;
  NORMAL=normalize(mat3(VIEW_MATRIX)*normalize(hn+delta));NORMAL_MAP=vec3(.5,.5,1.);NORMAL_MAP_DEPTH=0.;
 """

 var safe_code:=Terrain3DInvalidRegionGuard.apply_generated(shader.code)
 if safe_code.is_empty():return _fail("pinned generated shader invalid-region safety markers mismatch")
 shader.code=safe_code.replace(vertex_entry,geometry_header).replace(geometry_set,vertex_fix).replace(entry,insert).replace(end,end+suffix)
 var uniform_names:Array[String]=[]
 for uniform in shader.get_shader_uniform_list():uniform_names.append(str(uniform.name))
 if not "highland_contact_bounds" in uniform_names or not "scan_diff" in uniform_names or not "highland_tile_eligibility" in uniform_names:return _fail("generated source shader failed validation")
 m.shader_override=shader
 for key in ["habitat_weights","plant_likelihood","geom_exposure","survey_light_normals","scan_diff","scan_normal","scan_arm","source_min","source_span","source_size","source_ecotones","source_leaf_linear_rgb","sentinel_chroma_enabled","sentinel_chroma_map","sentinel_chroma_bounds"]:
  var value:Variant=surface_mat.get_shader_parameter(key)
  if value!=null:m.set_shader_param(key,value)
 # Hold original renderer rather than exposing mismatched material across
 # the ownership seam if any explicitly requested geographic chroma
 # resource was not accepted by the active official material.
 if bool(surface_mat.get_shader_parameter("sentinel_chroma_enabled")):
  for key in ["sentinel_chroma_enabled","sentinel_chroma_map","sentinel_chroma_bounds"]:
   if not _accepted_shader_param(m,key,surface_mat.get_shader_parameter(key)):return _fail("official shader source chroma parameter not accepted "+key)
  source_chroma_active=true
 m.set_shader_param("highland_visual_extent",EXTENT)
 m.set_shader_param("highland_tile_eligibility",tile_eligibility)
 if not _accepted_shader_param(m,"highland_tile_eligibility",tile_eligibility) or not _accepted_shader_param(m,"highland_visual_extent",EXTENT):return _fail("official shader ownership uniforms not accepted")
 _set_original("highland_visual_extent",EXTENT);_set_original("highland_tile_eligibility",tile_eligibility)
 enabled=true;status="official pinned Highland visual-only source clipmap"
 sync(Vector3(HighlandSurveyTerrain.ORIGIN.x,0.,HighlandSurveyTerrain.ORIGIN.y),Vector3.ZERO)
 var checked_guard:=Vector4(guard.position.x,guard.position.y,guard.end.x,guard.end.y)
 if not enabled or not _accepted_shader_param(m,"highland_contact_bounds",checked_guard):return _fail("official shader contact guard not accepted")
 # Original renderer is clipped only after actual native ownership and
 # guard parameters have been read back from the official active shader.
 _set_original("highland_clip_enabled",true)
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
  var img:=HighlandVerifiedSourceBytes.jpeg(path,str(row.sha256))
  if img==null or img.get_size()!=Vector2i(2048,2048):return null
  return img
 return null
func _accepted_shader_param(m:Object,key:String,expected:Variant)->bool:
 # Official Terrain3D v1.1.0 _set stores each accepted Resource/vector in
 # _shader_parameters before submitting RID/value to RenderingServer.
 # Actual headless dummy get_shader_param returns NIL even after successful
 # assignment (independent real API probe). Verify exact official storage
 # only in headless; actual native still requires active renderer readback.
 if DisplayServer.get_name()=="headless":
  var stored:Variant=m.get("_shader_parameters")
  return stored is Dictionary and stored.has(key) and stored[key]==expected
 return m.get_shader_param(key)==expected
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
 # Complementary ownership always changes at original source tile edges.
 var lo:=Vector2(floorf(b.position.x/TILE),floorf(b.position.y/TILE))*TILE
 var hi:=Vector2(ceilf(b.end.x/TILE),ceilf(b.end.y/TILE))*TILE
 b=Rect2(lo,hi-lo)
 if b==guard:return
 guard=b;guard_updates+=1
 var rect:=Vector4(b.position.x,b.position.y,b.end.x,b.end.y)
 terrain.material.set_shader_param("highland_contact_bounds",rect)
 if not _accepted_shader_param(terrain.material,"highland_contact_bounds",rect):
  _fail("official shader dynamic contact guard not accepted");return
 _set_original("highland_contact_bounds",rect)
func set_camera(camera:Camera3D)->void:
 if enabled and is_instance_valid(camera):terrain.call("set_camera",camera)
func plugin_height(q:Vector2)->float:return float(terrain.data.get_height(Vector3(q.x,0.,q.y))) if enabled else NAN
func uses_plugin_visual(q:Vector2)->bool:
 if not enabled or not Rect2(VIS_MIN,VIS_MAX-VIS_MIN).has_point(q) or guard.has_point(q):return false
 var grid:=(q-VIS_MIN)/TILE
 var k:=Vector2i(floori(grid.x),floori(grid.y));var local:=(grid-Vector2(k))*TILE
 return eligible_tiles.has(k) and minf(minf(local.x,TILE-local.x),minf(local.y,TILE-local.y))>=.05
func snapshot()->Dictionary:
 return {"enabled":enabled,"status":status,"source_hash":SOURCE_HASH,"archive_sha256":ARCHIVE_HASH,"regions":terrain.data.get_regions_active().size() if enabled else 0,"collision_mode":int(terrain.collision.mode) if enabled else -1,"spacing_m":SPACING,"guard":str(guard),"guard_updates":guard_updates,"source_post_parity_max_m":parity_max,"role_base_counts":Array(roles),"source_packed_role_hashes":packed_hashes,"build_ms":build_ms,"original_physics_authority":true,"native_texture_height_displacement":false,"visible_material_authority":"verified_original_eight_layer_palette","source_chroma_active":source_chroma_active,"eligible_source_tiles":eligible_tiles.size(),"retained_source_tiers":retained_tiers,"eligible_source_max_p95_4m":source_max_eligible_p95,"eligible_source_max_error_4m":source_max_eligible_error,"native_mesh_size":160,"native_max_lod_spacing_m":8.0,"source_edge_plateau_m":12.0,"pinned_invalid_region_guard":true,"uniform_acceptance_evidence":"official_storage_headless" if DisplayServer.get_name()=="headless" else "active_native_readback"}
