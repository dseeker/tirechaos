extends SceneTree
## Actual immutable terrain/landcover and exact original independent
## blade source records. Uses previous verified exact query caches only.
## Source demand upper bound excludes live scene occupancy/legacy flora;
## actual prior source camera/tire positions, not a loaded moving scene.
func _initialize()->void:call_deferred("run")
const BINS:=[0.,2.,4.,6.,8.,10.,12.,16.,22.,30.,44.,65.,82.]
func make_cells(grass:RegionalOpenGrass,eco:RegionalGroundEcology,centers:Array[Vector2],layer:int)->Dictionary:
 var size:=eco._stable_size(layer);var radius:=eco._stable_load_radius(layer)
 # Low close field includes a separate actual tire guard if tire and eye
 # coincide; this additional demand is reported, not activated.
 if eco.low and layer==2:radius=maxf(radius,RegionalGroundEcology.TIRE_CLOSE_GUARD_M)
 var wanted:Dictionary={}
 for p in centers:
  var a:=eco._key(p-Vector2.ONE*radius,size);var b:=eco._key(p+Vector2.ONE*radius,size)
  for x in range(a.x,b.x+1):
   for z in range(a.y,b.y+1):
    var k:=Vector2i(x,z)
    if eco._stable_cell_center(k,layer).distance_to(p)<=radius:wanted[k]=true
 var cells:Dictionary={}
 for k in wanted:
  var records:=grass.records(k,layer,size);var points:=PackedVector2Array();var ranks:=PackedFloat32Array()
  for d in records:points.append(d.p);ranks.append(float(d.rank))
  cells[k]={"points":points,"ranks":ranks,"count":records.size()}
 return cells
func sum_cells(set:Dictionary,cells:Dictionary)->int:
 var n:=0
 for k in set:n+=int(cells[k].count)
 return n
func bin_index(d:float)->int:
 for i in range(BINS.size()-1):
  if d<BINS[i+1]:return i
 return -1
func plan(eco:RegionalGroundEcology,cells:Array[Dictionary],center:Vector2)->Dictionary:
 var layers:Array[Dictionary]=[];var required:Array[Dictionary]=[];var load_sets:Array[Dictionary]=[];var bins:Array[Dictionary]=[]
 for i in range(BINS.size()-1):bins.append({"roots":[0,0,0],"visible":[0,0,0],"alive_area":[0.,0.,0.],"sqrt_area":[0.,0.,0.]})
 for layer in 3:
  var size:=eco._stable_size(layer);var load_radius:=eco._stable_load_radius(layer);var fade:=eco._stable_ranges(layer)
  var guard:=maxf(12.,fade.y);var req:Dictionary={};var load:Dictionary={};var guard_conservative:Dictionary={};var tire:Dictionary={};var near_count:=0;var visible_count:=0;var fully_visible:=0
  for k in cells[layer]:
   var cell:Dictionary=cells[layer][k];var dist:=eco._stable_cell_center(k,layer).distance_to(center)
   if dist<=load_radius:load[k]=true
   if dist<=guard+size*.707107:guard_conservative[k]=true
   if eco.low and layer==2 and dist<=RegionalGroundEcology.TIRE_CLOSE_GUARD_M:tire[k]=true
   var points:PackedVector2Array=cell.points;var ranks:PackedFloat32Array=cell.ranks;var needed:=false
   for i in points.size():
    var d:=points[i].distance_to(center)
    if d<=guard:needed=true
    if d<=12.:near_count+=1
    var b:=bin_index(d)
    if b<0:continue
    bins[b].roots[layer]+=1
    var remain:=1.-smoothstep(fade.x,fade.y,d)
    var alive:=smoothstep(ranks[i]*.60,ranks[i]*.60+.40,remain)
    # Actual shader scales width and height by this same radial alive.
    # Normalized area proxy only; no GPU/eye-near suppression/lighting.
    bins[b].alive_area[layer]+=alive*alive;bins[b].sqrt_area[layer]+=alive
    if alive>.001:bins[b].visible[layer]+=1;visible_count+=1
    if alive>.999:fully_visible+=1
   if needed:req[k]=true
  required.append(req);load_sets.append(load)
  layers.append({"layer":layer,"fade":[fade.x,fade.y],"size":size,"load_radius":load_radius,"priority_radius":eco._stable_priority_radius(layer),"req_cells":req.size(),"req_roots":sum_cells(req,cells[layer]),"conservative_guard_cells":guard_conservative.size(),"conservative_guard_roots":sum_cells(guard_conservative,cells[layer]),"load_cells":load.size(),"load_roots":sum_cells(load,cells[layer]),"near12_actual_roots":near_count,"shader_alive_roots":visible_count,"shader_fully_alive_roots":fully_visible,"coincident_low_tire_guard_roots":sum_cells(tire,cells[layer])})
 var cap:=eco._stable_global_limit();var need_i:=0;var need_t:=0;var full_i:=0;var full_t:=0
 for layer in 3:
  var reserve:=eco._stable_minimum_reserve(layer);var face:=3 if eco.low or layer==0 else 5
  need_i+=maxi(int(layers[layer].req_roots),reserve.x);need_t+=maxi(int(layers[layer].req_roots)*face,reserve.y)
  full_i+=maxi(int(layers[layer].load_roots),reserve.x);full_t+=maxi(int(layers[layer].load_roots)*face,reserve.y)
 for i in bins.size():
  var area:float=PI*(BINS[i+1]*BINS[i+1]-BINS[i]*BINS[i]);var b:=bins[i];b["distance"]=[BINS[i],BINS[i+1]];b["weighted_area_density"]=float(b.alive_area[0]+b.alive_area[1]+b.alive_area[2])/area;b["sqrt_area_density"]=float(b.sqrt_area[0]+b.sqrt_area[1]+b.sqrt_area[2])/area
 return {"center":[center.x,center.y],"layers":layers,"required":required,"load_sets":load_sets,"minimum_visible_plus_near_reserve":[need_i,need_t],"full_requested_plus_reserve":[full_i,full_t],"cap":[cap.x,cap.y],"visible_budget_fits":need_i<=cap.x and need_t<=cap.y,"full_load_budget_fits":full_i<=cap.x and full_t<=cap.y,"bins":bins}
