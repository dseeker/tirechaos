extends SceneTree
## Separate non-shipping capacity/selection study. Actual original low
## source planner, exact duplicated candidate generation verified against
## all original ordered packets. No actual Web export, game or GPU.
const CAP:=600
const RAD:=22.
func _initialize()->void:call_deferred("run")
func clipped(a:Dictionary,p:Vector2,radius:float)->Dictionary:
 var out:Dictionary={}
 for id:String in a:
  var q:Vector2=a[id].p
  if q.distance_to(p)<=radius:out[id]=a[id]
 return out
func compare(a:Dictionary,b:Dictionary,p:Vector2,q:Vector2,radius:float)->Dictionary:
 var common:=0;var lost:=0;var gained:=0;var changed:=0
 for id:String in a:
  var pt:Vector2=a[id].p
  if pt.distance_to(p)>radius or pt.distance_to(q)>radius:continue
  if not b.has(id):lost+=1
  else:
   common+=1
   if a[id].pose!=b[id].pose:changed+=1
 for id:String in b:
  var pt:Vector2=b[id].p
  if pt.distance_to(p)<=radius and pt.distance_to(q)<=radius and not a.has(id):gained+=1
 return {"common":common,"lost":lost,"gained":gained,"changed":changed}
func actual_original(landmarks:SwissLandmarks,world:SwissTerrain,p:Vector2)->Array[Transform3D]:
 landmarks.grass_stable_prefix=false;landmarks._start_grass(Vector3(p.x,world.height(p.x,p.y),p.y))
 for key in landmarks.grass_pending_cells:
  landmarks._grass_cell(key,CAP,true)
  if landmarks.grass_pending_transforms.size()>=CAP:break
 return landmarks.grass_pending_transforms.duplicate()
func source_pool(landmarks:SwissLandmarks,world:SwissTerrain,p:Vector2,fixed:bool,cap:int)->Dictionary:
 # Exact original low source candidate generation, here retaining stable
 # symbolic cell and candidate-prefix IDs. Actual original ordered pose
 # equivalence is checked for each tested source center before study.
 landmarks._start_grass(Vector3(p.x,world.height(p.x,p.y),p.y))
 var out:Dictionary={};var poses:Array[Transform3D]=[];var start:=Time.get_ticks_usec()
 for k in landmarks.grass_pending_cells:
  var r:=RandomNumberGenerator.new();r.seed=posmod(k.x*73856093+k.y*19349663+48397,2147483647)
  var d:float=(Vector2(k)*6.+Vector2(3,3)).distance_to(p)
  var attempts:=16 if d<16. else (10 if d<28. else 4)
  if fixed and d<28.:attempts=16
  for i in attempts:
   var q:=Vector2(k)*6.+Vector2(r.randf_range(.15,5.85),r.randf_range(.15,5.85))
   var scale:=r.randf_range(.70,1.42);var yaw:=r.randf()*TAU;var chance:=r.randf()
   if landmarks.mature_visual:scale*=.30/maxf(.05,landmarks.grass_mesh.get_aabb().size.y)
   if q.distance_to(p)>37.:continue
   var y:=world.height(q.x,q.y)
   if world.outside_map(Vector3(q.x,y,q.y)):continue
   if world.surface_kind(q.x,q.y)!="GRASS" or world.normal_at(q.x,q.y).y<.83 or not landmarks._building_clear(q):continue
   var alt:=world.altitude_m(y)
   if chance>lerpf(.88,.16,smoothstep(1650.,2200.,alt)):continue
   var basis:=Basis(Vector3.UP,yaw).scaled(Vector3.ONE*scale)
   var t:=Transform3D(basis,Vector3(q.x,y+.015,q.y)-basis*landmarks.grass_anchor)
   var actual_root:=t.origin+t.basis*landmarks.grass_anchor
   var id:="%d:%d:%d"%[k.x,k.y,i]
   out[id]={"p":Vector2(actual_root.x,actual_root.z),"pose":t};poses.append(t)
   if out.size()>=cap:break
  if out.size()>=cap:break
 return {"roots":out,"poses":poses,"time_ms":float(Time.get_ticks_usec()-start)/1000.}
