extends SceneTree
## Actual source sampling code, current real stage source, no game/renderer.
func _initialize()->void:call_deferred("run")
func digest(data:PackedByteArray)->String:
 var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(data);return h.finish().hex_encode()
func candidate_positions(anchor:Vector2i)->PackedVector2Array:
 var points:=PackedVector2Array()
 # Actual visual grid: 2m global sample locations for 4m and 16m cells.
 # Chosen around established launch cells; this isn't a live residency trace.
 for layer:int in [2,1,0]:
  var size:=4. if layer==2 else 16.;var radius:=5 if layer==2 else 3
  var base:=Vector2i((Vector2(anchor)*4./size).floor());var g:=ceili(size/2.)
  for dz in range(-radius,radius+1):
   for dx in range(-radius,radius+1):
    var corner:=Vector2(base+Vector2i(dx,dz))*size
    for z in range(g+1):
     for x in range(g+1):points.append(corner+Vector2(x,z)*size/float(g))
 return points
func test_source(profile:RegionalTerrainScale,anchor:Vector2i,landcover:RegionalLandcoverArt,label:String)->Dictionary:
 var world:=MountainWorld.new();world.regional_profile=profile
 var geo:=RegionalUplandLandscape.new();geo.profile=profile;geo.stage=profile.stage;geo.landcover=landcover
 var grass:=RegionalOpenGrass.new();grass.world=world;grass.profile=profile;grass.geo=geo;grass.stage=profile.stage
 var ecology:=RegionalGroundEcology.new();ecology.fine_noise.seed=81917+profile.stage*797;ecology.fine_noise.frequency=.19;ecology.fine_noise.fractal_octaves=2
 grass.eco=ecology;grass.corner_cache_active=true;grass.habitat_source_id=landcover.get_instance_id()
 var points:=candidate_positions(anchor)
 var a:=PackedColorArray();var b:=PackedColorArray();var direct:Array[float]=[];var cached:Array[float]=[];var exact:=true;var count:=0;var hits:=0;var resets:=0
 for rep in 3:
  a.clear();var start:=Time.get_ticks_usec()
  for p in points:a.append(grass._site(p))
  direct.append((Time.get_ticks_usec()-start)/1000.)
  b.clear();grass.habitat_cache_active=true;grass.habitat_sample_cache.clear();grass.habitat_cache_hits=0;grass.habitat_cache_misses=0;grass.habitat_cache_resets=0;start=Time.get_ticks_usec()
  for p in points:b.append(grass._grid_site(p))
  hits=grass.habitat_cache_hits;count=grass.habitat_cache_misses;resets=grass.habitat_cache_resets
  cached.append((Time.get_ticks_usec()-start)/1000.);exact=exact and a==b
 var records_equal:=true;var accepted:=0
 for low:bool in [false,true]:
  grass.low=low
  for layer:int in [2,1,0]:
   var size:=4. if layer==2 else 16.;var key:=Vector2i((Vector2(anchor)*4./size).floor())
   grass.habitat_cache_active=false;var original:=grass.records(key,layer,size)
   grass.habitat_cache_active=true;var reused:=grass.records(key,layer,size)
   records_equal=records_equal and original==reused;accepted+=original.size()
 # Force real bounded eviction via exact source sampling and check after clear.
 var reset_points:=PackedVector2Array()
 for ix in 4200:reset_points.append(Vector2(anchor)*4.+Vector2(ix%100,ix/100)*2.)
 grass.habitat_sample_cache.clear();grass.habitat_cache_resets=0
 for q in reset_points:
  var old:=grass._site(q);var new:=grass._grid_site(q);exact=exact and old==new
 var reset_ok:=grass.habitat_cache_resets>=1 and grass.habitat_sample_cache.size()<=RegionalOpenGrass.HABITAT_SAMPLE_LIMIT
 var out:={"source":label,"queries":points.size(),"source_evaluations":count,"cache_hits":hits,"cache_resets":resets,"direct_ms":direct,"reuse_ms":cached,"exact":exact,"actual_source_record_packets_exact":records_equal,"accepted_record_packets":accepted,"bounded_eviction_exact":reset_ok,"direct_sha256":digest(a.to_byte_array()),"reuse_sha256":digest(b.to_byte_array())}
 grass.eco=null;grass.world=null;grass.geo=null;ecology.free();world.free();geo.free();return out
func run()->void:
 var authored:=RegionalTerrainScale.new();authored.configure(1)
 var art:=RegionalLandcoverArt.new()
 # Same actual `configure` source art; no scene or material import.
 art.configure(authored)
 var mapped:=IrishMappedTerrain.new();mapped.configure(0)
 if not mapped.loaded:printerr("named mapped source unavailable");quit(2);return
 var mapped_art:=IrishMappedLandcoverArt.new();mapped_art.configure(mapped)
 var a:=test_source(authored,Vector2i(410,-133),art,"authored Highland actual source")
 var b:=test_source(mapped,Vector2i(-3,0),mapped_art,"named mapped Irish actual GLO30/landcover source")
 var ok:bool=a.exact and b.exact and a.actual_source_record_packets_exact and b.actual_source_record_packets_exact and a.bounded_eviction_exact and b.bounded_eviction_exact and a.direct_sha256==a.reuse_sha256 and b.direct_sha256==b.reuse_sha256
 print("HABITAT EXACT SOURCE MICROBENCH "+JSON.stringify({"scope":"actual source math, selected real launch grids, no live scene","pass":ok,"authored":a,"named_mapped":b}))
 quit(0 if ok else 1)