func close_microbuckets(cells:Dictionary,size:float)->Dictionary:
 var out:Dictionary={}
 for key in cells:
  var cell:Dictionary=cells[key];var points:PackedVector2Array=cell.points
  for i in points.size():
   var p:=points[i];var sub:=Vector2i((p/size).floor())
   if not out.has(sub):out[sub]=PackedVector2Array()
   var a:PackedVector2Array=out[sub];a.append(p);out[sub]=a
 return out
func micro_demand(buckets:Dictionary,p:Vector2,radius:float)->Dictionary:
 var count:=0;var cells:=0;var exact_points:=0
 for key in buckets:
  var points:PackedVector2Array=buckets[key];var need:=false
  for q in points:
   if q.distance_to(p)<=radius:need=true;exact_points+=1
  if need:count+=points.size();cells+=1
 return {"radius":radius,"bucket_count":cells,"packed_roots":count,"point_only_roots":exact_points}
func exact_partition_witness(grass:RegionalOpenGrass,key:Vector2i,size:float)->Dictionary:
 var records:=grass.records(key,2,4.);var groups:Dictionary={}
 for i in records.size():
  var d:Dictionary=records[i];var p:Vector2=d.p;var sub:=Vector2i((p/size).floor())
  if not groups.has(sub):groups[sub]=[]
  groups[sub].append({"index":i,"packet":d})
 var reunited:Array[Dictionary]=[];reunited.resize(records.size())
 for sub in groups:
  for item in groups[sub]:reunited[int(item.index)]=item.packet
 var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(var_to_bytes(records))
 return {"exact_full_packets":records==reunited,"count":records.size(),"subbuckets":groups.size(),"original_packet_sha":h.finish().hex_encode()}
func close_parent_buckets(cells:Dictionary)->Dictionary:
 # Immutable original parent key + original index. No source reseeding.
 var buckets:Dictionary={}
 for parent:Vector2i in cells:
  var points:PackedVector2Array=cells[parent].points
  for i in points.size():
   var p:=points[i];var sub:=Vector2i((p/2.).floor());var key:=Vector4i(parent.x,parent.y,sub.x,sub.y)
   if not buckets.has(key):buckets[key]={"parent":parent,"sub":sub,"indices":PackedInt32Array(),"points":PackedVector2Array()}
   var b:Dictionary=buckets[key];var idx:PackedInt32Array=b.indices;var pts:PackedVector2Array=b.points
   idx.append(i);pts.append(p);b.indices=idx;b.points=pts;buckets[key]=b
 return buckets
