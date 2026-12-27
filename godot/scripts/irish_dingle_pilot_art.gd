class_name IrishDinglePilotArt
extends RefCounted
## Actual source surfaces and visual context lifted from independent matched
## native review. Native explicit pilot only; no runtime network.
const SOURCE=IrishDingleSourcePilot.ROOT
const NX=641
const STEP=.5
const O=Vector2(-230.,-70.)
const MACRO_FLAG="--irish-dingle-source-macro"
const MACRO_SHA="6c170d5f1a6fb7c67abd709163ceb54e312be617dedc5a4d36dd27efe43f1d9b"
var near_data:PackedFloat32Array
var far_data:PackedFloat32Array
var info:Dictionary
var profile:IrishDingleSourcePilot
var scene:Node3D
var world
var ground:StaticBody3D
var near_mat:ShaderMaterial
var far_mat:ShaderMaterial
var near_triangles:=0
var far_triangles:=0
var stone_count:=0
var source_wall
var removed_old_wall_stones:=0
var collar_triangles:=0
var collar_data:PackedFloat32Array
var collar_info:Dictionary={}
var ocean_context_report:Dictionary={}
var scenic_detail_cells:Dictionary={}
var scenic_old_cells_removed:=0
var stream_system
var source_macro:Dictionary={"requested":false,"bound":false}
var scenic_pbr:Dictionary={"requested":false,"bound":false}
var source_appearance:Dictionary={"requested":false,"bound":false}
var coastal_light:Dictionary={"requested":false,"bound":false}
var status:="unconfigured"
func configure(w:Node3D,p:IrishDingleSourcePilot)->void:
 scene=w;world=w;profile=p
 near_data=p.near_data;far_data=p.far_data;info=p.source_info
 collar_data=FileAccess.get_file_as_bytes(SOURCE+"visual_collar.bin").to_float32_array()
 collar_info=JSON.parse_string(FileAccess.get_file_as_string(SOURCE+"collar-manifest.json"))
func height(q:Vector2)->float:return profile.source_height(q)
func valid(q:Vector2)->bool:return profile.valid(q)
func texture_param(m:ShaderMaterial,key:String,path:String)->void:m.set_shader_parameter(key,load(path))
func prepare_materials()->void:
 near_mat=ShaderMaterial.new();near_mat.shader=preload("res://shaders/irish_dingle_source_surface.gdshader")
 texture_param(near_mat,"roles",SOURCE+"roles.png")
 texture_param(near_mat,"measured_relative_field",SOURCE+"near_field_variation.png")
 texture_param(near_mat,"observed_medium_roles",SOURCE+"medium_field_roles.png")
 for a in [["leafy_color","terrain/leafy_grass_albedo.jpg"],["leafy_normal","terrain/leafy_grass_normal.jpg"],["leafy_orm","irish_surface/leafy_grass_orm.jpg"],["path_color","irish_surface/grass_path_3_albedo.jpg"],["path_normal","irish_surface/grass_path_3_normal.jpg"],["path_orm","irish_surface/grass_path_3_orm.jpg"]]:
  texture_param(near_mat,a[0],"res://assets/"+a[1])
 for a in [["green_color","short_grass_albedo.jpg"],["green_normal","short_grass_normal.jpg"],["green_ao","short_grass_ao.jpg"],["green_rough","short_grass_roughness.jpg"]]:
  texture_param(near_mat,a[0],"res://assets/terrain/"+a[1])
 far_mat=ShaderMaterial.new();far_mat.shader=preload("res://shaders/irish_dingle_ocean_land.gdshader")
 texture_param(far_mat,"green_color","res://assets/terrain/short_grass_albedo.jpg")
 texture_param(far_mat,"leafy_color","res://assets/terrain/leafy_grass_albedo.jpg")
 texture_param(far_mat,"observed_medium_roles",SOURCE+"medium_field_roles.png")
 texture_param(far_mat,"ocean_source_mask",SOURCE+"ocean_source_mask.png")
 bind_measured_macro()
 bind_scenic_pbr()
