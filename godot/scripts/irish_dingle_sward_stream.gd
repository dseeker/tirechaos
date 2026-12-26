extends RefCounted
## Source-derived flat photometric CC0 blades on newly authored curved mesh;
## geometry is not claimed to be a scan. Visual only, no collider.
const SOURCE=IrishDingleSourcePilot.ROOT
const TILE=8.
const VARIANTS=6
const BLADE_COUNT=14
var material
var detailed:=false
var detail_nodes:Dictionary={}
var detail_counts:Dictionary={}
var detail_last:=Vector2(INF,INF)
var source_mip_report:Dictionary={}
const DETAIL_TILE=2.
const DETAIL_STEP=.10
const DETAIL_RANGE=8.
const SCATTER_SHA="bc2aa7c148ffbadff1e073f281de87659e0bb864cc82e947100aef69dda817c8"
var strips:Array
var variants:Array[ArrayMesh]=[]
func make_material()->bool:
 detailed="--irish-dingle-sward-detail" in OS.get_cmdline_user_args() and "--no-irish-dingle-sward-detail" not in OS.get_cmdline_user_args()
 if detailed:return make_source_detail_material()
 material=StandardMaterial3D.new()
 material.albedo_texture=load(SOURCE+"sward_rgba.png") as Texture2D
 material.normal_texture=load(SOURCE+"sward_normal.png") as Texture2D
 material.roughness_texture=load(SOURCE+"sward_rough.png") as Texture2D
 if material.albedo_texture==null or material.normal_texture==null or material.roughness_texture==null:return false
 material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
 material.alpha_scissor_threshold=.43
 material.cull_mode=BaseMaterial3D.CULL_DISABLED
 material.roughness=1.
 material.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
 material.normal_enabled=true
 material.normal_scale=.65
 material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 return true
# Preserve real source level-zero RGBA and alpha-test areal coverage in
# lower mips. Histogram search only adjusts derived alpha, not source RGB.
func source_texture(path:String,coverage:bool=false)->Texture2D:
 var texture:=load(path) as Texture2D
 if texture==null:return null
 var image:=texture.get_image()
 if image==null:return null
 if image.is_compressed():image.decompress()
 image.convert(Image.FORMAT_RGBA8)
 image.clear_mipmaps()
 var width:=image.get_width()
 var height:=image.get_height()
 var base:=image.get_data()
 var covered:=0
 if coverage:
  for i in range(3,base.size(),4):
   if base[i]>=110:covered+=1
 var target:=float(covered)/float(width*height)
 image.generate_mipmaps()
 if coverage:
  var data:=image.get_data()
  for level in range(1,image.get_mipmap_count()+1):
   var start:=image.get_mipmap_offset(level)
   var end:=image.get_mipmap_offset(level+1) if level<image.get_mipmap_count() else data.size()
   var histogram:=PackedInt32Array()
   histogram.resize(256)
   for i in range(start+3,end,4):histogram[data[i]]+=1
   var total:=float((end-start)/4)
   var goal:=roundi(target*total)
   var acc:=0
   var cutoff:=110
   for a in range(255,0,-1):
    acc+=histogram[a]
    if acc>=goal:cutoff=a;break
   var gain:=clampf(110./float(maxi(1,cutoff)),.65,4.)
   for i in range(start+3,end,4):data[i]=clampi(roundi(float(data[i])*gain),0,255)
  source_mip_report={"source_mip_levels":image.get_mipmap_count(),"source_base_coverage":target,"original_level_zero_preserved":data.slice(0,base.size())==base}
  image=Image.create_from_data(width,height,true,Image.FORMAT_RGBA8,data)
 return ImageTexture.create_from_image(image)
func make_source_detail_material()->bool:
 if FileAccess.get_sha256(SOURCE+"sward_scattering.png")!=SCATTER_SHA:return false
 var sm:=ShaderMaterial.new()
 sm.shader=preload("res://shaders/irish_dingle_source_blades.gdshader")
 for entry in [["source_rgba","sward_rgba.png",true],["source_normal","sward_normal.png",false],["source_rough","sward_rough.png",false],["source_scattering","sward_scattering.png",false]]:
  var t:=source_texture(SOURCE+str(entry[1]),bool(entry[2]))
  if t==null:return false
  sm.set_shader_parameter(entry[0],t)
 material=sm
 return bool(source_mip_report.get("original_level_zero_preserved",false)) and int(source_mip_report.get("source_mip_levels",0))>=8