func other_required_budget(eco:RegionalGroundEcology,cells:Array[Dictionary],center:Vector2)->Vector2i:
 var count:=0;var tris:=0
 for layer in [0,1]:
  var radius:=maxf(12.,eco._stable_ranges(layer).y);var roots:=0;var face:=3 if eco.low or layer==0 else 5
  for k in cells[layer]:
   if eco._stable_cell_center(k,layer).distance_to(center)>radius+eco._stable_size(layer)*.707107:continue
   for p:Vector2 in cells[layer][k].points:
    if p.distance_to(center)<=radius:roots+=int(cells[layer][k].count);break
  var reserve:=eco._stable_minimum_reserve(layer);count+=maxi(roots,reserve.x);tris+=maxi(roots*face,reserve.y)
 return Vector2i(count,tris)
func select_parent_packet(buckets:Dictionary,center:Vector2,budget:int,prior:Dictionary,sticky:bool=false)->Dictionary:
 var started:=Time.get_ticks_usec();var selected:Dictionary={};var optional:Array[Dictionary]=[];var count:=0;var mandatory:=0
 for id:Vector4i in buckets:
  var b:Dictionary=buckets[id];var sub:Vector2i=b.sub
  if (Vector2(sub)*2.+Vector2.ONE).distance_to(center)>14.+1.415:continue
  var closest:=INF
  for p:Vector2 in b.points:closest=minf(closest,p.distance_to(center))
  if closest<=12.:
   selected[id]=true;count+=b.indices.size();mandatory+=b.indices.size()
  elif closest<=14.:
   # Prefer actual nearer prefetch then retain prior bucket within small
   # hysteresis bias, deterministic world parent/sub key tie-break.
   optional.append({"id":id,"priority":closest-((100. if sticky else .5) if prior.has(id) else 0.)})
 optional.sort_custom(func(a,b):
  if float(a.priority)==float(b.priority):return str(a.id)<str(b.id)
  return a.priority<b.priority)
 for d in optional:
  var n:int=buckets[d.id].indices.size()
  if count+n>budget:continue
  selected[d.id]=true;count+=n
 var parents:Dictionary={};var roots:Dictionary={}
 for id in selected:
  var b:Dictionary=buckets[id]
  if not parents.has(b.parent):parents[b.parent]=PackedInt32Array()
  var idx:PackedInt32Array=parents[b.parent];idx.append_array(b.indices);parents[b.parent]=idx
 for k in parents:
  var idx:PackedInt32Array=parents[k];idx.sort();parents[k]=idx
 var allocation_ms:=float(Time.get_ticks_usec()-started)/1000.;started=Time.get_ticks_usec()
 # QA map is deliberately separate; production need not materialize it.
 for id in selected:
  var b:Dictionary=buckets[id]
  for j in b.indices.size():roots[Vector3i(b.parent.x,b.parent.y,b.indices[j])]=b.points[j]
 return {"selected":selected,"parents":parents,"roots":roots,"count":count,"mandatory":mandatory,"fits":count<=budget and mandatory<=budget,"allocation_ms":allocation_ms,"qa_root_map_ms":float(Time.get_ticks_usec()-started)/1000.}
func source_visible_missing(buckets:Dictionary,selected:Dictionary,center:Vector2,radius:float)->int:
 var n:=0
 for id:Vector4i in buckets:
  if selected.has(id):continue
  var b:Dictionary=buckets[id];var sub:Vector2i=b.sub
  if (Vector2(sub)*2.+Vector2.ONE).distance_to(center)>radius+1.415:continue
  for p:Vector2 in b.points:
   if p.distance_to(center)<=radius:n+=1
 return n