# Directly verified data texture, no source-colour decode. Area-averaged
# official RGB-derived chroma is confidence-premultiplied and has its own
# independent mip chain. Native optional only, never raw aerial albedo.
func bind_measured_macro()->void:
 var requested:bool=not OS.has_feature("web") and MACRO_FLAG in OS.get_cmdline_user_args() and "--no-irish-dingle-source-macro" not in OS.get_cmdline_user_args()
 source_macro={"requested":requested,"bound":false,"status":"off; prior PBR unchanged"}
 if not requested:return
 var path:String=SOURCE+"observed_macro_chroma.png"
 if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=MACRO_SHA:
  source_macro.status="missing or incorrect source atlas; prior PBR unchanged";return
 var img:=Image.load_from_file(path)
 if img==null or img.get_width()!=1000 or img.get_height()!=1500 or img.get_format()!=Image.FORMAT_RGBA8:
  source_macro.status="incorrect native data format; prior PBR unchanged";return
 var mips:=img.generate_mipmaps()
 if mips!=OK or img.get_mipmap_count()<10:
  source_macro.status="native source mip chain failed; prior PBR unchanged";return
 var source:=ImageTexture.create_from_image(img)
 if source==null:return
 for mat in [near_mat,far_mat]:
  mat.set_shader_parameter("observed_macro_chroma",source);mat.set_shader_parameter("observed_macro_enabled",true)
 source_macro={"requested":true,"bound":near_mat.get_shader_parameter("observed_macro_chroma")==source and far_mat.get_shader_parameter("observed_macro_chroma")==source,"status":"actual verified official source-derived data texture bound in both native terrain materials","sha256":MACRO_SHA,"source_size_px":[source.get_width(),source.get_height()],"actual_mip_levels":img.get_mipmap_count()+1,"actual_native_data_format":"RGBA8 no source_color sampler","actual_max_texture_data_bytes":img.get_data_size(),"actual_supported_1m_source_area_m2":1574673,"actual_source_luminance_not_applied":true,"scope":"observed confidence-weighted source chroma normalized to existing base physical PBR luminance; normal/roughness/AO terrain/colliders unchanged; no full source stage claim"}
# Exact same locally authenticated material assets already used close to the
# tire; no fabricated PBR textures, terrain displacement or physical changes.
func bind_scenic_pbr()->void:
 var requested:bool=not OS.has_feature("web") and "--irish-dingle-scenic-pbr" in OS.get_cmdline_user_args()
 scenic_pbr={"requested":requested,"bound":false}
 if not requested:return
 for key in ["green_normal","green_ao","green_rough","leafy_normal","leafy_orm"]:
  var actual:Variant=near_mat.get_shader_parameter(key)
  if not actual is Texture2D:return
  far_mat.set_shader_parameter(key,actual)
 near_mat.set_shader_parameter("observed_scenic_pbr_enabled",true);far_mat.set_shader_parameter("observed_scenic_pbr_enabled",true)
 var same:=true
 for key in ["green_normal","green_ao","green_rough","leafy_normal","leafy_orm"]:same=same and near_mat.get_shader_parameter(key)==far_mat.get_shader_parameter(key)
 scenic_pbr={"requested":true,"bound":same,"actual_shared_authentic_maps":5,"actual_auto_footprint_mip":true,"actual_prior_fixed_mip":6.,"actual_near_full_detail_m":80.,"actual_far_end_m":300.,"scope":"actual source-supported scenic terrain and collar PBR maps only, no visual geometry or physics changes"}