func single_pass_union(landmarks:SwissLandmarks,world:SwissTerrain,p:Vector2)->Dictionary:
 # Nonshipping study optimization: original low baseline and canonical
 # visible field generated together, not two complete source passes.
 # Preserve old accepted order, exact stable IDs and original RNG draws.
 landmarks._start_grass(Vector3(p.x,world.height(p.x,p.y),p.y))
 var old:Dictionary={};var visible:Dictionary={};var poses:Array[Transform3D]=[];var start:=Time.get_ticks_usec();var queried:=0;var generated:=0
 for k in landmarks.grass_pending_cells:
  var d:float=(Vector2(k)*6.+Vector2(3,3)).distance_to(p)
  if old.size()>=CAP and d>=28.:break
  var r:=RandomNumberGenerator.new();r.seed=posmod(k.x*73856093+k.y*19349663+48397,2147483647)
  var old_attempts:=16 if d<16. else (10 if d<28. else 4)
  var attempts:=16 if d<28. else old_attempts
  for i in attempts:
   var q:=Vector2(k)*6.+Vector2(r.randf_range(.15,5.85),r.randf_range(.15,5.85))
   var scale:=r.randf_range(.70,1.42);var yaw:=r.randf()*TAU;var chance:=r.randf();generated+=1
   var old_eligible:=i<old_attempts and old.size()<CAP
   # Conservative exact source coordinate test; actual reconstructed
   # root is checked again after transform. The .01m margin cannot omit
   # a root whose floating-point transform reconstruction crosses 22m.
   var potentially_visible:=q.distance_to(p)<=RAD+.01
   if not old_eligible and not potentially_visible:continue
   if landmarks.mature_visual:scale*=.30/maxf(.05,landmarks.grass_mesh.get_aabb().size.y)
   if q.distance_to(p)>37.:continue
   queried+=1
   var y:=world.height(q.x,q.y)
   if world.outside_map(Vector3(q.x,y,q.y)):continue
   if world.surface_kind(q.x,q.y)!="GRASS" or world.normal_at(q.x,q.y).y<.83 or not landmarks._building_clear(q):continue
   var alt:=world.altitude_m(y)
   if chance>lerpf(.88,.16,smoothstep(1650.,2200.,alt)):continue
   var basis:=Basis(Vector3.UP,yaw).scaled(Vector3.ONE*scale)
   var t:=Transform3D(basis,Vector3(q.x,y+.015,q.y)-basis*landmarks.grass_anchor)
   var root:=t.origin+t.basis*landmarks.grass_anchor;var point:=Vector2(root.x,root.z)
   var id:="%d:%d:%d"%[k.x,k.y,i];var entry:={"p":point,"pose":t}
   if old_eligible:old[id]=entry;poses.append(t)
   if point.distance_to(p)<=RAD:visible[id]=entry
 var union:=old.duplicate();union.merge(visible,false)
 return {"old":old,"visible":visible,"union":union,"poses":poses,"time_ms":float(Time.get_ticks_usec()-start)/1000.,"source_queries":queried,"rng_candidates":generated}