func parent_packet_study(eco:RegionalGroundEcology,cells:Array[Dictionary],centers:Array[Vector2],sticky:bool=false,flora_count:int=0,flora_tris:int=0)->Dictionary:
 var buckets:=close_parent_buckets(cells[2]);var path:Array[Vector2]=[]
 for i in centers.size():
  if i==0:path.append(centers[i]);continue
  var a:=centers[i-1];var b:=centers[i];var steps:=maxi(1,ceili(a.distance_to(b)/2.))
  for j in range(1,steps+1):path.append(a.lerp(b,float(j)/steps))
 var prior:Dictionary={};var prev:=Vector2.INF;var rows:Array[Dictionary]=[];var lim:=eco._stable_global_limit();var face:=3 if eco.low else 5
 for p in path:
  var other:=other_required_budget(eco,cells,p)
  var budget:=mini(lim.x-other.x-flora_count,floori(float(lim.y-other.y-flora_tris)/float(face)))
  var select_start:=Time.get_ticks_usec();var s:=select_parent_packet(buckets,p,budget,prior.selected if not prior.is_empty() else {},sticky);var select_ms:=float(Time.get_ticks_usec()-select_start)/1000.
  var count:int=s.count;var changed_parents:=0;var added_parents:=0;var removed_parents:=0;var upload_roots:=0;var before_sync_visible_missing:=0;var common:=0;var lost:=0;var gained:=0;var min_slots:=0
  if prior.is_empty():
   added_parents=s.parents.size();upload_roots=count;min_slots=count
  else:
   before_sync_visible_missing=source_visible_missing(buckets,prior.selected,p,10.)
   for k in s.parents:
    if not prior.parents.has(k):added_parents+=1;upload_roots+=int(s.parents[k].size());min_slots+=int(s.parents[k].size())
    elif prior.parents[k]!=s.parents[k]:
     changed_parents+=1;upload_roots+=int(s.parents[k].size())
     var a:PackedInt32Array=prior.parents[k];var b:PackedInt32Array=s.parents[k]
     for i in b.size():
      if i>=a.size() or a[i]!=b[i]:min_slots+=1
   for k in prior.parents:
    if not s.parents.has(k):removed_parents+=1
   for id:Vector3i in prior.roots:
    var q:Vector2=prior.roots[id]
    if q.distance_to(prev)>12. or q.distance_to(p)>12.:continue
    if not s.roots.has(id):lost+=1
    else:common+=1
   for id:Vector3i in s.roots:
    var q:Vector2=s.roots[id]
    if q.distance_to(prev)<=12. and q.distance_to(p)<=12. and not prior.roots.has(id):gained+=1
  var post_visible_missing:=source_visible_missing(buckets,s.selected,p,12.)
  var headroom:=Vector2i(lim.x-other.x-flora_count-count,lim.y-other.y-flora_tris-count*face)
  var mandatory_headroom:=Vector2i(lim.x-other.x-int(s.mandatory),lim.y-other.y-int(s.mandatory)*face)
  rows.append({"center":[p.x,p.y],"shift":0.0 if not prev.is_finite() else prev.distance_to(p),"close_budget":budget,"mandatory":s.mandatory,"selected":count,"parents":s.parents.size(),"fits":s.fits,"headroom_after_other_visible_reserve":[headroom.x,headroom.y],"before_sync_visible10_missing":before_sync_visible_missing,"post_sync_near12_missing":post_visible_missing,"shared12_common":common,"shared12_lost":lost,"shared12_gained":gained,"changed_parents":changed_parents,"added_parents":added_parents,"removed_parents":removed_parents,"potential_upload_roots":upload_roots,"potential_setter_calls":upload_roots*2,"potential_transform_custom_bytes":upload_roots*64,"theoretical_ordered_changed_slots":min_slots,"theoretical_slot_setters":min_slots*2,"mandatory_headroom_before_flora":[mandatory_headroom.x,mandatory_headroom.y],"source_select_ms":select_ms,"allocation_ms":s.allocation_ms,"qa_root_map_ms":s.qa_root_map_ms})
  prior=s;prev=p
 return {"scope":"source-only interpolation <=2m along prior actual tire positions; hypothetical eye center, no actual scene/camera timing","sticky":sticky,"flora_count_stress":flora_count,"flora_triangle_stress":flora_tris,"rows":rows}
