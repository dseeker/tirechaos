class_name RegionalOpenGrass
extends RefCounted
## OpenGrass v0.3.1 derivative (MIT ©2026 javimosch), exact archived source
## and notice under addons/open_grass_tirechaos. Geometry rings from upstream
## _blade_mesh, actual world-space single blades instead of source tufts.
const UPSTREAM:="b68e4cc9bc8465e8f5e96a14c892b2fa7aeeb094"
const DEFAULT_ROLE_BASE:=10
const PROFILES:Array[PackedFloat32Array]=[[0.,.55],[0.,.38,.78],[0.,.38,.78]]
var eco:Node
var world:MountainWorld
var geo:RegionalUplandLandscape
var profile:RegionalTerrainScale
var low:=false
var stage:=0
var material:ShaderMaterial
var trails:OpenGrassTreadAtlas
var clock:=0.
var role_base:=DEFAULT_ROLE_BASE
var source_site:Callable
var source_population_scale:=1.0
var ground_bridge_allowed:=true
var contact_ground:ShaderMaterial
var ground_contact_requested:=false
var total_candidate_queries:=0
var exact_root_queries:=0
func configure(owner:Node,site_provider:Callable=Callable(),source_role_base:int=DEFAULT_ROLE_BASE,allow_ground_bridge:bool=true,population_scale:float=1.0)->void:
 eco=owner;world=eco.world;geo=eco.geo;profile=eco.profile;low=eco.low;stage=eco.stage
 source_site=site_provider;role_base=source_role_base;ground_bridge_allowed=allow_ground_bridge;source_population_scale=clampf(population_scale,.05,1.)
 trails=OpenGrassTreadAtlas.new(low);trails.configure_index(Rect2(profile.minimum,profile.dimensions()))
 material=ShaderMaterial.new();material.shader=preload("res://shaders/regional_open_grass.gdshader")
 material.set_shader_parameter("root_color",Color(.32,.40,.16) if stage==0 else Color(.31,.36,.19))
 material.set_shader_parameter("tip_color",Color(.53,.65,.25) if stage==0 else Color(.52,.58,.27))
 material.set_shader_parameter("dry_color",Color(.61,.57,.30))
 material.set_shader_parameter("dryness",.19 if stage==0 else .30)
 material.set_shader_parameter("blade_height",(.185 if stage==0 else .20) if low else (.205 if stage==0 else .25))
 material.set_shader_parameter("blade_width",.012 if not low else .014)
 material.set_shader_parameter("wind_strength",.34 if stage==0 else .47)
 material.set_shader_parameter("core_fade",eco._stable_ranges(0))
 material.set_shader_parameter("detail_fade",eco._stable_ranges(1))
 material.set_shader_parameter("close_fade",eco._stable_ranges(2))
 material.set_shader_parameter("page_index",trails.page_index_texture);material.set_shader_parameter("page_index_min",Vector2(trails.page_index_min));material.set_shader_parameter("tread_atlas",trails.texture);material.set_shader_parameter("atlas_columns",trails.columns)
 material.set_shader_parameter("tread_pages",trails.uploaded_metadata);material.set_shader_parameter("trail_span",OpenGrassTreadAtlas.SPAN);material.set_shader_parameter("trail_recovery",OpenGrassTreadAtlas.RECOVERY)
 # A separate, negative-wins dependent opt-in. Unsupported live terrain
 # materials cannot report a working bridge or receive stray parameters.
 var args:=OS.get_cmdline_user_args()
 ground_contact_requested="--open-grass-ground-contact" in args and not "--no-open-grass-ground-contact" in args
 var ground:ShaderMaterial=world.ground_material
 if ground_contact_requested and ground_bridge_allowed and ground!=null and ground.shader!=null and ground.shader.resource_path in ["res://shaders/regional_landcover.gdshader","res://shaders/regional_landcover_web.gdshader","res://shaders/irish_mapped_landcover.gdshader","res://shaders/irish_mapped_landcover_compat.gdshader"]:
  contact_ground=ground
  _bind_contact_ground()
  # Match the short turf beneath individual blades. Irish field is shorter
  # and less fluorescent; Highland retains its more muted dry grass.
  material.set_shader_parameter("root_color",Color(.28,.33,.15) if stage==0 else Color(.34,.40,.20))
  material.set_shader_parameter("tip_color",Color(.44,.53,.24) if stage==0 else Color(.47,.53,.26))
  material.set_shader_parameter("dry_color",Color(.50,.48,.28) if stage==0 else Color(.57,.53,.32))
  material.set_shader_parameter("blade_height",(.165 if stage==0 else .19) if low else (.175 if stage==0 else .23))
  material.set_shader_parameter("blade_width",.014 if not low else .015)