# Exact original OPW source local residual only (confidence and luminance
# proxy bounded, no direct RGB, no source material or collision invention).
func bind_source_appearance()->void:
 var requested:bool=not OS.has_feature("web") and "--irish-dingle-source-appearance" in OS.get_cmdline_user_args()
 source_appearance={"requested":requested,"bound":false}
 if not requested:return
 # Never paint measured raised source detail where true matching remote
 # DSM geometry failed to bind. Physical bare-earth crop is ground-masked.
 var fine:Dictionary=ocean_context_report.get("actual_scenic_source_relief",{}).get("actual_fine_dsm",{})
 if not bool(fine.get("actual_ready",false)):return
 var manifest_path:String=SOURCE+"observed-surface-detail-manifest.json"
 if not FileAccess.file_exists(manifest_path) or FileAccess.get_sha256(manifest_path)!="73aac7b2fa834ba9e755fe9fc1b49c813cc33e8a5bddec7c7a489a54c69c2dea":return
 var specs:Array=[["observed_source_detail_1m","observed_surface_detail_1m.png","2ff29256abe4034ce868e1b9e91d9b539a0ecfce2e7ed15745d51a9c9e4f4813",Vector2i(2000,3000)],["observed_source_detail_near20cm","observed_surface_detail_near20cm.png","5426d749fe706d6ddb1fc72b021189c0fa559bd61810df8a8877ad6a6de68288",Vector2i(1600,1600)],["observed_source_detail_remote20cm","observed_surface_detail_remote20cm.png","3130fbcae9c24be205ff08e4a5ca89f8378b524ff6552bf84cd2a56617809e9e",Vector2i(600,1600)]]
 var textures:Array[Texture2D]=[];var bytes:=0;var mip_levels:Array[int]=[]
 for spec in specs:
  var path:String=SOURCE+str(spec[1])
  if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=str(spec[2]):return
  var img:=Image.load_from_file(path)
  if img==null or img.get_size()!=spec[3]:return
  img.convert(Image.FORMAT_RGBA8)
  if img.generate_mipmaps()!=OK:return
  bytes+=img.get_data_size();mip_levels.append(img.get_mipmap_count()+1)
  var tex:=ImageTexture.create_from_image(img)
  if tex==null:return
  textures.append(tex)
 for i in specs.size():
  for mat in [near_mat,far_mat]:mat.set_shader_parameter(specs[i][0],textures[i])
 for mat in [near_mat,far_mat]:mat.set_shader_parameter("observed_source_appearance_enabled",true)
 var same:=true
 for i in specs.size():same=same and near_mat.get_shader_parameter(specs[i][0])==textures[i] and far_mat.get_shader_parameter(specs[i][0])==textures[i]
 source_appearance={"requested":true,"bound":same,"actual_native_texture_sizes":[[2000,3000],[1600,1600],[600,1600]],"actual_mip_levels":mip_levels,"actual_total_native_texture_data_bytes":bytes,"actual_full_supported_area_m2":1574673,"actual_full_appearance_eligible_area_m2":1486028,"actual_removed_unmatched_surface_area_m2":88645,"actual_high_resolution_source_area_m2":140800,"actual_high_resolution_eligible_area_m2":139689.2,"actual_matching_DSM_verified":true,"actual_physical_crop_resolution_m":.2,"actual_remote_crop_resolution_m":.2,"actual_bounded_local_reflectance_factor":[.66,1.34],"actual_raw_absolute_rgb_not_albedo":true,"actual_source_luminance_not_absolute":true,"scope":"actual source local contrast proxy with noise/shadow confidence; current PBR preserved; native source-supported appearance only, no geometry or physics"}
func build_geometry()->bool:
 prepare_materials()
 if not build_terrain() or not actual_collar() or not stones():
  status="source geometry/collar/stone failure";return false
 bind_source_appearance()
 world.surface=ground;world.ground_material=near_mat
 stream_system=preload("res://scripts/irish_dingle_sward_stream.gd").new()
 if not stream_system.init_stream(scene,Callable(profile,"source_height"),Callable(profile,"role"),Callable(profile,"valid")):
  status="actual source sward init failure";return false
 stream_system.update_stream(Vector3(profile.LAUNCH_Q.x,height(profile.LAUNCH_Q)+.5,profile.LAUNCH_Q.y))
 status="actual native source terrain, offshore and sward built"
 return true
func sync(p:Vector3)->void:
 if stream_system==null:return
 var cam:=scene.get_viewport().get_camera_3d()
 var focus:=cam.global_position if is_instance_valid(cam) and cam.global_position.is_finite() else p
 stream_system.update_stream(focus)
