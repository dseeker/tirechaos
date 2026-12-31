extends SceneTree
var checks:=0
var failed:=0
func ck(ok:bool,label:String)->void:
 checks+=1
 if not ok:
  failed+=1
  print("FAIL ",label)
func _initialize()->void:
 var f=ExperimentalFeatures
 var defs=f.definitions()
 var ids:Dictionary={}
 for d in defs:
  ck(not ids.has(d.id),"unique "+String(d.id))
  ids[d.id]=true
 ck(defs.size()==37 and f.defaults().size()==37 and f.validate({}).size()==37,"all persisted definitions")
 var pairs:Array=[["irish_lush_pasture","--irish-lush-pasture","--no-irish-lush-pasture","--irish-living-meadow","--no-irish-living-meadow"],["irish_habitat_mosaic","--irish-habitat-mosaic","--no-irish-habitat-mosaic","--irish-living-meadow","--no-irish-living-meadow"],["irish_meadow_distance_habitat_review","--irish-meadow-distance-habitat-review","--no-irish-meadow-distance-habitat-review","--irish-meadow-habitat-art","--no-irish-meadow-habitat-art"],["irish_starter_source_props","--irish-starter-source-props","--no-irish-starter-source-props","--irish-yielding-props-review","--no-irish-yielding-props-review"],["irish_meadow_natural_banks","--irish-meadow-natural-banks","--no-irish-meadow-natural-banks","",""],["irish_starter_flat_cartons","--irish-starter-flat-cartons","--no-irish-starter-flat-cartons","",""]]
 for p in pairs:
  var id=StringName(p[0])
  ck(ids.has(id) and not f.find(id).default_on,"default OFF "+p[0])
  ck(not f.requested(id,PackedStringArray([]),false),"stock "+p[0])
  ck(f.requested(id,PackedStringArray([p[1]]),false),"explicit positive "+p[0])
  ck(not f.requested(id,PackedStringArray([p[1],p[2]]),false),"explicit negative wins "+p[0])
  ck(not f.requested(id,PackedStringArray([p[2],p[1]]),false),"negative wins reversed order "+p[0])
  ck(not bool(f.validate({p[0]:false})[p[0]]),"saved explicit OFF retained "+p[0])
  if p[3]!="":
   ck(not f.effective_requested(id,PackedStringArray([p[1]]),false),"dependency blocked "+p[0])
   ck(f.effective_requested(id,PackedStringArray([p[1],p[3]]),false),"dependency on "+p[0])
   ck(not f.effective_requested(id,PackedStringArray([p[1],p[3],p[4]]),false),"dependency negative wins "+p[0])
 print("IRISH_REGISTRY_UNION_QA ",checks-failed,"/",checks)
 quit(0 if failed==0 else 1)
