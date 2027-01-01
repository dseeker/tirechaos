extends SceneTree
# Actual configured regional terrain and actual source material field atlas.
# No runtime game/world build, no renderer, no physics-body or score edits.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func digest(image:Image)->String:return IrishSatelliteMacro.digest(image.get_data())
func run()->void:
	var args:=OS.get_cmdline_user_args()
	var expected:=args.has("--irish-field-height-probe-cache-review") and not args.has("--no-irish-field-height-probe-cache-review")
	ck(ExperimentalFeatures.definitions().size()==110 and ExperimentalFeatures.runtime_requested(RegionalLandcoverArt.FIELD_HEIGHT_CACHE_ID)==expected,"actual source registry default-OFF cache and explicit negative wins")
	ck(not ExperimentalFeatures.effective_requested(RegionalLandcoverArt.FIELD_HEIGHT_CACHE_ID,PackedStringArray(["--irish-field-height-probe-cache-review"]),false),"cache cannot bypass original field-material dependency")
	var world:=MountainWorld.new();world.biome=0
	var profile:=IrishRegionalTerrain.new();profile.configure();world.regional_profile=profile
	ck(profile.rolling_meadows_active and profile.early_district_active and profile.broad_saddles_active and profile.opw_field_relief_active and profile.tributary_active,"actual exact current regional terrain source, no synthetic geometry")
	var art:=RegionalLandcoverArt.new()
	var start:=Time.get_ticks_usec()
	art.configure(profile);art.configure_opening_fan(world)
	var build_elapsed:=Time.get_ticks_usec()-start
	ck(art.field_material_active and art.field_material_source=="mapped_wicklow_actual" and is_instance_valid(art.mosaic_field) and art.opening_atlas!=null,"actual current source field atlas and original mapped material")
	if failures>0:world.free();quit(failures);return
	var actual_full:=art.opening_atlas.get_data()
	var actual_full_sha:=digest(art.opening_atlas)
	var actual_stats:=art.field_material_stats.duplicate(true)
	var actual_cache_stats:=art.field_height_probe_stats.duplicate(true)
	var broad_size:=art.meadow_size;var near_size:=RegionalLandcoverArt.OPENING_SIZE
	ck(broad_size==Vector2i(181,121) and near_size==Vector2i(111,141),"both existing exact meter-aligned atlas bands")
	var broad:=art.opening_atlas.get_region(Rect2i(art.field_material_meadow_origin,broad_size))
	var near:=art.opening_atlas.get_region(Rect2i(art.field_material_opening_origin,near_size))
	# Invoke literally original production algorithm independently on the
	# same actual physical profile and shared actual mapped field source.
	var legacy_times:Dictionary={}
	start=Time.get_ticks_usec()
	var original_broad:=art._field_type_atlas_legacy(world,art.mosaic_field,art.meadow_min,art.meadow_span,broad_size)
	legacy_times[str(broad_size)]=Time.get_ticks_usec()-start
	start=Time.get_ticks_usec()
	var original_near:=art._field_type_atlas_legacy(world,art.mosaic_field,RegionalLandcoverArt.OPENING_MIN,RegionalLandcoverArt.OPENING_SPAN,near_size)
	legacy_times[str(near_size)]=Time.get_ticks_usec()-start
	ck(broad.get_data()==original_broad.get_data(),"all actual broad source band RGBA8 bytes identical")
	ck(near.get_data()==original_near.get_data(),"all actual near source band RGBA8 bytes identical")
	ck(actual_stats==art.field_material_stats,"all original moisture/field/wet/dirt counts and extrema byte-exact unchanged")
	var reference_atlas:=art.opening_atlas.duplicate()
	art._copy_padded(reference_atlas,original_broad,art.field_material_meadow_origin)
	art._copy_padded(reference_atlas,original_near,art.field_material_opening_origin)
	ck(actual_full==reference_atlas.get_data() and actual_full_sha==digest(reference_atlas),"every complete actual packed atlas pixel including duplicated borders exactly unchanged")
	var original_queries:Dictionary={}
	for size in [broad_size,near_size]:
		var key:=str(size);var count:int=int(actual_stats[key].grass)*5
		original_queries[key]=count
		if expected:
			var row:Dictionary=actual_cache_stats.get(key,{})
			ck(row.get("attempts",0)==count and row.get("cache_hits",0)>0 and row.get("actual_height_queries",count)<count and row.get("actual_height_queries",0)+row.get("cache_hits",0)==count and row.get("fallback_queries",-1)==0,"actual exact coordinate reuse and unchanged source query sequence "+key)
			ck(row.get("cache_bytes",0)==(793881 if size==broad_size else 150075),"bounded one-band Float64 cache size "+key)
		else:ck(actual_cache_stats.is_empty(),"original production path no height cache allocation "+key)
	var full_size:=art.opening_atlas.get_size()
	print("IRISH_FIELD_HEIGHT_CACHE_ACTUAL "+JSON.stringify({"expected":expected,"checks":checks,"failures":failures,"full_sha":actual_full_sha,"full_size":[full_size.x,full_size.y],"broad_sha":digest(broad),"near_sha":digest(near),"base_sha":digest(art.image),"stats":actual_stats,"cache_diagnostics":actual_cache_stats,"original_height_queries":original_queries,"legacy_elapsed_usec":legacy_times,"actual_full_build_elapsed_usec":build_elapsed,"actual_profile":profile.get_script().resource_path,"actual_source":art.field_material_source,"physical_gpu_claim":false,"full_game_built":false,"quality_downgrade":false}))
	world.regional_profile=null;world.free();profile=null;art=null
	await process_frame
	quit(failures)
