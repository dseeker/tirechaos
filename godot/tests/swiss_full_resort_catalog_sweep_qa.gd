extends "res://tests/swiss_full_resort_catalog_physics_qa.gd"
## Independent bounded other-14 design sweep. Use the same tested region
## fixture, production unpark, legal terrain seat and actual Jolt ledger.
## Predeclare tire/settle choices before any result; no rescue/re-aim by outcome.
const SWEEP=[
	{"recipe":"lift_seat","tire":"monster_truck","speed":10.,"settle":0},
	{"recipe":"lodge_chair","tire":"mini_car","speed":8.,"settle":20},
	{"recipe":"lodge_wood_box","tire":"heavy_truck","speed":10.,"settle":0},
	{"recipe":"resort_map_board","tire":"heavy_truck","speed":10.,"settle":20},
	{"recipe":"ski_boots","tire":"adult_bike","speed":8.,"settle":0},
	{"recipe":"ski_lift_sheave","tire":"heavy_truck","speed":10.,"settle":20},
	{"recipe":"ski_tuning_bench","tire":"heavy_truck","speed":10.,"settle":0},
	{"recipe":"snow_fence","tire":"heavy_truck","speed":10.,"settle":20},
	{"recipe":"snow_groomer_track","tire":"heavy_truck","speed":10.,"settle":0},
	{"recipe":"snow_shovel_rack","tire":"mini_car","speed":8.,"settle":20},
	{"recipe":"snowboard_stand","tire":"heavy_truck","speed":10.,"settle":0},
	{"recipe":"snowshoe_pair","tire":"adult_bike","speed":8.,"settle":20},
	{"recipe":"trail_poles","tire":"adult_bike","speed":8.,"settle":0},
	{"recipe":"wood_toboggan","tire":"mini_car","speed":8.,"settle":20}
]
func run()->void:
	check(Catalog.allowed(),"explicit optional catalog positive for bounded other14 source fixture")
	if not Catalog.allowed():quit(1);return
	var before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	var world:=SwissTerrain.new();root.add_child(world)
	for i in SwissTerrain.POND_LOCS.size():
		var p:Vector2=SwissTerrain.POND_LOCS[i]
		world.ponds.append({"center":p,"radius":22. if i==3 else 24.,"depth":.38,"level":SwissTerrain.DEM.height(p.x,p.y)-.30})
	var landmarks:=SwissLandmarks.new();root.add_child(landmarks);landmarks.configure(world,false)
	var registry:=SwissTargetField.new();root.add_child(registry);registry.configure(world,true,landmarks)
	check(registry.source_count==8976 and registry.resort_catalog_sites.size()==68,"actual full registered source field and 17 recipe placements")
	for rec in SWEEP:
		var options:=source_cases(registry,world,rec.recipe)
		check(not options.is_empty(),"one predeclared highest normal registered real tile seat "+rec.recipe)
		if options.is_empty():continue
		await run_case(world,landmarks,options[0].spec,rec)
	check(before==(FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"),"ordinary career save unchanged")
	registry.queue_free();world.queue_free();landmarks.queue_free();await process_frame
	print("SWISS FULL CATALOG OTHER14 SWEEP ",checks-bad,"/",checks," failures=",bad);quit(int(bad>0))
