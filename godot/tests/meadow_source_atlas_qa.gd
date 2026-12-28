extends SceneTree
## Actual loaded GLB UVs and existing source/derived RGBA files; no rendered frame.
func _initialize()->void:call_deferred("run")
func texel(im:Image,uv:Vector2)->Color:
 var x:=clampi(floori(uv.x*im.get_width()),0,im.get_width()-1);var y:=clampi(floori(uv.y*im.get_height()),0,im.get_height()-1)
 return im.get_pixel(x,y)
func evaluate(mesh:Mesh,a:Image,b:Image)->Dictionary:
 var root:=Vector3(mesh.get_aabb().get_center().x,mesh.get_aabb().position.y,mesh.get_aabb().get_center().z)
 var chosen:=0;var dark_a:=0;var dark_b:=0;var mismatch:=0;var valid_a:=0.;var valid_b:=0.;var area_a:=0.;var area_b:=0.;var area_total:=0.;var alpha_eq:=true
 for surf in mesh.get_surface_count():
  var arr:=mesh.surface_get_arrays(surf);var v:PackedVector3Array=arr[Mesh.ARRAY_VERTEX];var uv:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV];var idx:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
  if uv.size()!=v.size():continue
  var count:=idx.size() if not idx.is_empty() else v.size()
  for i in range(0,count,3):
   var ia:=idx[i] if not idx.is_empty() else i;var ib:=idx[i+1] if not idx.is_empty() else i+1;var ic:=idx[i+2] if not idx.is_empty() else i+2
   var weight:float=(v[ib]-v[ia]).cross(v[ic]-v[ia]).length()*.5
   for y in range(1,8):
    for x in range(1,9-y):
     var u:=float(x)/9.;var w:=float(y)/9.;var q:Vector2=uv[ia]*(1.-u-w)+uv[ib]*u+uv[ic]*w
     var p:=texel(a,q);var r:=texel(b,q)
     alpha_eq=alpha_eq and p.a==r.a
     if p.a<.42:continue
     chosen+=1;area_total+=weight
     var old_dark:=maxf(p.r,maxf(p.g,p.b))<22./255.;var new_dark:=maxf(r.r,maxf(r.g,r.b))<22./255.
     if old_dark:dark_a+=1;area_a+=weight
     if new_dark:dark_b+=1;area_b+=weight
     if not old_dark and roundi(p.a*255.)>=112 and p!=r:mismatch+=1
     var pl:=p.srgb_to_linear();var rl:=r.srgb_to_linear()
     valid_a+=Vector3(pl.r,pl.g,pl.b).dot(Vector3(.2126,.7152,.0722))*weight
     valid_b+=Vector3(rl.r,rl.g,rl.b).dot(Vector3(.2126,.7152,.0722))*weight
 return {"anchor":[root.x,root.y,root.z],"aabb_height":mesh.get_aabb().size.y,"opaque_uv_samples":chosen,"dark_original_samples":dark_a,"dark_padded_samples":dark_b,"weighted_dark_original":area_a/maxf(area_total,.0000001),"weighted_dark_padded":area_b/maxf(area_total,.0000001),"weighted_linear_luma_original":valid_a/maxf(area_total,.0000001),"weighted_linear_luma_padded":valid_b/maxf(area_total,.0000001),"alpha_exact":alpha_eq,"non_dark_rgb_differences":mismatch}
func source_image(path:String)->Image:
 var im:=Image.new()
 if im.load_png_from_buffer(FileAccess.get_file_as_bytes(path))!=OK:return null
 return im
func identical_valid_source(a:Image,b:Image)->Dictionary:
 if a.get_size()!=b.get_size():return {"pass":false}
 a.convert(Image.FORMAT_RGBA8);b.convert(Image.FORMAT_RGBA8)
 var x:=a.get_data();var y:=b.get_data();var alpha_changes:=0;var valid_rgb_changes:=0;var invalid_changes:=0
 for i in range(0,x.size(),4):
  if x[i+3]!=y[i+3]:alpha_changes+=1
  var changed:=x[i]!=y[i] or x[i+1]!=y[i+1] or x[i+2]!=y[i+2]
  if changed:
   if x[i+3]>=112 and maxi(x[i],maxi(x[i+1],x[i+2]))>=22:valid_rgb_changes+=1
   else:invalid_changes+=1
 return {"pass":alpha_changes==0 and valid_rgb_changes==0 and invalid_changes>0,"alpha_changes":alpha_changes,"valid_rgb_changes":valid_rgb_changes,"invalid_rgb_changes":invalid_changes}
