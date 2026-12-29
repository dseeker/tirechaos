extends SceneTree
## Named source-only real raster/material/CPU roots. No terrain body/game/render.
var fails:=0
func check(ok:bool,label:String)->void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:fails+=1
func _initialize()->void:call_deferred("run")
func digest(rows:Array)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256)
	for d in rows:h.update(str(d).to_utf8_buffer())
	return h.finish().hex_encode()
func run()->void:
	var expected:=OS.get_cmdline_user_args().has("--expect-open-current")
	var terrain:=IrishMappedTerrain.new();terrain.configure();check(terrain.loaded,"actual verified national source loaded")
	var world:=MountainWorld.new();world.regional_profile=terrain;world.biome=0
	var geo:=IrishMappedHabitat.new();geo.world=world;geo.profile=terrain;geo.stage=0;geo.low_budget=false
	var source:=IrishMappedLandcoverArt.new();source.configure(terrain);geo.landcover=source
	var ecology:=RegionalGroundEcology.new();check(ecology.configure(geo),"actual source mesh materials, policy configure")
	var has_open:=false
	for prop in ecology.get_property_list():
		if prop.name=="open_grass_enabled":has_open=bool(ecology.get("open_grass_enabled"));break
	check(has_open==expected,"expected actual registry/source effective backend")
	check(ecology.stable_stream==OS.get_cmdline_user_args().has("--expect-stable-current"),"expected formal Stable registry decision")
	var eye:=Vector2(-13.5512018203735,-2.35204696655273);var hit:=Vector2(-11.8441524505615,-1.27356135845184)
	var source_counts:Dictionary={}
	for r in [4.0,8.0,12.0,22.0,32.0]:
		var radius:float=r;var cnt:=0;var bad:=0
		for xi in range(floori((eye.x-radius+2702)/2.0),ceili((eye.x+radius+2702)/2.0)+1):
			for zi in range(floori((eye.y-radius+330)/2.0),ceili((eye.y+radius+330)/2.0)+1):
				var p:=Vector2(-2701+2*xi,-329+2*zi)
				if p.distance_to(eye)>radius:continue
				cnt+=1
				if terrain.class_at(p)!=1:bad+=1
		source_counts[str(r)]=[cnt,bad]
		check(bad==0,"actual camera radius %.0fm homogeneous improved grass"%radius)
	print("SOURCE CAMERA ",JSON.stringify(source_counts))
	if expected:
		var blade:Variant=ecology.get("open_grass");var snap:Dictionary=blade.snapshot();check(snap.mapped_population_active and snap.corner_cache_active,"actual named population + exact cache active")
		check(ecology._stable_global_limit()==Vector2i(210000,1450000),"original native OpenGrass global ceiling")
		var all_rows:=0;var max_seat:=0.0
		for key in [Vector2i(-4,-1),Vector2i(-3,-1),Vector2i(-3,0)]:
			var rows:Array=blade.records(key,2,4.0);blade.corner_cache_active=false;var uncached:Array=blade.records(key,2,4.0);blade.corner_cache_active=true
			check(rows==uncached,"actual source CPU rows cache parity "+str(key));all_rows+=rows.size()
			for d in rows:
				var p:Vector2=d.p;max_seat=maxf(max_seat,absf(d.pose.origin.y+.008-world.surface_fx_height(p.x,p.y)))
			check(rows.size()>1000,"actual dense source-root population for near field "+str(key));print("SOURCE ROOT CELL ",str(key)," ",rows.size()," ",digest(rows))
		check(max_seat<.00002,"actual source support seats, no physical terrain change")
		check(blade.contact_habitat(hit),"real hit point accepted actual mapped grass")
		print("SOURCE BLADE TOTAL ",all_rows," MAX_SEAT_M ",max_seat," SNAP ",JSON.stringify(blade.snapshot()))
	else:
		for layer in 3:
			var key:=ecology._key(eye,ecology._stable_size(layer));var rows:Array=ecology._stable_records(key,layer)
			print("SOURCE LEGACY CELL ",layer," ",key," ",rows.size()," ",digest(rows))
		check(ecology._stable_global_limit()==Vector2i(9500,1450000),"existing formal native coverage cap")
	ecology.free();geo.free();world.targets.free();world.debris.free();world.free();print("CURRENT NAMED GRASS SOURCE QA ",fails," failures; no live game, no native renderer");quit(0 if fails==0 else 1)
