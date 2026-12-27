extends Node3D
## Native optional actual Guber exterior from verified official DTM/photo/LAS.
## Original tutorial body/targets/launch/course bounds are never modified.
const FLAG="--industrial-guber-source"
const DIR="res://assets/industrial_guber_source/"
const MANIFEST_SHA="4a43b27fac09cb510e0caf652610bb79c095a7396d49c9c0bb7ec671a3f4fa4d"
const OUTER:=Vector4(-220.,-350.,550.,350.)
const NEAR:=Vector4(-100.,-180.,420.,180.)
const COURSE:=Vector4(-20.,-38.,320.,38.)
const TRANSITION:=36.
const NEAR_CAP:=192
var outer_raw:PackedFloat32Array
var near_raw:PackedFloat32Array
var outer:PackedFloat32Array
var near_grid:PackedFloat32Array
var stats:Dictionary={}
var source_canopy_records:Array[Transform3D]=[]
var yard:Node3D
var source_material:ShaderMaterial
var visual:=false
static func allowed()->bool:return not OS.has_feature("web") and FLAG in OS.get_cmdline_user_args() and (DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()=="forward_plus")
static func _distance(x:float,z:float)->float:
 return Vector2(maxf(maxf(COURSE.x-x,x-COURSE.z),0.),maxf(maxf(COURSE.y-z,z-COURSE.w),0.)).length()
static func _width(g:Vector4,k:float)->int:return roundi((g.z-g.x)/k)+1
static func _height(g:Vector4,k:float)->int:return roundi((g.w-g.y)/k)+1
static func _contains(g:Vector4,p:Vector2)->bool:return p.x>=g.x and p.x<=g.z and p.y>=g.y and p.y<=g.w
func configure(host:Node3D)->bool:
 yard=host;visual=DisplayServer.get_name()!="headless"
 var path:=DIR+"guber_source_manifest.json"
 if FileAccess.get_sha256(path)!=MANIFEST_SHA:return false
 var m:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
 if not m is Dictionary or m.representative_canopies!=5716 or m.representative_building_massings!=24:return false
 for row in m.files.values():
  var local:=DIR+str(row.file)
  if FileAccess.get_sha256(local)!=row.sha256 or FileAccess.get_file_as_bytes(local).size()!=int(row.bytes):return false
 for row in m.pbr.assets:
  if FileAccess.get_sha256(DIR+str(row.file))!=row.sha256:return false
 outer_raw=FileAccess.get_file_as_bytes(DIR+m.files.outer.file).to_float32_array();near_raw=FileAccess.get_file_as_bytes(DIR+m.files.near.file).to_float32_array()
 if outer_raw.size()!=_width(OUTER,2.)*_height(OUTER,2.) or near_raw.size()!=_width(NEAR,1.)*_height(NEAR,1.):return false
 outer=_prepare(outer_raw,OUTER,2.);near_grid=_prepare(near_raw,NEAR,1.)
 # 1m near source shares exact 2m outer perimeter: odd boundary vertices
 # interpolate between the same coarser measured endpoints (no cracks).
 var width:=_width(NEAR,1.);var height:=_height(NEAR,1.)
 var seam:=0.
 for z in height:
  for x in width:
   if x!=0 and x!=width-1 and z!=0 and z!=height-1:continue
   var p:=Vector2(NEAR.x+x,NEAR.y+z);var y:=_sample(outer,OUTER,2.,p)
   near_grid[z*width+x]=y;seam=maxf(seam,absf(near_grid[z*width+x]-y))
 var edge:=0.
 for x in range(-20,321):
  for z in [-38.,38.]:edge=maxf(edge,absf(_sample(near_grid,NEAR,1.,Vector2(x,z))-float(yard.surface_height(x,z))))
 for z in range(-38,39):
  for x in [-20.,320.]:edge=maxf(edge,absf(_sample(near_grid,NEAR,1.,Vector2(x,z))-float(yard.surface_height(x,z))))
 if seam>.0002 or edge>.0002:return false
 if visual and not _material(m):return false
 var a:=_mesh(outer,OUTER,2.,NEAR,"GuberSurveyOuter2m");var b:=_mesh(near_grid,NEAR,1.,COURSE,"GuberSurveyNear1m")
 stats={"verified_source":true,"source_manifest_sha256":MANIFEST_SHA,"source_area_km2":.539,"source_dtm_lattice_m":.5,"near_mesh_step_m":1.,"outer_mesh_step_m":2.,"outer_triangles":a.mesh.get_faces().size()/3,"near_triangles":b.mesh.get_faces().size()/3,"seam_max_error_m":seam,"physical_edge_max_error_m":edge,"source_canopy_representatives":m.representative_canopies,"source_building_massings":m.representative_building_massings,"source_las_points":int(m.source_las_stats[0].point_count)+int(m.source_las_stats[1].point_count),"source_macro_bytes":int(m.files.macro.bytes),"physical_course_unchanged":true,"transition_m":TRANSITION}
 var trees:Variant=JSON.parse_string(FileAccess.get_file_as_string(DIR+m.files.trees.file));var buildings:Variant=JSON.parse_string(FileAccess.get_file_as_string(DIR+m.files.buildings.file))
 if not trees is Array or trees.size()!=5716 or not buildings is Array or buildings.size()!=24:return false
 if not _trees(trees):return false
 if not _buildings(buildings):return false
 print("INDUSTRIAL GUBER SOURCE ",JSON.stringify(stats));return true
