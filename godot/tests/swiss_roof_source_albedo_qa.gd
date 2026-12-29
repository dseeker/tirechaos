extends SceneTree
const Roof=preload("res://scripts/swiss/swiss_roof_source_albedo.gd")
var checks:=0
var failed:=0
func check(ok:bool,label:String)->void:
 checks+=1;failed+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func digest(value:Variant)->String:
 var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(var_to_bytes(value));return h.finish().hex_encode()
func material_non_color(m:StandardMaterial3D)->Array:
 return [m.albedo_texture.resource_path if m.albedo_texture!=null else "",m.normal_texture.resource_path if m.normal_texture!=null else "",m.roughness_texture.resource_path if m.roughness_texture!=null else "",m.normal_enabled,m.normal_scale,m.roughness,m.metallic,m.emission_enabled,m.emission,m.emission_energy_multiplier,m.cull_mode,m.texture_filter,m.uv1_scale,m.uv1_triplanar,m.uv1_triplanar_sharpness]
func areas(body:StaticBody3D)->Dictionary:
 var rows:Array=[];var counts:=0;var collision:Array=[]
 for child in body.get_children():
  if child is MeshInstance3D:
   for i in child.mesh.get_surface_count():
    var a:Array=child.mesh.surface_get_arrays(i);counts+=int((a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX]!=null else a[Mesh.ARRAY_VERTEX].size())/3)
    var mat:=child.mesh.surface_get_material(i) as StandardMaterial3D
    rows.append([String(child.name),i,digest(a),material_non_color(mat)])
  elif child is CollisionShape3D:collision.append([String(child.name),child.transform,child.shape.size,child.disabled])
 return {"geometry_material_noncolor_sha":digest(rows),"triangle_count":counts,"collision_unchanged_fixture_sha":digest([body.collision_layer,body.collision_mask,collision])}
func building(label:String)->StaticBody3D:
 var b:=StaticBody3D.new();b.name=label;b.collision_layer=1;b.collision_mask=0
 # This is an independent retained shape witness, not a surveyed stage
 # foundation; actual full stage collision/footprint native proof is later.
 var c:=CollisionShape3D.new();c.name="IndependentRetainedBox";var shape:=BoxShape3D.new();shape.size=Vector3(10,6,12);c.shape=shape;c.position.y=3;b.add_child(c);return b
func _initialize()->void:
 check(Roof.allowed(true,true,"forward_plus",false,false,true,true),"only actual native source realist path is eligible")
 for status in [[false,true,"forward_plus",false,false,true,true],[true,false,"forward_plus",false,false,true,true],[true,true,"forward_plus",true,false,true,true],[true,true,"forward_plus",false,true,true,true],[true,true,"mobile",false,false,true,true],[true,true,"forward_plus",false,false,false,true],[true,true,"forward_plus",false,false,true,false]]:
  check(not Roof.allowed(status[0],status[1],status[2],status[3],status[4],status[5],status[6]),"ineligible or OFF source path untouched")
 check(not ExperimentalFeatures.defaults()["swiss_roof_source_albedo"] and not ExperimentalFeatures.validate({"swiss_roof_source_albedo":false})["swiss_roof_source_albedo"],"registered default and validated saved OFF")
 check(ExperimentalFeatures.cli_decision(&"swiss_roof_source_albedo",PackedStringArray(["--swiss-roof-source-albedo-review","--no-swiss-roof-source-albedo-review"]))==false,"explicit negative beats positive")
 var args:=OS.get_cmdline_user_args();var requested:bool="--swiss-roof-source-albedo-review" in args and "--no-swiss-roof-source-albedo-review" not in args
 check(ExperimentalFeatures.runtime_requested(&"swiss_roof_source_albedo")==requested,"actual source startup/CLI requested arm is explicit")
 check(FileAccess.get_sha256(Roof.BASE+"slate_albedo.jpg")=="ad7caff0fae22a67c2429021129840d3d9247ec4370bafadc2c031e1693fe8a9" and FileAccess.get_sha256(Roof.BASE+"terracotta_albedo.jpg")=="1b30c1f0a9d3f761afb1354d95b36990fc670fac5f811889af8cb2ab682c8e66","exact actual licensed source albedo files")
 for craft in [false,true]:
  var a:=SwissArchitecture.new();a.realist=true;a.craft=craft;a.craft_web_budget=false;a.configure();a._realist_profiles()
  var b:=SwissArchitecture.new();b.realist=true;b.craft=craft;b.craft_web_budget=false;b.configure();b._realist_profiles()
  for i in 4:
   var x:Dictionary=a.facade_profiles[i];var y:Dictionary=b.facade_profiles[i]
   var slate_before:Color=y.slate.albedo_color;var tile_before:Color=y.terracotta.albedo_color
   check(not Roof.install(y.slate,y.terracotta,i,true,false) and y.slate.albedo_color==slate_before and y.terracotta.albedo_color==tile_before,"actual real dummy headless runtime fallback keeps stock source colors")
   # Explicit pure source material qualification using actual resource
   # objects, simulated capability only; never claim active native shader.
   check(Roof.apply_if_qualified(y.slate,y.terracotta,i,true,true,"forward_plus",false,false,true,true),"actual exact existing source roof material objects qualify under pure native capability policy")
   var t:Color=y.slate.albedo_color.srgb_to_linear();var expected:float=Roof.FACTORS[i]
   check(absf(t.r-expected)<.00001 and absf(t.g-expected)<.00001 and absf(t.b-expected)<.00001 and t.r<=1.00001 and y.slate.albedo_color==y.terracotta.albedo_color,"actual authored neutral source tint preserves88–100 percent linear reflectance")
   check(material_non_color(x.slate)==material_non_color(y.slate) and material_non_color(x.terracotta)==material_non_color(y.terracotta),"actual normal/roughness/UV/textures and noncolor material fields exact")
   for key in x:
    if key in ["slate","terracotta"]:continue
    check(x[key].albedo_color==y[key].albedo_color,"nonroof materials exact")
  # Real architecture build mesh arrays using identical inputs/profile IDs.
  for i in 5:
   var first:=building("Alpine_Held_QA_%d"%i);var second:=building("Alpine_Held_QA_%d"%i);var church:=i==4
   a.build(first,10.+i*.25,12.+i*.4,6.+i*.1,1.0,church,i%2==0,i%3==0)
   b.build(second,10.+i*.25,12.+i*.4,6.+i*.1,1.0,church,i%2==0,i%3==0)
   var ga:=areas(first);var gb:=areas(second)
   check(ga==gb and ga.triangle_count>0,"actual chalet/church visual triangle/UV/normal/material noncolor and retained collision fixture bytes exact")
   first.free();second.free()
 print("SWISS ROOF SOURCE ALBEDO QA %d assertions, %d failures"%[checks,failed]);quit(failed)