func snapshot()->Dictionary:
 var stats:Dictionary=stream_system.stream_report() if stream_system!=null else {}
 stats.erase("actual_source")
 return {"status":status,"real_near_triangles":near_triangles,"actual_physical_stone_colliders":stone_count,"actual_source_wall":source_wall.report if source_wall!=null else {"status":"not requested"},"visual_collar_triangles":collar_triangles,"collar":collar_info,"offshore":ocean_context_report,"stream":stats,"actual_source_macro":source_macro,"actual_scenic_pbr":scenic_pbr,"actual_source_appearance":source_appearance,"actual_coastal_grazing_light":coastal_light,"source_scope":"bounded native Dingle source pilot; not completed Irish career stage"}
func lighting()->bool:
 var env_node:=WorldEnvironment.new()
 var e:=Environment.new()
 env_node.environment=e;scene.add_child(env_node)
 var sky:=Sky.new()
 var sm:=ShaderMaterial.new();sm.shader=preload("res://shaders/swiss_last_light_photographic_sky.gdshader")
 var photo:=load(SOURCE+"kloppenheim_03_puresky_1k.hdr") as Texture2D
 if photo==null or photo.get_width()!=1024:return false
 var az:=120.
 var a:=deg_to_rad(az);var elev:=deg_to_rad(58.6386356593)
 var sun_dir:=Vector3(sin(a)*cos(elev),sin(elev),-cos(a)*cos(elev))
 sm.set_shader_parameter("panorama",photo);sm.set_shader_parameter("source_rotation_turns",(216.0559047818-az)/360.)
 sm.set_shader_parameter("source_sun_direction",sun_dir);sm.set_shader_parameter("disk_adjacent_reference",Vector3(15.8125,14.40625,13.171875))
 sky.sky_material=sm;sky.radiance_size=Sky.RADIANCE_SIZE_256;sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL
 e.sky=sky;e.background_mode=Environment.BG_SKY;e.background_intensity=18000.;e.ambient_light_source=Environment.AMBIENT_SOURCE_SKY;e.ambient_light_sky_contribution=1.;e.reflected_light_source=Environment.REFLECTION_SOURCE_SKY;e.tonemap_mode=Environment.TONE_MAPPER_AGX;e.tonemap_exposure=1.;e.adjustment_enabled=false
 e.fog_enabled=true;e.fog_mode=Environment.FOG_MODE_EXPONENTIAL;e.fog_density=.00011;e.fog_aerial_perspective=.68;e.fog_light_color=Color("#aebac7");e.fog_light_energy=.42;e.fog_sky_affect=0.;e.fog_sun_scatter=.13
 var sun:=DirectionalLight3D.new();sun.basis=Basis.looking_at(-sun_dir,Vector3.UP);sun.light_intensity_lux=18000.*2.366510879;sun.light_temperature=6377.;sun.light_color=Color.WHITE;sun.light_angular_distance=.53;sun.shadow_enabled=true;sun.directional_shadow_max_distance=110.;scene.add_child(sun)
 var lens:=CameraAttributesPhysical.new();lens.exposure_aperture=8.;lens.exposure_shutter_speed=250.;lens.exposure_sensitivity=100.;lens.exposure_multiplier=1.;lens.auto_exposure_enabled=false;lens.frustum_near=.05;lens.frustum_far=40000.;lens.frustum_focal_length=36.;lens.frustum_focus_distance=3.;env_node.camera_attributes=lens
 # Compare a second authentic calibrated pure-sky light field. This is
 # deliberate late-afternoon coastal art direction, not a local weather
 # or historical source claim. Same physical camera exposure and terrain.
 var requested:bool=not OS.has_feature("web") and "--irish-dingle-coastal-grazing-light" in OS.get_cmdline_user_args()
 coastal_light={"requested":requested,"bound":false}
 if requested:
  var grazing=preload("res://scripts/swiss/swiss_last_light_grazing_environment.gd")
  var hdr:=grazing.HDR_PATH as String
  if FileAccess.get_sha256(hdr)!="9ac3609a3b1381c1c5f0775abf65835ac4215739b5860c60883cf0b215132dfd" or not grazing.apply(env_node,sun,lens,210.):return false
  lens.exposure_aperture=8.;lens.exposure_shutter_speed=250.;lens.exposure_sensitivity=100.;lens.auto_exposure_enabled=false;env_node.camera_attributes=lens
  e=env_node.environment;sun_dir=grazing.direction(210.)
  var uv:Vector2=grazing.source_uv(sun_dir,210.)
  coastal_light={"requested":true,"bound":true,"actual_source_title":"Qwantani Late Afternoon (Pure Sky) / Poly Haven CC0 Greg Zaal/Jarod Guest","actual_source_sha256":"9ac3609a3b1381c1c5f0775abf65835ac4215739b5860c60883cf0b215132dfd","actual_source_solar_elevation_deg":grazing.SOURCE_ELEVATION,"authored_azimuth_deg":210.,"actual_source_solar_uv":[uv.x,uv.y],"actual_directional_lux":sun.light_intensity_lux,"actual_source_scene_scale_nits":e.background_intensity,"actual_source_direct_diffuse_ratio":grazing.DIRECT_SOURCE_RELATIVE/grazing.DIFFUSE_SOURCE_RELATIVE,"actual_source_temperature_k":sun.light_temperature,"actual_same_camera_ev100":log(lens.exposure_aperture*lens.exposure_aperture*lens.exposure_shutter_speed)/log(2.),"actual_fog_extinction_m":e.fog_density,"actual_shadow_max_distance_m":sun.directional_shadow_max_distance,"actual_no_color_grade":not e.adjustment_enabled,"scope":"authentic photographed calibrated pure sky with authored azimuth; no real Ireland weather/time claim and no geometry or physical change"}
 world.env=e;world.exposure=lens;world.sky_sun_direction=sun_dir
 return true
