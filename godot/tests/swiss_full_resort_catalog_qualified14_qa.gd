extends "res://tests/swiss_full_resort_catalog_sweep_qa.gd"
## All fourteen individually qualified designs, same predeclared source
## route choices from the original three and original other14 sequence.
## Runtime flag intentionally yields stock boxes for three held recipes.
func run()->void:
	check(Catalog.allowed() and Catalog.qualified_requested() and Catalog.qualified_eligible("snow_fence"),"explicit qualified14 and both parent flags")
	if not Catalog.allowed() or not Catalog.qualified_requested() or not Catalog.qualified_eligible("snow_fence"):quit(1);return
	var before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	var world:=SwissTerrain.new();root.add_child(world)
	for i in SwissTerrain.POND_LOCS.size():
		var p:Vector2=SwissTerrain.POND_LOCS[i]
		world.ponds.append({"center":p,"radius":22. if i==3 else 24.,"depth":.38,"level":SwissTerrain.DEM.height(p.x,p.y)-.30})
	var landmarks:=SwissLandmarks.new();root.add_child(landmarks);landmarks.configure(world,false)
	var registry:=SwissTargetField.new();root.add_child(registry);registry.configure(world,true,landmarks)
	check(registry.source_count==8976 and registry.resort_catalog_sites.size()==68,"original17 source recipe site selection unchanged; held source IDs remain registered")
	var recs:Array=CASES.duplicate();recs.append_array(SWEEP)
	var count:=0
	for rec in recs:
		if not Catalog.qualified_eligible(rec.recipe):continue
		count+=1
		var options:=source_cases(registry,world,rec.recipe)
		check(not options.is_empty(),"existing exact qualified14 source seat "+rec.recipe)
		if options.is_empty():continue
		await run_case(world,landmarks,options[0].spec,rec)
	check(count==14,"exact fourteen qualified source designs in same original predeclared launch paths")
	check(before==(FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"),"ordinary career save unchanged")
	registry.queue_free();world.queue_free();landmarks.queue_free();await process_frame
	print("SWISS QUALIFIED14 ACTUAL SWEEP ",checks-bad,"/",checks," failures=",bad);quit(int(bad>0))