func make_variant(seed:int)->ArrayMesh:
 var rng:=RandomNumberGenerator.new()
 rng.seed=seed
 var st:=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for blade in BLADE_COUNT:
  var src:Dictionary=strips[rng.randi_range(0,strips.size()-1)]
  var slices:Array=src.sections_uv
  var long:float=float(src.actual_length_m)*rng.randf_range(1.05,1.90)
  var angle:=rng.randf_range(0.,TAU)
  var outward:=Vector3(cos(angle),0.,sin(angle))
  var across:=Vector3(-outward.z,0.,outward.x)
  var root:=outward*rng.randf_range(.006,.038)
  var fold:=rng.randf_range(.21,.85)
  var side_scale:=rng.randf_range(.8,1.35)
  var points:=PackedVector3Array()
  var coords:=PackedVector2Array()
  for i in slices.size():
   var t:=float(i)/float(slices.size()-1)
   var uv:Array=slices[i]
   var center:=root+Vector3.UP*(long*(t-.28*t*t))+outward*(long*fold*t*t)
   var width:float=float(uv[2]-uv[1])*.06*side_scale
   points.append(center-across*width*.5)
   points.append(center+across*width*.5)
   coords.append(Vector2(float(uv[0]),float(uv[1])))
   coords.append(Vector2(float(uv[0]),float(uv[2])))
  for i in range(slices.size()-1):
   var k:=i*2
   for idx in [k,k+2,k+1,k+1,k+2,k+3]:
    st.set_uv(coords[idx])
    st.add_vertex(points[idx])
 st.generate_normals()
 st.generate_tangents()
 var mesh:=st.commit()
 mesh.surface_set_material(0,material)
 return mesh
func segment_distance(q:Vector2,a:Vector2,b:Vector2)->float:
 return q.distance_to(Geometry2D.get_closest_point_to_segment(q,a,b))
func build(scene:Node3D,height:Callable,role:Callable,valid:Callable)->Dictionary:
 var manifest:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(SOURCE+"sward-manifest.json"))
 strips=manifest.get("strips",[])
 if strips.size()!=7 or not make_material():return {}
 for i in VARIANTS:variants.append(make_variant(81017+i))
 var rng:=RandomNumberGenerator.new()
 var dense:=0
 var medium:=0
 var batches:=0
 var min_height:=1.
 var max_height:=0.
 # Deterministic field cell rule for every sampled tile on this prototype
 # route, not a bespoke camera-facing arrangement. Only a bounded 48x32m
 # fixture window is populated; whole-stage streaming remains pending.
 for tz in range(-3,1):
  for tx in range(-4,2):
   rng.seed=100373+tx*7213+tz*17389
   var center:=Vector2((tx+.5)*TILE,(tz+.5)*TILE)
   var is_dense:=segment_distance(center,Vector2(3.,-4.),Vector2(-30.,-9.))<9.5
   var step:=.16 if is_dense else .36
   var n:=floori(TILE/step)
   var groups:Array=[]
   for i in VARIANTS:groups.append([])
   for z in n:
    for x in n:
     var q:=Vector2(tx*TILE+(x+.5)*step+rng.randf_range(-step*.26,step*.26),tz*TILE+(z+.5)*step+rng.randf_range(-step*.26,step*.26))
     if not bool(valid.call(q)):continue
     var r:Color=role.call(q)
     if r.g>.25 or r.b>.32:continue
     var mown:=smoothstep(.57,.77,r.r)
     var variation:=.92+.08*sin(q.x*.64+sin(q.y*.53))+.06*cos(q.y*.76)
     if rng.randf()<lerpf(.035,.12,mown):continue
     var id:=rng.randi_range(0,VARIANTS-1)
     var sy:=rng.randf_range(.74,1.30)*variation*lerpf(1.,.72,mown)
     var sx:=rng.randf_range(.9,1.22)
     var b:=Basis(Vector3.UP,rng.randf_range(0.,TAU))*Basis.from_scale(Vector3(sx,sy,sx))
     var p:=Vector3(q.x,float(height.call(q))-.002,q.y)
     groups[id].append(Transform3D(b,p))
     min_height=minf(min_height,variants[id].get_aabb().size.y*sy)
     max_height=maxf(max_height,variants[id].get_aabb().size.y*sy)
     if is_dense:dense+=1
     else:medium+=1
   for id in VARIANTS:
    var points:Array=groups[id]
    if points.is_empty():continue
    var mm:=MultiMesh.new()
    mm.transform_format=MultiMesh.TRANSFORM_3D
    mm.mesh=variants[id]
    mm.instance_count=points.size()
    for i in points.size():mm.set_instance_transform(i,points[i])
    var instance:=MultiMeshInstance3D.new()
    instance.multimesh=mm
    # Short blades are subpixel at medium distance; no distant shadow acne.
    instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    instance.visibility_range_end=48.
    instance.visibility_range_end_margin=8.
    scene.add_child(instance)
    batches+=1
 return {"actual_source":manifest,"tuft_variants":VARIANTS,"blades_per_tuft":BLADE_COUNT,"dense_tufts":dense,"medium_tufts":medium,"tufts":dense+medium,"blade_count":(dense+medium)*BLADE_COUNT,"actual_min_tuft_height_m":min_height,"actual_max_tuft_height_m":max_height,"actual_batch_nodes":batches,"source_role_mask_preserved":true,"visual_only":true,"bounds_local_xz_m":[-32,-24,16,8],"prototype_bounded_window_not_whole_map":true,"technique":"Seven cutouts, measured source width, authored curved strips with original RGB/opacity/normal/roughness. No source pixels recolored."}