func select_capacity(old:Dictionary,full:Dictionary,p:Vector2,cap:int,prior:Dictionary={},previous:=Vector2.INF)->Dictionary:
 # Study only: protect original current visible roots, then keep genuinely
 # shared previous roots by stable world cell:index ID, then full stable
 # canonical visible field, then existing original farther rows. No new
 # source seeds, no density reduction inside original visible radius.
 var start:=Time.get_ticks_usec();var selected:=clipped(old,p,RAD);var mandatory_old:=selected.size()
 var carry:Dictionary={}
 if previous.is_finite():
  for id:String in prior:
   var point:Vector2=prior[id].p
   if full.has(id) and point.distance_to(previous)<=RAD and point.distance_to(p)<=RAD and not selected.has(id):carry[id]=full[id]
 var priority:Array=carry.keys();priority.sort_custom(func(a,b):
  var da:=Vector2(carry[a].p).distance_squared_to(p);var db:=Vector2(carry[b].p).distance_squared_to(p)
  return str(a)<str(b) if da==db else da<db)
 var dropped_carry:=0
 for id:String in priority:
  if selected.size()>=cap:dropped_carry+=1;continue
  selected[id]=carry[id]
 var visible:=clipped(full,p,RAD)
 var ids:Array=visible.keys();ids.sort() # stable world cell:index IDs, never random by eye
 for id:String in ids:
  if selected.size()>=cap:break
  if not selected.has(id):selected[id]=visible[id]
 for id:String in old:
  if selected.size()>=cap:break
  if not selected.has(id):selected[id]=old[id]
 return {"roots":selected,"mandatory_old":mandatory_old,"carry":carry.size(),"dropped_carry":dropped_carry,"canonical_missing":visible.size()-clipped(selected,p,RAD).size(),"select_ms":float(Time.get_ticks_usec()-start)/1000.}
func missing(a:Dictionary,b:Dictionary)->int:
 var count:=0
 for id:String in a:
  if not b.has(id) or a[id].pose!=b[id].pose:count+=1
 return count
