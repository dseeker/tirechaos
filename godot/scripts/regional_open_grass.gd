class_name RegionalOpenGrass
extends RefCounted
## OpenGrass v0.3.1 derivative (MIT ©2026 javimosch), exact archived source
## and notice under addons/open_grass_tirechaos. Geometry rings from upstream
## _blade_mesh, actual world-space single blades instead of source tufts.
const UPSTREAM:="b68e4cc9bc8465e8f5e96a14c892b2fa7aeeb094"
const ROLE_BASE:=10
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
# Reversible, actual photographed leaf appearance only. No effect on roots,
# ecology sampling, atlas observation, terrain physics, geometry budgets.
var leaf_albedo_requested:=false
var leaf_albedo:Texture2D
var natural_form_requested:=false
var natural_form_active:=false
const LEAF_ALBEDO_PATH:="res://assets/irish_surface/open_grass_leaf_albedo.png"
const LEAF_SHADER_PATH:="res://shaders/regional_open_grass_leaf_form.gdshader"
const PASTURE_SHADER_PATH:="res://shaders/regional_open_grass_pasture.gdshader"
const PASTURE_ALPHA_PATH:="res://assets/irish_surface/open_grass_pasture_leaf_alpha.png"
const PASTURE_GROUND_PATH:="res://assets/terrain/short_grass_albedo.jpg"
var pasture_requested:=false
var pasture_active:=false
var pasture_material:ShaderMaterial
const TILLER_SHADER_PATH:="res://shaders/regional_open_grass_sward_tillers.gdshader"
const TILLER_ROLE_HIGH:=13
var tillers_requested:=false
var tillers_active:=false
var tiller_material:ShaderMaterial
var mapped_population_requested:=false
var mapped_population_active:=false
# Original observed class likelihood and true contact eligibility do not
# change. This is a separate optional visual population budget for the
# saturated mapped Irish near-ring, under original global renderer caps.
const MAPPED_POPULATION_SCALE:=.50
var total_candidate_queries:=0
var exact_root_queries:=0
var corner_cache_requested:=false
var corner_cache_active:=false
var corner_cache_cells:=0
var corner_cache_unique:=0
var corner_cache_roots:=0
func configure(owner:Node)->void:
 eco=owner;world=eco.world;geo=eco.geo;profile=eco.profile;low=eco.low;stage=eco.stage
 trails=OpenGrassTreadAtlas.new(low);trails.configure_index(Rect2(profile.minimum,profile.dimensions()))
 # Bind the original shader by default; optional resource is not even
 # loaded unless a valid licensed texture and the independent opt-in exist.
 var args:=OS.get_cmdline_user_args()
 var leaf_shader:Shader
 leaf_albedo_requested="--open-grass-leaf-albedo" in args and not "--no-open-grass-leaf-albedo" in args
 if leaf_albedo_requested and ResourceLoader.exists(LEAF_ALBEDO_PATH):
  leaf_albedo=load(LEAF_ALBEDO_PATH) as Texture2D
  if leaf_albedo!=null and leaf_albedo.get_size()==Vector2(32,256) and ResourceLoader.exists(LEAF_SHADER_PATH):
   leaf_shader=load(LEAF_SHADER_PATH) as Shader
  if leaf_shader==null:leaf_albedo=null
 natural_form_requested="--open-grass-natural-form" in args and not "--no-open-grass-natural-form" in args
 natural_form_active=natural_form_requested and is_instance_valid(leaf_albedo) and is_instance_valid(leaf_shader)
 material=ShaderMaterial.new();material.shader=preload("res://shaders/regional_open_grass.gdshader")
 if leaf_shader!=null:material.shader=leaf_shader
 material.set_shader_parameter("root_color",Color(.28,.33,.15) if stage==0 else Color(.31,.36,.19))
 material.set_shader_parameter("tip_color",Color(.44,.53,.24) if stage==0 else Color(.52,.58,.27))
 material.set_shader_parameter("dry_color",Color(.50,.48,.28))
 material.set_shader_parameter("dryness",.19 if stage==0 else .30)
 material.set_shader_parameter("blade_height",(.165 if stage==0 else .20) if low else (.175 if stage==0 else .25))
 material.set_shader_parameter("blade_width",.014 if not low else .015)
 material.set_shader_parameter("wind_strength",.34 if stage==0 else .47)
 material.set_shader_parameter("core_fade",eco._stable_ranges(0))
 material.set_shader_parameter("detail_fade",eco._stable_ranges(1))
 material.set_shader_parameter("close_fade",eco._stable_ranges(2))
 material.set_shader_parameter("page_index",trails.page_index_texture);material.set_shader_parameter("page_index_min",Vector2(trails.page_index_min));material.set_shader_parameter("tread_atlas",trails.texture);material.set_shader_parameter("atlas_columns",trails.columns)
 material.set_shader_parameter("tread_pages",trails.uploaded_metadata);material.set_shader_parameter("trail_span",OpenGrassTreadAtlas.SPAN);material.set_shader_parameter("trail_recovery",OpenGrassTreadAtlas.RECOVERY)
 # A separate, negative-wins dependent opt-in. Unsupported live terrain
 # materials cannot report a working bridge or receive stray parameters.
 mapped_population_requested="--open-grass-mapped-population" in args and not "--no-open-grass-mapped-population" in args
 mapped_population_active=mapped_population_requested and profile is IrishMappedTerrain and profile.loaded and not "--no-open-grass-tread" in args and not "--legacy-ground-stream" in args
 corner_cache_requested="--open-grass-exact-corner-cache" in args and not "--no-open-grass-exact-corner-cache" in args
 # Only the existing immutable authored/mapped profiles using the exact
 # inherited integer fine-grid diagonal; unknown overrides fail closed.
 var source_path:String=profile.get_script().resource_path
 corner_cache_active=corner_cache_requested and not "--no-open-grass-tread" in args and not "--legacy-ground-stream" in args and profile.fine_spacing_m>0 and source_path in ["res://scripts/regional_terrain_scale.gd","res://scripts/irish_regional_terrain.gd","res://scripts/irish_mapped_terrain.gd"]
 # Optional uniforms exist only on the separately loaded shader.
 if leaf_shader!=null:
  material.set_shader_parameter("leaf_albedo_texture",leaf_albedo)
  material.set_shader_parameter("leaf_source_mean",Color(.4761915,.5063328,.3426212))
  material.set_shader_parameter("leaf_albedo_enabled",true)
  if natural_form_active:material.set_shader_parameter("natural_form_enabled",true)
 # Distinct native stage0 high-quality close-only reversible appearance.
 # Original photo-form material and every original far/detail root stay exact.
 pasture_requested="--open-grass-pasture-sward" in args and not "--no-open-grass-pasture-sward" in args
 if pasture_requested and natural_form_active and stage==0 and not low and profile is IrishMappedTerrain and profile.loaded and ResourceLoader.exists(PASTURE_ALPHA_PATH) and ResourceLoader.exists(PASTURE_GROUND_PATH) and ResourceLoader.exists(PASTURE_SHADER_PATH):
  var silhouette:=load(PASTURE_ALPHA_PATH) as Texture2D;var ground_color:=load(PASTURE_GROUND_PATH) as Texture2D;var pasture_shader:=load(PASTURE_SHADER_PATH) as Shader
  if is_instance_valid(silhouette) and silhouette.get_size()==Vector2(64,256) and is_instance_valid(ground_color) and is_instance_valid(pasture_shader):
   pasture_material=ShaderMaterial.new();pasture_material.shader=pasture_shader
   for name in ["root_color","tip_color","dry_color","dryness","blade_height","blade_width","wind_strength","core_fade","detail_fade","close_fade","page_index","page_index_min","tread_atlas","atlas_columns","tread_pages","trail_span","trail_recovery","leaf_albedo_texture","leaf_source_mean","leaf_albedo_enabled","natural_form_enabled"]:
    pasture_material.set_shader_parameter(name,material.get_shader_parameter(name))
   pasture_material.set_shader_parameter("pasture_alpha_source",silhouette)
   pasture_material.set_shader_parameter("pasture_ground_source",ground_color)
   pasture_active=true
 # Source rooted paired leaflets, same per-cell triangle budget, separately reversible.
 tillers_requested="--open-grass-sward-tillers" in args and not "--no-open-grass-sward-tillers" in args
 if tillers_requested and pasture_active and ResourceLoader.exists(TILLER_SHADER_PATH):
  var source_shader:=load(TILLER_SHADER_PATH) as Shader
  if is_instance_valid(source_shader):
   tiller_material=ShaderMaterial.new();tiller_material.shader=source_shader
   for name in ["root_color","tip_color","dry_color","dryness","blade_height","blade_width","wind_strength","core_fade","detail_fade","close_fade","page_index","page_index_min","tread_atlas","atlas_columns","tread_pages","trail_span","trail_recovery","leaf_albedo_texture","leaf_source_mean","leaf_albedo_enabled","natural_form_enabled","pasture_alpha_source","pasture_ground_source"]:
    tiller_material.set_shader_parameter(name,pasture_material.get_shader_parameter(name))
   tiller_material.set_shader_parameter("root_color",Color(.17,.24,.085))
   tiller_material.set_shader_parameter("tip_color",Color(.37,.52,.19))
   tiller_material.set_shader_parameter("photographic_floor",false)
   var photo_floor:bool="--irish-pasture-photographic-floor" in args and not "--no-irish-pasture-photographic-floor" in args and not "--mapped-art-legacy" in args and not "--mapped-apron-legacy" in args and not "--mapped-apron-baked-fallback" in args and ResourceLoader.exists("res://shaders/irish_mapped_landcover_sward_floor.gdshader") and ResourceLoader.exists("res://assets/terrain/leafy_grass_albedo.jpg")
   if photo_floor:
    tiller_material.set_shader_parameter("pasture_ground_source",load("res://assets/terrain/leafy_grass_albedo.jpg"))
    tiller_material.set_shader_parameter("photographic_floor",true)
   tillers_active=true