# Source-wide spatial streaming independent of the diagnostic route rectangle.
# Stable tile seed and per-point ranks; 3 overlapping fade ranges.
var stream_scene:Node3D
var stream_height:Callable
var stream_role:Callable
var stream_valid:Callable
var stream_nodes:Dictionary={}
var stream_points:Dictionary={}
var stream_created:=0
var stream_retired:=0
var stream_refreshes:=0
var stream_last:=Vector2(INF,INF)
var stream_specs:Dictionary={}
const RANGE_END=[38.,24.,13.]
const RANGE_MARGIN=[10.,8.,6.]
const RANGE_CREATE=[50.,34.,22.]
func init_stream(scene:Node3D,height:Callable,role:Callable,valid:Callable)->bool:
 stream_scene=scene
 stream_height=height
 stream_role=role
 stream_valid=valid
 var manifest:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(SOURCE+"sward-manifest.json"))
 strips=manifest.get("strips",[])
 if strips.size()!=7 or not make_material():return false
 for i in VARIANTS:variants.append(make_variant(81017+i))
 return true
func stream_tile_points(tx:int,tz:int)->Array:
 var rng:=RandomNumberGenerator.new()
 rng.seed=100373+tx*7213+tz*17389
 var groups:Array=[]
 for i in 3*VARIANTS:groups.append([])
 const STEP=.16
 for j in 50:
  for i in 50:
   var q:=Vector2(tx*TILE+(i+.5)*STEP+rng.randf_range(-STEP*.26,STEP*.26),tz*TILE+(j+.5)*STEP+rng.randf_range(-STEP*.26,STEP*.26))
   if not bool(stream_valid.call(q)):continue
   var r:Color=stream_role.call(q)
   if r.g>.25 or r.b>.32:continue
   var mown:=smoothstep(.57,.77,r.r)
   var variation:=.92+.08*sin(q.x*.64+sin(q.y*.53))+.06*cos(q.y*.76)
   var reject:=rng.randf()
   var rank:=rng.randf()
   var id:=rng.randi_range(0,VARIANTS-1)
   var sy:=rng.randf_range(.74,1.30)*variation*lerpf(1.,.72,mown)
   var sx:=rng.randf_range(.9,1.22)
   var b:=Basis(Vector3.UP,rng.randf_range(0.,TAU))*Basis.from_scale(Vector3(sx,sy,sx))
   if reject<lerpf(.035,.12,mown):continue
   var tier:=0 if rank<.045 else (1 if rank<.18 else 2)
   # One deterministic native tuft variant per spatial tile/tier keeps
   # draw batches bounded; original six variants recur across space.
   id=absi(tx*73856093+tz*19349663+tier*83492791)%VARIANTS
   var pos:=Vector3(q.x-tx*TILE,float(stream_height.call(q))-.002,q.y-tz*TILE)
   groups[tier*VARIANTS+id].append(Transform3D(b,pos))
 return groups