func run()->void:
 var world:=SwissTerrain.new()
 for i in SwissTerrain.POND_LOCS.size():
  var p:Vector2=SwissTerrain.POND_LOCS[i]
  world.ponds.append({"center":p,"radius":22. if i==3 else 24.,"depth":.38,"level":SwissTerrain.DEM.height(p.x,p.y)-.30})
 var landmarks:=SwissLandmarks.new();landmarks.world=world;landmarks._configure_grass()
 var rows:Array[Dictionary]=[];var centers:Array[Dictionary]=[];var exact:=true;var loop_rows:Array[Dictionary]=[]
 for site in [Vector2(4400,500),Vector2(2230,4570),world.local_from_lv95(SwissTerrain.VALLEYS[0].lv95),world.local_from_lv95(SwissTerrain.VALLEYS[5].lv95)]:
  var p:Vector2=site;var plans:Array[Dictionary]=[]
  for offset in [Vector2.ZERO,Vector2(15,0),Vector2(-15,0),Vector2(0,15),Vector2(0,-15),Vector2(11,11)]:
   var q:Vector2=p+offset;var actual:=actual_original(landmarks,world,q);var old:=source_pool(landmarks,world,q,false,CAP);var full:=source_pool(landmarks,world,q,true,10000)
   exact=exact and actual==old.poses and missing(old.roots,full.roots)==0
   var old22:=clipped(old.roots,q,RAD);var full22:=clipped(full.roots,q,RAD);var union:Dictionary=old.roots.duplicate();union.merge(full22,false)
   var one:=single_pass_union(landmarks,world,q);var one_exact:bool=one.poses==actual and one.old==old.roots and one.visible==full22 and one.union==union;exact=exact and one_exact
   var center:={"center":[q.x,q.y],"old12":clipped(old.roots,q,12.).size(),"old22":old22.size(),"full12":clipped(full.roots,q,12.).size(),"full22":full22.size(),"full37":full.roots.size(),"old_plus_full22_union":union.size(),"old_ms":old.time_ms,"full_ms":full.time_ms,"single_pass_ms":one.time_ms,"single_pass_exact":one_exact,"single_pass_source_queries":one.source_queries,"single_pass_rng_candidates":one.rng_candidates}
   for cap in [600,640,736,768]:
    var s:=select_capacity(old.roots,full.roots,q,cap);center["cap%d"%cap]={"count":s.roots.size(),"full22_missing":s.canonical_missing,"old_all_missing":missing(old.roots,s.roots),"old12_missing":missing(clipped(old.roots,q,12.),s.roots),"old22_missing":missing(old22,s.roots),"select_ms":s.select_ms}
   centers.append(center);plans.append({"p":q,"old":old.roots,"full":full.roots})
  for i in range(1,plans.size()):
   var a:=plans[0];var b:=plans[i];var q:Vector2=b.p
   var mandatory:=clipped(b.old,q,RAD);mandatory.merge(clipped(clipped(a.old,p,RAD),q,RAD),false)
   var row:={"center":[p.x,p.y],"shift":[q.x-p.x,q.y-p.y],"old22":compare(a.old,b.old,p,q,RAD),"full22":compare(a.full,b.full,p,q,RAD),"must_preserve_old22_and_prior_overlap":mandatory.size()}
   for cap in [600,640,736,768]:
    var s:=select_capacity(a.old,a.full,p,cap);var t:=select_capacity(b.old,b.full,q,cap,s.roots,p)
    row["cap%d"%cap]={"shared12":compare(s.roots,t.roots,p,q,12.),"shared22":compare(s.roots,t.roots,p,q,RAD),"dropped_carry":t.dropped_carry,"old12_missing":missing(clipped(b.old,q,12.),t.roots),"old22_missing":missing(clipped(b.old,q,RAD),t.roots),"old_all_missing":missing(b.old,t.roots),"count":t.roots.size(),"canonical22_missing":t.canonical_missing}
   rows.append(row)
  # Sequential closed route, same source centers (not an actual tire run).
  for cap in [600,640,736,768]:
   var prior:Dictionary={};var previous:=Vector2.INF
   for idx:int in [0,1,3,5,2,4,0]:
    var a:=plans[idx];var q:Vector2=a.p;var s:=select_capacity(a.old,a.full,q,cap,prior,previous)
    if previous.is_finite():loop_rows.append({"cap":cap,"center":[q.x,q.y],"shared22":compare(prior,s.roots,previous,q,RAD),"dropped_carry":s.dropped_carry,"old12_missing":missing(clipped(a.old,q,12.),s.roots),"old22_missing":missing(clipped(a.old,q,RAD),s.roots),"count":s.roots.size(),"canonical22_missing":s.canonical_missing})
    prior=s.roots;previous=q
 var evidence:=exact;var full_over:=0;var union_over:=0
 for c in centers:
  full_over+=int(c.full22>CAP);union_over+=int(c.old_plus_full22_union>CAP)
  evidence=evidence and int(c.cap736.old_all_missing)==0 and int(c.cap736.full22_missing)==0 and int(c.cap736.count)<=736 and int(c.cap600.old12_missing)==0 and int(c.cap600.old22_missing)==0
 for r in rows:
  evidence=evidence and int(r.cap736.shared22.lost)+int(r.cap736.shared22.gained)+int(r.cap736.shared22.changed)==0 and int(r.cap736.old_all_missing)==0 and int(r.cap736.canonical22_missing)==0
 for r in loop_rows:
  if int(r.cap)==736:evidence=evidence and int(r.shared22.lost)+int(r.shared22.gained)+int(r.shared22.changed)==0 and int(r.canonical22_missing)==0 and int(r.old22_missing)==0
 evidence=evidence and full_over>0 and union_over==centers.size()
 print("SWISS LOW CAPACITY STUDY "+JSON.stringify({"scope":"actual source plan only; nonshipping capacity study, no game/renderer","ordered_original_exact":exact,"observations_valid":evidence,"actual_source_mesh_faces":landmarks.grass_faces,"full_over_600_centers":full_over,"union_over_600_centers":union_over,"rows":rows,"centers":centers,"loop_rows":loop_rows}))
 landmarks.free();world.free();quit(0 if evidence else 1)