func mesh_grid(data:PackedFloat32Array,nx:int,nz:int,x0:int,z0:int,w:int,h:int,offset:Vector2,step:float,outer:bool)->ArrayMesh:
 var v:=PackedVector3Array();var n:=PackedVector3Array();var tangent:=PackedFloat32Array();var idx:=PackedInt32Array();var uv:=PackedVector2Array()
 v.resize(w*h);n.resize(w*h);tangent.resize(w*h*4);uv.resize(w*h)
 for j in h:
  for i in w:
   var xi:=i+x0;var zi:=j+z0;var p:=j*w+i;var k:=zi*nx+xi
   var x:=offset.x+xi*step;var z:=offset.y+zi*step;v[p]=Vector3(x,data[k],z);uv[p]=Vector2(x,z)
   var dx:float=(data[zi*nx+mini(nx-1,xi+1)]-data[zi*nx+maxi(0,xi-1)])/(step*2.)
   var dz:float=(data[mini(nz-1,zi+1)*nx+xi]-data[maxi(0,zi-1)*nx+xi])/(step*2.)
   n[p]=Vector3(-dx,1.,-dz).normalized();var t:=Vector3(1.,dx,0.).normalized();tangent[p*4]=t.x;tangent[p*4+1]=t.y;tangent[p*4+2]=t.z;tangent[p*4+3]=1.
 for j in h-1:
  for i in w-1:
   if outer:
    var q:=offset+Vector2(i+x0,j+z0)*step
    var ring:=40.
    if q.x>=O.x-ring and q.x<O.x+320.+ring and q.y>=O.y-ring and q.y<O.y+320.+ring:continue
    if scenic_detail_cells.has(Vector2i(i+x0,j+z0)):
     scenic_old_cells_removed+=1;continue
   var a:=j*w+i;var b:=a+1;var c:=a+w;var d:=c+1
   idx.append_array(PackedInt32Array([a,b,c,b,d,c]))
 var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX);arrays[Mesh.ARRAY_VERTEX]=v;arrays[Mesh.ARRAY_NORMAL]=n;arrays[Mesh.ARRAY_TANGENT]=tangent;arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_INDEX]=idx
 var m:=ArrayMesh.new();m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
 if outer:far_triangles+=idx.size()/3
 else:near_triangles+=idx.size()/3
 return m
