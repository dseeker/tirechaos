extends SceneTree
## Actual original Swiss DTM and existing pond beds / source grass planning.
## Explicit native and Web CPU density profiles only: no game/render/eye,
## no loaded village/target clearance, no actual Web export or GPU claim.
func _initialize()->void:call_deferred("run")
func plan(landmarks:SwissLandmarks,world:SwissTerrain,p:Vector2,stable:bool,web:bool)->Dictionary:
 landmarks.grass_stable_prefix=stable;landmarks._start_grass(Vector3(p.x,world.height(p.x,p.y),p.y))
 var cap:=SwissLandmarks.GRASS_WEB_LIMIT if web else SwissLandmarks.GRASS_LIMIT
 var start:=Time.get_ticks_usec()
 for key in landmarks.grass_pending_cells:
  landmarks._grass_cell(key,cap,web)
  if landmarks.grass_pending_transforms.size()>=cap:break
 var ms:=float(Time.get_ticks_usec()-start)/1000.;var out:Dictionary={};var invalid:=0
 var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(var_to_bytes(landmarks.grass_pending_transforms));var packet_sha:=h.finish().hex_encode()
 for t in landmarks.grass_pending_transforms:
  var root:Vector3=t.origin+t.basis*landmarks.grass_anchor;var q:=Vector2(root.x,root.z)
  out[q]=t
  if world.in_lake(q.x,q.y) or world.surface_kind(q.x,q.y)!="GRASS":invalid+=1
 return {"roots":out,"time_ms":ms,"invalid":invalid,"source_count":landmarks.grass_pending_transforms.size(),"packet_sha":packet_sha}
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
func counts(a:Dictionary,p:Vector2)->Dictionary:
 var out:={"12":0,"22":0,"32":0,"37":0}
 for k:Vector2 in a:
  var d:=k.distance_to(p)
  for r in [12,22,32,37]:
   if d<=r:out[str(r)]+=1
 return out
func run()->void:
 var world:=SwissTerrain.new()
 for i in SwissTerrain.POND_LOCS.size():
  var p:Vector2=SwissTerrain.POND_LOCS[i]
  world.ponds.append({"center":p,"radius":22. if i==3 else 24.,"depth":.38,"level":SwissTerrain.DEM.height(p.x,p.y)-.30})
 var landmarks:=SwissLandmarks.new();landmarks.world=world;landmarks._configure_grass()
 var rows:Array[Dictionary]=[];var density:Array[Dictionary]=[];var valid:=true
 for web:bool in [false,true]:
  var cap:=SwissLandmarks.GRASS_WEB_LIMIT if web else SwissLandmarks.GRASS_LIMIT
  for site in [Vector2(4400,500),Vector2(2230,4570),world.local_from_lv95(SwissTerrain.VALLEYS[0].lv95),world.local_from_lv95(SwissTerrain.VALLEYS[5].lv95)]:
   var p:Vector2=site;var a:=plan(landmarks,world,p,false,web);var c:=plan(landmarks,world,p,true,web)
   density.append({"web_profile":web,"center":[p.x,p.y],"old":counts(a.roots,p),"new":counts(c.roots,p),"same12":compare(a.roots,c.roots,p,p,12.),"same22":compare(a.roots,c.roots,p,p,22.),"same32":compare(a.roots,c.roots,p,p,32.),"old_time_ms":a.time_ms,"new_time_ms":c.time_ms,"old_packet_sha":a.packet_sha,"new_packet_sha":c.packet_sha})
   valid=valid and a.invalid==0 and c.invalid==0 and a.source_count<=cap and c.source_count<=cap
   for offset in [Vector2(15,0),Vector2(-15,0),Vector2(0,15),Vector2(0,-15),Vector2(11,11)]:
    var q:Vector2=p+offset;var b:=plan(landmarks,world,q,false,web);var d:=plan(landmarks,world,q,true,web)
    valid=valid and b.invalid==0 and d.invalid==0 and b.source_count<=cap and d.source_count<=cap
    density.append({"web_profile":web,"center":[q.x,q.y],"old":counts(b.roots,q),"new":counts(d.roots,q),"same12":compare(b.roots,d.roots,q,q,12.),"same22":compare(b.roots,d.roots,q,q,22.),"same32":compare(b.roots,d.roots,q,q,32.),"old_time_ms":b.time_ms,"new_time_ms":d.time_ms,"old_packet_sha":b.packet_sha,"new_packet_sha":d.packet_sha})
    rows.append({"web_profile":web,"center":[p.x,p.y],"shift":[offset.x,offset.y],"old12":compare(a.roots,b.roots,p,q,12.),"new12":compare(c.roots,d.roots,p,q,12.),"old22":compare(a.roots,b.roots,p,q,22.),"new22":compare(c.roots,d.roots,p,q,22.)})
 var flags:=SwissLandmarks.stable_grass_prefix_effective(PackedStringArray(["--swiss-stable-grass-prefix"]),false) and not SwissLandmarks.stable_grass_prefix_effective(PackedStringArray(["--swiss-stable-grass-prefix"]),true) and SwissLandmarks.stable_grass_prefix_requested(PackedStringArray(["--swiss-stable-grass-prefix"])) and not SwissLandmarks.stable_grass_prefix_requested(PackedStringArray(["--swiss-stable-grass-prefix","--no-swiss-stable-grass-prefix"])) and not SwissLandmarks.stable_grass_prefix_requested(PackedStringArray(["--swiss-stable-grass-prefix","--baseline-swiss-valley"])) and not SwissLandmarks.stable_grass_prefix_requested(PackedStringArray()) and not SwissLandmarks.stable_grass_prefix_requested(PackedStringArray(["--swiss-stable-grass-prefix","--baseline-swiss-mature"])) and not SwissLandmarks.stable_grass_prefix_requested(PackedStringArray(["--swiss-stable-grass-prefix","--baseline-swiss-visual"]))
 var native_strict:=true;var low_exact:=true
 for r in rows:
  if r.web_profile:low_exact=low_exact and r.old12==r.new12 and r.old22==r.new22
  else:native_strict=native_strict and r.old12==r.new12 and int(r.new22.lost)==0 and int(r.new22.gained)==0 and int(r.new22.changed)==0 and int(r.new22.common)>0
 for r in density:
  if r.web_profile:low_exact=low_exact and r.old_packet_sha==r.new_packet_sha and r.old==r.new and int(r.same12.lost)+int(r.same12.gained)+int(r.same12.changed)+int(r.same22.lost)+int(r.same22.gained)+int(r.same22.changed)+int(r.same32.lost)+int(r.same32.gained)+int(r.same32.changed)==0
  else:
   native_strict=native_strict and int(r.same12.lost)+int(r.same12.gained)+int(r.same12.changed)+int(r.same22.lost)+int(r.same22.changed)==0 and int(r.same22.gained)>0
   for k in ["12","22","32","37"]:native_strict=native_strict and int(r.new[k])>=int(r.old[k])
 var passed:bool=valid and flags and native_strict and low_exact
 print("SWISS STABLE GRASS PREFIX SOURCE "+JSON.stringify({"scope":"actual source plan only, explicit native and low/Web CPU densities; no game/render","source_valid":valid and flags,"native_strict":native_strict,"low_exact_fallback":low_exact,"pass":passed,"rows":rows,"density":density}))
 landmarks.free();world.free();quit(0 if passed else 1)
