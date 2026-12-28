extends SceneTree
## Actual immutable terrain/landcover code and original rank/clear logic.
## No live scene, physics, or renderer. Explicit fixed clearance/wood test
## fixtures are not claims of actual scene prop/tree placements.
func _initialize()->void:call_deferred("run")
func filtered(rows:Array[Dictionary])->Array[Dictionary]:
 var out:Array[Dictionary]=[]
 for d in rows:
  if d.role in [5,6]:out.append(d)
 return out
func test_source(profile:RegionalTerrainScale,art:RegionalLandcoverArt,anchor:Vector2i,label:String)->Dictionary:
 var world:=MountainWorld.new();world.regional_profile=profile
 var geo:=RegionalUplandLandscape.new();geo.profile=profile;geo.stage=profile.stage;geo.landcover=art
 geo.broad_noise.seed=134151+profile.stage*4171;geo.broad_noise.frequency=.007 if profile.stage==0 else .0045;geo.broad_noise.fractal_octaves=3
 geo.patch_noise.seed=81231+profile.stage*1181;geo.patch_noise.frequency=.022;geo.patch_noise.fractal_octaves=2
 var eco:=RegionalGroundEcology.new();eco.geo=geo;eco.world=world;eco.profile=profile;eco.stage=profile.stage
 eco.habitat_noise.seed=52483+profile.stage*293;eco.habitat_noise.frequency=.031;eco.habitat_noise.fractal_octaves=3
 eco.fine_noise.seed=81917+profile.stage*797;eco.fine_noise.frequency=.19;eco.fine_noise.fractal_octaves=2
 var keys:Array[Vector2i]=[]
 for dz in range(-2,3):
  for dx in range(-2,3):keys.append(anchor+Vector2i(dx,dz))
 # A lower-altitude source area to exercise real fern/heather predicates.
 var alternate:=Vector2i(105,10) if profile.stage==1 else Vector2i(-65,82)
 for dz in range(-1,2):
  for dx in range(-1,2):keys.append(alternate+Vector2i(dx,dz))
 # Explicit non-scene fixtures for exclusion/wood: exercise original
 # actual _is_clear and _grove at named real source coordinates.
 for cell in [anchor,alternate]:
  var p:=Vector2(cell)*16.+Vector2(7.,8.)
  geo.models=[{"tree":true}];geo.plans.append({"p":p,"physical_radius":2.1,"sku":0});geo.occupancy.append(Vector3(p.x,p.y,2.1))
  geo.occupancy.append(Vector3(p.x+5.,p.y+3.,1.4))
 eco._build_clearance()
 var tie:=Vector2i.MAX
 for dz in range(-12,13):
  for dx in range(-12,13):
   var k:=anchor+Vector2i(dx,dz)
   if eco._ranked_flora_candidates(k).is_empty():tie=k;break
  if tie!=Vector2i.MAX:break
 if tie!=Vector2i.MAX and not keys.has(tie):keys.append(tie)
 var exact:=eco._ranked_flora_known_source();var results:Array[Dictionary]=[];var total_flora:=0
 for low:bool in [false,true]:
  eco.low=low;var a:Array[Array]=[];var original_detail_count:=0;var original_core_count:=0;var original_tier2_count:=0;var retained:=0;var fern:=0;var heath:=0
  var begin:=Time.get_ticks_usec()
  eco.stable_core_cache.clear()
  for k in keys:
   var original:=eco._legacy_stable_records(k,1)
   var kept:=filtered(original);a.append(kept);original_detail_count+=original.size();retained+=kept.size()
   for d in kept:
    if int(d.role)==5:heath+=1
    else:fern+=1
  var old_ms:float=(Time.get_ticks_usec()-begin)/1000.
  for k in keys:
   original_core_count+=eco._stable_core_records(k).size();original_tier2_count+=eco.records(k,2).size()
  eco.stable_core_cache.clear();eco.ranked_flora_stats={"cells":0,"rank_candidates":0,"source_candidates":0,"terrain_queries":0,"accepted_detail":0,"retained_flora":0,"fallbacks":0}
  begin=Time.get_ticks_usec()
  for i in keys.size():
   var candidate:=eco._ranked_flora_detail(keys[i]);exact=exact and candidate==a[i]
  var new_ms:float=(Time.get_ticks_usec()-begin)/1000.
  var stats:=eco.ranked_flora_stats.duplicate();total_flora+=retained
  results.append({"low":low,"cells":keys.size(),"original_source_candidate_visits":keys.size()*RegionalGroundEcology.GRID*RegionalGroundEcology.GRID,"old_core_rows":original_core_count,"old_tier2_rows_after_inner_cap":original_tier2_count,"old_detail_rows_after_core_and_outer_cap":original_detail_count,"discarded_detail_rows":original_detail_count-retained,"retained_flora":retained,"fern":fern,"heath":heath,"ranked_stats":stats,"old_ms":old_ms,"ranked_ms":new_ms})
  exact=exact and int(stats.retained_flora)<=retained and int(stats.fallbacks)>0 and tie!=Vector2i.MAX
 var out:={"source":label,"exact":exact,"actual_retained_flora_total":total_flora,"natural_rank_or_position_tie_cell":[tie.x,tie.y],"results":results}
 eco.world=null;eco.geo=null;eco.free();world.targets.free();world.debris.free();world.free();geo.free();return out
func run()->void:
 var authored:=RegionalTerrainScale.new();authored.configure(1);var art:=RegionalLandcoverArt.new();art.configure(authored)
 var mapped:=IrishMappedTerrain.new();mapped.configure(0)
 if not mapped.loaded:printerr("named mapped source unavailable");quit(2);return
 var mapped_art:=IrishMappedLandcoverArt.new();mapped_art.configure(mapped)
 var a:=test_source(authored,art,Vector2i(102,-34),"actual authored Highland source, observed launch area")
 var b:=test_source(mapped,mapped_art,Vector2i(-1,0),"actual named Irish GLO30/landcover source")
 var ok:bool=a.exact and b.exact and a.actual_retained_flora_total>0
 print("RANKED FLORA SOURCE QA "+JSON.stringify({"scope":"actual source functions with explicit non-scene test clear/wood fixtures, no real game/render","pass":ok,"authored":a,"named_mapped":b}))
 quit(0 if ok else 1)