func append_models(models:Array[Dictionary])->void:
 for layer in 3:
  var rings:PackedFloat32Array=PackedFloat32Array([0.,.55]) if low and layer>=1 else PROFILES[layer]
  if natural_form_active and not low and layer==2:rings=PackedFloat32Array([0.,.19,.63])
  if pasture_active and layer==2:rings=PackedFloat32Array([0.,.16,.39,.69])
  var mesh:=_tiller_mesh(false) if tillers_active and layer==2 else _blade_mesh(rings);mesh.surface_set_material(0,tiller_material if tillers_active and layer==2 else (pasture_material if pasture_active and layer==2 else material))
  models.append({"kind":"single_blade","near":mesh,"far":mesh,"near_tris":mesh.get_faces().size()/3,"far_tris":mesh.get_faces().size()/3,"height":.4})
 if tillers_active:
  # Rendering-only high variant, never a root record role.
  var high:=_tiller_mesh(true);high.surface_set_material(0,tiller_material)
  models.append({"kind":"single_blade","near":high,"far":high,"near_tris":high.get_faces().size()/3,"far_tris":high.get_faces().size()/3,"height":.4})
static func _tiller_mesh(high:bool)->ArrayMesh:
 var verts:=PackedVector3Array();var uvs:=PackedVector2Array();var leaf_ids:=PackedVector2Array();var normals:=PackedVector3Array();var index:=PackedInt32Array()
 for leaf in 2:
  var rings:=PackedFloat32Array([0.,.26,.68]) if high and leaf==0 else PackedFloat32Array([0.,.42 if leaf==0 else .53])
  var one:=_blade_mesh(rings).surface_get_arrays(0);var offset:=verts.size()
  verts.append_array(one[Mesh.ARRAY_VERTEX]);uvs.append_array(one[Mesh.ARRAY_TEX_UV]);normals.append_array(one[Mesh.ARRAY_NORMAL])
  for i in one[Mesh.ARRAY_VERTEX].size():leaf_ids.append(Vector2(float(leaf),0.))
  for i in one[Mesh.ARRAY_INDEX]:index.append(int(i)+offset)
 var a:=[];a.resize(Mesh.ARRAY_MAX);a[Mesh.ARRAY_VERTEX]=verts;a[Mesh.ARRAY_TEX_UV]=uvs;a[Mesh.ARRAY_TEX_UV2]=leaf_ids;a[Mesh.ARRAY_NORMAL]=normals;a[Mesh.ARRAY_INDEX]=index
 var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a);return mesh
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
 if world.surface_kind(p.x,p.y)!="GRASS":return false
 if profile is IrishMappedTerrain and not profile.class_at(p) in [1,2,3,4]:return false
 return _site(p).r>.045
