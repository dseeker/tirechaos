extends SceneTree
## Lightweight actual terrain-source query microbenchmark only. No scene,
## tire, renderer, physics, or accepted-root residency/visual qualification.
## Use exact real source candidate grid parameters and previously observed
## actual launch cells, before habitat acceptance.
func _initialize()->void:call_deferred("run")
func actual_candidate_grid(key:Vector2i,stage:int)->PackedVector2Array:
 var size:=4.;var layer:=2;var grid:=roundi(size/.061);var step:=size/float(grid)
 var corner:=Vector2(key)*size
 var rng:=RandomNumberGenerator.new();rng.seed=73529+stage*19231+layer*2191+key.x*73856093+key.y*19349663
 var result:=PackedVector2Array()
 for z in grid:
  for x in grid:
   result.append(corner+Vector2(x+rng.randf(),z+rng.randf())*step)
   # Consume exact original candidate chance/hue/rank draws. No accepted
   # root mask here: only actual pre-acceptance source terrain queries.
   rng.randf();rng.randf();rng.randf()
 return result
func digest(bytes:PackedByteArray)->String:
 var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(bytes);return h.finish().hex_encode()
func sample(profile:RegionalTerrainScale,launch:Vector2i,stage:int,label:String)->Dictionary:
 var groups:Array[PackedVector2Array]=[]
 for z in range(-1,2):
  for x in range(-1,2):
   groups.append(actual_candidate_grid(launch+Vector2i(x,z),stage))
 var source:PackedFloat64Array=PackedFloat64Array()
 var cached:PackedFloat64Array=PackedFloat64Array()
 var direct_ms:Array[float]=[];var cached_ms:Array[float]=[]
 var unique:=0;var exact:=true
 for rep in 3:
  var begin:=Time.get_ticks_usec()
  source.clear()
  for positions in groups:
   for q in positions:source.append(profile.collision_height(q.x,q.y))
  direct_ms.append(float(Time.get_ticks_usec()-begin)/1000.)
  begin=Time.get_ticks_usec();cached.clear();unique=0
  for positions in groups:
   var cell_corner_cache:Dictionary={}
   for q in positions:cached.append(profile.visual_collision_height_cached(q.x,q.y,cell_corner_cache))
   unique+=cell_corner_cache.size()
  cached_ms.append(float(Time.get_ticks_usec()-begin)/1000.)
  exact=exact and source==cached
 # Explicit actual source grid-edge and both-triangle probes at same
 # observed real cell. Check integer negative coordinates and u+v=1.
 var h:=float(profile.fine_spacing_m);var anchor:=Vector2(launch)*4.
 var cache:Dictionary={};var boundary_exact:=true
 for dz in range(-1,2):
  for dx in range(-1,2):
   var base:=anchor+Vector2(dx,dz)*h
   for uv in [Vector2.ZERO,Vector2(.25,.25),Vector2(.5,.5),Vector2(.75,.75),Vector2(1.,0.),Vector2(0.,1.)]:
    var q:Vector2=base+Vector2(uv)*h
    boundary_exact=boundary_exact and profile.collision_height(q.x,q.y)==profile.visual_collision_height_cached(q.x,q.y,cache)
 return {"source":label,"actual_launch_cell":[launch.x,launch.y],"candidate_queries":source.size(),"unique_corner_entries":unique,"all_candidate_height_doubles_exact":exact,"actual_grid_boundary_and_diagonal_exact":boundary_exact,"direct_sha256":digest(source.to_byte_array()),"cached_sha256":digest(cached.to_byte_array()),"direct_ms":direct_ms,"cached_ms":cached_ms}
func run()->void:
 var authored:=RegionalTerrainScale.new();authored.configure(1)
 var mapped:=IrishMappedTerrain.new();mapped.configure(0)
 if not mapped.loaded:printerr("actual mapped source unavailable");quit(2);return
 var a:=sample(authored,Vector2i(410,-133),1,"actual original authored Highland profile, observed launch grid")
 var b:=sample(mapped,Vector2i(-3,0),0,"actual existing GLO30 DSM/2m Irish mapped source, observed default launch grid")
 var ok:bool=a.all_candidate_height_doubles_exact and a.actual_grid_boundary_and_diagonal_exact and b.all_candidate_height_doubles_exact and b.actual_grid_boundary_and_diagonal_exact and a.direct_sha256==a.cached_sha256 and b.direct_sha256==b.cached_sha256
 print("EXACT CORNER SOURCE MICROBENCH "+JSON.stringify({"scope":"lightweight actual terrain query only, not scene/game/rendered proof","checks_pass":ok,"authored":a,"named_mapped":b}))
 quit(0 if ok else 1)