func mesh_sha(mesh:Mesh)->String:
 var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256)
 for i in mesh.get_surface_count():h.update(var_to_bytes(mesh.surface_get_arrays(i)))
 return h.finish().hex_encode()
func binding(material:ShaderMaterial,id:String,enabled:bool)->Dictionary:
 var original:Texture2D=material.get_shader_parameter("plant_color")
 var rgb:Texture2D=material.get_shader_parameter("plant_padded_color")
 var active:=bool(material.get_shader_parameter("use_padded_plant_color"))
 var old_path:="res://assets/irish_surface/"+id+"_color.png";var new_path:="res://assets/models/upland_ground/"+id+"_padded_color.png"
 var ok:=original!=null and original.resource_path==old_path and active==enabled and (not enabled or (rgb!=null and rgb.resource_path==new_path))
 return {"pass":ok,"original_alpha":original.resource_path if original!=null else "","padded_rgb":rgb.resource_path if rgb!=null else "","active":active,"shader":material.shader.resource_path}
func run()->void:
 var rows:Array[Dictionary]=[];var atlas_rows:Array[Dictionary]=[];var bindings:Array[Dictionary]=[];var ok:=true
 var args:=OS.get_cmdline_user_args();var enabled:bool="--meadow-padded-grass-atlas" in args and not "--no-meadow-padded-grass-atlas" in args
 var manifest:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://assets/models/upland_ground/GRASS-ATLAS.json"))
 for id:String in ["grass_medium_01","grass_medium_02"]:
  var original:="res://assets/irish_surface/"+id+"_color.png";var padded:="res://assets/models/upland_ground/"+id+"_padded_color.png"
  var a:=source_image(original);var b:=source_image(padded)
  if a==null or b==null:quit(2);return
  var provenance:Dictionary={}
  for m in manifest:
   if str(m.source).ends_with(id+"_color.png"):provenance=m;break
  var verified:bool=not provenance.is_empty() and FileAccess.get_sha256(original)==str(provenance.source_sha256) and FileAccess.get_sha256(padded)==str(provenance.sha256)
  var texel_check:=identical_valid_source(a,b);texel_check["asset"]=id;texel_check["hash_verified"]=verified;atlas_rows.append(texel_check);ok=ok and verified and texel_check.pass
  var source:Node=load("res://assets/irish_surface/"+id+".glb").instantiate()
  for mi:MeshInstance3D in source.find_children("*","MeshInstance3D",true,false):
   var row:=evaluate(mi.mesh,a,b);row["asset"]=id;row["variant"]=str(mi.name);row["mesh"]= "original"
   rows.append(row);ok=ok and row.alpha_exact and int(row.non_dark_rgb_differences)==0
   var reduced:=WebProfile.reduced_mesh(mi.mesh,160 if id=="grass_medium_02" else 240,false)
   var rr:=evaluate(reduced,a,b);rr["asset"]=id;rr["variant"]=str(mi.name);rr["mesh"]="reduced";rows.append(rr);ok=ok and rr.alpha_exact and int(rr.non_dark_rgb_differences)==0
  source.free()
  for web:bool in [false,true]:
   var meadow:=IrishMeadowArt.new();var meshes:=meadow._variants(id,.5,web)
   for mesh in meshes:
    var m:=mesh.surface_get_material(0) as ShaderMaterial;var out:=binding(m,id,enabled);out["owner"]="irish_native" if not web else "irish_compatibility";out["asset"]=id;out["geometry_sha"]=mesh_sha(mesh);bindings.append(out);ok=ok and out.pass
   meadow.free()
 var landmarks:=SwissLandmarks.new();landmarks._configure_grass()
 var swiss:=binding(landmarks.grass_material,"grass_medium_02",enabled);swiss["owner"]="swiss_native_source";swiss["geometry_sha"]=mesh_sha(landmarks.grass_mesh);bindings.append(swiss);ok=ok and swiss.pass and landmarks.grass_padded_atlas_active==enabled;landmarks.free()
 var herb:=IrishMeadowArt.new();var herb_meshes:=herb._variants("dandelion_01",.5,false);var other:=binding(herb_meshes[0].surface_get_material(0) as ShaderMaterial,"dandelion_01",false);other["owner"]="unchanged_herb";other["geometry_sha"]=mesh_sha(herb_meshes[0]);bindings.append(other);ok=ok and other.pass;herb.free()
 print("MEADOW ACTUAL SOURCE ATLAS "+JSON.stringify({"scope":"actual mesh UV triangle samples, original/derived RGBA nearest source texels, not GPU framebuffer","pass":ok,"enabled":enabled,"rows":rows,"atlas_integrity":atlas_rows,"actual_bindings":bindings}))
 quit(0 if ok else 1)