func _bind_contact_ground()->void:
 contact_ground.set_shader_parameter("page_index",trails.page_index_texture)
 contact_ground.set_shader_parameter("page_index_min",Vector2(trails.page_index_min))
 contact_ground.set_shader_parameter("tread_atlas",trails.texture)
 contact_ground.set_shader_parameter("atlas_columns",trails.columns)
 contact_ground.set_shader_parameter("tread_pages",trails.uploaded_metadata)
 contact_ground.set_shader_parameter("trail_span",OpenGrassTreadAtlas.SPAN)
 contact_ground.set_shader_parameter("trail_recovery",OpenGrassTreadAtlas.RECOVERY)
 contact_ground.set_shader_parameter("trail_now",trails.now)
 contact_ground.set_shader_parameter("meadow_turf_calibration",true)
 contact_ground.set_shader_parameter("open_grass_ground_contact",true)

func is_blade_role(role:int)->bool:return role>=role_base and role<role_base+3
func append_models(models:Array[Dictionary])->void:
 assert(models.size()==role_base)
 for layer in 3:
  var rings:PackedFloat32Array=PackedFloat32Array([0.,.55]) if low and layer>=1 else PROFILES[layer]
  var mesh:=_blade_mesh(rings);mesh.surface_set_material(0,material)
  models.append({"kind":"single_blade","near":mesh,"far":mesh,"near_tris":mesh.get_faces().size()/3,"far_tris":mesh.get_faces().size()/3,"height":.4})
static func _blade_mesh(rings:PackedFloat32Array)->ArrayMesh:
 # Exact upstream OpenGrass single blade geometry/profile; actual positions
 # are reconstructed per blade by the world-space source-derived shader.
 var verts:=PackedVector3Array();var uvs:=PackedVector2Array();var normals:=PackedVector3Array();var index:=PackedInt32Array()
 var segments:=rings.size()
 for t in rings:
  for side in 2:uvs.append(Vector2(side,t))
 uvs.append(Vector2(.5,1.))
 for uv in uvs:verts.append(Vector3(uv.x-.5,uv.y,0));normals.append(Vector3.BACK)
 for s in segments-1:
  var a:=s*2;index.append_array([a,a+2,a+1,a+1,a+2,a+3])
 var last:=(segments-1)*2;index.append_array([last,last+2,last+1])
 var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
 arrays[Mesh.ARRAY_VERTEX]=verts;arrays[Mesh.ARRAY_TEX_UV]=uvs;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_INDEX]=index
 var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);return mesh
func _site(p:Vector2)->Color:
 if source_site.is_valid():return source_site.call(p)
 var h:=world.surface_fx_height(p.x,p.y);var n:=profile.normal_at(p.x,p.y)
 var cover:Color
 if is_instance_valid(geo.landcover):cover=geo.landcover.weights(p,h,n)
 else:cover=geo._habitat(p,h,n).cover
 var wet:=clampf(cover.r+cover.g*.72 if stage==0 else cover.r+cover.b*.35,0.,1.)
 var density:=clampf(.20+.82*wet-1.10*cover.a,0.,.98)*smoothstep(.72,.91,n.y)
 if stage==1:density*=.68
 return Color(density,wet,cover.a,n.y)
func contact_habitat(p:Vector2)->bool:
 if not Rect2(profile.minimum,profile.dimensions()).has_point(p) or not eco._is_clear(p) or world.in_lake(p.x,p.y):return false
 if profile is IrishMappedTerrain and not profile.class_at(p) in [1,2,3,4,6,7,8,9,10,11,17,18,19,23]:return false
 return _site(p).r>.045