func far_height(q:Vector2)->float:
 var dims:Array=info.far_dims;var nx:int=int(dims[1]);var nz:int=int(dims[0]);var o:=Vector2(info.far_origin_xz[0],info.far_origin_xz[1]);var fu:float=(float(q.x)-float(o.x))/float(info.far_step_m);var fv:float=(float(q.y)-float(o.y))/float(info.far_step_m);var i:=clampi(floori(fu),0,nx-2);var j:=clampi(floori(fv),0,nz-2);var u:=clampf(fu-i,0.,1.);var v:=clampf(fv-j,0.,1.);var a:=far_data[j*nx+i];var b:=far_data[j*nx+i+1];var c:=far_data[(j+1)*nx+i];var d:=far_data[(j+1)*nx+i+1]
 if u+v<=1.:return a+(b-a)*u+(c-a)*v
 return d+(c-d)*(1.-u)+(b-d)*(1.-v)
func actual_collar()->bool:
 if collar_data.size()!=801*801:return false
 var inner_error:=0.;var outer_error:=0.;var co:=Vector2(-270.,-110.)
 for i in 641:
  inner_error=maxf(inner_error,absf(collar_data[80*801+80+i]-near_data[i]));inner_error=maxf(inner_error,absf(collar_data[720*801+80+i]-near_data[640*641+i]));inner_error=maxf(inner_error,absf(collar_data[(80+i)*801+80]-near_data[i*641]));inner_error=maxf(inner_error,absf(collar_data[(80+i)*801+720]-near_data[i*641+640]))
 for i in 801:
  outer_error=maxf(outer_error,absf(collar_data[i]-far_height(co+Vector2(i*.5,0))));outer_error=maxf(outer_error,absf(collar_data[800*801+i]-far_height(co+Vector2(i*.5,400.))));outer_error=maxf(outer_error,absf(collar_data[i*801]-far_height(co+Vector2(0,i*.5))));outer_error=maxf(outer_error,absf(collar_data[i*801+800]-far_height(co+Vector2(400.,i*.5))))
 collar_info["runtime_inner_border_error_m"]=inner_error;collar_info["runtime_outer_border_error_m"]=outer_error
 print("IRISH_VISUAL_COLLAR_EDGE ",inner_error," / ",outer_error)
 if inner_error>0.00001 or outer_error>.00003:return false
 for strip in [Vector4i(0,0,81,801),Vector4i(720,0,81,801),Vector4i(80,0,641,81),Vector4i(80,720,641,81)]:
  var saved:=near_triangles;var m:=mesh_grid(collar_data,801,801,strip.x,strip.y,strip.z,strip.w,co,.5,false);collar_triangles+=near_triangles-saved;near_triangles=saved;var mi:=MeshInstance3D.new();mi.mesh=m;mi.material_override=near_mat;scene.add_child(mi)
 return collar_triangles==460800
func build_terrain()->bool:
 ground=StaticBody3D.new();ground.name="OPW_ActualBareEarthCollision";ground.collision_layer=1;ground.collision_mask=6;var pm:=PhysicsMaterial.new();pm.friction=.91;pm.bounce=.06;ground.physics_material_override=pm;scene.add_child(ground)
 for j in 2:
  for i in 2:
   var mesh:=mesh_grid(near_data,NX,NX,i*320,j*320,321,321,O,STEP,false)
   var mi:=MeshInstance3D.new();mi.mesh=mesh;mi.material_override=near_mat;ground.add_child(mi)
   var col:=CollisionShape3D.new();col.shape=mesh.create_trimesh_shape();ground.add_child(col)
 return build_geographic_ocean_context()