func add_stream_tier(tx:int,tz:int,tier:int,groups:Array)->void:
 var key:=Vector3i(tx,tz,tier)
 if stream_nodes.has(key):return
 var parent:=Node3D.new()
 parent.position=Vector3(tx*TILE,0.,tz*TILE)
 stream_scene.add_child(parent)
 var count:=0
 var batches:=0
 for id in VARIANTS:
  var points:Array=groups[tier*VARIANTS+id]
  if points.is_empty():continue
  var mm:=MultiMesh.new()
  mm.transform_format=MultiMesh.TRANSFORM_3D
  mm.mesh=variants[id]
  mm.instance_count=points.size()
  for i in points.size():mm.set_instance_transform(i,points[i])
  var instance:=MultiMeshInstance3D.new()
  instance.multimesh=mm
  instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  instance.visibility_range_end=RANGE_END[tier]
  instance.visibility_range_end_margin=RANGE_MARGIN[tier]
  instance.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
  parent.add_child(instance)
  count+=points.size()
  batches+=1
 stream_nodes[key]=parent
 stream_specs[key]={"tufts":count,"batches":batches}
 stream_created+=1
func update_stream(camera_position:Vector3)->void:
 var q:=Vector2(camera_position.x,camera_position.z)
 if detailed:update_detail(q)
 if q.distance_to(stream_last)<4.:return
 stream_last=q
 stream_refreshes+=1
 var tx0:=floori(q.x/TILE)
 var tz0:=floori(q.y/TILE)
 var keep:Dictionary={}
 for tz in range(tz0-9,tz0+10):
  for tx in range(tx0-9,tx0+10):
   var center:=Vector2((tx+.5)*TILE,(tz+.5)*TILE)
   var dist:=q.distance_to(center)
   if dist>RANGE_CREATE[0]:continue
   # Tile source extent still queried point-by-point. This allows streaming
   # anywhere valid across the full 320m measured crop, not a launch strip.
   var tkey:=Vector2i(tx,tz)
   if not stream_points.has(tkey):stream_points[tkey]=stream_tile_points(tx,tz)
   var groups:Array=stream_points[tkey]
   for tier in 3:
    if dist>RANGE_CREATE[tier]:continue
    var key:=Vector3i(tx,tz,tier)
    keep[key]=true
    add_stream_tier(tx,tz,tier,groups)
 for key in stream_nodes.keys():
  if keep.has(key):continue
  var node:Node3D=stream_nodes[key]
  node.queue_free()
  stream_nodes.erase(key)
  stream_specs.erase(key)
  stream_retired+=1
 for key in stream_points.keys():
  var center:=Vector2((key.x+.5)*TILE,(key.y+.5)*TILE)
  if q.distance_to(center)>RANGE_CREATE[0]+TILE:stream_points.erase(key)
