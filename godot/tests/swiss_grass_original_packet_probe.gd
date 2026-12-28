extends SceneTree
## Actual prior source ordered packet witness; no gameplay or render.
func _initialize()->void:call_deferred("run")
func run()->void:
 var world:=SwissTerrain.new()
 for i in SwissTerrain.POND_LOCS.size():
  var p:Vector2=SwissTerrain.POND_LOCS[i]
  world.ponds.append({"center":p,"radius":22. if i==3 else 24.,"depth":.38,"level":SwissTerrain.DEM.height(p.x,p.y)-.30})
 var landmarks:=SwissLandmarks.new();landmarks.world=world;landmarks._configure_grass()
 if "grass_stable_prefix" in landmarks:landmarks.set("grass_stable_prefix",landmarks.call("stable_grass_prefix_effective"))
 var rows:Array[Dictionary]=[]
 for site in [Vector2(4400,500),Vector2(2230,4570),world.local_from_lv95(SwissTerrain.VALLEYS[0].lv95),world.local_from_lv95(SwissTerrain.VALLEYS[5].lv95)]:
  for offset in [Vector2.ZERO,Vector2(15,0),Vector2(-15,0),Vector2(0,15),Vector2(0,-15),Vector2(11,11)]:
   var p:Vector2=site+offset
   landmarks._start_grass(Vector3(p.x,world.height(p.x,p.y),p.y))
   for key in landmarks.grass_pending_cells:
    landmarks._grass_cell(key,SwissLandmarks.GRASS_LIMIT)
    if landmarks.grass_pending_transforms.size()>=SwissLandmarks.GRASS_LIMIT:break
   var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(var_to_bytes(landmarks.grass_pending_transforms))
   rows.append({"center":[p.x,p.y],"count":landmarks.grass_pending_transforms.size(),"sha":h.finish().hex_encode()})
 print("SWISS ORIGINAL ORDERED SOURCE PACKETS "+JSON.stringify(rows))
 landmarks.free();world.free();quit()