func test_source(profile:RegionalTerrainScale,art:RegionalLandcoverArt,centers:Array[Vector2],low:bool,label:String)->Dictionary:
 var world:=MountainWorld.new();world.regional_profile=profile;world.biome=profile.stage
 var geo:=RegionalUplandLandscape.new();geo.profile=profile;geo.stage=profile.stage;geo.landcover=art
 var eco:=RegionalGroundEcology.new();eco.geo=geo;eco.world=world;eco.profile=profile;eco.stage=profile.stage;eco.low=low;eco.open_grass_enabled=true;eco.stable_stream=true
 eco.fine_noise.seed=81917+profile.stage*797;eco.fine_noise.frequency=.19;eco.fine_noise.fractal_octaves=2
 var grass:=RegionalOpenGrass.new();grass.eco=eco;grass.world=world;grass.profile=profile;grass.geo=geo;grass.stage=profile.stage;grass.low=low;grass.corner_cache_active=true;grass.habitat_cache_active=true;grass.habitat_source_id=art.get_instance_id()
 var cells:Array[Dictionary]=[];var start:=Time.get_ticks_usec()
 for layer in 3:cells.append(make_cells(grass,eco,centers,layer))
 var generation_ms:=float(Time.get_ticks_usec()-start)/1000.;var rows:Array[Dictionary]=[];var shared:Array[Dictionary]=[];var prior:Dictionary={};var prior_center:=Vector2.INF
 var micro2:=close_microbuckets(cells[2],2.);var micro1:=close_microbuckets(cells[2],1.);var exact_witness:=exact_partition_witness(grass,eco._key(centers[0],4.),2.)
 var total_parent_roots:=0;var total_micro2_roots:=0;var total_micro1_roots:=0
 for k in cells[2]:total_parent_roots+=int(cells[2][k].count)
 for k in micro2:total_micro2_roots+=micro2[k].size()
 for k in micro1:total_micro1_roots+=micro1[k].size()
 for p in centers:
  var a:=plan(eco,cells,p)
  var others_i:=0;var others_t:=0
  for layer in [0,1]:
   var reserve:=eco._stable_minimum_reserve(layer);var face:=3 if eco.low or layer==0 else 5
   others_i+=maxi(int(a.layers[layer].req_roots),reserve.x);others_t+=maxi(int(a.layers[layer].req_roots)*face,reserve.y)
  var reserve:=eco._stable_minimum_reserve(2);var face:=3 if eco.low else 5;var lim:=eco._stable_global_limit();var micro:Array[Dictionary]=[]
  for size in [2.,1.]:
   var buckets:=micro2 if size==2. else micro1
   for radius:float in [12.,14.,16.]:
    var d:=micro_demand(buckets,p,radius);d["subcell_m"]=size
    d["total_with_other_required_reserve"]=[others_i+maxi(int(d.packed_roots),reserve.x),others_t+maxi(int(d.packed_roots)*face,reserve.y)]
    d["point_only_total_with_other_required_reserve"]=[others_i+maxi(int(d.point_only_roots),reserve.x),others_t+maxi(int(d.point_only_roots)*face,reserve.y)]
    d["fits"] = int(d.total_with_other_required_reserve[0])<=lim.x and int(d.total_with_other_required_reserve[1])<=lim.y
    micro.append(d)
  a["close_microbucket_study"]=micro
  if prior_center.is_finite():
   var overlap:=[0,0,0];var retained_cells:=[0,0,0];var union_roots:=[0,0,0]
   for layer in 3:
    var before:Dictionary=prior.required[layer];var after:Dictionary=a.required[layer];var union:=before.duplicate();union.merge(after,false)
    union_roots[layer]=sum_cells(union,cells[layer])
    for key in before:
     if after.has(key):retained_cells[layer]+=1
    # Same exact source points in overlapping physical circles; no live
    # allocation or actual camera movement in this source-only gate.
    for key in union:
     for root:Vector2 in cells[layer][key].points:
      if root.distance_to(prior_center)<=12. and root.distance_to(p)<=12.:overlap[layer]+=1
   shared.append({"distance":prior_center.distance_to(p),"canonical_shared12":overlap,"required_cell_overlap":retained_cells,"required_union_roots":union_roots})
  prior=a;prior_center=p;var row:=a.duplicate();row.erase("required");row.erase("load_sets");rows.append(row)
 var packet_study:=parent_packet_study(eco,cells,centers) if profile is IrishMappedTerrain and not low else {}
 var sticky_study:=parent_packet_study(eco,cells,centers,true) if profile is IrishMappedTerrain and not low else {}
 # Actual prior authored Highland witnessed 300 heather and 498076
 # additional triangles relative to all-blade counts; +1500 conservative
 # base triangles is a stress reserve, not actual named Irish flora.
 var flora_study:=parent_packet_study(eco,cells,centers,true,300,499576) if profile is IrishMappedTerrain and not low else {}
 var out:={"source":label,"parent_partial_packet_study":packet_study,"parent_sticky_packet_study":sticky_study,"parent_flora_stress_study":flora_study,"low":low,"source_cell_counts":[cells[0].size(),cells[1].size(),cells[2].size()],"source_record_generation_ms":generation_ms,"exact_partition_witness":exact_witness,"partition_counts_exact":total_parent_roots==total_micro2_roots and total_parent_roots==total_micro1_roots,"parent_roots":total_parent_roots,"micro2_cells":micro2.size(),"micro1_cells":micro1.size(),"source_queries":grass.exact_root_queries,"rows":rows,"shared":shared}
 grass.eco=null;grass.world=null;grass.geo=null;eco.world=null;eco.geo=null;eco.free();world.targets.free();world.debris.free();world.free();geo.free();return out
