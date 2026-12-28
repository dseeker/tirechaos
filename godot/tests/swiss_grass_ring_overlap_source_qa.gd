extends SceneTree
## Actual existing native grass-ring source plans on measured Swiss DTM,
## no complete gameplay scene, building/target exclusions or rendering.
func _initialize()->void:call_deferred("run")
func plan(landmarks:SwissLandmarks,world:SwissTerrain,p:Vector2)->Dictionary:
 landmarks._start_grass(Vector3(p.x,world.height(p.x,p.y),p.y))
 for key in landmarks.grass_pending_cells:
  landmarks._grass_cell(key,SwissLandmarks.GRASS_LIMIT)
  if landmarks.grass_pending_transforms.size()>=SwissLandmarks.GRASS_LIMIT:break
 var out:Dictionary={}
 for t in landmarks.grass_pending_transforms:
  var root:Vector3=t.origin+t.basis*landmarks.grass_anchor;out[Vector2(root.x,root.z)]=t
 return out
func compare(a:Dictionary,b:Dictionary,p:Vector2,q:Vector2,radius:float)->Dictionary:
 var common:=0;var lost:=0;var gained:=0;var changed:=0
 for k:Vector2 in a:
  if k.distance_to(p)>radius or k.distance_to(q)>radius:continue
  if not b.has(k):lost+=1
  else:
   common+=1
   if a[k]!=b[k]:changed+=1
 for k:Vector2 in b:
  if k.distance_to(p)<=radius and k.distance_to(q)<=radius and not a.has(k):gained+=1
 return {"radius":radius,"common":common,"lost":lost,"gained":gained,"changed":changed}
func run()->void:
 var world:=SwissTerrain.new()
 for i in SwissTerrain.POND_LOCS.size():
  var p:Vector2=SwissTerrain.POND_LOCS[i]
  world.ponds.append({"center":p,"radius":22. if i==3 else 24.,"depth":.38,"level":SwissTerrain.DEM.height(p.x,p.y)-.30})
 var landmarks:=SwissLandmarks.new();landmarks.world=world;landmarks._configure_grass()
 var rows:Array[Dictionary]=[]
 for site in [Vector2(4400,500),Vector2(2230,4570),world.local_from_lv95(SwissTerrain.VALLEYS[0].lv95),world.local_from_lv95(SwissTerrain.VALLEYS[5].lv95)]:
  var p:Vector2=site;var a:=plan(landmarks,world,p)
  for offset in [Vector2(15,0),Vector2(-15,0),Vector2(0,15),Vector2(0,-15),Vector2(11,11)]:
   var q:Vector2=p+offset;var b:=plan(landmarks,world,q)
   rows.append({"center":[p.x,p.y],"shift":[offset.x,offset.y],"a":a.size(),"b":b.size(),"near12":compare(a,b,p,q,12.),"shader_full22":compare(a,b,p,q,22.)})
 print("SWISS NATIVE GRASS RING OVERLAP SOURCE "+JSON.stringify({"scope":"actual source plan only, no scene/render/physical body or building clearance","rows":rows}))
 landmarks.free();world.free();quit()