func records(key:Vector2i,layer:int,size:float)->Array[Dictionary]:
 var result:Array[Dictionary]=[]
 var corner:=Vector2(key)*size
 var cell_corner_cache:Dictionary={} # owned by this one exact visual cell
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
   var density:=cover.r*lerpf(.72,1.18,detail)
   if mapped_population_active:density*=MAPPED_POPULATION_SCALE
   if chance>density:continue
   if not Rect2(profile.minimum,profile.dimensions()).has_point(p) or not eco._is_clear(p) or world.in_lake(p.x,p.y):continue
   if profile is IrishMappedTerrain and not profile.class_at(p) in [1,2,3,4,6,7,8,9,10,11,17,18,19,23]:continue
   var h:=profile.visual_collision_height_cached(p.x,p.y,cell_corner_cache) if corner_cache_active else world.surface_fx_height(p.x,p.y)
   exact_root_queries+=1
   if corner_cache_active:corner_cache_roots+=1
   if not is_finite(h):continue
   # Direct actual ground support seat, no GPU root translation/clumping.
   result.append({"role":ROLE_BASE+layer,"p":p,"pose":Transform3D(Basis.IDENTITY,Vector3(p.x,h-.008,p.y)),"color":Color(hue,cover.g,rank,1.),"rank":rank})
 if corner_cache_active:
  corner_cache_cells+=1;corner_cache_unique+=cell_corner_cache.size()
 return result