func run()->void:
 var authored:=RegionalTerrainScale.new();authored.configure(1);var art:=RegionalLandcoverArt.new();art.configure(authored)
 var named:=IrishMappedTerrain.new();named.configure(0)
 if not named.loaded:printerr("actual mapped source unavailable");quit(2);return
 var mapped_art:=IrishMappedLandcoverArt.new();mapped_art.configure(named)
 var irish:=IrishRegionalTerrain.new();irish.configure(0);var irish_art:=RegionalLandcoverArt.new();irish_art.configure(irish)
 var h:Array[Vector2]=[Vector2(1636.88330078125,-525.920837402344),Vector2(1638.9560546875,-526.473266601562),Vector2(1641.76013183594,-525.724060058594)]
 var m:Array[Vector2]=[Vector2(-12.1003656387329,.190836817026138),Vector2(-13.9201927185059,3.6928608417511),Vector2(-16.1358222961426,8.00443267822266),Vector2(-18.5479736328125,12.7889556884766),Vector2(-20.305456161499,16.6319980621338)]
 var a:=test_source(authored,art,h,false,"authored Highland actual prior native eye source coordinates")
 var b:=test_source(named,mapped_art,m,false,"named mapped Irish actual prior solver tire coordinates, not eye")
 var c:=test_source(authored,art,h,true,"authored Highland same source coordinates, explicit low CPU profile")
 var i:Array[Vector2]=[Vector2(-11.8501930236816,1.48040735721588),Vector2(-7.04404306411743,3.66969633102417),Vector2(-1.25550985336304,3.69227480888367)]
 var d:=test_source(irish,irish_art,i,false,"authored Irish actual prior native eye source coordinates")
 var e:=test_source(irish,irish_art,i,true,"authored Irish same source coordinates, explicit low CPU profile")
 var passed:=true
 for source in [a,b,c,d,e]:passed=passed and source.partition_counts_exact and source.exact_partition_witness.exact_full_packets
 var old_over:=0
 for row in b.rows:
  old_over+=int(not row.visible_budget_fits)
  for micro in row.close_microbucket_study:
   if float(micro.subcell_m)==2. and float(micro.radius)==12.:passed=passed and micro.fits
   if float(micro.subcell_m)==2. and float(micro.radius)==14.:passed=passed and not micro.fits
 passed=passed and old_over>0
 for study in [b.parent_partial_packet_study,b.parent_sticky_packet_study]:
  for row in study.rows:passed=passed and row.fits and row.before_sync_visible10_missing==0 and row.post_sync_near12_missing==0 and row.shared12_lost==0 and row.shared12_gained==0
 for row in b.parent_flora_stress_study.rows:passed=passed and not row.fits
 print("REGIONAL FULL DENSITY SOURCE BALANCE "+JSON.stringify({"scope":"actual source root plans, no live scene occupancy/legacy flora/camera/renderer/physics; nominal radial fade source math","pass":passed,"authored_native":a,"named_native":b,"authored_low":c,"irish_authored_native":d,"irish_authored_low":e}))
 quit(0 if passed else 1)