func _prepare(raw:PackedFloat32Array,g:Vector4,k:float)->PackedFloat32Array:
 var result:=raw.duplicate();var width:=_width(g,k)
 for j in _height(g,k):
  for i in width:
   var x:=g.x+i*k;var z:=g.y+j*k;var d:=_distance(x,z)
   if d>=TRANSITION:continue
   var edge:float=yard.surface_height(clampf(x,COURSE.x,COURSE.z),clampf(z,COURSE.y,COURSE.w))
   result[j*width+i]=lerpf(edge,raw[j*width+i],smoothstep(0.,TRANSITION,d))
 return result
static func _sample(h:PackedFloat32Array,g:Vector4,k:float,p:Vector2)->float:
 var width:=_width(g,k);var height:=_height(g,k);var q:=Vector2((p.x-g.x)/k,(p.y-g.y)/k)
 var i:=clampi(floori(q.x),0,width-2);var j:=clampi(floori(q.y),0,height-2)
 var u:=clampf(q.x-i,0.,1.);var v:=clampf(q.y-j,0.,1.);var idx:=j*width+i
 var a:=h[idx];var b:=h[idx+1];var c:=h[idx+width];var d:=h[idx+width+1]
 return a+(b-a)*u+(c-a)*v if u+v<=1. else d+(c-d)*(1.-u)+(b-d)*(1.-v)
func height_at(x:float,z:float)->float:
 var p:=Vector2(x,z);return _sample(near_grid,NEAR,1.,p) if _contains(NEAR,p) else _sample(outer,OUTER,2.,p)
func _mesh(h:PackedFloat32Array,g:Vector4,k:float,hole:Vector4,label:String)->MeshInstance3D:
 var width:=_width(g,k);var height:=_height(g,k);var vertices:=PackedVector3Array();var normals:=PackedVector3Array();var uv:=PackedVector2Array();var indices:=PackedInt32Array()
 vertices.resize(width*height);normals.resize(vertices.size());uv.resize(vertices.size())
 for j in height:
  for i in width:
   var idx:=j*width+i;var x:=g.x+i*k;var z:=g.y+j*k
   vertices[idx]=Vector3(x,h[idx],z);uv[idx]=Vector2((x-OUTER.x)/(OUTER.z-OUTER.x),(z-OUTER.y)/(OUTER.w-OUTER.y))
   var l:=h[j*width+maxi(0,i-1)];var r:=h[j*width+mini(width-1,i+1)];var f:=h[maxi(0,j-1)*width+i];var b:=h[mini(height-1,j+1)*width+i]
   normals[idx]=Vector3(l-r,2*k,f-b).normalized()
 for j in height-1:
  for i in width-1:
   var p:=Vector2(g.x+(i+.5)*k,g.y+(j+.5)*k)
   if _contains(hole,p):continue
   var q:=j*width+i;indices.append_array(PackedInt32Array([q,q+1,q+width,q+1,q+width+1,q+width]))
 var arrays:=[];arrays.resize(Mesh.ARRAY_MAX);arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_INDEX]=indices
 var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
 var node:=MeshInstance3D.new();node.name=label;node.mesh=mesh;node.material_override=source_material;node.add_to_group("industrial_exterior_render_only");node.add_to_group("industrial_guber_source_render_only");add_child(node);return node
func _material(m:Dictionary)->bool:
 source_material=ShaderMaterial.new();source_material.shader=preload("res://shaders/industrial_guber_source_ground.gdshader")
 for pair in [["grass_color","res://assets/terrain/leafy_grass_albedo.jpg"],["grass_normal","res://assets/terrain/leafy_grass_normal.jpg"],["grass_rough","res://assets/terrain/leafy_grass_roughness.jpg"],["gravel_color","res://assets/terrain/rock_ground_albedo.jpg"],["gravel_normal","res://assets/terrain/rock_ground_normal.jpg"],["gravel_rough","res://assets/terrain/rock_ground_roughness.jpg"]]:
  var tex:=load(pair[1]) as Texture2D
  if tex==null:return false
  source_material.set_shader_parameter(pair[0],tex)
 var raw:=FileAccess.get_file_as_bytes(DIR+m.files.macro.file);var image:=Image.create_from_data(1540,1400,false,Image.FORMAT_RGBA8,raw)
 if image==null or image.generate_mipmaps()!=OK:return false
 source_material.set_shader_parameter("macro_data",ImageTexture.create_from_image(image))
 for pair in [["quarry_color","quarry_wall_02_diff_2k.jpg"],["quarry_normal","quarry_wall_02_nor_gl_2k.jpg"],["quarry_arm","quarry_wall_02_arm_2k.jpg"]]:
  var tex:=Image.load_from_file(DIR+str(pair[1]))
  if tex==null or tex.get_size()!=Vector2i(2048,2048) or tex.generate_mipmaps(pair[0]=="quarry_normal")!=OK:return false
  source_material.set_shader_parameter(pair[0],ImageTexture.create_from_image(tex))
 return true