func records(key:Vector2i,layer:int,size:float)->Array[Dictionary]:
 var result:Array[Dictionary]=[]
 var corner:=Vector2(key)*size
 var step_m:float=([1.60,.34,.075] if low else [1.30,.29,.061])[layer]
 var grid:=maxi(1,roundi(size/step_m));step_m=size/float(grid)
 # Shared exact habitat sample every two metres. Each accepted root uses
 # the actual collision triangulation height and exact map exclusion.
 var habitat_grid:=maxi(1,ceili(size/2.0));var samples:=PackedColorArray()
 for z in range(habitat_grid+1):
  for x in range(habitat_grid+1):samples.append(_site(corner+Vector2(x,z)*size/float(habitat_grid)))
 var rng:=RandomNumberGenerator.new();rng.seed=73529+stage*19231+layer*2191+key.x*73856093+key.y*19349663
 for z in grid:
  for x in grid:
   var p:=corner+Vector2(x+rng.randf(),z+rng.randf())*step_m
   var chance:=rng.randf();var hue:=rng.randf();var rank:=rng.randf()
   total_candidate_queries+=1
   var uv:=(p-corner)/size*habitat_grid;var ix:=clampi(floori(uv.x),0,habitat_grid-1);var iz:=clampi(floori(uv.y),0,habitat_grid-1)
   var f:=uv-Vector2(ix,iz);var at:=iz*(habitat_grid+1)+ix
   var cover:=samples[at].lerp(samples[at+1],f.x).lerp(samples[at+habitat_grid+1].lerp(samples[at+habitat_grid+2],f.x),f.y)
   var detail:float=eco.fine_noise.get_noise_2dv(p)*.5+.5
   # Surveyed source provider supplies the exact source probability;
   # do not superimpose the authored regional fine-noise field on it.
   var density:=cover.r*source_population_scale if source_site.is_valid() else cover.r*lerpf(.72,1.18,detail)
   if chance>density:continue
   if not Rect2(profile.minimum,profile.dimensions()).has_point(p) or not eco._is_clear(p) or world.in_lake(p.x,p.y):continue
   if profile is IrishMappedTerrain and not profile.class_at(p) in [1,2,3,4,6,7,8,9,10,11,17,18,19,23]:continue
   if source_site.is_valid():
    # Conservative exact source mask at the accepted root: do not let the
    # 2m cached interpolation cross an actual observed exclusion/rock edge.
    var exact:=_site(p)
    if exact.r<=.045 or chance>exact.r*source_population_scale:continue
    cover=exact
   var h:=world.surface_fx_height(p.x,p.y);exact_root_queries+=1
   if not is_finite(h):continue
   # Direct actual ground support seat, no GPU root translation/clumping.
   result.append({"role":role_base+layer,"p":p,"pose":Transform3D(Basis.IDENTITY,Vector3(p.x,h-.008,p.y)),"color":Color(hue,cover.g,rank,1.),"rank":rank})
 return result
func set_camera(pos:Vector3)->void:material.set_shader_parameter("stream_camera",pos)
func observe(tire:TireDeformableBody,spec:Dictionary,active:bool)->void:trails.observe(world,tire,spec,active,contact_habitat)
func step(delta:float,eye:Vector3)->void:
 clock+=delta;trails.step(delta,eye,low)
 material.set_shader_parameter("grass_clock",clock);material.set_shader_parameter("trail_now",trails.now);material.set_shader_parameter("tread_pages",trails.uploaded_metadata)
 if is_instance_valid(contact_ground):
  contact_ground.set_shader_parameter("trail_now",trails.now)
  contact_ground.set_shader_parameter("tread_pages",trails.uploaded_metadata)
func snapshot()->Dictionary:
 return {"enabled":true,"ground_contact_requested":ground_contact_requested,"ground_contact_active":is_instance_valid(contact_ground) and bool(contact_ground.get_shader_parameter("open_grass_ground_contact")),"ground_contact_shader":contact_ground.shader.resource_path if is_instance_valid(contact_ground) else "","ground_contact_policy":"supported live original terrain only" if ground_bridge_allowed else "held: surveyed blades-only; original ground shader unchanged","upstream":UPSTREAM,"root_queries":exact_root_queries,"candidate_queries":total_candidate_queries,"trail":trails.snapshot(),"source_population_scale":source_population_scale,"independent_blade_roles":[role_base,role_base+1,role_base+2]}