func set_camera(pos:Vector3)->void:
 material.set_shader_parameter("stream_camera",pos)
 if pasture_active:pasture_material.set_shader_parameter("stream_camera",pos)
 if tillers_active:tiller_material.set_shader_parameter("stream_camera",pos)
func observe(tire:TireDeformableBody,spec:Dictionary,active:bool)->void:trails.observe(world,tire,spec,active,contact_habitat)
func step(delta:float,eye:Vector3)->void:
 clock+=delta;trails.step(delta,eye,low)
 material.set_shader_parameter("grass_clock",clock);material.set_shader_parameter("trail_now",trails.now);material.set_shader_parameter("tread_pages",trails.uploaded_metadata)
 if pasture_active:
  pasture_material.set_shader_parameter("grass_clock",clock);pasture_material.set_shader_parameter("trail_now",trails.now);pasture_material.set_shader_parameter("tread_pages",trails.uploaded_metadata)
 if tillers_active:
  tiller_material.set_shader_parameter("grass_clock",clock);tiller_material.set_shader_parameter("trail_now",trails.now);tiller_material.set_shader_parameter("tread_pages",trails.uploaded_metadata)

func snapshot()->Dictionary:
 return {"enabled":true,"ground_contact_active":false,"mapped_population_requested":mapped_population_requested,"mapped_population_active":mapped_population_active,"mapped_population_scale":MAPPED_POPULATION_SCALE if mapped_population_active else 1.,"corner_cache_requested":corner_cache_requested,"corner_cache_active":corner_cache_active,"corner_cache_cells":corner_cache_cells,"corner_cache_unique":corner_cache_unique,"corner_cache_roots":corner_cache_roots,"upstream":UPSTREAM,"root_queries":exact_root_queries,"candidate_queries":total_candidate_queries,"trail":trails.snapshot(),"independent_blade_roles":[10,11,12]}