func build_geographic_ocean_context()->bool:
 ocean_context_report=JSON.parse_string(FileAccess.get_file_as_string(SOURCE+"ocean-context-manifest.json"))
 var dims:Array=ocean_context_report.dimensions;var nx:int=int(dims[1]);var nz:int=int(dims[0]);var data:=FileAccess.get_file_as_bytes(SOURCE+"ocean_context_dsm.bin").to_float32_array()
 var mask:=load(SOURCE+"ocean_source_mask.png") as Texture2D
 if nx!=926 or nz!=806 or data.size()!=nx*nz or mask==null or mask.get_width()!=nx or mask.get_height()!=nz or int(ocean_context_report.nw_camera_cone_unknown)!=0:return false
 var image:=mask.get_image()
 if image.is_compressed():image.decompress()
 var actual_ocean:=0;var actual_unknown:=0;var actual_land:=0
 for y in range(0,nz,7):
  for x in range(0,nx,7):
   var p:=image.get_pixel(x,y)
   if p.g<.5:actual_unknown+=1
   elif p.r>.5:actual_ocean+=1
   else:actual_land+=1
 if actual_ocean<5000 or actual_land<100 or actual_unknown==0:return false
 var a:Array=ocean_context_report.original_far_offset_xy;var ox:=int(a[0]);var oz:=int(a[1]);var source_nx:=int(info.far_dims[1]);var source_nz:=int(info.far_dims[0]);var copied:=0
 for z in source_nz:
  for x in source_nx:
   data[(oz+z)*nx+ox+x]=far_data[z*source_nx+x];copied+=1
 var maxerr:=0.
 for z in source_nz:
  for x in source_nx:maxerr=maxf(maxerr,absf(data[(oz+z)*nx+ox+x]-far_data[z*source_nx+x]))
 if copied!=source_nx*source_nz or maxerr!=0.:return false
 var o:=Vector2(ocean_context_report.origin_xz[0],ocean_context_report.origin_xz[1]);var end:=Vector2(ocean_context_report.end_xz[0],ocean_context_report.end_xz[1]);var far:=MeshInstance3D.new()
 var detail_type=preload("res://scripts/irish_dingle_scenic_relief.gd")
 var detail=detail_type.new()
 scenic_detail_cells.clear();scenic_old_cells_removed=0
 if detail_type.requested() and detail.prepare(SOURCE,data,nx,nz,o,image,far_mat):
  scenic_detail_cells=detail.cells
 far.mesh=mesh_grid(data,nx,nz,0,0,nx,nz,o,40.,true);far.material_override=far_mat;far.extra_cull_margin=180.;far.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 if not scenic_detail_cells.is_empty() and scenic_old_cells_removed!=scenic_detail_cells.size():
  # Never leave holes or overlap if actual old ownership does not match.
  scenic_detail_cells.clear();scenic_old_cells_removed=0;far_triangles=0
  far.mesh=mesh_grid(data,nx,nz,0,0,nx,nz,o,40.,true)
  detail.report.actual_source_ready=false;detail.report.status="actual old mesh ownership gate failed; exact coarse geometry rebuilt"
 scene.add_child(far)
 if not scenic_detail_cells.is_empty():
  detail.attach(scene);far_triangles+=int(detail.report.actual_all_source_triangles)
 detail.report["actual_old_cells_cut"]=scenic_old_cells_removed;detail.report["actual_old_triangles_cut"]=scenic_old_cells_removed*2
 ocean_context_report["actual_scenic_source_relief"]=detail.report
 var ocean:=MeshInstance3D.new();var plane:=PlaneMesh.new();plane.size=end-o;plane.subdivide_width=92;plane.subdivide_depth=80;ocean.mesh=plane;ocean.position=Vector3((o.x+end.x)*.5,0.,(o.y+end.y)*.5);ocean.extra_cull_margin=180.;ocean.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 var m:=ShaderMaterial.new();m.shader=preload("res://shaders/irish_dingle_ocean_water.gdshader");m.set_shader_parameter("ocean_source_mask",mask);m.set_shader_parameter("sea_level",float(ocean_context_report.scene_mean_sea_level_m));ocean.material_override=m;scene.add_child(ocean)
 var seal:=preload("res://scripts/irish_dingle_coast_seal.gd").build(scene,data,nx,nz,image,o,40.,float(ocean_context_report.scene_mean_sea_level_m))
 if int(seal.get("actual_source_classified_boundary_edges",0))<50:return false
 ocean_context_report["actual_classified_coast_seal"]=seal
 ocean_context_report["actual_old_far_vertex_count_copied"]=copied;ocean_context_report["actual_old_far_exact_copy_max_error_m"]=maxerr;ocean_context_report["actual_imported_mask_every_seventh_sample"]={"ocean":actual_ocean,"land_or_lake":actual_land,"unknown":actual_unknown};ocean_context_report["actual_water_collision_added"]=false;ocean_context_report["actual_scene_far_triangles"]=far_triangles
 return true