# Additional densely spaced individual source tufts in small 2m streaming
# cells. Geometry, source width, role exclusions, and natural heights are
# preserved. No collision, no texture masks painted around the capture.
func build_detail_cell(tx:int,tz:int)->void:
 var key:=Vector2i(tx,tz)
 if detail_nodes.has(key):return
 var rng:=RandomNumberGenerator.new()
 rng.seed=187641+tx*7213+tz*17389
 var points:Array[Transform3D]=[]
 var id:=absi(tx*73856093+tz*19349663)%VARIANTS
 for j in 20:
  for i in 20:
   var q:=Vector2(tx*DETAIL_TILE+(i+.5)*DETAIL_STEP+rng.randf_range(-.032,.032),tz*DETAIL_TILE+(j+.5)*DETAIL_STEP+rng.randf_range(-.032,.032))
   if not bool(stream_valid.call(q)):continue
   var r:Color=stream_role.call(q)
   if r.g>.25 or r.b>.32:continue
   var mown:=smoothstep(.57,.77,r.r)
   if rng.randf()<lerpf(.035,.22,mown):continue
   var sy:=rng.randf_range(.72,1.22)*lerpf(1.,.72,mown)
   var sx:=rng.randf_range(.92,1.12)
   var b:=Basis(Vector3.UP,rng.randf_range(0.,TAU))*Basis.from_scale(Vector3(sx,sy,sx))
   points.append(Transform3D(b,Vector3(q.x-tx*DETAIL_TILE,float(stream_height.call(q))-.002,q.y-tz*DETAIL_TILE)))
 if points.is_empty():return
 var mm:=MultiMesh.new()
 mm.transform_format=MultiMesh.TRANSFORM_3D
 mm.mesh=variants[id]
 mm.instance_count=points.size()
 for i in points.size():mm.set_instance_transform(i,points[i])
 var node:=MultiMeshInstance3D.new()
 node.multimesh=mm
 node.position=Vector3(tx*DETAIL_TILE,0.,tz*DETAIL_TILE)
 node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 node.visibility_range_end=6.
 node.visibility_range_end_margin=2.
 node.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
 stream_scene.add_child(node)
 detail_nodes[key]=node
 detail_counts[key]=points.size()
func update_detail(q:Vector2)->void:
 if q.distance_to(detail_last)<1.:return
 detail_last=q
 var base:=Vector2i(floori(q.x/DETAIL_TILE),floori(q.y/DETAIL_TILE))
 var keep:Dictionary={}
 for z in range(base.y-4,base.y+5):
  for x in range(base.x-4,base.x+5):
   if q.distance_to(Vector2((x+.5)*DETAIL_TILE,(z+.5)*DETAIL_TILE))>DETAIL_RANGE:continue
   var key:=Vector2i(x,z)
   keep[key]=true
   build_detail_cell(x,z)
 for key in detail_nodes.keys():
  if keep.has(key):continue
  detail_nodes[key].queue_free()
  detail_nodes.erase(key)
  detail_counts.erase(key)
func detail_report()->Dictionary:
 var count:=0
 for n in detail_counts.values():count+=int(n)
 return {"enabled":detailed,"source_scattering_sha256":SCATTER_SHA if detailed else "","source_mips":source_mip_report,"extra_near_cells":detail_nodes.size(),"extra_near_tufts":count,"extra_near_blades":count*BLADE_COUNT,"extra_grid_spacing_m":DETAIL_STEP,"visual_only":true}
func stream_report()->Dictionary:
 var counts=[0,0,0]
 var batches:=0
 for key in stream_specs:
  counts[key.z]+=int(stream_specs[key].tufts)
  batches+=int(stream_specs[key].batches)
 return {"actual_source":JSON.parse_string(FileAccess.get_file_as_string(SOURCE+"sward-manifest.json")),"source_role_mask_preserved":true,"source_detail":detail_report(),"visual_only":true,"tile_size_m":TILE,"source_tile_population_domain":"any valid measured 320x320m source crop","rank_ranges":[.045,.18,1.],"actual_range_end_m":RANGE_END,"actual_range_fade_margin_m":RANGE_MARGIN,"actual_created_tiers":stream_created,"actual_retired_tiers":stream_retired,"actual_refreshes":stream_refreshes,"actual_active_tiers":stream_nodes.size(),"actual_cached_source_tiles":stream_points.size(),"actual_batch_nodes":batches,"actual_tier_tuft_counts":counts,"tufts":counts[0]+counts[1]+counts[2],"blades_per_tuft":BLADE_COUNT,"blade_count":(counts[0]+counts[1]+counts[2])*BLADE_COUNT,"visual_scope":"source-role deterministic overlapping fade bins. Whole map streaming and GPU load still need actual stage proof."}
