extends SceneTree
# Actual licensed source LOD arrays and transform policy, no native raster claim.
const H=preload("res://scripts/swiss/swiss_foliage_width_coherent.gd")
var tests:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 tests+=1;failed+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func digest(v:Variant)->String:
 var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(var_to_bytes(v));return h.finish().hex_encode()
func run()->void:
 check(ExperimentalFeatures.defaults().get("swiss_foliage_width_coherent")==false and ExperimentalFeatures.cli_decision(&"swiss_foliage_width_coherent",PackedStringArray(["--swiss-foliage-width-coherent-review","--no-swiss-foliage-width-coherent-review"]))==false,"default OFF and explicit negative wins")
 var rows:Array=[]
 for lod in [1,2]:
  var actual:=SwissMatureSpruce.load_lod(lod)
  check(not actual.is_empty(),"actual existing licensed glTF LOD"+str(lod))
  if actual.is_empty():quit(failed);return
  var mesh:Mesh=actual.mesh;var a:=mesh.get_aabb()
  var expected_height:float=20.59904793 if lod==1 else 20.27228966
  check(absf(a.size.y-expected_height)<.005 and actual.faces>0 and actual.leaf_faces>0,"actual transformed source geometry dimensions and leaves")
  var surface_hashes:Array=[]
  for i in mesh.get_surface_count():surface_hashes.append(digest(mesh.surface_get_arrays(i)))
  for width in [.65,.8,1.,1.05]:
   var scale:=15.0/a.size.y;var yaw:=.71
   var stock:=H.choice(false,"forward_plus",false,false,true,true,yaw,scale,width)
   var expected:=Basis(Vector3.UP,yaw).scaled(Vector3.ONE*scale)
   var changed:=H.choice(true,"forward_plus",false,false,true,true,yaw,scale,width)
   check(stock==expected,"exact original stock basis")
   check(absf(changed.x.length()-scale*width)<.00001 and absf(changed.z.length()-scale*width)<.00001 and changed.y==stock.y,"same actual LOD height, existing authored XZ width")
   check(H.choice(true,"forward_plus",true,false,true,true,yaw,scale,width)==stock and H.choice(true,"forward_plus",false,true,true,true,yaw,scale,width)==stock and H.choice(true,"forward_plus",false,false,false,true,yaw,scale,width)==stock and H.choice(true,"forward_plus",false,false,true,false,yaw,scale,width)==stock and H.choice(true,"gl_compatibility",false,false,true,true,yaw,scale,width)==stock,"native-only actual device/mature policy fallback")
   check(H.live_basis(yaw,scale,width,true)==stock and DisplayServer.get_name()=="headless" and RenderingServer.get_rendering_device()==null,"actual headless source fallback, no renderer claim")
   rows.append({"lod":lod,"width":width,"source_bounds_size":[a.size.x,a.size.y,a.size.z],"source_faces":actual.faces,"source_leaf_faces":actual.leaf_faces,"source_surface_hashes":surface_hashes,"stock_basis_scale":[stock.x.length(),stock.y.length(),stock.z.length()],"review_basis_scale":[changed.x.length(),changed.y.length(),changed.z.length()]})
 print("SWISS_FOLIAGE_WIDTH_SOURCE "+JSON.stringify({"tests":tests,"failures":failed,"rows":rows,"actual_headless_fallback":true,"actual_raster_claim":false,"collider_equivalence_claim":false}))
 quit(failed)