func _batch(mesh:Mesh,poses:Array[Transform3D],label:String)->MultiMeshInstance3D:
 var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=mesh;mm.instance_count=poses.size()
 for i in poses.size():mm.set_instance_transform(i,poses[i])
 var node:=MultiMeshInstance3D.new();node.name=label;node.multimesh=mm;node.add_to_group("industrial_exterior_render_only");node.add_to_group("industrial_guber_source_render_only");add_child(node);return node
func _trees(rows:Array)->bool:
 var order:=rows.duplicate();order.sort_custom(func(a,b):return _distance(a.x,a.z)<_distance(b.x,b.z))
 var near_src:Dictionary=SwissMatureSpruce.load_lod(2);var far_src:=SwissMatureSpruce.distant_mesh()
 if near_src.is_empty() or far_src==null:return false
 var near_mesh:Mesh=near_src.mesh;var near_h:=near_mesh.get_aabb().size.y;var far_h:=far_src.get_aabb().size.y
 var near_poses:Array[Transform3D]=[];var far_poses:Array[Transform3D]=[];var error:=0.
 for row in order:
  var p:=Vector2(row.x,row.z)
  if not _contains(OUTER,p) or _distance(p.x,p.y)<=TRANSITION+4 or row.source_lidar_class!=3 or row.height_m<3 or row.height_m>60:return false
  var use_near:=near_poses.size()<NEAR_CAP and _distance(p.x,p.y)<100.;var scale:float=float(row.height_m)/(near_h if use_near else far_h)
  var yaw:=float(posmod(roundi(float(row.source_e)*7.+float(row.source_n)*13.),360))*PI/180.;var y:=height_at(p.x,p.y);var t:=Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*scale),Vector3(p.x,y,p.y));error=maxf(error,absf(t.origin.y-y))
  source_canopy_records.append(t)
  if use_near:near_poses.append(t)
  else:far_poses.append(t)
 _batch(near_mesh,near_poses,"GuberMeasuredCanopyNear");_batch(far_src,far_poses,"GuberMeasuredCanopyFar")
 stats["source_near_canopies"]=near_poses.size();stats["source_far_canopies"]=far_poses.size();stats["source_canopy_seat_error_m"]=error;stats["source_canopy_triangle_budget"]=int(near_src.faces)*near_poses.size()+far_poses.size()*2
 return near_poses.size()+far_poses.size()==rows.size()
func _buildings(rows:Array)->bool:
 var walls:Array[Transform3D]=[];var roofs:Array[Transform3D]=[]
 for row in rows:
  var p:=Vector2(row.x,row.z);var L:=float(row.length_m);var W:=float(row.width_m);var H:=float(row.height_m);var yaw:=float(row.yaw_rad);var basis:=Basis(Vector3.UP,yaw)
  if not _contains(OUTER,p) or _distance(p.x,p.y)<TRANSITION or row.class6_supported_area_m2<14:return false
  var ground:=height_at(p.x,p.y);var low:=ground
  for x in [-.5,.5]:
   for z in [-.5,.5]:
    var corner:=basis*Vector3(L*x,0,W*z);low=minf(low,height_at(p.x+corner.x,p.y+corner.z))
  var top:=ground+H;var h:=top-low
  walls.append(Transform3D(basis.scaled_local(Vector3(L,h,W)),Vector3(p.x,low+h*.5,p.y)));roofs.append(Transform3D(basis.scaled_local(Vector3(L+.25,.22,W+.25)),Vector3(p.x,top+.11,p.y)))
 var wall_mesh:=BoxMesh.new();wall_mesh.size=Vector3.ONE;wall_mesh.material=yard.wall
 var roof_mesh:=BoxMesh.new();roof_mesh.size=Vector3.ONE;roof_mesh.material=yard.steel
 _batch(wall_mesh,walls,"GuberSourceBuildingMassing");_batch(roof_mesh,roofs,"GuberSourceBuildingRoofProxy")
 stats["rendered_source_building_massings"]=walls.size();return walls.size()==rows.size()
func _exit_tree()->void:
 if is_instance_valid(source_material):
  for key in ["macro_data","quarry_color","quarry_normal","quarry_arm"]:source_material.set_shader_parameter(key,null)
 source_material=null
