extends SceneTree
# Isolated actual Godot CPU cache test, no rendered FPS or simulated run.
const Summit=preload("res://scripts/storm_summit_terrain.gd")
func _initialize()->void:call_deferred("run")
func run()->void:
	var start:=Time.get_ticks_usec()
	var cache:=Summit.build_height_cache()
	var build_ms:=(Time.get_ticks_usec()-start)/1000.
	var rng:=RandomNumberGenerator.new();rng.seed=571234
	var points:=PackedVector2Array()
	for i in 20000:points.append(Vector2(rng.randf_range(Summit.X0-5.,Summit.X1+5.),rng.randf_range(Summit.Z0-5.,Summit.Z1+5.)))
	points.append_array(PackedVector2Array([Vector2(Summit.X0,Summit.Z0),Vector2(Summit.X1,Summit.Z1),Vector2(12.,15.),Vector2(-850.37,-40.3),Vector2(-466.7,30.2)]))
	var old:=PackedFloat64Array();old.resize(points.size())
	start=Time.get_ticks_usec()
	for i in points.size():old[i]=Summit.height(points[i].x,points[i].y)
	var legacy_ms:=(Time.get_ticks_usec()-start)/1000.
	var next:=PackedFloat64Array();next.resize(points.size())
	start=Time.get_ticks_usec()
	for i in points.size():next[i]=Summit.height_from_cache(cache,points[i].x,points[i].y)
	var cached_ms:=(Time.get_ticks_usec()-start)/1000.
	var max_error:=0.0
	for i in old.size():max_error=maxf(max_error,absf(old[i]-next[i]))
	var exact:=old==next
	var memory:=cache.size()*8
	print("STORM HEIGHT CACHE "+JSON.stringify({"samples":points.size(),"exact":exact,"max_error_m":max_error,"cache_bytes":memory,"build_ms":build_ms,"legacy_query_ms":legacy_ms,"cached_query_ms":cached_ms,"query_speedup":legacy_ms/maxf(cached_ms,.00001)}))
	print(("PASS" if exact else "FAIL")+" identical interpolated source values at both triangles, exact boundaries and analytic fallback")
	print(("PASS" if memory<600000 else "FAIL")+" bounded double precision cache")
	quit(0 if exact and memory<600000 else 1)
