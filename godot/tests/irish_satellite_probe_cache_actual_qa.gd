extends SceneTree
# Actual MountainWorld surface/water methods and configured IrishRegionalTerrain,
# with no full game, no rendering, no physics-body or score mutation.
var failures:=0
var checks:=0
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func original(source:MountainWorld)->Dictionary:
	# Independent exact original algorithm retained verbatim except counters.
	var start:=Time.get_ticks_usec()
	var raw:=IrishSatelliteMacro.decode()
	if raw==null:return {}
	var image:=Image.create(IrishSatelliteMacro.MASK_SIZE.x,IrishSatelliteMacro.MASK_SIZE.y,false,Image.FORMAT_RGBA8)
	image.fill(Color(.5,.5,.5,0.))
	var source_count:=0;var safe_count:=0;var terrain_rejected:=0;var wet_rejected:=0;var attempted:=0;var water_queries:=0
	for z in IrishSatelliteMacro.SIZE.y:
		for x in IrishSatelliteMacro.SIZE.x:
			var c:=raw.get_pixel(x,z)
			if c.a<=0.:continue
			source_count+=1
			for cz in 2:
				for cx in 2:
					var sub:=Vector2i(x*2+cx,z*2+cz)
					var p:=IrishSatelliteMacro.MINIMUM+(Vector2(sub)+Vector2(.5,.5))*IrishSatelliteMacro.MASK_STEP
					var all_grass:=true;var all_dry:=true
					for dx in [-2.5,0.,2.5]:
						for dz in [-2.5,0.,2.5]:
							var q:=p+Vector2(dx,dz)
							attempted+=1
							if source.surface_kind(q.x,q.y)!="GRASS":all_grass=false;break
							water_queries+=1
							if source.lake_distance(q.x,q.y)<=1.30:all_dry=false;break
						if not all_grass or not all_dry:break
					if not all_dry:wet_rejected+=1
					if not all_grass:terrain_rejected+=1
					if not all_dry or not all_grass:continue
					image.set_pixelv(sub,c);safe_count+=1
	return {"image":image,"source_count":source_count,"safe_count":safe_count,"terrain_rejected":terrain_rejected,"wet_rejected":wet_rejected,"raw_sha":IrishSatelliteMacro.RAW_SHA,"actual_mask_sha":IrishSatelliteMacro.digest(image.get_data()),"physics_writes":0,"mask_step":IrishSatelliteMacro.MASK_STEP,"attempted_probes":attempted,"surface_queries":attempted,"water_queries":water_queries,"elapsed_usec":Time.get_ticks_usec()-start}
func run()->void:
	var args:=OS.get_cmdline_user_args()
	var expected:=args.has("--irish-satellite-probe-cache-review") and not args.has("--no-irish-satellite-probe-cache-review")
	ck(ExperimentalFeatures.definitions().size()==108 and ExperimentalFeatures.runtime_requested(IrishSatelliteMacro.PROBE_CACHE_ID)==expected,"actual exact optional cache registry, default OFF and explicit negative wins")
	ck(not ExperimentalFeatures.effective_requested(IrishSatelliteMacro.PROBE_CACHE_ID,PackedStringArray(["--irish-satellite-probe-cache-review"]),false),"cache cannot bypass original satellite source dependency")
	var world:=MountainWorld.new()
	world.biome=0
	var profile:=IrishRegionalTerrain.new();profile.configure();world.regional_profile=profile
	ck(profile.rolling_meadows_active and profile.opw_field_relief_active and profile.early_district_active and profile.broad_saddles_active and profile.tributary_active and profile.natural_banks_active,"actual exact current physical profile, not a synthetic classification")
	var lattice_errors:=0;var lattice_posts:=0
	for z in IrishSatelliteMacro.MASK_SIZE.y:
		for x in IrishSatelliteMacro.MASK_SIZE.x:
			var sub:=Vector2i(x,z)
			var p:=IrishSatelliteMacro.MINIMUM+(Vector2(sub)+Vector2(.5,.5))*IrishSatelliteMacro.MASK_STEP
			for ix in 3:
				for iz in 3:
					var q:=p+Vector2(float(ix-1)*2.5,float(iz-1)*2.5)
					var exact:=IrishSatelliteMacro.MINIMUM+Vector2(sub*2+Vector2i(ix,iz))*2.5
					if q!=exact:lattice_errors+=1
					lattice_posts+=1
	ck(lattice_errors==0 and lattice_posts==497664,"all exact source probe coordinates equal true 2.5m lattice indices, not quantized")
	var diagnostics:Dictionary={}
	var reference:=original(world)
	var candidate:=IrishSatelliteMacro.prepare(world,diagnostics)
	ck(not reference.is_empty() and not candidate.is_empty(),"actual original and candidate raw source masks")
	if reference.is_empty() or candidate.is_empty():world.free();quit(failures+1);return
	var keys:=["source_count","safe_count","terrain_rejected","wet_rejected","raw_sha","actual_mask_sha","physics_writes","mask_step"]
	for key in keys:ck(reference[key]==candidate[key],"exact original actual result "+key)
	ck(reference.image.get_data()==candidate.image.get_data(),"all actual source RGBA8 mask bytes identical, including every absent/eligible subcell")
	var production:=IrishSatelliteMacro.prepare(world)
	ck(not production.is_empty() and production.image.get_data()==reference.image.get_data() and production.actual_mask_sha==reference.actual_mask_sha and production.safe_count==reference.safe_count and production.terrain_rejected==reference.terrain_rejected and production.wet_rejected==reference.wet_rejected,"exact actual default production call also preserves all mask bytes and counters")
	ck(reference.source_count==10107 and reference.safe_count>=1000,"actual complete source and physical dry mask")
	ck(diagnostics.attempted_probes==reference.attempted_probes and diagnostics.surface_queries+diagnostics.cache_hits==diagnostics.attempted_probes and diagnostics.cached==expected,"same actual early-break probe sequence and runtime cache owner")
	if expected:
		ck(diagnostics.cache_bytes==222145 and diagnostics.cache_hits>0 and diagnostics.surface_queries<reference.surface_queries and diagnostics.water_queries<reference.water_queries,"actual repeated soil/water queries eliminated in bounded invocation cache")
	else:
		ck(diagnostics.cache_bytes==0 and diagnostics.cache_hits==0 and diagnostics.surface_queries==reference.surface_queries and diagnostics.water_queries==reference.water_queries,"actual stock/explicit negative original query counts unchanged")
	var stats:Dictionary={}
	for key in keys:stats[key]=candidate[key]
	print("IRISH_SATELLITE_CACHE_ACTUAL "+JSON.stringify({"expected":expected,"checks":checks,"failures":failures,"stats":stats,"cache_diagnostics":diagnostics,"reference_diagnostics":{"attempted_probes":reference.attempted_probes,"surface_queries":reference.surface_queries,"water_queries":reference.water_queries,"elapsed_usec":reference.elapsed_usec},"lattice_errors":lattice_errors,"lattice_posts":lattice_posts,"actual_profile":profile.get_script().resource_path,"full_game_built":false,"gpu_performance_claim":false}))
	world.regional_profile=null;world.free();profile=null;reference.clear();candidate.clear();production.clear()
	await process_frame
	quit(failures)