func stones()->bool:
 var packed:=load("res://assets/models/farm_wall_stones.glb") as PackedScene
 if packed==null:return false
 var node:=packed.instantiate();var meshes:Array[Mesh]=[]
 for child in node.find_children("*","MeshInstance3D",true,false):
  if child.mesh!=null:meshes.append(child.mesh)
 node.free()
 if meshes.is_empty():return false
 var line:Array=info.interpreted_stone_path_local_xz;var rng:=RandomNumberGenerator.new();rng.seed=1223
 # Actual visible mapped wall segment, with deliberately small varied physical
 # scan pieces, not a blocking artificial wall across the launch field.
 var wall:=StaticBody3D.new();wall.name="InterpretedPhotoBoundaryScannedStones";scene.add_child(wall)
 var courses_type=preload("res://scripts/irish_dingle_coursed_wall.gd")
 if courses_type.requested():
  var courses=courses_type.new()
  if courses.prepare(profile,line):
   source_wall=courses
   if not courses.attach(wall):return false
   stone_count=courses.shapes.size()
   return stone_count==20
 var source_wall_type=preload("res://scripts/irish_dingle_source_wall.gd")
 if source_wall_type.requested():
  source_wall=source_wall_type.new()
  source_wall.prepare(profile,line)
 for k in range(2,line.size()-1):
  var a:=Vector2(line[k][0],line[k][1]);var b:=Vector2(line[k+1][0],line[k+1][1]);var v:=b-a;var count:=ceili(v.length()/.58)
  for i in count:
   var q:=a.lerp(b,(i+.5)/count)
   if not valid(q):continue
   for row in 2:
    var m:=meshes[rng.randi_range(0,meshes.size()-1)];var box:=m.get_aabb();var scale:=Vector3(.58,.24,.46) / box.size;var basis:=Basis(Vector3.UP,-atan2(v.y,v.x)+rng.randf_range(-.1,.1)).scaled(scale)
    var center:=Vector3(q.x,height(q)+.12+row*.21,q.y);var pos:=center-basis*box.get_center()
    # Consume exactly the same old mesh/rotation RNG for every old stone,
    # including removed ones, preserving unrelated old geometry byte-for-byte.
    if source_wall!=null and source_wall.replacement_cell(k,i):
     removed_old_wall_stones+=1
     continue
    var mi:=MeshInstance3D.new();mi.mesh=m;mi.transform=Transform3D(basis,pos);wall.add_child(mi)
    var hull:=m.create_convex_shape(true,true);var pts:=PackedVector3Array()
    for p in hull.points:pts.append(basis*p+pos)
    var shape:=ConvexPolygonShape3D.new();shape.points=pts;var cs:=CollisionShape3D.new();cs.shape=shape;wall.add_child(cs);stone_count+=1
 if source_wall!=null and source_wall.mesh!=null:
  if removed_old_wall_stones!=18 or not source_wall.attach(wall):return false
  source_wall.report["actual_removed_old_colliders"]=removed_old_wall_stones
  source_wall.report["actual_remaining_old_colliders"]=stone_count
  stone_count+=1
 return stone_count>30
