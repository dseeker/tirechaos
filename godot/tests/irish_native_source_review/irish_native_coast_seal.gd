extends RefCounted
## Visual-only seal along exact source classified ocean/land interfaces.
## Neither measured vertical cliff geometry nor gameplay collision.
static func surface_height(data:PackedFloat32Array,nx:int,nz:int,q:Vector2,o:Vector2,step:float)->float:
 var uv:Vector2=(q-o)/step
 var i:=clampi(floori(uv.x),0,nx-2)
 var j:=clampi(floori(uv.y),0,nz-2)
 var u:=clampf(uv.x-i,0.,1.)
 var v:=clampf(uv.y-j,0.,1.)
 var a:=data[j*nx+i]
 var b:=data[j*nx+i+1]
 var c:=data[(j+1)*nx+i]
 var d:=data[(j+1)*nx+i+1]
 if u+v<=1.:return a+(b-a)*u+(c-a)*v
 return d+(c-d)*(1.-u)+(b-d)*(1.-v)
static func curvature(q:Vector2)->float:
 var r:=q.length()
 return r*r/12742000.*smoothstep(500.,2000.,r)
static func boundary(a:Color,b:Color)->bool:
 return a.g>.5 and b.g>.5 and (a.r>.5)!=(b.r>.5)
static func add_edge(st:SurfaceTool,data:PackedFloat32Array,nx:int,nz:int,o:Vector2,step:float,a:Vector2,b:Vector2,sea:float,outward:Vector2)->float:
 var ha:=surface_height(data,nx,nz,a,o,step)
 var hb:=surface_height(data,nx,nz,b,o,step)
 # Precisely close between the same source terrain interpolator and the
 # same mean-water surface. Two-centimetre optical overlap is subpixel at
 # this distance, never part of source height or collider.
 var pa:=Vector3(a.x,ha-curvature(a)+.025,a.y)
 var pb:=Vector3(b.x,hb-curvature(b)+.025,b.y)
 var wa:=Vector3(a.x,sea-curvature(a)-.025,a.y)
 var wb:=Vector3(b.x,sea-curvature(b)-.025,b.y)
 var n:=Vector3(outward.x,0.,outward.y)
 var length:=a.distance_to(b)
 var points:=[pa,wa,pb,pb,wa,wb]
 var uvs:=[Vector2(0.,ha*.5),Vector2(0.,sea*.5),Vector2(length*.5,hb*.5),Vector2(length*.5,hb*.5),Vector2(0.,sea*.5),Vector2(length*.5,sea*.5)]
 for i in points.size():
  st.set_normal(n)
  st.set_uv(uvs[i])
  st.add_vertex(points[i])
 return maxf(absf(ha-sea),absf(hb-sea))
static func build(scene:Node3D,data:PackedFloat32Array,nx:int,nz:int,mask:Image,o:Vector2,step:float,sea:float)->Dictionary:
 if data.size()!=nx*nz or mask.get_width()!=nx or mask.get_height()!=nz:return {}
 var st:=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var count:=0
 var max_height:=0.
 var horizontal:=0
 var vertical:=0
 for z in nz:
  for x in range(nx-1):
   var a:=mask.get_pixel(x,z)
   var b:=mask.get_pixel(x+1,z)
   if not boundary(a,b):continue
   var center:=o+Vector2(x*step+step*.5,z*step)
   var normal:=Vector2.RIGHT if b.r>.5 else Vector2.LEFT
   max_height=maxf(max_height,add_edge(st,data,nx,nz,o,step,center-Vector2(0.,step*.5),center+Vector2(0.,step*.5),sea,normal))
   count+=1
   vertical+=1
 for z in range(nz-1):
  for x in nx:
   var a:=mask.get_pixel(x,z)
   var b:=mask.get_pixel(x,z+1)
   if not boundary(a,b):continue
   var center:=o+Vector2(x*step,z*step+step*.5)
   var normal:=Vector2.DOWN if b.r>.5 else Vector2.UP
   max_height=maxf(max_height,add_edge(st,data,nx,nz,o,step,center-Vector2(step*.5,0.),center+Vector2(step*.5,0.),sea,normal))
   count+=1
   horizontal+=1
 if count<50:return {}
 st.generate_tangents()
 var mesh:=st.commit()
 var mat:=StandardMaterial3D.new()
 mat.albedo_texture=load("res://assets/terrain/rock_ground_02_albedo.jpg") as Texture2D
 mat.roughness_texture=load("res://assets/terrain/rock_ground_02_roughness.jpg") as Texture2D
 mat.normal_texture=load("res://assets/terrain/rock_ground_02_normal.jpg") as Texture2D
 if mat.albedo_texture==null or mat.roughness_texture==null or mat.normal_texture==null:return {}
 mat.roughness=1.
 mat.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
 mat.normal_enabled=true
 mat.normal_scale=.7
 mat.cull_mode=BaseMaterial3D.CULL_DISABLED
 mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 var mi:=MeshInstance3D.new()
 mi.mesh=mesh
 mi.material_override=mat
 mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 mi.name="ActualClassifiedCoastVisualSeal"
 scene.add_child(mi)
 return {"actual_source_classified_boundary_edges":count,"actual_vertical_edges":vertical,"actual_horizontal_edges":horizontal,"actual_skirt_triangles":count*2,"actual_largest_visual_seal_height_m":max_height,"actual_unknown_edges_excluded":true,"visual_only_no_collision":true,"top_matches_same_terrain_interpolator":true,"bottom_matches_same_mean_water_surface":true,"optical_overlap_m":.025,"material":"existing licensed rock_ground_02 scan; not claimed measured cliff surface","source_truth_note":"Classified land/ocean cell interfaces; vertical closing faces are authored optical seam seals, not measured cliffs."}
